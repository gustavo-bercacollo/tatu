import 'package:firebase_messaging/firebase_messaging.dart';

import 'avisos_push.dart';
import 'firebase_tatu.dart';

/// Issue #87: no app do Android (Play Store), os avisos com o app fechado
/// vêm pelo Firebase Cloud Messaging. Com o app fechado, o próprio Android
/// mostra o aviso; tocar nele abre o app. O chamado tem aviso próprio
/// (`aviso_chamado_android.dart`, RN-339).
AparelhoPush aparelhoPushPadrao() => _Firebase();

class _Firebase implements AparelhoPush {
  bool get _configurado => firebaseConfigurado;

  Future<FirebaseMessaging> _mensagens() => firebaseDoTatu();

  static PermissaoPush _ler(AuthorizationStatus s) => switch (s) {
    AuthorizationStatus.authorized ||
    AuthorizationStatus.provisional => PermissaoPush.permitida,
    AuthorizationStatus.denied ||
    AuthorizationStatus.deniedPermanently => PermissaoPush.negada,
    AuthorizationStatus.notDetermined => PermissaoPush.naoPerguntada,
  };

  @override
  String get tipo => 'fcm';

  @override
  Future<PermissaoPush> lerPermissao() async {
    if (!_configurado) return PermissaoPush.indisponivel;
    final m = await _mensagens();
    return _ler((await m.getNotificationSettings()).authorizationStatus);
  }

  @override
  Future<PermissaoPush> pedirPermissao() async {
    if (!_configurado) return PermissaoPush.indisponivel;
    final m = await _mensagens();
    return _ler((await m.requestPermission()).authorizationStatus);
  }

  /// O token deste aparelho (nulo antes de inscrever).
  String? _token;

  @override
  Future<Map<String, String>?> inscrever(String? chavePublica) async {
    if (!_configurado) return null;
    final m = await _mensagens();
    // O token de registro, que o envio do servidor (FCM HTTP v1,
    // `message.token`) espera. O `register()` novo devolve o ID da
    // instalação, que esse envio não aceita (e no Android nem respondeu).
    // ignore: deprecated_member_use
    final t = await m.getToken().timeout(const Duration(seconds: 20));
    if (t == null || t.isEmpty) return null;
    _token = t;
    return {'endpoint': t};
  }

  @override
  Future<String?> cancelar() async {
    if (!_configurado) return null;
    final m = await _mensagens();
    final t = _token;
    _token = null;
    // ignore: deprecated_member_use
    await m.deleteToken();
    return t;
  }

  @override
  Stream<Map<String, String>> toques() async* {
    if (!_configurado) return;
    final m = await _mensagens();
    Map<String, String> dados(RemoteMessage r) => {
      for (final e in r.data.entries) e.key: '${e.value}',
    };
    final primeira = await m.getInitialMessage();
    if (primeira != null) yield dados(primeira);
    yield* FirebaseMessaging.onMessageOpenedApp.map(dados);
  }
}
