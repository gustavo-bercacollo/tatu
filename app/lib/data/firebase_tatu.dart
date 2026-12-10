import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Issue #87: o projeto do Firebase do Tatu (avisos no Android). A
/// configuração vem do `chaves.json` (fora do git,
/// `--dart-define-from-file`), como a chave do Google Maps. Sem ela (e nos
/// testes), não há avisos com o app fechado.
const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
const _appId = String.fromEnvironment('FIREBASE_APP_ID');
const _remetente = String.fromEnvironment('FIREBASE_SENDER_ID');
const _projeto = String.fromEnvironment('FIREBASE_PROJECT_ID');

/// Só no Android e com a configuração do Firebase (iPhone: depois).
bool get firebaseConfigurado =>
    !kIsWeb &&
    defaultTargetPlatform == TargetPlatform.android &&
    _apiKey.isNotEmpty &&
    _appId.isNotEmpty &&
    _remetente.isNotEmpty &&
    _projeto.isNotEmpty;

Future<FirebaseMessaging>? _iniciando;

/// O Firebase Messaging do Tatu, iniciado uma vez (também no isolado do
/// aviso em segundo plano).
Future<FirebaseMessaging> firebaseDoTatu() => _iniciando ??= () async {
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
