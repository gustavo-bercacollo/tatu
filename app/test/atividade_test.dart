import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/features/cliente/chamar/procurando_page.dart';
import 'package:tatu/features/cliente/home_page.dart';

Future<void> _abrirAtividade(WidgetTester t) async {
  t.view.physicalSize = const Size(1179, 2556); // 393×852
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(theme: tatuTheme(), home: const HomeClientePage()),
  );
  await t.tap(find.text('Atividade'));
  await t.pumpAndSettle();
}

void main() {
  setUp(pedidos.restaurar);

  testWidgets('Em andamento: pedido e busca em segundo plano', (t) async {
    await _abrirAtividade(t);
    expect(find.text('Encanador · Vazamento na pia'), findsOneWidget);
    // RN-311: uma linha só, sem botões.
    expect(find.text('Buscando eletricista'), findsOneWidget);
    expect(find.text('Avisamos quando alguém aceitar'), findsOneWidget);
    expect(find.text('Tentar de novo'), findsNothing);
    expect(find.text('Cancelar pedido'), findsNothing);
  });

  testWidgets('RN-311: a linha abre a busca, onde se cancela', (t) async {
    await _abrirAtividade(t);
    await t.tap(find.text('Buscando eletricista'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(ProcurandoPage), findsOneWidget);
    await t.tap(find.text('Cancelar pedido'));
    await t.pumpAndSettle();
    expect(find.byType(ProcurandoPage), findsNothing);
    expect(pedidos.buscas, isEmpty);
  });

  testWidgets('Cancelar pedido → Pedido cancelado → Ninguém aceitou', (
    t,
  ) async {
    await _abrirAtividade(t);
    await t.tap(find.text('Encanador · Vazamento na pia'));
    await t.pumpAndSettle();
    // RN-165: a caminho, o pedido abre o mapa.
    expect(find.textContaining('Chega em'), findsOneWidget);
    await t.tap(find.text('Cancelar pedido'));
    await t.pumpAndSettle();
    // 16c/16d · RN-320: a caminho, grátis ou com o deslocamento andado.
    expect(find.text('Manter pedido'), findsOneWidget);
    await t.tap(find.widgetWithText(TextButton, 'Cancelar pedido').last);
    await t.pumpAndSettle();
    expect(find.text('Pedido cancelado'), findsOneWidget);

    await t.tap(find.text('Voltar para Atividade'));
    await t.pumpAndSettle();
    expect(find.text('Buscando eletricista'), findsOneWidget);
  });

  testWidgets('Concluídos: lista e detalhe', (t) async {
    await _abrirAtividade(t);
    await t.tap(find.text('Concluídos'));
    await t.pump();
    expect(find.text('Novembro'), findsOneWidget);
    expect(find.text('Rafael Lima'), findsOneWidget);
    await t.tap(find.text('Luiza Souza'));
    await t.pumpAndSettle();
    expect(find.text('Pedido concluído'), findsOneWidget);
    expect(find.text('Sua avaliação'), findsNothing); // ainda não avaliou
    // 143 · RN-323: "O que aconteceu" com as etapas.
    expect(find.text('O QUE ACONTECEU'), findsOneWidget);
    expect(find.text('Você confirmou e pagou'), findsOneWidget);
    expect(find.text('Pedir de novo'), findsOneWidget);
  });

  testWidgets('Vazio: Pedir um serviço volta para a Home', (t) async {
    pedidos.limpar();
    await _abrirAtividade(t);
    expect(find.text('Nenhum pedido agora'), findsOneWidget);
    await t.tap(find.text('Concluídos'));
    await t.pump();
    expect(find.text('Nada por aqui ainda'), findsOneWidget);
    await t.tap(find.text('Em andamento'));
    await t.pump();
    await t.tap(find.text('Pedir um serviço'));
    await t.pumpAndSettle();
    expect(find.text('O que está acontecendo?'), findsOneWidget);
  });
}
