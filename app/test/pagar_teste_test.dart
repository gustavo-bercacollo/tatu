import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/pagamento.dart';
import 'package:tatu/features/cliente/pagamento/pagar_pix_sheet.dart';

void main() {
  testWidgets('"Pagar como teste" passa pelo Pix sem cobrar', (t) async {
    bool? pago;
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () async => pago = await pagarComPix(
              c,
              valor: 190,
              nome: 'o koko',
              ate: DateTime.now().add(const Duration(minutes: 30)),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    expect(PagamentoTeste.ligado, isTrue);
    await t.tap(find.text('Pagar como teste (nada é cobrado)'));
    await t.pumpAndSettle();
    expect(pago, isTrue);
  });
}
