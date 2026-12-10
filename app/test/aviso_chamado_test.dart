import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/aviso_chamado.dart';

void main() {
  setUp(() => pedidoDoAviso = null);

  // RN-340: abriu por "Ver chamado" e o chamado ainda está lá: nada a avisar.
  test('chamado do aviso ainda disponível não avisa', () {
    final antes = chamadoIndisponivel.value;
    pedidoDoAviso = 'p1';
    conferirChamadoDoAviso(['p0', 'p1']);
    expect(chamadoIndisponivel.value, antes);
    expect(pedidoDoAviso, isNull);
  });

  // RN-340: "Este chamado não está mais disponível".
  test('chamado do aviso que já saiu avisa uma vez', () {
    final antes = chamadoIndisponivel.value;
    pedidoDoAviso = 'p1';
    conferirChamadoDoAviso(const []);
    expect(chamadoIndisponivel.value, antes + 1);
    conferirChamadoDoAviso(const []);
    expect(chamadoIndisponivel.value, antes + 1);
  });

  // RN-341: sem o tipo "Chamados" (testes, navegador), o teste toca o som
  // do próprio app.
  test('sem aviso próprio no navegador e nos testes', () async {
    expect(temAvisoChamado, isFalse);
    expect(await avisoChamado.silenciado(), isFalse);
  });
}
