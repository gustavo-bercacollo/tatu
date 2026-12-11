import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/shared/widgets/lista_agrupada.dart';

/// Perfil do profissional: com uma profissão de nome longo ("Designer de
/// sobrancelhas"), o rótulo "Profissões" sumia. Agora o valor ganha "…" e
/// o "+2" fica.
void main() {
  setUpAll(() async {
    final f = FontLoader('Inter');
    for (final p in ['400', '500', '600', '700']) {
      f.addFont(rootBundle.load('assets/fonts/Inter-$p.ttf'));
    }
    await f.load();
  });

  testWidgets('valor longo não esconde o rótulo e mantém o "+2"', (t) async {
    t.view.physicalSize = const Size(1179, 2556); // 393×852
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: ItemLista(
              icone: TablerIcons.tools,
              texto: 'Profissões',
              valor: 'Designer de sobrancelhas e cílios',
              valorSufixo: ' +2',
              onTap: () {},
            ),
          ),
        ),
      ),
    );
    final rotulo = t.renderObject<RenderParagraph>(find.text('Profissões'));
    expect(rotulo.didExceedMaxLines, isFalse);
    expect(t.getSize(find.text('Profissões')).width, greaterThan(60));
    final valor = t.renderObject<RenderParagraph>(
      find.text('Designer de sobrancelhas e cílios'),
    );
    expect(valor.didExceedMaxLines, isTrue); // cortado com "…"
    expect(find.text(' +2'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
