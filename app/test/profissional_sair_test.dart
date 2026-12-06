import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/features/profissional/perfil/perfil_profissional_page.dart';

void main() {
  tearDown(() {
    conta.restaurar();
    profissional.restaurar();
  });

  testWidgets('Perfil do profissional: "Sair da conta" volta à Home sem conta '
      '(RN-271)', (t) async {
    t.view.physicalSize = const Size(430, 1000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    profissional.demo();
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const PerfilProfissionalPage()),
    );
    await t.scrollUntilVisible(find.text('Sair da conta'), 200);
    await t.ensureVisible(find.text('Sair da conta'));
    await t.pumpAndSettle();
    await t.tap(find.text('Sair da conta'));
    await t.pumpAndSettle();
    expect(find.text('Entrar'), findsOneWidget);
    expect(find.text('Quer trabalhar no Tatu?'), findsOneWidget);
  });
}
