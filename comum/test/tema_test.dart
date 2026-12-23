import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu_comum/servidor/login.dart';
import 'package:tatu_comum/tema/tatu_medidas.dart';
import 'package:tatu_comum/tema/tatu_theme.dart';

void main() {
  test('tema e medidas do Tatu', () {
    expect(tatuTheme().useMaterial3, isTrue);
    expect(TatuMedidas.alturaBotao, 56);
  });

  testWidgets('sem espaço a mais entre as letras; quem define mantém', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: const Scaffold(
          body: Column(
            children: [
              Text('comum'),
              Text('do guia', style: TextStyle(letterSpacing: -0.3)),
              TextField(),
            ],
          ),
        ),
      ),
    );
    double? espaco(String s) => t
        .widget<RichText>(
          find.descendant(of: find.text(s), matching: find.byType(RichText)),
        )
        .text
        .style
        ?.letterSpacing;
    expect(espaco('comum'), 0);
    expect(espaco('do guia'), -0.3);
    expect(
      t.widget<EditableText>(find.byType(EditableText)).style.letterSpacing,
      0,
    );
    final x = tatuTheme().textTheme;
    for (final e in [
      x.titleLarge,
      x.titleMedium,
      x.titleSmall,
      x.bodyLarge,
      x.bodyMedium,
      x.bodySmall,
      x.labelLarge,
      x.labelMedium,
      x.labelSmall,
    ]) {
      expect(e!.letterSpacing, 0);
      expect(e.fontFamily, 'Inter');
    }
  });

  test('mensagem de conta ausente existe', () {
    expect(mensagensDoServidor['sem_conta'], isNotNull);
  });
}
