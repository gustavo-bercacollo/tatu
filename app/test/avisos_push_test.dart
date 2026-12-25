import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/avisos_push.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/notificacoes.dart';
import 'package:tatu/data/notificacoes_profissional.dart';

/// Issue #87: o aparelho se inscreve nos avisos com o app fechado e o
/// servidor guarda a inscrição (`20261209000001_avisos_push.sql`).
class _Servidor implements Login {
  final chamadas = <(String, Map<String, Object?>)>[];
  Object? chave = 'chave-publica';
  bool falhar = false;

  /// #431: registros que o Firebase já recusou.
  final recusados = <String>{};

  @override
  bool get ativo => true;

  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async {
    if (falhar) throw const ErroLogin('Sem internet.');
    chamadas.add((nome, dados));
    if (nome == 'chave_publica_push') return chave;
    if (nome == 'registrar_aparelho_push') {
      return !recusados.contains(dados['p_endpoint']);
    }
    return null;
  }

  @override
  Future<Object?> chamarPublica(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async => null;

  @override
  Future<void> confirmar(String destino, String codigo) async {}

  @override
  Future<void> enviarCodigo(String destino) async {}

  @override
  Future<PessoaServidor?> minhaPessoa() async => null;

  @override
  Future<bool> retomar() async => false;

  @override
  Future<void> sair() async {}
}

class _Aparelho implements AparelhoPush {
  _Aparelho(this.permissao, {this.tipo = 'web'});

  @override
  Stream<Map<String, String>> toques() => const Stream.empty();

  PermissaoPush permissao;

  @override
  final String tipo;

  @override
  Future<PermissaoPush> lerPermissao() async => permissao;

  /// O que a pessoa responde no pedido do sistema.
  PermissaoPush resposta = PermissaoPush.permitida;
  int pedidos = 0;
  String? chaveUsada;
  bool inscrito = false;
  int cancelados = 0;

  @override
  Future<PermissaoPush> pedirPermissao() async {
    pedidos++;
    return permissao = resposta;
  }

  @override
  Future<Map<String, String>?> inscrever(String? chavePublica) async {
    chaveUsada = chavePublica;
    inscrito = true;
    if (tipo == 'fcm') {
      return {
        'endpoint': cancelados == 0
            ? 'token-firebase'
            : 'token-firebase-$cancelados',
      };
    }
    return {
      'endpoint': 'https://push.exemplo/abc',
      'p256dh': 'p256',
      'auth': 'aut',
    };
  }

