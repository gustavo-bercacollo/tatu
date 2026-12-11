import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/features/cliente/endereco/onde_sheet.dart';
import 'package:tatu/shared/widgets/folha.dart';

/// Issue #161: arrastar a alça para baixo leva a folha junto e fecha,
/// mesmo com a alça dentro de uma lista que rola.
Future<void> _abrir(WidgetTester t, void Function(BuildContext) abrir) async {
  t.view.physicalSize = const Size(1179, 2556);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: tatuTheme(),
      home: Builder(
        builder: (c) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => abrir(c),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('Abrir'));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('Folha de endereço: puxar a alça para baixo fecha', (t) async {
    await _abrir(t, abrirOndeServico);
    expect(find.text('Onde vai ser o serviço?'), findsOneWidget);
    await t.drag(find.byType(AlcaFolha), const Offset(0, 600));
    await t.pumpAndSettle();
    expect(find.text('Onde vai ser o serviço?'), findsNothing);
  });

  testWidgets('Puxar só um pouco: a folha acompanha e volta', (t) async {
    await _abrir(t, abrirOndeServico);
    final antes = t.getTopLeft(find.text('Onde vai ser o serviço?')).dy;
    final g = await t.startGesture(t.getCenter(find.byType(AlcaFolha)));
    await g.moveBy(const Offset(0, 40));
    await g.moveBy(const Offset(0, 40));
    await t.pump();
    // Acompanha o dedo.
    expect(
      t.getTopLeft(find.text('Onde vai ser o serviço?')).dy,
      greaterThan(antes + 30),
    );
    await g.up();
    await t.pumpAndSettle();
    // Voltou para o lugar.
    expect(t.getTopLeft(find.text('Onde vai ser o serviço?')).dy, antes);
  });

  testWidgets('Pega o dedo um pouco abaixo do desenho da alça', (t) async {
    await _abrir(t, abrirOndeServico);
    await t.dragFrom(
      t.getCenter(find.byType(AlcaFolha)) + const Offset(0, 12),
      const Offset(0, 600),
    );
    await t.pumpAndSettle();
    expect(find.text('Onde vai ser o serviço?'), findsNothing);
  });

  testWidgets('Folha que rola (conteúdo comprido): a alça fecha', (t) async {
    await _abrir(
      t,
      (c) => mostrarFolha<void>(
        c,
        alturaRelativa: 0.9,
        builder: (_) => SingleChildScrollView(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            children: [
              const AlcaFolha(),
              const SizedBox(height: 24),
              for (var i = 0; i < 40; i++) Text('Linha $i'),
            ],
          ),
        ),
      ),
    );
    await t.drag(find.byType(AlcaFolha), const Offset(0, 600));
    await t.pumpAndSettle();
    expect(find.text('Linha 0'), findsNothing);
  });

  testWidgets('Folha que só fecha pelos botões não fecha pela alça', (t) async {
    await _abrir(
      t,
      (c) => mostrarFolha<void>(
        c,
        fechavel: false,
        builder: (_) => ListView(
          shrinkWrap: true,
          children: const [AlcaFolha(), Text('Fixa')],
        ),
      ),
    );
    await t.drag(find.byType(AlcaFolha), const Offset(0, 600));
    await t.pumpAndSettle();
    expect(find.text('Fixa'), findsOneWidget);
  });
}
