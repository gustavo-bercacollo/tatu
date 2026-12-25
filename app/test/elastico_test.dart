import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_medidas.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/features/cliente/home_page.dart';
import 'package:tatu/shared/widgets/borda_animada.dart';
import 'package:tatu/shared/widgets/elastico.dart';

/// #433: arrastar a tela sempre tem uma reação, e ela volta ao lugar.
void main() {
  BordaAnimada.girar = false;
  var toques = 0;

  Future<void> abrir(WidgetTester t, {bool parado = false}) {
    toques = 0;
    return t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        builder: (context, filho) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: parado),
          child: filho!,
        ),
        home: Scaffold(
          // Ocupa a tela toda, como na Home.
          body: SizedBox.expand(
            child: Elastico(
              child: TextButton(
                onPressed: () => toques++,
                child: const Text('Oi'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  for (final (nome, passo) in const [
    ('baixo', Offset(0, 20)),
    ('cima', Offset(0, -20)),
    ('direita', Offset(20, 0)),
    ('esquerda', Offset(-20, 0)),
  ]) {
    testWidgets('para $nome: cede com resistência e volta', (t) async {
      await abrir(t);
      final antes = t.getTopLeft(find.text('Oi'));
      // No meio da tela, longe do conteúdo.
      final dedo = await t.startGesture(const Offset(400, 400));
      for (var i = 0; i < 10; i++) {
        await dedo.moveBy(passo);
        await t.pump();
      }
      final andou = t.getTopLeft(find.text('Oi')) - antes;
      final noSentido = passo.dx != 0 ? andou.dx : andou.dy;
      expect(noSentido.sign, (passo.dx + passo.dy).sign);
      expect(noSentido.abs(), inExclusiveRange(10, 200));
      if (passo.dx != 0) {
        expect(noSentido.abs(), lessThan(TatuMedidas.elasticoLado));
      }
      await dedo.up();
      await t.pumpAndSettle();
      final fim = t.getTopLeft(find.text('Oi')) - antes;
      expect(fim, Offset.zero);
    });
  }

  testWidgets('tocar continua funcionando no primeiro toque', (t) async {
    await abrir(t);
    await t.tap(find.text('Oi'));
    expect(toques, 1);
  });

  testWidgets('sem animações: solta e já está no lugar', (t) async {
    await abrir(t, parado: true);
    final antes = t.getTopLeft(find.text('Oi'));
    await t.dragFrom(const Offset(400, 400), const Offset(200, 0));
    await t.pump();
    expect(t.getTopLeft(find.text('Oi')), antes);
  });

  testWidgets('a Home do cliente cede ao arrastar e volta', (t) async {
    t.view.physicalSize = const Size(1179, 2556);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const HomeClientePage()),
    );
    await t.pumpAndSettle();
    final antes = t.getTopLeft(find.text('Serviço'));
    final vazio = Offset(196, antes.dy);
    for (final passo in const [Offset(0, 20), Offset(20, 0)]) {
      final dedo = await t.startGesture(vazio);
      for (var i = 0; i < 6; i++) {
        await dedo.moveBy(passo);
        await t.pump();
      }
      final andou = t.getTopLeft(find.text('Serviço')) - antes;
      expect(andou.distance, greaterThan(8));
      await dedo.up();
      await t.pumpAndSettle();
      expect(
        (t.getTopLeft(find.text('Serviço')) - antes).distance,
        lessThan(0.5),
      );
    }
  });
}
