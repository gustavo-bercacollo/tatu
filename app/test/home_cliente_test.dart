import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/shared/widgets/tatu_chip.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/features/cliente/home_page.dart';

FilledButton _botao(WidgetTester t) => t.widget(find.byType(FilledButton));

Future<void> _abrir(WidgetTester t) async {
  t.view.physicalSize = const Size(1179, 2556); // 393×852
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(theme: tatuTheme(), home: const HomeClientePage()),
  );
}

void main() {
  // RN-318: os chips são medidos; sem a Inter, a fonte de teste é larga
  // demais e quase nenhum caberia.
  setUpAll(() async {
    final f = FontLoader('Inter');
    for (final p in ['400', '500', '600', '700']) {
      f.addFont(rootBundle.load('assets/fonts/Inter-$p.ttf'));
    }
    await f.load();
  });

  // Sem profissional a caminho: a Home mostra a saudação (RN-165).
  setUp(
    () => pedidos
      ..restaurar()
      ..cancelarAndamento(),
  );

  testWidgets('Home vazia: saudação, iniciais e botão desabilitado', (t) async {
    await _abrir(t);
    expect(find.text('O que está acontecendo?'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Perfil')), findsOneWidget);
    expect(find.text('Agora perto de você'), findsOneWidget);
    expect(find.text('Escolha um serviço'), findsOneWidget);
    expect(_botao(t).onPressed, isNull);
  });

  testWidgets('IA marca o serviço pela descrição; escolha manual vence', (
    t,
  ) async {
    await _abrir(t);
    await t.enterText(
      find.byType(TextField),
      'o cano da pia da cozinha está vazando e a água não para',
    );
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Chamar encanador'), findsOneWidget);
    expect(
      find.text('Sugerido pela descrição. Toque em outro para trocar.'),
      findsOneWidget,
    );

    await t.tap(find.text('Eletricista'));
    await t.pump();
    expect(find.text('Chamar eletricista'), findsOneWidget);
    expect(
      find.text('Sugerido pela descrição. Toque em outro para trocar.'),
      findsNothing,
    );

    // Mudar a descrição não troca a escolha manual.
    await t.enterText(find.byType(TextField), 'tem um vazamento no cano');
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Chamar eletricista'), findsOneWidget);
  });

  testWidgets('#283: com o teclado aberto, a tela sobe até a tag da IA', (
    t,
  ) async {
    await _abrir(t);
    t.view.viewInsets = FakeViewPadding(bottom: 330 * t.view.devicePixelRatio);
    addTearDown(t.view.resetViewInsets);
    await t.enterText(find.byType(TextField), 'o cano da pia está vazando');
    await t.pump(const Duration(milliseconds: 600));
    await t.pumpAndSettle();
    final tag = find.widgetWithText(TatuChip, 'Encanador');
    expect(tag.hitTestable(), findsOneWidget);
    final rolagem = find
        .ancestor(of: tag, matching: find.byType(SingleChildScrollView))
        .first;
    expect(t.getRect(tag).bottom, lessThanOrEqualTo(t.getRect(rolagem).bottom));
  });

  Future<void> escolherNaoSei(WidgetTester t) async {
    await t.tap(find.text('Outros'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('Não sei qual serviço'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await t.tap(find.text('Não sei qual serviço'));
    await t.pumpAndSettle();
  }

  Future<void> escrever(WidgetTester t, String texto) async {
    await t.enterText(find.byType(TextField), texto);
    await t.pump(const Duration(milliseconds: 600));
  }

  for (final antes in [true, false]) {
    testWidgets(
      'RN-16: "Não sei" ${antes ? 'antes' : 'depois'} da descrição dá lugar '
      'à profissão identificada',
      (t) async {
        await _abrir(t);
        if (antes) await escolherNaoSei(t);
        await escrever(t, 'o cano da pia está vazando água');
        if (!antes) await escolherNaoSei(t);
        expect(find.text('Não sei'), findsNothing);
        expect(find.text('Chamar encanador'), findsOneWidget);
        // Editou a descrição: identifica de novo.
        await escrever(t, 'a tomada deu curto e o disjuntor caiu');
        expect(find.text('Chamar eletricista'), findsOneWidget);
        expect(find.text('Chamar profissional'), findsNothing);
      },
    );
  }

  testWidgets('RN-16: "Não sei" depois de desmarcar a sugestão', (t) async {
    await _abrir(t);
    await escrever(t, 'o cano da pia está vazando água');
    await t.tap(find.text('Eletricista'));
    await t.pump();
    await t.tap(find.text('Eletricista'));
    await t.pump();
    await escolherNaoSei(t);
    expect(find.text('Não sei'), findsNothing);
    expect(find.text('Chamar encanador'), findsOneWidget);
  });

  testWidgets('RN-16: "Não sei" depois de desmarcar a própria sugestão', (
    t,
  ) async {
    await _abrir(t);
    await escrever(t, 'o cano da pia está vazando água');
    await t.tap(find.text('Encanador')); // fixa
    await t.pump();
    await t.tap(find.text('Encanador')); // desmarca
    await t.pump();
    await escolherNaoSei(t);
    expect(find.text('Não sei'), findsNothing);
    expect(find.text('Chamar encanador'), findsOneWidget);
  });

  testWidgets(
    'Avatar abre o Perfil; Início volta; Sair volta à Home sem conta',
    (t) async {
      await _abrir(t);
      await t.tap(find.bySemanticsLabel(RegExp('^Perfil')));
      await t.pumpAndSettle();
      expect(find.text('Ana Martins'), findsOneWidget);
      expect(find.text('Trocar para modo profissional'), findsOneWidget);
      // Nota e pedidos reais da conta (aqui, os de exemplo).
      expect(
        find.textContaining(RegExp(r'^\d,\d · \d+ pedidos$')),
        findsOneWidget,
      );

      await t.tap(find.text('Início'));
      await t.pumpAndSettle();
      expect(find.text('O que está acontecendo?'), findsOneWidget);

      // Uma busca em segundo plano da conta (RN-343).
      pedidos.buscarEmSegundoPlano(
        BuscaSegundoPlano(servico: 'Eletricista', endereco: 'Rua A, 1'),
      );
      await t.pump();
      expect(find.text('Procurando eletricista'), findsOneWidget);

      await t.tap(find.bySemanticsLabel(RegExp('^Perfil')));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.text('Sair da conta'), 200);
      await t.tap(find.text('Sair da conta'));
      await t.pumpAndSettle();
      // RN-271: volta para a Home, sem conta.
      expect(find.text('Entrar'), findsOneWidget);
      expect(find.text('Quer trabalhar no Tatu?'), findsOneWidget);
      // A faixa "Procurando…" é da conta: some ao sair.
      expect(find.text('Procurando eletricista'), findsNothing);
      expect(pedidos.buscas, isEmpty);
    },
  );

  testWidgets('Sem confiança, a IA não marca nada', (t) async {
    await _abrir(t);
    await t.enterText(find.byType(TextField), 'preciso de ajuda em casa');
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Escolha um serviço'), findsOneWidget);
  });
}
