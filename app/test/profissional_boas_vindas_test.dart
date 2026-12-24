import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/features/cliente/home_page.dart';
import 'package:tatu/features/entrada/boas_vindas_page.dart';
import 'package:tatu/features/profissional/home/home_profissional_page.dart';

/// Pedido do Gustavo (07/12/2026): "Como você quer usar o Tatu?" só
/// direciona para a Home de cada modo; nenhum cadastro começa ali.

Future<void> _abrir(WidgetTester t) async {
  t.view.physicalSize = const Size(393, 852);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(theme: tatuTheme(), home: const BoasVindasPage()),
  );
}

void main() {
  setUp(() {
    conta.limpar();
    profissional.restaurar(); // sem cadastro de profissional
    pedidos
      ..restaurar()
      ..cancelarAndamento();
  });
  tearDown(conta.restaurar);

  testWidgets('Preciso de um serviço abre a Home do cliente', (t) async {
    await _abrir(t);
    await t.tap(find.text('Preciso de um serviço'));
    await t.pumpAndSettle();
    expect(find.byType(HomeClientePage), findsOneWidget);
    expect(find.text('O que está acontecendo?'), findsOneWidget);
    expect(find.text('Qual é o seu celular?'), findsNothing);
    // Sem voltar para a escolha.
    expect(find.byType(BoasVindasPage), findsNothing);
  });

  testWidgets('Quero trabalhar abre a Home do profissional; o cadastro '
      'começa no Ficar online', (t) async {
    await _abrir(t);
    await t.tap(find.text('Quero trabalhar'));
    await t.pumpAndSettle();
    expect(find.byType(HomeProfissionalPage), findsOneWidget);
    expect(find.text('Você está offline'), findsOneWidget);
    expect(find.text('Trabalhe com o que você sabe fazer'), findsNothing);
    expect(find.byType(BoasVindasPage), findsNothing);
    await t.tap(find.text('Ficar online').last);
    await t.pumpAndSettle();
    expect(find.text('Trabalhe com o que você sabe fazer'), findsOneWidget);
    expect(profissional.online, isFalse);
    expect(find.text('Serviços'), findsOneWidget);
    expect(find.text('Seus dados'), findsOneWidget);
    expect(find.text('Selfie'), findsOneWidget);
    expect(find.text('Receber'), findsNothing);
    await t.tap(find.text('Começar cadastro'));
    await t.pumpAndSettle();
    // RN-276: o mesmo caminho de "Quer trabalhar no Tatu?".
    expect(find.text('Quais serviços\nvocê faz?'), findsOneWidget);
  });
}
