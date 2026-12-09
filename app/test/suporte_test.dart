import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/ajuda.dart';
import 'package:tatu/data/suporte.dart';

/// RN-331: o assistente virtual (simulado) responde com os textos da Ajuda
/// e oferece uma pessoa quando não sabe.
void main() {
  final s = SuporteSimulado();

  test('profissional: Pix e repasse (RN-35)', () {
    expect(
      s.responder('O Pix não caiu.', conteudoProfissional),
      contains('24 horas depois que o serviço é concluído'),
    );
  });

  test('cliente: cancelar (RN-319, RN-311)', () {
    expect(
      s.responder('Quero cancelar meu pedido', conteudoCliente),
      startsWith('No chat do pedido, toque em ··· e em Cancelar pedido.'),
    );
  });

  test('sem resposta: oferece uma pessoa', () {
    expect(
      s.responder('xyzw', conteudoCliente),
      SuporteSimulado.semResposta,
    );
    expect(s.responder('?', conteudoCliente), SuporteSimulado.semResposta);
  });

  test('a pessoa do Tatu se apresenta', () {
    expect(
      s.entrada('Ana'),
      'Oi, Ana! Sou o Rafael, da equipe do Tatu. Já li a conversa.',
    );
  });
}
