import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/shared/campo_texto.dart';
import 'package:tatu/shared/widgets/campo_busca.dart';
import 'package:tatu/shared/widgets/campo_texto_longo.dart';
import 'package:tatu/shared/widgets/campo_valor.dart';
import 'package:tatu/shared/widgets/chat.dart';
import 'package:tatu/shared/widgets/sugestoes_corretor.dart';
import 'package:tatu/shared/widgets/tatu_field.dart';

/// RN-354: correção ao digitar só no texto livre.
void main() {
  Future<TextField> campo(WidgetTester t, Widget w) async {
    // O celular tem corretor (Android, qualquer teclado, e iOS).
    CampoTexto.temCorretor = () => true;
    addTearDown(() => CampoTexto.temCorretor = () => false);
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: Scaffold(body: SingleChildScrollView(child: w)),
      ),
    );
    return t.widget<TextField>(find.byType(TextField));
  }

  void livre(TextField c) {
    // Serviço explícito: não depende do corretor ser o do Gboard.
    expect(
      c.spellCheckConfiguration?.spellCheckService,
      isA<DefaultSpellCheckService>(),
    );
    // Estilo do Tatu: sublinhado vermelho e caixinha própria.
    expect(c.spellCheckConfiguration?.misspelledTextStyle, estiloPalavraErrada);
    expect(
      c.spellCheckConfiguration?.spellCheckSuggestionsToolbarBuilder,
      SugestoesCorretor.construir,
    );
    // O teclado sugere, mas nunca troca a palavra sozinho.
    expect(c.autocorrect, isFalse);
    expect(c.enableSuggestions, isTrue);
    expect(c.textCapitalization, TextCapitalization.sentences);
  }

  void dado(TextField c) {
    expect(c.spellCheckConfiguration, isNull);
    expect(c.autocorrect, isFalse);
    expect(c.enableSuggestions, isFalse);
  }

  group('texto livre: com corretor', () {
    testWidgets('mensagem do chat', (t) async {
      livre(
        await campo(
          t,
          BarraMensagem(
            controller: TextEditingController(),
            onEnviar: () {},
            onCamera: () {},
          ),
        ),
      );
    });

    testWidgets('texto longo (contestação, retorno)', (t) async {
      livre(
        await campo(
          t,
          CampoTextoLongo(controller: TextEditingController(), hint: 'Conte'),
        ),
      );
    });

    testWidgets('TatuField livre (denúncia, legenda)', (t) async {
      livre(
        await campo(
          t,
          const TatuField(label: 'Contar mais', tipo: CampoTexto.livre),
        ),
      );
    });
  });

  group('dados: sem correção', () {
    testWidgets('TatuField padrão (CPF, data, telefone…)', (t) async {
      dado(await campo(t, const TatuField(label: 'CPF')));
    });

    testWidgets('nome: cada palavra com maiúscula', (t) async {
      final c = await campo(
        t,
        const TatuField(label: 'Nome', tipo: CampoTexto.nome),
      );
      dado(c);
      expect(c.textCapitalization, TextCapitalization.words);
    });

    testWidgets('e-mail: sem maiúscula e teclado de e-mail', (t) async {
      final c = await campo(
        t,
        const TatuField(label: 'E-mail', tipo: CampoTexto.email),
      );
      dado(c);
      expect(c.textCapitalization, TextCapitalization.none);
      expect(c.keyboardType, TextInputType.emailAddress);
    });

    testWidgets('busca', (t) async {
      dado(
        await campo(
          t,
          CampoBusca(hint: 'Buscar', controller: TextEditingController()),
        ),
      );
    });

    testWidgets('valor', (t) async {
      dado(
        await campo(
          t,
          CampoValorGrande(
            rotulo: 'Valor',
            controller: TextEditingController(),
            onChanged: (_) {},
          ),
        ),
      );
    });
  });

  testWidgets('tocar na palavra errada: sugestões no estilo do Tatu', (
    t,
  ) async {
    final c = TextEditingController(text: 'xuveiro');
    await campo(t, TatuField(controller: c, tipo: CampoTexto.livre));
    await t.tap(find.byType(TextField));
    await t.pump();
    final estado = t.state<EditableTextState>(find.byType(EditableText));
    estado.spellCheckResults = const SpellCheckResults('xuveiro', [
      SuggestionSpan(TextRange(start: 0, end: 7), ['chuveiro']),
    ]);
    c.selection = const TextSelection.collapsed(offset: 3);
    await t.pump();
    expect(estado.showSpellCheckSuggestionsToolbar(), isTrue);
    await t.pumpAndSettle();
    expect(find.byType(SugestoesCorretor), findsOneWidget);
    await t.tap(find.text('chuveiro'));
    await t.pumpAndSettle();
    expect(c.text, 'chuveiro');
  });

  testWidgets('sem corretor no aparelho: não liga e não dá erro', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: const Scaffold(
          body: TatuField(label: 'Legenda', tipo: CampoTexto.livre),
        ),
      ),
    );
    final c = t.widget<TextField>(find.byType(TextField));
    expect(c.spellCheckConfiguration, isNull);
    expect(t.takeException(), isNull);
  });
}
