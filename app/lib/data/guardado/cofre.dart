import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// RN-355 (4): quanto tempo cada dado guardado vale. Vencido, ainda
/// aparece, com um carregando discreto até o servidor responder.
/// Números em configuração (RN-247).
class ValidadeGuardado {
  static Duration conversas = const Duration(days: 7);
  static Duration atividade = const Duration(days: 7);
  static Duration enderecos = const Duration(days: 30);
  static Duration perfil = const Duration(days: 30);
  static Duration profissoes = const Duration(days: 3);
}

/// Onde o cofre grava os textos (já criptografados). Trocado nos testes.
abstract class ArmazemCofre {
  Future<String?> ler(String nome);
  Future<void> gravar(String nome, String valor);

  /// Apaga tudo o que começa com [prefixo].
  Future<void> apagar(String prefixo);
}

class ArmazemPreferencias implements ArmazemCofre {
  @override
  Future<String?> ler(String nome) async =>
      (await SharedPreferences.getInstance()).getString(nome);

  @override
  Future<void> gravar(String nome, String valor) async =>
      (await SharedPreferences.getInstance()).setString(nome, valor);

  @override
  Future<void> apagar(String prefixo) async {
    final p = await SharedPreferences.getInstance();
    for (final k in p.getKeys().where((k) => k.startsWith(prefixo)).toList()) {
      await p.remove(k);
    }
  }
}

/// Só em memória (testes).
class ArmazemMemoria implements ArmazemCofre {
  final dados = <String, String>{};

  @override
  Future<String?> ler(String nome) async => dados[nome];

  @override
  Future<void> gravar(String nome, String valor) async => dados[nome] = valor;

  @override
  Future<void> apagar(String prefixo) async =>
      dados.removeWhere((k, _) => k.startsWith(prefixo));
}

/// A chave do cofre: no Keychain/Keystore do celular (RN-355). Trocada nos
/// testes.
abstract class GuardaChave {
  Future<String?> ler();
  Future<void> gravar(String chave);
}

class GuardaChaveSegura implements GuardaChave {
  static const _nome = 'tatu.cofre.chave';
  static const _seguro = FlutterSecureStorage();

  @override
  Future<String?> ler() => _seguro.read(key: _nome);

  @override
  Future<void> gravar(String chave) => _seguro.write(key: _nome, value: chave);
}

class GuardaChaveMemoria implements GuardaChave {
  String? chave;

  @override
  Future<String?> ler() async => chave;

  @override
  Future<void> gravar(String c) async => chave = c;
}

/// Um dado guardado e a hora em que chegou do servidor.
typedef Guardado = ({Object? valor, DateTime em});

/// RN-355: os dados que o app guarda no celular para abrir na hora.
/// Criptografados (AES-GCM; a chave fica no cofre do celular), separados
/// por conta e com a data em que chegaram. Mudou o formato numa
/// atualização ([versaoFormato]): o guardado antigo é descartado.
class Cofre {
  Cofre({ArmazemCofre? armazem, GuardaChave? chave})
    : armazem = armazem ?? ArmazemPreferencias(),
      _guardaChave = chave ?? GuardaChaveSegura();

  /// Sobe quando o formato do que é guardado muda.
  static const versaoFormato = 1;

  static const _prefixo = 'tatu.cofre.';
  static const _versao = '${_prefixo}versao';
  static const _conta = '${_prefixo}conta';

  final ArmazemCofre armazem;
  final GuardaChave _guardaChave;
  final _aes = AesGcm.with256bits();
  SecretKey? _segredo;

  /// Conta dona do que está aberto (nulo = nada aberto).
  String? conta;

  /// A conta guardada da última vez (para abrir antes do servidor).
  Future<String?> ultimaConta() async {
    if (await armazem.ler(_versao) != '$versaoFormato') return null;
    return armazem.ler(_conta);
  }

  /// Abre o cofre de [id]. Formato antigo ou outra conta: apaga tudo antes
  /// (trocar de conta nunca mostra nada da outra).
  Future<void> abrir(String id) async {
    final versao = await armazem.ler(_versao);
    final dono = await armazem.ler(_conta);
    if (versao != '$versaoFormato' || dono != id) {
      await armazem.apagar(_prefixo);
      await armazem.gravar(_versao, '$versaoFormato');
      await armazem.gravar(_conta, id);
    }
    conta = id;
  }

  Future<SecretKey> _chave() async {
    if (_segredo case final s?) return s;
    var b64 = await _guardaChave.ler();
    if (b64 == null) {
      final r = Random.secure();
      b64 = base64Encode(List.generate(32, (_) => r.nextInt(256)));
      await _guardaChave.gravar(b64);
    }
    return _segredo = SecretKey(base64Decode(b64));
  }

  String _nome(String chave) => '$_prefixo${conta ?? '-'}.$chave';

  Future<void> guardar(String chave, Object? valor) async {
    if (conta == null) return;
    final texto = jsonEncode({
      'em': DateTime.now().toUtc().toIso8601String(),
      'v': valor,
    });
    final caixa = await _aes.encrypt(
      utf8.encode(texto),
      secretKey: await _chave(),
    );
    await armazem.gravar(_nome(chave), base64Encode(caixa.concatenation()));
  }

  Future<Guardado?> ler(String chave) async {
    if (conta == null) return null;
    final b64 = await armazem.ler(_nome(chave));
    if (b64 == null) return null;
    try {
      final caixa = SecretBox.fromConcatenation(
        base64Decode(b64),
        nonceLength: _aes.nonceLength,
        macLength: _aes.macAlgorithm.macLength,
      );
      final texto = utf8.decode(
        await _aes.decrypt(caixa, secretKey: await _chave()),
      );
      final j = jsonDecode(texto) as Map;
      return (valor: j['v'], em: DateTime.parse(j['em'] as String).toLocal());
    } catch (e) {
      // Estragado ou de outra chave: como se não houvesse.
      debugPrint('cofre: $chave ilegível ($e)');
      return null;
    }
  }

  /// Sair ou excluir a conta: apaga tudo do aparelho.
  Future<void> apagarTudo() async {
    conta = null;
    await armazem.apagar(_prefixo);
  }
}