  @override
  Future<String?> cancelar() async {
    if (!inscrito) return null;
    inscrito = false;
    cancelados++;
    return 'https://push.exemplo/abc';
  }
}

void main() {
  late Login original;
  late _Servidor servidor;

  setUp(() {
    original = login;
    servidor = _Servidor();
    login = servidor;
    conta.pessoaId = 'pessoa-1';
    notificacoes.restaurar();
    notificacoesProfissional.restaurar();
  });

  tearDown(() {
    login = original;
    conta.pessoaId = null;
    notificacoes.restaurar();
    notificacoesProfissional.restaurar();
  });

  List<String> nomes() => [for (final c in servidor.chamadas) c.$1];

  test('sem conta no servidor, nada acontece', () async {
    conta.pessoaId = null;
    final a = _Aparelho(PermissaoPush.permitida);
    expect(await AvisosPush(aparelho: a).ativar(pedir: true), isFalse);
    expect(a.inscrito, isFalse);
    expect(servidor.chamadas, isEmpty);
  });

  test('#431: registro recusado: pede um novo e guarda o novo', () async {
    servidor.recusados.add('token-firebase');
    final a = _Aparelho(PermissaoPush.permitida, tipo: 'fcm');
    final avisos = AvisosPush(aparelho: a);
    expect(await avisos.ativar(), isTrue);
    expect(a.cancelados, 1);
    expect(avisos.endpoint, 'token-firebase-1');
    expect(
      [for (final c in servidor.chamadas) c.$2['p_endpoint']],
      ['token-firebase', 'token-firebase-1'],
    );
  });

  test(
    '#431: registro bom não é trocado; o novo recusado não repete',
    () async {
      final bom = _Aparelho(PermissaoPush.permitida, tipo: 'fcm');
      expect(await AvisosPush(aparelho: bom).ativar(), isTrue);
      expect(bom.cancelados, 0);

      servidor.recusados.addAll(['token-firebase', 'token-firebase-1']);
      final ruim = _Aparelho(PermissaoPush.permitida, tipo: 'fcm');
      final avisos = AvisosPush(aparelho: ruim);
      expect(await avisos.ativar(), isFalse);
      expect(ruim.cancelados, 1);
      expect(avisos.endpoint, isNull);
    },
  );

  test('ao abrir o app, não pede a permissão sozinho', () async {
    final a = _Aparelho(PermissaoPush.naoPerguntada);
    expect(await AvisosPush(aparelho: a).ativar(), isFalse);
    expect(a.pedidos, 0);
    expect(servidor.chamadas, isEmpty);
  });

  test(
    'permitiu: inscreve com a chave do servidor e guarda na conta',
    () async {
      final a = _Aparelho(PermissaoPush.naoPerguntada);
      final avisos = AvisosPush(aparelho: a);
      expect(await avisos.ativar(pedir: true), isTrue);
      expect(a.pedidos, 1);
      expect(a.chaveUsada, 'chave-publica');
      expect(nomes(), ['chave_publica_push', 'registrar_aparelho_push']);
      expect(servidor.chamadas.last.$2, {
        'p_tipo': 'web',
        'p_endpoint': 'https://push.exemplo/abc',
        'p_p256dh': 'p256',
        'p_auth': 'aut',
      });
      expect(avisos.endpoint, 'https://push.exemplo/abc');
      expect(notificacoes.permitidoNoCelular, isTrue);
      expect(notificacoesProfissional.perguntado, isTrue);
    },
  );

  test('já permitido: renova sem perguntar de novo', () async {
    final a = _Aparelho(PermissaoPush.permitida);
    expect(await AvisosPush(aparelho: a).ativar(pedir: true), isTrue);
    expect(a.pedidos, 0);
    expect(nomes(), contains('registrar_aparelho_push'));
  });

  test('negou: as telas mostram bloqueado e nada vai ao servidor', () async {
    final a = _Aparelho(PermissaoPush.naoPerguntada)
      ..resposta = PermissaoPush.negada;
    expect(await AvisosPush(aparelho: a).ativar(pedir: true), isFalse);
    expect(a.inscrito, isFalse);
    expect(servidor.chamadas, isEmpty);
    expect(notificacoes.permitidoNoCelular, isFalse);
    expect(notificacoesProfissional.permitidoNoCelular, isFalse);
  });

  test('Android (Firebase): registra o token, sem chave do servidor', () async {
    final a = _Aparelho(PermissaoPush.naoPerguntada, tipo: 'fcm');
    expect(await AvisosPush(aparelho: a).ativar(pedir: true), isTrue);
    expect(a.chaveUsada, isNull);
    expect(nomes(), ['registrar_aparelho_push']);
    expect(servidor.chamadas.single.$2, {
      'p_tipo': 'fcm',
      'p_endpoint': 'token-firebase',
      'p_p256dh': null,
      'p_auth': null,
    });
  });

  test(
    'aparelho sem push (Firebase ainda sem configurar): nada muda',
    () async {
      final a = _Aparelho(PermissaoPush.indisponivel);
      expect(await AvisosPush(aparelho: a).ativar(pedir: true), isFalse);
      expect(a.pedidos, 0);
      expect(notificacoes.permitidoNoCelular, isTrue);
    },
  );

  test('servidor ainda sem chave: não inscreve', () async {
    servidor.chave = null;
    final a = _Aparelho(PermissaoPush.permitida);
    expect(await AvisosPush(aparelho: a).ativar(), isFalse);
    expect(a.inscrito, isFalse);
    expect(nomes(), ['chave_publica_push']);
  });

  test('sem internet: não quebra (tenta de novo ao abrir o app)', () async {
    servidor.falhar = true;
    final a = _Aparelho(PermissaoPush.permitida);
    expect(await AvisosPush(aparelho: a).ativar(), isFalse);
  });

  test('sair da conta: cancela no aparelho e no servidor', () async {
    final a = _Aparelho(PermissaoPush.permitida);
    final avisos = AvisosPush(aparelho: a);
    await avisos.ativar();
    servidor.chamadas.clear();
    await avisos.esquecer();
    expect(a.inscrito, isFalse);
    expect(avisos.endpoint, isNull);
    expect(nomes(), ['remover_aparelho_push']);
    expect(servidor.chamadas.single.$2, {
      'p_endpoint': 'https://push.exemplo/abc',
    });
  });

  test('sair sem inscrição: nada vai ao servidor', () async {
    await AvisosPush(aparelho: _Aparelho(PermissaoPush.negada)).esquecer();
    expect(servidor.chamadas, isEmpty);
  });
}
