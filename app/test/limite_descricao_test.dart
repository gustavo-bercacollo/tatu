import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/limite_descricao.dart';
import 'package:tatu/features/cliente/home_page.dart';
import 'package:tatu/shared/widgets/borda_animada.dart';

TextEditingValue _v(String t) => TextEditingValue(
  text: t,
  selection: TextSelection.collapsed(offset: t.length),
);

void main() {
  // RN-342: contador só a partir de 400.
  test('contador', () {
    expect(RegrasDescricao.contador(399), isNull);
    expect(RegrasDescricao.contador(400), '100 restantes');
    expect(RegrasDescricao.contador(499), '1 restante');
    expect(RegrasDescricao.contador(500), '0 restantes');
  });

  test('ditado cortado em 500', () {
    expect(RegrasDescricao.cortar('a' * 600).length, 500);
    expect(RegrasDescricao.cortar('curto'), 'curto');
  });

  group('campo', () {
    var cortes = 0;
    final f = LimiteDescricao(aoCortar: () => cortes++);
    setUp(() => cortes = 0);

    test('no limite, digitar não entra', () {
      final antes = _v('a' * 500);
      expect(f.formatEditUpdate(antes, _v('${'a' * 500}b')), antes);
      expect(cortes, 0);
    });

    test('colar maior entra cortado com aviso', () {
      final r = f.formatEditUpdate(
        _v('a' * 490),
        _v('${'a' * 490}${'b' * 30}'),
      );
      expect(r.text.length, 500);
      expect(r.text.endsWith('b' * 10), isTrue);
      expect(r.selection.baseOffset, 500);
      expect(cortes, 1);
    });

    test('colar no meio respeita o cursor', () {
      final antes = TextEditingValue(
        text: 'x' * 495 + 'yy',
        selection: const TextSelection.collapsed(offset: 495),
      );
      final depois = TextEditingValue(
        text: '${'x' * 495}${'b' * 10}yy',
        selection: const TextSelection.collapsed(offset: 505),
      );
      final r = f.formatEditUpdate(antes, depois);
      expect(r.text, '${'x' * 495}bbbyy');
      expect(cortes, 1);
    });

    test('dentro do limite passa igual', () {
      final depois = _v('ok');
      expect(f.formatEditUpdate(_v('o'), depois), depois);
    });
  });

  // RN-342 na Home: colar 600 entra 500, com contador e aviso.
  testWidgets('Home: colar texto longo corta em 500', (t) async {
    BordaAnimada.girar = false;
    t.view.physicalSize = const Size(1179, 2556);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const HomeClientePage()),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('O que está acontecendo?'));
    await t.pump();
    await t.enterText(find.byType(TextField), 'a' * 450);
    await t.pump();
    expect(find.text('50 restantes'), findsOneWidget);
    expect(find.text(RegrasDescricao.textoColadoCortado), findsNothing);
    await t.enterText(find.byType(TextField), 'a' * 600);
    await t.pump();
    final campo = t.widget<TextField>(find.byType(TextField));
    expect(campo.controller!.text.length, 500);
    expect(find.text('0 restantes'), findsOneWidget);
    expect(find.text(RegrasDescricao.textoColadoCortado), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    await t.pumpWidget(const SizedBox());
  });
}
