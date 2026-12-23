import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/features/cliente/mensagens/mensagens_page.dart';
import 'package:tatu/features/entrada/canal_tatu_page.dart';
import 'package:tatu/shared/widgets/chat.dart';
import 'package:tatu/shared/widgets/selo_verificado.dart';

void main() {
  test('o selo de verificado tem um desenho só, num arquivo só', () {
    final usam = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File &&
            f.path.endsWith('.dart') &&
            RegExp(
              r'rosette_discount_check_filled|'
              r'circle_check_filled,\s*size: \d+,\s*color: TatuColors\.verified',
            ).hasMatch(f.readAsStringSync()))
          f.uri.pathSegments.last,
    ];
    expect(usam, ['selo_verificado.dart']);
  });

  testWidgets('Mensagens: foto do ícone no Tatu e selo só nele', (t) async {
    t.view.physicalSize = const Size(393, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const MensagensPage()),
    );
    await t.pump();
    final foto = find.descendant(
      of: find.byType(AvatarTatu),
      matching: find.byType(Image),
    );
    expect(foto, findsOneWidget);
    expect(
      (t.widget<Image>(foto).image as AssetImage).assetName,
      'assets/marca/tatu.png',
    );
    expect(find.text('T'), findsNothing);

    // Há outras conversas, e só a do Tatu tem o selo (RN-115).
    expect(find.byType(LinhaConversa).evaluate().length, greaterThan(1));
    expect(find.byType(SeloVerificado), findsOneWidget);
  });
}
