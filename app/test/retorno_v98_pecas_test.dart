import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_colors.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/retorno.dart' show OpcaoHorario, PeriodoDia;
import 'package:tatu/data/retorno_v98.dart';
import 'package:tatu/features/entrada/retorno_page.dart';
import 'package:tatu/shared/widgets/barrinhas_retorno.dart';
import 'package:tatu/shared/widgets/cartao_retorno.dart';
import 'package:tatu/shared/widgets/estrelas.dart';
import 'package:tatu/shared/widgets/folha.dart';
import 'package:tatu/shared/widgets/popup_horario.dart';

import 'retorno_v98_exemplos.dart';

/// #296: card, página, barrinhas e pop-up de horário (RN-207, 213, 362, 363).

/// Celular pequeno (360 × 640), com letra de tamanho [letra].
Future<void> _abrir(
  WidgetTester t,
  Widget w, {
  double letra = 1,
  Size tela = const Size(360, 640),
  bool semMovimento = false,
}) async {
  t.view.physicalSize = tela;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: tatuTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(letra),
          disableAnimations: semMovimento,
        ),
        child: child!,
      ),
      home: w,
    ),
  );
}

Widget _card(
  String tela, {
  ValueChanged<AcaoRetorno>? onAcao,
  VoidCallback? onAbrir,
  ValueChanged<String>? onCodigo,
  bool errado = false,
}) {
  final ex = exemplos[tela]!;
  return Scaffold(
    body: SingleChildScrollView(
      child: CartaoDoRetorno(
        retorno: Retorno.de(ex.json)!,
        agora: ex.agora,
        onAbrir: onAbrir ?? () {},
        onAcao: onAcao,
        onCodigo: onCodigo,
        codigoErrado: errado,
        minutos: 12,
      ),
    ),
  );
}

Widget _pagina(
  String tela, {
  ValueChanged<AcaoRetorno>? onAcao,
  VoidCallback? onMensagem,
  ValueChanged<int>? onNota,
}) {
  final ex = exemplos[tela]!;
  return RetornoPage(
    retorno: Retorno.de(ex.json)!,
    agora: ex.agora,
    onMensagem: onMensagem ?? () {},
    onAcao: onAcao ?? (_) {},
    onNota: onNota,
    minutos: 12,
  );
}

final _agora = DateTime(2026, 11, 10, 14, 30); // terça
OpcaoHorario _o(int dia, PeriodoDia p) =>
    OpcaoHorario(DateTime(2026, 11, dia), p);

/// O pop-up dentro da folha de verdade.
Future<void> _popup(WidgetTester t, Widget folha, {double letra = 1}) async {
  await _abrir(
    t,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => mostrarFolha<void>(context, builder: (_) => folha),
        child: const Text('abrir'),
      ),
    ),
    letra: letra,
  );
  await t.tap(find.text('abrir'));
  await t.pumpAndSettle();
}

FilledButton _botao(WidgetTester t, String texto) =>
    t.widget(find.widgetWithText(FilledButton, texto));

PinturaBarrinhas _pintura(WidgetTester t) =>
    t
            .widget<CustomPaint>(
              find.descendant(
                of: find.byType(BarrinhasRetorno),
                matching: find.byType(CustomPaint),
              ),
            )
            .painter!
        as PinturaBarrinhas;

