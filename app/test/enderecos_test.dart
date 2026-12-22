import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/enderecos.dart';
import 'package:tatu/features/cliente/home_page.dart';

Future<void> _abrirHome(WidgetTester t) async {
  enderecos.restaurar();
  t.view.physicalSize = const Size(1179, 2556); // 393×852
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(theme: tatuTheme(), home: const HomeClientePage()),
  );
}

Future<void> _abrirFolha(WidgetTester t) async {
  await t.tap(find.text(enderecos.atual!.rua));
  await t.pumpAndSettle();
  expect(find.text('Onde vai ser o serviço?'), findsOneWidget);
}

void main() {
  // Sem profissional a caminho: a Home mostra a saudação (RN-165).
  setUp(
    () => pedidos
      ..restaurar()
      ..cancelarAndamento(),
  );

  testWidgets('Folha: escolher um endereço salvo troca o topo da Home', (
    t,
  ) async {
    await _abrirHome(t);
    expect(find.text('Rua Bruno Lobo, 29'), findsOneWidget);
    await _abrirFolha(t);
    expect(find.byIcon(TablerIcons.check), findsOneWidget); // ✓ na Casa

    await t.tap(find.text('Trabalho'));
    await t.pumpAndSettle();
    expect(find.text('Onde vai ser o serviço?'), findsNothing);
    expect(find.text('Av. Paulista, 1000'), findsOneWidget);
  });

  // RN-327: a busca fica na própria folha; resultado com bairro e cidade.
  testWidgets('Folha: buscar e escolher um resultado troca o topo', (t) async {
    await _abrirHome(t);
    await _abrirFolha(t);
    expect(find.text('Usar localização atual'), findsOneWidget);
    expect(find.text('Rua Bruno Lobo, 29 · Centro'), findsOneWidget);
    expect(find.text('ENDEREÇOS SALVOS'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, 'bruno lo');
    await t.pump();
    expect(find.text('RESULTADOS'), findsOneWidget);
    expect(find.text('ENDEREÇOS SALVOS'), findsNothing);
    expect(find.text('Vila Nova · São Paulo'), findsOneWidget);
    await t.tap(find.text('Rua Bruno Lobo, 300'));
    await t.pumpAndSettle();
    expect(find.text('Onde vai ser o serviço?'), findsNothing);
    expect(find.text('Rua Bruno Lobo, 300'), findsOneWidget);
    expect(enderecos.atual!.cidade, 'São Paulo');
    // Usar sem salvar.
    expect(enderecos.salvos.length, 2);
  });

  testWidgets('"Não achou?" abre o pino no mapa e volta para a Home', (
    t,
  ) async {
    await _abrirHome(t);
    await _abrirFolha(t);
    await t.enterText(find.byType(TextField).last, 'bruno lo');
    await t.pump();
    await t.tap(find.text('Não achou? Ajuste o pino no mapa'));
    await t.pumpAndSettle();
    expect(find.text('Confirme o endereço'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, 'Bloco B');
    await t.tap(find.text('Outro'));
    await t.pump();
    await t.tap(find.text('Confirmar endereço'));
    await t.pumpAndSettle();
    expect(find.text('O que está acontecendo?'), findsOneWidget);
    expect(enderecos.salvos.length, 3);
    expect(enderecos.atual!.complemento, 'Bloco B');
  });

  testWidgets('Sem permissão de localização: tela e "Digitar endereço"', (
    t,
  ) async {
    await _abrirHome(t);
    enderecos.localizacaoPermitida = false;
    await _abrirFolha(t);
    await t.tap(find.text('Usar localização atual'));
    await t.pumpAndSettle();
    expect(find.text('Localização desativada'), findsOneWidget);

    await t.tap(find.text('Digitar endereço'));
    await t.pumpAndSettle();
    expect(find.text('Buscar endereço'), findsOneWidget);
  });

  testWidgets('Perfil → Endereços: editar, excluir até ficar vazio', (t) async {
    await _abrirHome(t);
    await t.tap(find.bySemanticsLabel(RegExp('^Perfil')));
    await t.pumpAndSettle();
    await t.tap(find.text('Endereços'));
    await t.pumpAndSettle();
    expect(find.text('Rua Bruno Lobo, 29 · Apto 4'), findsOneWidget);

    await t.tap(find.text('Casa'));
    await t.pumpAndSettle();
    expect(find.text('Editar endereço'), findsOneWidget);
    await t.enterText(find.byType(TextField).at(2), 'Apto 7');
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    expect(find.text('Rua Bruno Lobo, 29 · Apto 7'), findsOneWidget);

    for (final nome in ['Casa', 'Trabalho']) {
      await t.tap(find.text(nome));
      await t.pumpAndSettle();
      await t.tap(find.text('Excluir endereço'));
      await t.pumpAndSettle();
    }
    expect(find.text('Nenhum endereço salvo'), findsOneWidget);
    expect(find.text('Adicionar endereço'), findsOneWidget);
  });
}
