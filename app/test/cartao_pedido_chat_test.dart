import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/shared/widgets/chat.dart';

/// #316: endereço comprido não espreme o serviço no card do chat.
void main() {
  setUpAll(() async {
    final f = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter-400.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Inter-600.ttf'));
    await f.load();
  });

  Future<void> abrir(WidgetTester t, String lado) => t.pumpWidget(
    MaterialApp(
      theme: tatuTheme(),
      home: Center(
        child: SizedBox(
          width: 353,
          child: Material(
            child: CartaoPedidoChat(
              servico: 'Eletricista',
              descricao: 'A tomada da sala parou',
              lado: lado,
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets('comprido: até 40% e uma linha', (t) async {
    const rua = 'Avenida Nossa Senhora de Copacabana, 1234, bloco B, apto 901';
    await abrir(t, rua);
    expect(t.takeException(), isNull);
    expect(t.getSize(find.text(rua)).width, lessThanOrEqualTo(325 * 0.4));
    expect(t.getSize(find.text(rua)).height, lessThan(24));
    // O serviço cabe em uma linha.
    expect(t.getSize(find.text('Pedido · Eletricista')).height, lessThan(24));
  });

  testWidgets('curto: inteiro, encostado à direita', (t) async {
    await abrir(t, '28 out');
    expect(
      t.getTopRight(find.text('28 out')).dx,
      closeTo(t.getTopRight(find.byType(CartaoPedidoChat)).dx - 14, 0.5),
    );
  });
}