void main() {
  for (final letra in [1.0, 2.0]) {
    testWidgets('todo card e toda página cabem em 360, letra $letra', (
      t,
    ) async {
      for (final tela in exemplos.keys) {
        await _abrir(
          t,
          tela.contains('pagina') ? _pagina(tela) : _card(tela),
          letra: letra,
        );
        await t.pump();
        expect(t.takeException(), isNull, reason: tela);
      }
    });
  }

  group('card (RN-207)', () {
    testWidgets('tocar no card abre a página; no botão, age', (t) async {
      var abriu = 0;
      final acoes = <AcaoRetorno>[];
      await _abrir(
        t,
        _card(
          '22-atividade-ficou-bom',
          onAcao: acoes.add,
          onAbrir: () => abriu++,
        ),
      );
      await t.tap(find.text('Ficou bom agora?'));
      expect(abriu, 1);
      await t.tap(find.text('Ficou'));
      await t.tap(find.text('Ainda não'));
      expect(acoes, [AcaoRetorno.ficou, AcaoRetorno.aindaNao]);
      expect(abriu, 1);
    });

    testWidgets('fica do tamanho do conteúdo, mesmo com espaço sobrando', (
      t,
    ) async {
      final ex = exemplos['13-atividade-marcado']!;
      await _abrir(
        t,
        Center(
          child: CartaoDoRetorno(
            retorno: Retorno.de(ex.json)!,
            agora: ex.agora,
            onAbrir: () {},
          ),
        ),
      );
      expect(t.getSize(find.byType(CartaoDoRetorno)).height, lessThan(250));
    });

    testWidgets('com a ação indo para o servidor, nada toca duas vezes', (
      t,
    ) async {
      await _abrir(t, _card('01-atividade-pediram-retorno'));
      expect(_botao(t, 'Marcar horário').onPressed, isNull);
    });

    testWidgets('código: confere no quarto número; errado, avisa', (t) async {
      final codigos = <String>[];
      await _abrir(t, _card('15-atividade-codigo', onCodigo: codigos.add));
      await t.enterText(find.byType(TextField), '48');
      expect(codigos, isEmpty);
      await t.enterText(find.byType(TextField), '4821');
      expect(codigos, ['4821']);
      // Indo para o servidor (trava) e voltando errado (limpa e avisa).
      await _abrir(t, _card('15-atividade-codigo'));
      await _abrir(
        t,
        _card('15-atividade-codigo', onCodigo: codigos.add, errado: true),
      );
      await t.pump();
      expect(find.text('Código incorreto. Confira com a Ana.'), findsOneWidget);
      expect(t.widget<TextField>(find.byType(TextField)).controller!.text, '');
    });

    testWidgets('o código do cliente é lido número por número', (t) async {
      final s = t.ensureSemantics();
      await _abrir(t, _card('18-atividade-a-caminho'));
      expect(find.bySemanticsLabel(RegExp('Código 4 8 2 1')), findsOneWidget);
      s.dispose();
    });
  });

  group('página (RN-362)', () {
    testWidgets('"O que aconteceu" vem fechado e abre ali mesmo', (t) async {
      await _abrir(t, _pagina('31-pagina-marcado'), tela: const Size(393, 852));
      expect(find.text('Retorno marcado'), findsNothing);
      await t.tap(find.text('O que aconteceu'));
      await t.pump();
      expect(find.text('Retorno marcado'), findsOneWidget);
      expect(find.text('Hoje, 14:30'), findsOneWidget);
      await t.tap(find.text('O que aconteceu'));
      await t.pump();
      expect(find.text('Retorno marcado'), findsNothing);
    });

    testWidgets('mensagem, mudar horário e desistir', (t) async {
      var mensagem = 0;
      final acoes = <AcaoRetorno>[];
      await _abrir(
        t,
        _pagina(
          '31-pagina-marcado',
          onAcao: acoes.add,
          onMensagem: () => mensagem++,
        ),
        tela: const Size(393, 852),
      );
      await t.tap(find.byTooltip('Mensagem'));
      await t.tap(find.text('Mudar horário'));
      await t.tap(find.text('Prefiro meu dinheiro de volta'));
      await t.tap(find.text('Não preciso mais do retorno'));
      expect(mensagem, 1);
      expect(acoes, [
        AcaoRetorno.mudarHorario,
        AcaoRetorno.queroDinheiro,
        AcaoRetorno.cancelar,
      ]);
    });

    testWidgets('resolvido: antes, agora e a nota', (t) async {
      final notas = <int>[];
      await _abrir(
        t,
        _pagina('34-pagina-resolvido', onNota: notas.add),
        tela: const Size(393, 852),
      );
      expect(find.text('Antes'), findsOneWidget);
      expect(find.text('Agora'), findsOneWidget);
      expect(t.widget<EstrelasEscolha>(find.byType(EstrelasEscolha)).nota, 3);
      await t.tap(find.bySemanticsLabel('5 estrelas'));
      expect(notas, [5]);
      // Sem resposta do cliente, não tem nota para mudar.
      await _abrir(
        t,
        _pagina('49-pagina-resolvido-sem-resposta', onNota: notas.add),
      );
      expect(find.byType(EstrelasEscolha), findsNothing);
    });
  });

  group('barrinhas (RN-363)', () {
    Widget barras(EtapasRetorno e, {bool nomes = false}) => Scaffold(
      body: BarrinhasRetorno(etapas: e, nomes: nomes),
    );
    const nomes = ['Aviso', 'Marcado', 'No local', 'Resolvido'];
    List<double> cheias(WidgetTester t) => _pintura(t).cheias;

    testWidgets('cada tela enche as barras do estado, no card e na página', (
      t,
    ) async {
      for (final MapEntry(key: tela, value: ex) in exemplos.entries) {
        final e = etapasDoRetorno(Retorno.de(ex.json)!);
        for (final w in [_card(tela), _pagina(tela)]) {
          // Do zero: sem animação de uma tela para a outra.
          await t.pumpWidget(const SizedBox());
          await _abrir(t, w);
          expect(
            cheias(t).fold(0.0, (a, b) => a + b),
            closeTo(e.posicao + 1, 0.001),
            reason: tela,
          );
          expect(cheias(t), hasLength(e.nomes.length), reason: tela);
          expect(
            _pintura(t).cor,
            Retorno.de(ex.json)!.estado == EstadoRetorno.resolvido
                ? TatuColors.online
                : TatuColors.action,
            reason: tela,
          );
        }
      }
    });

    testWidgets('"O Tatu decide" destaca "Decisão"', (t) async {
      await _abrir(t, _pagina('35-pagina-tatu-decide'));
      FontWeight? peso(String s) =>
          t.widget<Text>(find.text(s)).style?.fontWeight;
      expect(peso('Decisão'), FontWeight.w600);
      expect(peso('No local'), FontWeight.w400);
      expect(cheias(t), [1, 1, 1, 0.5]);
    });

    test('a caminho: a terceira acompanha a distância', () {
      final r = Retorno.de(exemplos['18-atividade-a-caminho']!.json)!;
      double terceira(double? c) =>
          BarrinhasRetorno.cheia(2, etapasDoRetorno(r, caminho: c).posicao);
      expect(terceira(0), 0);
      // Começou: pelo menos 10%.
      expect(terceira(0.02), 0.1);
      expect(terceira(0.3), closeTo(0.3, 0.001));
      expect(terceira(1), 1);
      expect(terceira(null), 0.5);
    });

    testWidgets('caminho curto (Aviso → Devolvido): 2 barras', (t) async {
      await _abrir(t, _pagina('45-pagina-ela-devolveu'));
      expect(cheias(t), [1, 1]);
    });

    testWidgets('enche uma vez até o novo ponto, em 400 ms', (t) async {
      await _abrir(t, barras(const EtapasRetorno(nomes, 0)));
      expect(cheias(t), [1, 0, 0, 0]);
      expect(t.hasRunningAnimations, isFalse);
      await _abrir(t, barras(const EtapasRetorno(nomes, 1)));
      await t.pump(const Duration(milliseconds: 200));
      expect(cheias(t)[1], inExclusiveRange(0.2, 0.8));
      await t.pump(const Duration(milliseconds: 201));
      expect(cheias(t), [1, 1, 0, 0]);
      await t.pump();
      expect(t.hasRunningAnimations, isFalse);
    });

    testWidgets('com "reduzir movimento", muda direto', (t) async {
      await _abrir(
        t,
        barras(const EtapasRetorno(nomes, 0)),
        semMovimento: true,
      );
      await _abrir(
        t,
        barras(const EtapasRetorno(nomes, 3)),
        semMovimento: true,
      );
      await t.pump();
      expect(cheias(t), [1, 1, 1, 1]);
      expect(t.hasRunningAnimations, isFalse);
    });

    testWidgets('leitor de tela: "Etapa 4 de 4, Decisão"', (t) async {
      final s = t.ensureSemantics();
      await _abrir(t, _pagina('35-pagina-tatu-decide'));
      expect(find.bySemanticsLabel('Etapa 4 de 4, Decisão'), findsOneWidget);
      s.dispose();
    });

    testWidgets('320 de largura e letra 1,3: nada cortado', (t) async {
      for (final tela in exemplos.keys) {
        for (final w in [_card(tela), _pagina(tela)]) {
          await _abrir(t, w, letra: 1.3, tela: const Size(320, 640));
          await t.pump();
          expect(t.takeException(), isNull, reason: tela);
        }
        // Os nomes cabem embaixo da própria barra.
        final e = etapasDoRetorno(Retorno.de(exemplos[tela]!.json)!);
        final barra =
            (t.getSize(find.byType(BarrinhasRetorno)).width -
                6 * (e.nomes.length - 1)) /
            e.nomes.length;
        for (final p in t.renderObjectList<RenderParagraph>(
          find.descendant(
            of: find.byType(BarrinhasRetorno),
            matching: find.byType(RichText),
          ),
        )) {
          expect(
            p.getMaxIntrinsicWidth(double.infinity),
            lessThanOrEqualTo(barra + 0.5),
            reason: tela,
          );
        }
      }
    });

    testWidgets('botão de 46 com toque de 48', (t) async {
      await _abrir(t, _card('22-atividade-ficou-bom', onAcao: (_) {}));
      final b = find.widgetWithText(FilledButton, 'Ficou');
      expect(t.getSize(b).height, 48);
      expect(
        t
            .getSize(find.descendant(of: b, matching: find.byType(Material)))
            .height,
        46,
      );
    });
  });

  group('pop-up de horário (RN-213)', () {
    testWidgets('marcar vários, sem limite, na ordem do calendário', (t) async {
      final s = t.ensureSemantics();
      List<OpcaoHorario>? saiu;
      await _popup(
        t,
        FolhaMarcarHorarios(
          titulo: 'Quando dá para você?',
          detalhe: 'Marque quantos quiser. A Luiza escolhe um.',
          botao: 'Pronto',
          agora: _agora,
          onPronto: (l) => saiu = l,
        ),
      );
      expect(_botao(t, 'Pronto').onPressed, isNull);
      await t.tap(find.bySemanticsLabel('Quinta, tarde'));
      await t.tap(find.bySemanticsLabel('Amanhã, manhã'));
      await t.pump();
      expect(find.bySemanticsLabel('Amanhã, manhã, marcado'), findsOneWidget);
      // Hoje de manhã já passou: não toca.
      expect(find.bySemanticsLabel('Hoje, manhã, não dá'), findsOneWidget);
      await t.tap(find.text('Pronto'));
      expect(saiu, [_o(11, PeriodoDia.manha), _o(12, PeriodoDia.tarde)]);

      await t.tap(find.text('Marcar todos'));
      await t.pump();
      await t.tap(find.text('Pronto'));
      expect(saiu, hasLength(20));
      await t.tap(find.text('Limpar'));
      await t.pump();
      expect(_botao(t, 'Pronto').onPressed, isNull);
      s.dispose();
    });

    testWidgets('escolher um: período, hora e o botão diz a escolha', (
      t,
    ) async {
      final s = t.ensureSemantics();
      DateTime? saiu;
      await _popup(
        t,
        FolhaEscolherHorario(
          titulo: 'Quando você volta?',
          detalhe: 'A Ana pode nestes horários.',
          agora: _agora,
          oferecidos: [_o(11, PeriodoDia.manha), _o(16, PeriodoDia.noite)],
          verbo: 'Volto',
          onEscolher: (d) => saiu = d,
        ),
      );
      expect(_botao(t, 'Escolha um horário').onPressed, isNull);
      expect(find.text('Que horas?'), findsNothing);
      expect(find.text('Pode'), findsNWidgets(2));
      await t.tap(find.bySemanticsLabel('Amanhã, manhã, pode'));
      await t.pump();
      await t.ensureVisible(find.text('9h'));
      await t.tap(find.text('9h'));
      await t.pump();
      expect(_botao(t, 'Volto amanhã, 9h').onPressed, isNotNull);
      // Trocar de período pede a hora de novo. A noite do último dia vale.
      await t.ensureVisible(find.bySemanticsLabel('Segunda, noite, pode'));
      await t.tap(find.bySemanticsLabel('Segunda, noite, pode'));
      await t.pump();
      expect(_botao(t, 'Escolha um horário').onPressed, isNull);
      await t.ensureVisible(find.text('20h'));
      await t.tap(find.text('20h'));
      await t.pump();
      await t.tap(find.text('Volto segunda, 20h'));
      expect(saiu, DateTime(2026, 11, 16, 20));
      s.dispose();
    });

    testWidgets('um período só já vem marcado; o que passou não aparece', (
      t,
    ) async {
      await _popup(
        t,
        FolhaEscolherHorario(
          titulo: 'Qual fica melhor?',
          detalhe: 'A Luiza pode nestes horários.',
          agora: _agora,
          oferecidos: [_o(10, PeriodoDia.manha), _o(10, PeriodoDia.tarde)],
          verbo: 'Fica',
          onEscolher: (_) {},
        ),
      );
      expect(find.text('Que horas?'), findsOneWidget);
      expect(find.text('14h'), findsNothing);
      expect(find.text('15h'), findsOneWidget);
    });

    for (final letra in [1.0, 2.0]) {
      testWidgets('tela pequena, letra $letra: botão sempre à vista', (
        t,
      ) async {
        await _popup(
          t,
          FolhaEscolherHorario(
            titulo: 'Quando você volta?',
            detalhe: 'A Ana pediu para mudar. Ela pode nestes horários.',
            agora: _agora,
            oferecidos: [_o(16, PeriodoDia.tarde)],
            verbo: 'Volto',
            onEscolher: (_) {},
            link: 'Nenhum serve',
            onLink: () {},
          ),
          letra: letra,
        );
        expect(t.takeException(), isNull);
        final r = t.getRect(find.byType(FilledButton));
        expect(r.bottom, lessThanOrEqualTo(640));
        expect(r.top, greaterThan(0));
        await t.ensureVisible(find.text('17h'));
        await t.pumpAndSettle();
        await t.tap(find.text('17h'));
        await t.pump();
        expect(_botao(t, 'Volto segunda, 17h').onPressed, isNotNull);
      });
    }
  });
}
