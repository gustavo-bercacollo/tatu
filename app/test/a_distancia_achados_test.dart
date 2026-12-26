import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conversa_servidor.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/trabalho_distancia.dart';
import 'package:tatu/features/cliente/atividade/atividade_page.dart';
import 'package:tatu/features/cliente/atividade/pedido_andamento_page.dart';
import 'package:tatu/features/cliente/mensagens/cartao_valor.dart';
import 'package:tatu/features/cliente/mensagens/entrega_distancia.dart';

/// Achados do teste do à distância no Android virtual (#445 a #448).

Map<String, Object?> _servidor({
  String situacao = 'em_servico',
  bool entrega = false,
  String? ajuste,
}) => {
  'situacao': situacao,
  'servico_centavos': 25000,
  'sinal_centavos': 7500,
  'sinal_situacao': entrega ? 'liberado' : 'guardado',
  'prazo_em': clock.now().add(const Duration(days: 7)).toIso8601String(),
  'ajuste': ajuste,
  'arquivos': [
    if (entrega)
      {
        'id': 'e1',
        'tipo': 'entrega',
        'numero': 1,
        'caminho': 'p/e1.pdf',
        'nome': 'convite.pdf',
        'bytes': 2048,
        'enviada_em': clock.now().toIso8601String(),
      },
  ],
};

void _pedido(String id) {
  pedidos.aceitar(
    PedidoAndamento(
      servico: 'Designer gráfico',
      profissao: 'Designer gráfico',
      profissional: 'Marina Reis',
      nota: '',
      endereco: '',
      valor: r'R$ 250,00',
      pagamento: '',
      etapasFeitas: 3,
      distancia: true,
      sinal: 75,
      idServidor: id,
    ),
  );
}

Future<void> _abrir(WidgetTester t, Widget tela) async {
  t.view.physicalSize = const Size(1179, 2556);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: tela));
  await t.pump();
}

