import 'dart:convert';

import 'package:http/http.dart' as http;

/// Login por código (RN-02), numa camada separada: o e-mail é provisório e
/// pode ser trocado por celular (RN-274) sem mexer nas telas.
///
/// Desligado por padrão (a demonstração continua simulada). Para ligar:
/// `flutter run -d chrome --dart-define=SUPABASE=true`.
abstract class Login {
  /// Falso = demonstração: qualquer código de 6 dígitos é aceito.
  bool get ativo;

  Future<void> enviarCodigo(String destino);

  Future<void> confirmar(String destino, String codigo);
}

/// Mensagem pronta para mostrar na tela.
class ErroLogin implements Exception {
  const ErroLogin(this.mensagem);
  final String mensagem;
}

class LoginEmailSupabase implements Login {
  LoginEmailSupabase({http.Client? cliente, this.ativo = false})
    : _cliente = cliente ?? http.Client();

  static const _url = 'https://qtnbnzkitctrywskjlcj.supabase.co';
  // Chave pública: pode ficar no app, quem protege os dados é o RLS.
  static const _chave = 'sb_publishable_LdRGHlC3u4rbhHtT9-CCdQ_eOq1tIJA';

  final http.Client _cliente;

  @override
  final bool ativo;

  /// Só em memória: fechou o app, entra de novo.
  String? token;

  @override
  Future<void> enviarCodigo(String destino) async {
    await _post('otp', {'email': destino, 'create_user': true});
  }

  @override
  Future<void> confirmar(String destino, String codigo) async {
    final resposta = await _post('verify', {
      'type': 'email',
      'email': destino,
      'token': codigo,
    });
    token = (jsonDecode(resposta.body) as Map)['access_token'] as String?;
    if (token == null) throw const ErroLogin('Não deu para entrar.');
  }

  Future<http.Response> _post(String caminho, Map<String, Object> corpo) async {
    final http.Response resposta;
    try {
      resposta = await _cliente
          .post(
            Uri.parse('$_url/auth/v1/$caminho'),
            headers: {'apikey': _chave, 'Content-Type': 'application/json'},
            body: jsonEncode(corpo),
          )
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      throw const ErroLogin('Sem conexão. Tente de novo.');
    }
    if (resposta.statusCode == 429) {
      throw const ErroLogin('Muitos códigos pedidos. Tente mais tarde.');
    }
    if (resposta.statusCode >= 400) {
      throw ErroLogin(
        caminho == 'verify'
            ? 'Código errado ou vencido.'
            : 'Não deu para enviar o código.',
      );
    }
    return resposta;
  }
}

/// Trocado nos testes.
Login login = LoginEmailSupabase(ativo: const bool.fromEnvironment('SUPABASE'));
