import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'avisos_push.dart';

/// Issue #87: no app do Android (Play Store), os avisos com o app fechado
/// vêm pelo Firebase Cloud Messaging. Com o app fechado, o próprio Android
/// mostra o aviso; tocar nele abre o app.
///
/// A configuração do projeto do Firebase vem do `chaves.json` (fora do
/// git, `--dart-define-from-file`), como a chave do Google Maps. Sem ela
/// (e nos testes), não há avisos com o app fechado.
AparelhoPush aparelhoPushPadrao() => _Firebase();

const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
const _appId = String.fromEnvironment('FIREBASE_APP_ID');
const _remetente = String.fromEnvironment('FIREBASE_SENDER_ID');
const _projeto = String.fromEnvironment('FIREBASE_PROJECT_ID');

class _Firebase implements AparelhoPush {
  /// Só no Android e com a configuração do Firebase (iPhone: depois).
  bool get _configurado =>
      defaultTargetPlatform == TargetPlatform.android &&
      _apiKey.isNotEmpty &&
      _appId.isNotEmpty &&
      _remetente.isNotEmpty &&
      _projeto.isNotEmpty;

  Future<FirebaseMessaging>? _iniciando;

  Future<FirebaseMessaging> _mensagens() => _iniciando ??= () async {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: _apiKey,
          appId: _appId,
          messagingSenderId: _remetente,
          projectId: _projeto,
        ),
      );
    }
    return FirebaseMessaging.instance;
  }();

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
    final token = m.onRegistered.first.timeout(const Duration(seconds: 20));
    await m.register();
    final t = await token;
    if (t.isEmpty) return null;
    _token = t;
    return {'endpoint': t};
  }

  @override
  Future<String?> cancelar() async {
    if (!_configurado) return null;
    final m = await _mensagens();
    final t = _token;
    _token = null;
    await m.unregister();
    return t;
  }
}
