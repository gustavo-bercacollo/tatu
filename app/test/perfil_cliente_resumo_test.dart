import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/avaliacoes.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/seguranca.dart';
import 'package:tatu/features/cliente/perfil_page.dart';

/// Fase real: o Perfil do cliente mostra a nota e os pedidos da conta,
/// nunca números de exemplo.
Future<void> _abrir(WidgetTester t) async {
  t.view.physicalSize = const Size(1179, 2556); // 393×852
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(theme: tatuTheme(), home: const PerfilClientePage()),
  );
  await t.pump();
}

void main() {
  tearDown(() {
    avaliacoes.restaurar();
    pedidos.restaurar();
    seguranca.restaurar();
  });

  testWidgets('conta nova: sem nota, sem pedidos e sem selo', (t) async {
    avaliacoes.limpar();
    pedidos.limpar();
    seguranca.limpar();
    await _abrir(t);
    expect(find.text('Nenhum pedido ainda'), findsOneWidget);
    expect(find.byIcon(TablerIcons.star_filled), findsNothing);
    expect(find.bySemanticsLabel('Verificado'), findsNothing);
  });

  testWidgets('com pedidos e avaliações: nota real e contagem', (t) async {
    await _abrir(t);
    final n = pedidos.concluidos.length;
    final nota = avaliacoes.media.toStringAsFixed(1).replaceAll('.', ',');
    expect(find.text('$nota · $n pedidos'), findsOneWidget);
  });
}
