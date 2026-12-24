import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/features/entrada/codigo_page.dart';
import 'package:tatu/shared/widgets/digitar_codigo.dart';
import 'package:tatu/shared/widgets/caixas_codigo.dart';

/// A tela do código abre na hora (o envio segue por trás) e aceita colar.
void main() {
  group('codigoDoTexto', () {
    test('acha os 6 dígitos', () {
      expect(codigoDoTexto('123456'), '123456');
      expect(codigoDoTexto(' 123 456 '), '123456');
      expect(codigoDoTexto('Seu código do Tatu é 482913.'), '482913');
      expect(codigoDoTexto('12345'), isNull);
      expect(codigoDoTexto('1234567'), isNull);
      expect(codigoDoTexto(''), isNull);
    });
  });

  Future<void> abrir(WidgetTester t, Widget tela) async {
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: Builder(
          builder: (c) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () =>
                    Navigator.of(c)
                        .push(MaterialPageRoute(builder: (_) => tela)),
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

  testWidgets('abre antes de o envio terminar', (t) async {
    final envio = Completer<void>();
    await abrir(
      t,
      CodigoPage.email(destino: 'ana@teste.invalid', envio: envio.future),
    );
    expect(find.text('Digite o código'), findsOneWidget);
    envio.complete();
    await t.pump();
    expect(find.text('Digite o código'), findsOneWidget);
  });

  testWidgets('envio falhou: volta com o aviso', (t) async {
    final envio = Completer<void>();
    await abrir(
      t,
      CodigoPage.email(destino: 'ana@teste.invalid', envio: envio.future),
    );
    envio.completeError(const ErroSemConexao());
    await t.pumpAndSettle();
    expect(find.text('Digite o código'), findsNothing);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('segurar e colar põe o código nas caixas e confere', (t) async {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => call.method == 'Clipboard.getData'
          ? {'text': 'Seu código: 482913'}
          : call.method == 'Clipboard.hasStrings'
          ? {'value': true}
          : null,
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    var confirmou = false;
    await abrir(
      t,
      CodigoPage.email(
        destino: 'ana@teste.invalid',
        onConfirmado: (_) => confirmou = true,
      ),
    );
    await t.longPress(find.byType(CaixasCodigo));
    await t.pumpAndSettle();
    await t.tap(find.text('Colar'));
    await t.pumpAndSettle();
    for (final d in '482913'.split('')) {
      expect(find.text(d), findsOneWidget);
    }
    expect(confirmou, isTrue);
  });
}
