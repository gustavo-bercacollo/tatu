import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/canal_tatu.dart';

/// Bug (08/12/2026): o profissional não recebia a mensagem do Tatu. O
/// canal só existe na memória e zerava ao abrir o app ou entrar; as
/// boas-vindas só nasciam no fim do cadastro (RN-115/RN-116).
void main() {
  test('quem já tem cadastro volta a ver as boas-vindas', () {
    final canais = CanaisTatu()
      ..garantirBoasVindas(cliente: 'Ana', profissional: 'Luiza');
    expect(canais.cliente.mensagens.single.id, 'boas-vindas');
    expect(canais.cliente.mensagens.single.resumo, contains('Ana'));
    expect(canais.profissional.mensagens.single.id, 'boas-vindas');
    expect(canais.profissional.mensagens.single.resumo, contains('Luiza'));
    expect(canais.profissional.naoLidas, 1);
  });

  test('sem cadastro de profissional, o canal dele fica vazio', () {
    final canais = CanaisTatu()..garantirBoasVindas(cliente: 'Ana');
    expect(canais.profissional.mensagens, isEmpty);
    canais.garantirBoasVindas(cliente: '', profissional: null);
    expect(canais.cliente.mensagens, hasLength(1));
  });

  test('não repete nem apaga o que já chegou', () {
    final canais = CanaisTatu()..restaurar();
    final antes = canais.profissional.mensagens.length;
    canais.garantirBoasVindas(cliente: 'Ana', profissional: 'Luiza');
    expect(canais.profissional.mensagens, hasLength(antes));
  });
}
