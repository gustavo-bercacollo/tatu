import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/limite_chat.dart';
import 'package:tatu/data/perfil.dart';
import 'package:tatu/features/cliente/home_page.dart';
import 'package:tatu/shared/widgets/chat.dart';

/// Issue #119: com o teclado aberto, a última mensagem fica à vista.
void main() {
  setUp(() {
    conversas.restaurar();
    perfil.restaurar();
    limiteChat.restaurar();
  });
  tearDown(() {
    conversas.definirSemInternet(false);
    ConversasRepo.filaLigada = false;
  });

  ScrollPosition posicao(WidgetTester t) => t
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(TelaChat),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position;

  Future<void> abrir(WidgetTester t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    final c = conversas.conversas.firstWhere((c) => c.nome == 'Luiza Souza');
    for (var i = 0; i < 40; i++) {
      c.mensagens.add(MensagemChat(texto: 'm$i', minha: true));
    }
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const HomeClientePage()),
    );
    await t.tap(find.text('Mensagens'));
    await t.pumpAndSettle();
    await t.tap(find.text('Luiza Souza'));
    await t.pumpAndSettle();
  }

  Future<void> teclado(WidgetTester t, double altura) async {
    // Abre aos poucos, como no celular.
    for (var i = 1; i <= 6; i++) {
      t.view.viewInsets = FakeViewPadding(bottom: altura * i / 6);
      await t.pump(const Duration(milliseconds: 30));
    }
    await t.pumpAndSettle();
  }

  testWidgets('o teclado abre e a conversa continua no fim', (t) async {
    await abrir(t);
    expect(posicao(t).extentAfter, 0);
    await t.showKeyboard(find.byType(TextField));
    await teclado(t, 880);
    expect(posicao(t).extentAfter, 0);
  });

  testWidgets('duas seguidas, sem internet e com o teclado aberto', (t) async {
    await abrir(t);
    ConversasRepo.filaLigada = true;
    await t.showKeyboard(find.byType(TextField));
    await teclado(t, 880);
    conversas.definirSemInternet(true); // a faixa aparece
    await t.pumpAndSettle();
    for (final s in ['teste 1', 'teste 2']) {
      await t.enterText(find.byType(TextField), s);
      await t.pump();
      await t.tap(find.bySemanticsLabel('Enviar mensagem'));
      await t.pumpAndSettle();
      expect(find.text(s).hitTestable(), findsOneWidget);
      expect(posicao(t).extentAfter, 0);
    }
  });

  testWidgets('quem subiu para ler não é levado de volta ao fim', (t) async {
    await abrir(t);
    await t.drag(find.byType(ListView).last, const Offset(0, 400));
    await t.pumpAndSettle();
    final antes = posicao(t).pixels;
    conversas.definirSemInternet(true);
    await t.pumpAndSettle();
    expect(posicao(t).pixels, antes);
  });
}
