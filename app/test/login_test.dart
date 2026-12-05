import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tatu/data/login.dart';

void main() {
  test('desligado por padrão: a demonstração segue simulada', () {
    expect(login.ativo, isFalse);
  });

  test('código certo guarda a sessão', () async {
    final l = LoginEmailSupabase(
      cliente: MockClient(
        (_) async => http.Response('{"access_token":"x"}', 200),
      ),
    );
    await l.confirmar('ana@teste.invalid', '123456');
    expect(l.token, 'x');
  });

  test('código errado vira mensagem em português', () async {
    final l = LoginEmailSupabase(
      cliente: MockClient((_) async => http.Response('{}', 403)),
    );
    await expectLater(
      l.confirmar('ana@teste.invalid', '000000'),
      throwsA(
        isA<ErroLogin>().having(
          (e) => e.mensagem,
          'mensagem',
          'Código errado ou vencido.',
        ),
      ),
    );
  });
}
