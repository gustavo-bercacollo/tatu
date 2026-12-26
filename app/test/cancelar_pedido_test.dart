import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/atendimento_profissional.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/ganhos.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/prazos.dart';
import 'package:tatu/data/perfil.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/data/servico_profissional.dart';
import 'package:tatu/features/cliente/atividade/cancelar_pedido_sheet.dart';
import 'package:tatu/features/cliente/atividade/pedido_concluido_page.dart';
import 'package:tatu/features/cliente/home_page.dart';
import 'package:tatu/features/profissional/atividade/atividade_profissional_page.dart';
import 'package:tatu/features/profissional/atividade/detalhes_chamado_page.dart';
import 'package:tatu/features/profissional/servico/cliente_cancelou_page.dart';

/// Cancelar pedido e Concluídos (RN-319 a RN-324).

Future<void> _carregarInter() async {
  final f = FontLoader('Inter');
  for (final p in ['400', '500', '600', '700']) {
    f.addFont(rootBundle.load('assets/fonts/Inter-$p.ttf'));
  }
  await f.load();
}

Future<void> _abrir(WidgetTester t, Widget tela) async {
  t.view.physicalSize = const Size(1179, 2556); // 393×852
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: tela));
  await t.pumpAndSettle();
}

/// Abre a folha "Cancelar pedido?" com um botão de teste.
Future<List<CancelamentoEscolhido?>> _abrirFolha(
  WidgetTester t, {
  PedidoAndamento? pedido,
  double? reserva,
}) async {
  final escolhas = <CancelamentoEscolhido?>[];
  await _abrir(
    t,
    Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () async => escolhas.add(
              await mostrarCancelarPedido(
                context,
                profissional: 'Luiza Souza',
                servico: 'Encanador',
                feminino: true,
                pedido: pedido,
                reserva: reserva,
              ),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('abrir'));
  await t.pumpAndSettle();
  return escolhas;
}

PedidoAndamento _aCaminho(DateTime saiuEm) => PedidoAndamento(
  servico: 'Encanador',
  profissao: 'Encanadora',
  profissional: 'Luiza Souza',
  nota: '4,9',
  endereco: 'Rua das Flores, 120',
  valor: r'R$ 150,00',
  pagamento: 'Visa 4242',
  etapasFeitas: 3,
  saiuEm: saiuEm,
);

void main() {
  setUpAll(_carregarInter);
  setUp(() {
    conversas.restaurar();
    pedidos.restaurar();
    perfil.restaurar();
    atendimentoProfissional.restaurar();
    Prazos.aceleracao = 1; // relógio de verdade (RN-320: 2 min grátis)
  });
  tearDown(() => Prazos.aceleracao = 20);

  testWidgets('16c · RN-320: antes de sair é grátis; "Manter pedido" fecha', (
    t,
  ) async {
    final escolhas = await _abrirFolha(t, reserva: 150);
    expect(find.text('Cancelar pedido?'), findsOneWidget);
    expect(find.text('Encanador · Luiza Souza'), findsOneWidget);
    expect(find.text('R\$ 0,00'), findsOneWidget);
    expect(find.text('Grátis'), findsOneWidget);
    await t.tap(find.text('Manter pedido'));
    await t.pumpAndSettle();
    expect(escolhas, [null]);
  });

  testWidgets('16d · RN-320: a caminho há mais tempo, paga o deslocamento', (
    t,
  ) async {
    final agora = DateTime(2026, 12, 6, 13, 20);
    await withClock(Clock.fixed(agora), () async {
      final p = _aCaminho(agora.subtract(const Duration(minutes: 15)));
      final custo = custoParaCancelar(p, agora);
      expect(custo.custo, greaterThan(0));
      final escolhas = await _abrirFolha(t, pedido: p, reserva: 150);
      expect(find.textContaining('já andou'), findsOneWidget);
      // Motivo opcional, só o Tatu vê.
      await t.tap(find.text(MotivoCancelamento.values.first.texto));
      await t.pump();
      await t.tap(find.widgetWithText(TextButton, 'Cancelar pedido'));
      await t.pumpAndSettle();
      expect(escolhas.single!.custo, custo.custo);
      expect(escolhas.single!.motivo, MotivoCancelamento.values.first);
    });
  });

  test('RN-320: nos primeiros 2 min a caminho continua grátis', () {
    final agora = DateTime(2026, 12, 6, 13, 20);
    final p = _aCaminho(agora.subtract(const Duration(minutes: 1)));
    expect(custoParaCancelar(p, agora).custo, 0);
    expect(custoParaCancelar(null, agora).custo, 0);
  });

  testWidgets('16b/16e · RN-319/RN-321: menu ⋯ → cancelar → só leitura', (
    t,
  ) async {
    pedidos.limpar();
    await _abrir(t, const HomeClientePage());
    await t.tap(find.text('Mensagens'));
    await t.pumpAndSettle();
    await t.tap(find.text('Luiza Souza'));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel(RegExp('^Opções da conversa')));
    await t.pumpAndSettle();
    // 16b: perfil em cima; cancelar e denunciar no fim, separados.
    expect(find.text('Ver perfil da Luiza'), findsOneWidget);
    expect(find.text('Denunciar'), findsOneWidget);
    await t.tap(find.text('Cancelar pedido'));
    await t.pumpAndSettle();
    expect(find.text('Cancelar pedido?'), findsOneWidget);
    await t.tap(find.widgetWithText(TextButton, 'Cancelar pedido'));
    await t.pumpAndSettle();
    // 16e: conversa encerrada, sem campo de mensagem.
    final c = conversas.conversas.firstWhere((c) => c.nome == 'Luiza Souza');
    expect(c.cancelamento, isNotNull);
    expect(c.emAndamento, isFalse);
    expect(find.textContaining('Conversa encerrada'), findsOneWidget);
    expect(find.text('Pedir de novo'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    // Entra em Concluídos como cancelado (RN-322).
    expect(pedidos.concluidos.first.cancelado, isTrue);
  });

  testWidgets('23d · RN-321: o profissional a caminho vê a tela cheia', (
    t,
  ) async {
    profissional.online = true;
    addTearDown(() => profissional.online = false);
    atendimentoProfissional.aceitar(chamadoExemplo);
    atendimentoProfissional.clienteCancelou(recebe: 12, km: 7, aCaminho: true);
    final x = atendimentoProfissional.avisoCancelado!;
    expect(atendimentoProfissional.cancelados['Ana Martins'], same(x));
    await _abrir(t, ClienteCancelouPage(cancelamento: x));
    expect(find.text('A Ana cancelou'), findsOneWidget);
    expect(find.text('R\$ 12,00'), findsOneWidget);
    expect(
      find.text('Deslocamento de 7 km · sem taxa do Tatu'),
      findsOneWidget,
    );
    expect(
      find.text('Não conta contra você. Você continua online.'),
      findsOneWidget,
    );
  });

  testWidgets('142 · RN-322: detalhe do pedido cancelado', (t) async {
    final p = PedidoConcluido(
      servico: 'Encanador',
      profissao: 'Encanadora',
      profissional: 'Luiza Souza',
      descricao: 'Vazamento na pia',
      endereco: 'Rua das Flores, 120',
      pagamento: 'Visa 4242',
      valor: r'R$ 150,00',
      dia: 'hoje',
      hora: '13:20',
      mes: 'Dezembro',
      numero: '#TT-1',
      cancelado: true,
      deslocamento: 12,
      kmDeslocamento: 7,
      etapas: [
        EtapaFeita('Pedido feito', DateTime(2026, 12, 6, 12, 44)),
        EtapaFeita('Você cancelou', DateTime(2026, 12, 6, 13, 20)),
      ],
    );
    await _abrir(t, PedidoCanceladoDetalhePage(pedido: p));
    expect(find.text('Pedido cancelado'), findsOneWidget);
    expect(find.text('Você cancelou'), findsOneWidget);
    expect(find.text('Deslocamento · 7 km'), findsOneWidget);
    expect(find.text('R\$ 12,00'), findsNWidgets(2)); // deslocamento e total
    expect(find.text('Pedir de novo'), findsOneWidget);
    expect(find.text('Preciso de ajuda com este pedido'), findsOneWidget);
  });

  testWidgets('29b · RN-324: Concluídos do profissional por mês', (t) async {
    await _abrir(t, const AtividadeProfissionalPage(aba: 1));
    expect(find.text('Dezembro'), findsOneWidget);
    expect(find.textContaining('recebidos'), findsWidgets);
    expect(find.text('Deslocamento'), findsOneWidget);
    expect(find.text('Cancelado'), findsOneWidget);
  });

  testWidgets('29c · RN-324: detalhe com deslocamento (cancelado)', (t) async {
    final s = ganhos.servicos.firstWhere(
      (s) => s.situacao == SituacaoGanho.deslocamento,
    );
    await _abrir(t, DetalhesChamadoPage(servico: s));
    expect(find.text('Detalhes do chamado'), findsOneWidget);
    expect(find.text('A Ana cancelou'), findsOneWidget);
    expect(find.text('Deslocamento · 7 km'), findsOneWidget);
    expect(find.textContaining('não conta contra você'), findsOneWidget);
    // Cancelado não tem "Avaliar cliente".
    expect(find.text('Avaliar cliente'), findsNothing);
    expect(find.text('Preciso de ajuda com este chamado'), findsOneWidget);
  });

  testWidgets('29d · RN-324: detalhe pago com gorjeta e avaliar', (t) async {
    final s = ganhos.servicos.firstWhere((s) => s.cliente == 'Marcos Lima');
    await _abrir(t, DetalhesChamadoPage(servico: s));
    expect(find.text('Gorjetas (100% suas)'), findsOneWidget);
    expect(find.text('Taxa do Tatu (10%)'), findsOneWidget);
    expect(find.text('Recebido'), findsOneWidget);
    expect(find.text('No Pix de 05 dez'), findsOneWidget);
    expect(find.text('Avaliar cliente'), findsOneWidget);
  });
}
