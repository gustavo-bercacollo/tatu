import 'package:flutter/foundation.dart';

import 'conta.dart';
import 'login.dart';
import 'notificacoes.dart';
import 'notificacoes_profissional.dart';

import 'avisos_push_nativo.dart'
    if (dart.library.js_interop) 'avisos_push_web.dart';

/// Issue #87: avisos no celular com o app fechado. No app do Android
/// (Play Store) o aparelho se inscreve no Firebase Cloud Messaging; no
/// navegador (link de teste), no Web Push. O servidor guarda a inscrição
/// (`20261209000001_avisos_push.sql`) e, a cada evento, manda o aviso,
/// respeitando as escolhas de notificação (issue #82).

/// Situação da permissão de notificação no aparelho.
enum PermissaoPush { permitida, negada, naoPerguntada, indisponivel }

/// O que o aparelho sabe fazer com os avisos (trocado nos testes).
abstract class AparelhoPush {
  /// 'fcm' (Firebase, Android) ou 'web' (navegador).
  String get tipo;

  Future<PermissaoPush> lerPermissao();

  /// Mostra o pedido de permissão do sistema.
  Future<PermissaoPush> pedirPermissao();

  /// Inscreve o aparelho. O navegador usa a chave pública do servidor
  /// ([chavePublica]); o Firebase não. Devolve `endpoint` (no Firebase, o
  /// token do aparelho) e, no navegador, `p256dh` e `auth` (nulo se não
  /// deu).
  Future<Map<String, String>?> inscrever(String? chavePublica);

  /// Cancela a inscrição. Devolve o endpoint que havia.
  Future<String?> cancelar();

  /// Toques nos avisos: os dados do aviso (`tela`, `pedido`, `modo`) que
  /// abriu o app ou que a pessoa tocou com ele em segundo plano.
  Stream<Map<String, String>> toques();
}

class AvisosPush {
  AvisosPush({AparelhoPush? aparelho})
    : aparelho = aparelho ?? aparelhoPushPadrao();

  AparelhoPush aparelho;

  /// A inscrição deste aparelho guardada no servidor.
  String? endpoint;

  bool get _noServidor => login.ativo && conta.pessoaId != null;

  /// Liga os avisos deste aparelho na conta. Com [pedir], mostra o pedido
  /// de permissão do sistema se ele ainda não foi feito; sem [pedir], só
  /// renova a inscrição de quem já permitiu (ao abrir o app e ao entrar).
  /// Verdadeiro se o aparelho ficou recebendo.
  Future<bool> ativar({bool pedir = false}) async {
    if (!_noServidor) return false;
    try {
      var p = await aparelho.lerPermissao();
      if (p == PermissaoPush.indisponivel) return false;
      if (p == PermissaoPush.naoPerguntada && pedir) {
        p = await aparelho.pedirPermissao();
      }
      _mostrarPermissao(p);
      if (p != PermissaoPush.permitida) return false;
      String? chave;
      if (aparelho.tipo == 'web') {
        final c = await login.chamarFuncao('chave_publica_push');
        if (c is! String || c.isEmpty) return false;
        chave = c;
      }
      final ficou = await _registrar(chave);
      if (ficou != false) return ficou ?? false;
      // #431: este registro já foi recusado (o aparelho guarda o mesmo e
      // não sabe). Joga fora e pede um novo, uma vez só.
      await aparelho.cancelar();
      return await _registrar(chave) ?? false;
    } catch (e) {
      // Sem internet, Firebase fora ou o navegador recusou: tenta de novo
      // ao abrir o app.
      debugPrint('Avisos: não ativou ($e)');
      return false;
    }
  }

  /// Falso se o servidor já recusou este registro; nulo se o aparelho não
  /// se inscreveu.
  Future<bool?> _registrar(String? chave) async {
    final s = await aparelho.inscrever(chave);
    if (s == null) return null;
    final r = await login.chamarFuncao('registrar_aparelho_push', {
      'p_tipo': aparelho.tipo,
      'p_endpoint': s['endpoint'],
      'p_p256dh': s['p256dh'],
      'p_auth': s['auth'],
    });
    if (r == false) return false;
    endpoint = s['endpoint'];
    return true;
  }

  /// Ao sair da conta (antes de encerrar a sessão): este aparelho para de
  /// receber os avisos dela.
  Future<void> esquecer() async {
    String? e;
    try {
      e = await aparelho.cancelar();
    } catch (_) {
      // segue: o servidor também esquece
    }
    e ??= endpoint;
    endpoint = null;
    if (e == null || !_noServidor) return;
    try {
      await login.chamarFuncao('remover_aparelho_push', {'p_endpoint': e});
    } catch (_) {
      // Sem internet: o servidor apaga quando o navegador recusar o aviso.
    }
  }

  /// A tela de Notificações mostra o que o aparelho permite de verdade.
  void _mostrarPermissao(PermissaoPush p) {
    if (p == PermissaoPush.negada) {
      notificacoes.definirPermissao(false);
      notificacoesProfissional.negarNoCelular();
    } else if (p == PermissaoPush.permitida) {
      notificacoes.definirPermissao(true);
      notificacoesProfissional.responderPermissao(permitiu: true);
    }
  }
}

/// Instância única do app.
final avisosPush = AvisosPush();
