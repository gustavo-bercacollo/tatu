import 'package:flutter_test/flutter_test.dart';
import 'package:tatu_comum/servidor/login.dart';
import 'package:tatu_comum/tema/tatu_medidas.dart';
import 'package:tatu_comum/tema/tatu_theme.dart';

void main() {
  test('tema e medidas do Tatu', () {
    expect(tatuTheme().useMaterial3, isTrue);
    expect(TatuMedidas.alturaBotao, 56);
  });

  test('mensagem de conta ausente existe', () {
    expect(mensagensDoServidor['sem_conta'], isNotNull);
  });
}
