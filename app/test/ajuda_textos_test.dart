import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/ajuda.dart';

/// Issue #121: os textos da Ajuda seguem as regras.
void main() {
  test('Ajuda do cliente: cancelar é pelo ··· do chat (RN-319, RN-311)', () {
    final t = artigoCancelar.resumo ?? '';
    expect(t, contains('No chat do pedido, toque em ···'));
    expect(t, contains('tela da busca'));
    expect(t, isNot(contains('Atividade')));
  });
}