void main() {
  setUpAll(() async {
    final f = FontLoader('Inter');
    for (final p in ['400', '500', '600', '700']) {
      f.addFont(rootBundle.load('assets/fonts/Inter-$p.ttf'));
    }
    await f.load();
  });
  setUp(() {
    conversas.restaurar();
    pedidos.restaurar();
  });

  testWidgets('antes da entrega: dá para cancelar e mostra o prazo', (t) async {
    trabalhosDistancia.receber('ped-1', _servidor(), souCliente: true);
    _pedido('ped-1');
    await _abrir(t, const PedidoAndamentoPage());
    expect(find.text('Cancelar pedido'), findsOneWidget);
    expect(find.text('Entrega até'), findsOneWidget);
    expect(find.text('Ver entrega'), findsNothing);
  });

  testWidgets('com a entrega: sem cancelar, "Ver entrega" no lugar', (t) async {
    trabalhosDistancia.receber(
      'ped-2',
      _servidor(situacao: 'aguardando_confirmacao', entrega: true),
      souCliente: true,
    );
    _pedido('ped-2');
    await _abrir(t, const PedidoAndamentoPage());
    expect(find.text('Cancelar pedido'), findsNothing);
    expect(find.text('Ver entrega'), findsOneWidget);
    expect(find.text('Entrega até'), findsNothing);
    // No selo e nas etapas.
    expect(find.text('Entrega enviada'), findsNWidgets(2));
    expect(find.text('Entrega aprovada'), findsNothing);
  });

  testWidgets('depois do ajuste: volta a "Em andamento", sem cancelar', (
    t,
  ) async {
    trabalhosDistancia.receber(
      'ped-3',
      _servidor(entrega: true, ajuste: 'Troque a cor'),
      souCliente: true,
    );
    _pedido('ped-3');
    await _abrir(t, const PedidoAndamentoPage());
    expect(find.text('Cancelar pedido'), findsNothing);
    expect(find.text('Ver entrega'), findsNothing);
    expect(find.text('Em andamento'), findsNWidgets(2));
  });

  testWidgets('Atividade: a entrega que chega chama para aprovar', (t) async {
    trabalhosDistancia.receber('ped-4', _servidor(), souCliente: true);
    _pedido('ped-4');
    await _abrir(t, const AtividadePage());
    expect(find.text('Entrega para aprovar'), findsNothing);
    trabalhosDistancia.receber(
      'ped-4',
      _servidor(situacao: 'aguardando_confirmacao', entrega: true),
      souCliente: true,
      avisar: false,
    );
    await t.pump();
    expect(find.text('Entrega para aprovar'), findsOneWidget);
  });

  group('RN-224 (#449): Pix com sinal cobra tudo agora', () {
    ValorProposta valor({required bool pix}) =>
        ValorProposta(visita: 0, servico: 250, sinal: 75)..pix = pix;
    Future<void> cartoes(WidgetTester t, {required bool pix}) => _abrir(
      t,
      Scaffold(
        body: ListView(
          children: [
            CartaoValorRecebido(
              valor: valor(pix: pix),
              nome: 'a Marina',
              onConfirmar: () {},
              onTrocar: () {},
              onPedirOutro: () {},
            ),
            CartaoValorConfirmado(valor: valor(pix: pix)),
            CartaoEntregaRecebida(
              numero: 1,
              arquivo: 'convite.pdf',
              detalhe: 'PDF',
              restante: 175,
              pix: pix,
              onAprovar: () {},
              onOutro: () {},
            ),
          ],
        ),
      ),
    );

    testWidgets('no Pix, o restante fica guardado', (t) async {
      await cartoes(t, pix: true);
      expect(find.text('Sinal · vai na 1ª entrega'), findsOneWidget);
      expect(find.text('Restante · guardado até aprovar'), findsOneWidget);
      expect(find.textContaining('Você paga tudo agora'), findsOneWidget);
      expect(find.textContaining('cobrado agora'), findsNothing);
      expect(
        find.text(r'Pix pago · R$ 175 guardados até você aprovar'),
        findsOneWidget,
      );
      expect(
        find.text(r'Aprove para liberar o restante de R$ 175,00.'),
        findsOneWidget,
      );
    });

    testWidgets('no cartão, continua sinal agora e restante depois', (t) async {
      await cartoes(t, pix: false);
      expect(find.text('Sinal · cobrado agora'), findsOneWidget);
      expect(find.text('Restante · quando aprovar'), findsOneWidget);
      expect(find.textContaining('Você paga tudo agora'), findsNothing);
      expect(
        find.text(r'Aprove para pagar o restante de R$ 175,00.'),
        findsOneWidget,
      );
    });
  });

  test('a mensagem recebida guarda a hora em que foi escrita', () {
    withClock(Clock.fixed(DateTime(2026, 12, 26, 1, 30)), () {
      final c = conversas.comecar(
        nome: 'Marina Reis',
        profissao: 'Designer gráfico',
        feminino: true,
        servico: 'Designer gráfico',
        rua: 'À distância',
        distancia: true,
      );
      conversas.receberMensagem(c, 'Oi', em: DateTime(2026, 12, 26, 1, 19));
      expect(c.mensagens.last.hora, '01:19');
    });
  });

  test('validade e lista dizem o dia certo', () {
    withClock(Clock.fixed(DateTime(2026, 12, 31, 23, 30)), () {
      expect(validoAte(DateTime(2026, 12, 31, 23, 50)), '23:50');
      expect(validoAte(DateTime(2027, 1, 1, 1, 16)), 'amanhã, 01:16');
      expect(validoAte(DateTime(2027, 1, 2, 10)), endsWith(', 10:00'));
      expect(quandoNaLista(DateTime(2026, 12, 31, 8, 5)), '08:05');
      expect(quandoNaLista(DateTime(2026, 12, 30, 23, 59)), 'ontem');
      expect(quandoNaLista(DateTime(2026, 12, 26, 8)), contains('dez'));
    });
  });
}
