import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conversa_servidor.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/conversas_servidor.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/features/cliente/atividade/pedido_andamento_page.dart';
import 'package:tatu/features/cliente/atividade/pedido_cancelado_page.dart';

/// #451 e #452: ao reabrir o app, o cliente continua vendo que pagou no Pix
/// e a hora em que o valor foi enviado.

final _agora = DateTime(2026, 12, 26, 20);

ConversaServidor _c({
  String situacao = 'em_servico',
  bool? pix = true,
  String? sinalSituacao = 'guardado',
}) => conversaDoServidor({
  'id': 'c1',
  'sou_cliente': true,
  'cliente': 'Ana',
  'profissional': 'Marina Reis',
  'profissional_genero': 'mulher',
  'pedido': {
    'id': 'p1',
    'profissao': 'Designer gráfico',
    'descricao': 'Uma logo',
    'modo': 'distancia',
    'bairro': '',
    'situacao': situacao,
    'visita_centavos': 0,
    'servico_centavos': 25000,
    'valor_em': DateTime(2026, 12, 26, 3, 4).toUtc().toIso8601String(),
    'pix': pix,
    'sinal_centavos': 7500,
    'sinal_situacao': sinalSituacao,
    if (situacao == 'cancelado') ...{
      'cancelado_em': DateTime(2026, 12, 26, 5).toUtc().toIso8601String(),
      'cancelado_por': 'cliente',
    },
  },
  'mensagens': [
    for (final h in [2, 6])
      {
        'texto': 'Oi às $h',
        'minha': false,
        'criada_em': DateTime(2026, 12, 26, h).toUtc().toIso8601String(),
      },
  ],
  'nao_lidas': 0,
})!;

Future<void> _abrir(WidgetTester t, Widget tela) async {
  t.view.physicalSize = const Size(1179, 2556);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: tela));
  await t.pump();
}

void main() {
  setUp(() {
    conversas
      ..restaurar()
      ..conversas.clear();
    pedidos
      ..restaurar()
      ..cancelarAndamento();
  });

  test('reabrir: o valor volta com o Pix, a hora e o lugar certos', () {
    withClock(Clock.fixed(_agora), () {
      conversas.doServidor([_c()]);
      final v = conversas.conversas.single.valor!;
      expect(v.situacao, SituacaoValor.confirmado);
      expect(v.pix, isTrue);
      expect(v.enviadoEm, DateTime(2026, 12, 26, 3, 4));
      expect(v.ancora, 1, reason: 'entre a mensagem das 2 h e a das 6 h');
      final p = pedidos.doProfissional('Marina Reis')!;
      expect(p.pix, isTrue);
      expect(p.etapas, contains('Valor combinado · pago no Pix'));
      expect(p.etapas.last, 'Restante liberado');
    });
  });

  test('no cartão (ou app antigo, que não disse) nada muda', () {
    withClock(Clock.fixed(_agora), () {
      conversas.doServidor([_c(pix: null)]);
      expect(conversas.conversas.single.valor!.pix, isFalse);
      final p = pedidos.doProfissional('Marina Reis')!;
      expect(p.etapas, contains('Valor combinado · sinal pago'));
      expect(p.etapas.last, 'Pagamento do restante');
    });
  });

  test('o que estava guardado sem o Pix se acerta com o servidor', () {
    withClock(Clock.fixed(_agora), () {
      conversas.doServidor([_c(pix: null)]);
      conversas.doServidor([_c()]);
      expect(conversas.conversas.single.valor!.pix, isTrue);
    });
  });

  test('cancelado: o resumo sabe que foi Pix', () {
    withClock(Clock.fixed(_agora), () {
      conversas.doServidor([
        _c(situacao: 'cancelado', sinalSituacao: 'liberado'),
      ]);
      final x = conversas.conversas.single.cancelamento!;
      expect(x.pix, isTrue);
      expect(x.sinalVolta, isFalse);
    });
  });

  test('#452: o valor pendente não ganha prazo novo ao reabrir', () {
    withClock(Clock.fixed(_agora), () {
      final c = conversas.comecar(
        nome: 'Marina Reis',
        profissao: 'Designer gráfico',
        feminino: true,
        servico: 'Designer gráfico',
        rua: 'À distância',
        distancia: true,
      );
      conversas.receberValor(
        c,
        visita: 0,
        servico: 250,
        em: DateTime(2026, 12, 26, 3, 4),
      );
      expect(c.valor!.valeAte, DateTime(2026, 12, 27, 3, 4));
      // Relógio do aparelho atrasado: nunca "no futuro".
      conversas.receberValor(
        c,
        visita: 0,
        servico: 250,
        em: DateTime(2026, 12, 26, 20, 5),
      );
      expect(c.valor!.enviadoEm, _agora);
    });
  });

  testWidgets('Pedido: diz que foi pago no Pix', (t) async {
    pedidos.aceitar(
      const PedidoAndamento(
        servico: 'Designer gráfico',
        profissao: 'Designer gráfico',
        profissional: 'Marina Reis',
        nota: '',
        endereco: '',
        valor: r'R$ 250,00',
        pagamento: 'Pix',
        etapasFeitas: 3,
        distancia: true,
        sinal: 75,
        pix: true,
      ),
    );
    await _abrir(t, const PedidoAndamentoPage());
    expect(find.text('Pago no Pix'), findsOneWidget);
    expect(find.text('Sinal pago'), findsNothing);
    expect(find.textContaining('Pagamento do restante'), findsNothing);
  });

  for (final (volta, pago, frase) in [
    (true, 250.0, r'Os R$ 250 do Pix voltam para você.'),
    (true, 0.0, r'O sinal de R$ 75 volta para você.'),
    (
      false,
      250.0,
      r'O sinal de R$ 75 ficou com ela. Os outros R$ 175 voltam para você.',
    ),
    (false, 0.0, r'O sinal de R$ 75 ficou com ela. O resto não é cobrado.'),
  ]) {
    testWidgets('Pedido cancelado: $frase', (t) async {
      await _abrir(
        t,
        PedidoCanceladoPage(
          profissional: 'Marina',
          sinal: 75,
          sinalVolta: volta,
          pago: pago,
        ),
      );
      expect(find.textContaining(frase), findsOneWidget);
    });
  }
}
