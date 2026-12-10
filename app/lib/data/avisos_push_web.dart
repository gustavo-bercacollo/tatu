import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'avisos_push.dart';

/// Issue #87: Web Push do navegador. O service worker fica em
/// `web/avisos/sw.js` (escopo próprio, longe do service worker do
/// Flutter).
AparelhoPush aparelhoPushPadrao() => _PushNavegador();

const _script = 'avisos/sw.js';
const _escopo = 'avisos/';

class _PushNavegador implements AparelhoPush {
  /// iPhone fora da tela de início e navegadores antigos não têm push.
  bool get _suporta =>
      globalContext.has('Notification') &&
      globalContext.has('PushManager') &&
      (web.window.navigator as JSObject).has('serviceWorker');

  static PermissaoPush _ler(String p) => switch (p) {
    'granted' => PermissaoPush.permitida,
    'denied' => PermissaoPush.negada,
    _ => PermissaoPush.naoPerguntada,
  };

  @override
  String get tipo => 'web';

  @override
  Future<PermissaoPush> lerPermissao() async =>
      _suporta ? _ler(web.Notification.permission) : PermissaoPush.indisponivel;

  @override
  Future<PermissaoPush> pedirPermissao() async {
    if (!_suporta) return PermissaoPush.indisponivel;
    final r = await web.Notification.requestPermission().toDart;
    return _ler(r.toDart);
  }

  @override
  Future<Map<String, String>?> inscrever(String? chavePublica) async {
    if (!_suporta || chavePublica == null) return null;
    final sw = web.window.navigator.serviceWorker;
    final reg = await sw
        .register(_script.toJS, web.RegistrationOptions(scope: _escopo))
        .toDart;
    // Na primeira vez o service worker ainda está instalando.
    for (var i = 0; reg.active == null && i < 50; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (reg.active == null) return null;
    final s = await reg.pushManager
        .subscribe(
          web.PushSubscriptionOptionsInit(
            userVisibleOnly: true,
            applicationServerKey: chavePublica.toJS,
          ),
        )
        .toDart;
    final j = s.toJSON();
    final chaves = j.keys;
    final p256dh = chaves['p256dh'];
    final auth = chaves['auth'];
    if (!p256dh.isA<JSString>() || !auth.isA<JSString>()) return null;
    return {
      'endpoint': s.endpoint,
      'p256dh': (p256dh as JSString).toDart,
      'auth': (auth as JSString).toDart,
    };
  }

  @override
  Future<String?> cancelar() async {
    if (!_suporta) return null;
    final reg = await web.window.navigator.serviceWorker
        .getRegistration(_escopo)
        .toDart;
    if (reg == null) return null;
    final s = await reg.pushManager.getSubscription().toDart;
    if (s == null) return null;
    final e = s.endpoint;
    await s.unsubscribe().toDart;
    return e;
  }

  /// O service worker abre o app com `?aviso=chat&pedido=…&modo=…` ou,
  /// com o app já aberto, manda uma mensagem `{tipo: 'aviso', dados}`.
  @override
  Stream<Map<String, String>> toques() {
    final saida = StreamController<Map<String, String>>();
    final q = Uri.base.queryParameters;
    if (q['aviso'] case final tela?) {
      saida.add({'tela': tela, 'pedido': ?q['pedido'], 'modo': ?q['modo']});
    }
    if (_suporta) {
      web.window.navigator.serviceWorker.addEventListener(
        'message',
        ((web.MessageEvent e) {
          final d = e.data.dartify();
          if (d is! Map || d['tipo'] != 'aviso' || d['dados'] is! Map) return;
          saida.add({
            for (final x in (d['dados'] as Map).entries)
              '${x.key}': '${x.value}',
          });
        }).toJS,
      );
    }
    return saida.stream;
  }
}
