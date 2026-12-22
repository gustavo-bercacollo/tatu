import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_medidas.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/ditado.dart';
import 'package:tatu/data/guardado/cofre.dart';
import 'package:tatu/data/guardado/guardados.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/features/cliente/home_page.dart';
import 'package:tatu/features/cliente/oi_na_caixa.dart';
import 'package:tatu/shared/widgets/borda_animada.dart';
import 'package:tatu/shared/widgets/perto_de_voce.dart';
import 'package:tatu/shared/widgets/tatu_chip.dart';

/// RN-370: o oi e a pergunta dentro da caixa da Home (#306).
const _pergunta = 'O que está acontecendo?';

Future<void> _abrir(
  WidgetTester t, {
  Size tela = const Size(393, 852),
  double letra = 1,
  bool reduzir = false,
  bool distancia = false,
}) async {
  t.view.physicalSize = tela;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: tatuTheme(),
      builder: (context, w) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(letra),
          disableAnimations: reduzir,
        ),
        child: w!,
      ),
      home: HomeClientePage(distancia: distancia),
    ),
  );
}

final _oi = find.text('Oi, Ana');

/// Fica só a pergunta do campo, visível.
void _soPergunta(WidgetTester t) {
  expect(find.byType(OiNaCaixa), findsNothing);
  expect(find.text(_pergunta), findsOneWidget);
  expect(t.widget<Text>(find.text(_pergunta)).style!.color!.a, 1);
}

void main() {
  setUpAll(() async {
    final f = FontLoader('Inter');
    for (final p in ['400', '500', '600', '700']) {
      f.addFont(rootBundle.load('assets/fonts/Inter-$p.ttf'));
    }
    await f.load();
  });
  setUp(() {
    OiNaCaixa.animar = true;
    OiNaCaixa.jaMostrou = false;
    conta.restaurar();
    pedidos
      ..restaurar()
      ..cancelarAndamento();
  });
  tearDown(() {
    OiNaCaixa.animar = false;
    guardados.definirRascunho('pedido', '');
    conta.restaurar();
    pedidos.restaurar();
  });

  testWidgets('1. ao abrir: o oi e, depois de 1,5 s, a pergunta', (t) async {
    await _abrir(t);
    await t.pump(const Duration(milliseconds: 1400));
    expect(_oi, findsOneWidget);
    final opaco = find.ancestor(of: _oi, matching: find.byType(Opacity)).first;
    expect(t.widget<Opacity>(opaco).opacity, 1);
    await t.pump(const Duration(milliseconds: 700));
    await t.pump();
    _soPergunta(t);
  });

  testWidgets('2. voltar para a Home: só a pergunta', (t) async {
    await _abrir(t);
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpWidget(const SizedBox());
    await _abrir(t);
    await t.pump();
    _soPergunta(t);
  });

  testWidgets('2b. outra tela por cima durante o oi: volta na pergunta', (
    t,
  ) async {
    await _abrir(t);
    await t.pump(const Duration(milliseconds: 400));
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await t.pumpAndSettle();
    nav.pop();
    await t.pumpAndSettle();
    _soPergunta(t);
  });

  testWidgets('3. tocar na caixa encerra o oi e dá para escrever', (t) async {
    await _abrir(t);
    await t.pump(const Duration(milliseconds: 300));
    await t.tapAt(t.getCenter(_oi));
    await t.pump();
    _soPergunta(t);
    t.testTextInput.enterText('a pia vazou');
    await t.pump();
    expect(find.text('a pia vazou'), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('4. ditar, anexar ou escolher serviço encerra o oi', (t) async {
    final antes = ditado;
    addTearDown(() => ditado = antes);
    ditado = const DitadoIndisponivel();
    for (final alvo in [
      find.bySemanticsLabel('Ditar'),
      find.bySemanticsLabel('Anexar'),
      find.widgetWithText(TatuChip, 'Encanador'),
      find.widgetWithText(TatuChip, 'Outros'),
    ]) {
      OiNaCaixa.jaMostrou = false;
      await t.pumpWidget(const SizedBox());
      await _abrir(t);
      await t.pump(const Duration(milliseconds: 300));
      expect(_oi, findsOneWidget);
      await t.tap(alvo);
      await t.pump();
      expect(_oi, findsNothing, reason: '$alvo');
      await t.pump(const Duration(seconds: 5));
    }
  });

  testWidgets('5. sem conta: só a pergunta e os convites', (t) async {
    conta.logada = false;
    await _abrir(t);
    await t.pump();
    _soPergunta(t);
    expect(find.text('Entrar'), findsOneWidget);
    expect(find.text('Quer trabalhar no Tatu?'), findsOneWidget);
  });

  testWidgets('nome que chega atrasado não traz o oi', (t) async {
    conta.nome = '';
    await _abrir(t);
    await t.pump();
    _soPergunta(t);
    conta.entrouPeloServidor(const PessoaServidor(id: 'eu', nome: 'Ana Prado'));
    await t.pump(const Duration(milliseconds: 300));
    _soPergunta(t);
  });

  testWidgets('6. com rascunho: o texto volta, sem oi', (t) async {
    await t.runAsync(
      () => guardados.abrir(
        Cofre(armazem: ArmazemMemoria(), chave: GuardaChaveMemoria()),
      ),
    );
    addTearDown(guardados.desligar);
    guardados.definirRascunho('pedido', 'Torneira pingando');
    await _abrir(t);
    await t.pump();
    expect(find.text('Torneira pingando'), findsOneWidget);
    expect(find.byType(OiNaCaixa), findsNothing);
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('7. com faixa no topo ou conta pausada: sem oi', (t) async {
    pedidos.restaurar();
    await _abrir(t);
    await t.pump();
    expect(find.text('Luiza chega em 12 min'), findsOneWidget);
    _soPergunta(t);

    await t.pumpWidget(const SizedBox());
    pedidos.cancelarAndamento();
    OiNaCaixa.jaMostrou = false;
    conta.pausarPorAusenciasParaDemo();
    await _abrir(t);
    await t.pump();
    _soPergunta(t);
  });

  testWidgets('7b. a faixa chega durante o oi: o oi sai', (t) async {
    await _abrir(t);
    await t.pump(const Duration(milliseconds: 300));
    expect(_oi, findsOneWidget);
    pedidos.restaurar();
    pedidos.saiu();
    await t.pump();
    _soPergunta(t);
  });

  testWidgets('8. "Reduzir movimento": sem oi', (t) async {
    await _abrir(t, reduzir: true);
    await t.pump();
    _soPergunta(t);
  });

  testWidgets('9. o leitor de tela lê a pergunta, também durante o oi', (
    t,
  ) async {
    final s = t.ensureSemantics();
    await _abrir(t);
    await t.pump(const Duration(milliseconds: 500));
    expect(find.bySemanticsLabel(_pergunta), findsOneWidget);
    expect(find.bySemanticsLabel('Oi, Ana'), findsNothing);
    s.dispose();
    await t.pump(const Duration(seconds: 2));
  });

  for (final (tela, letra) in [
    (const Size(360, 640), 1.0),
    (const Size(360, 640), 1.3),
    (const Size(393, 852), 1.3),
  ]) {
    testWidgets('10. ${tela.width}×${tela.height}, letra $letra: nada corta', (
      t,
    ) async {
      await _abrir(t, tela: tela, letra: letra);
      await t.pump(const Duration(milliseconds: 1000));
      expect(t.takeException(), isNull);
      await t.pump(const Duration(milliseconds: 1200));
      await t.pump();
      final p = t.getRect(find.text(_pergunta));
      final foto = t.getRect(find.bySemanticsLabel('Tirar foto'));
      expect(p.bottom, lessThanOrEqualTo(foto.top));
      for (final c in t.widgetList<TatuChip>(find.byType(TatuChip))) {
        final r = t.getRect(find.widgetWithText(TatuChip, c.label));
        expect(r.right, lessThanOrEqualTo(tela.width - TatuMedidas.margem));
      }
      expect(find.widgetWithText(TatuChip, 'Outros'), findsOneWidget);
      expect(find.text('Escolha um serviço').hitTestable(), findsOneWidget);
    });
  }

  double topo(WidgetTester t, Finder f) => t.getRect(f).top;

  testWidgets('11. no local e à distância: os mesmos espaços', (t) async {
    final caixas = <Rect>[];
    for (final distancia in [false, true]) {
      await t.pumpWidget(const SizedBox());
      await _abrir(t, distancia: distancia);
      await t.pump(const Duration(seconds: 3));
      final caixa = t.getRect(find.byType(BordaAnimada));
      caixas.add(caixa);
      expect(caixa.height, TatuMedidas.homeAlturaCaixa);
      expect(topo(t, find.text('No local')) - caixa.bottom, greaterThan(32));
      final chips = [
        for (final e in find.byType(TatuChip).evaluate())
          t.getRect(find.byWidget(e.widget)),
      ];
      final linhas = {for (final c in chips) c.top}.toList()..sort();
      expect(linhas, hasLength(2));
      expect(linhas[1] - linhas[0] - chips.first.height, 12);
      final card = find.byType(
        distancia ? CartaoOnlineDistancia : CartaoAgoraPerto,
      );
      expect(topo(t, card) - linhas[1] - chips.first.height, 32);
    }
    expect(caixas.first, caixas.last);
  });

  testWidgets('tela baixa e sem conta: respiro de 24', (t) async {
    double vao() {
      final chips = [
        for (final e in find.byType(TatuChip).evaluate())
          t.getRect(find.byWidget(e.widget)).bottom,
      ]..sort();
      return topo(t, find.byType(CartaoAgoraPerto)) - chips.last;
    }

    await _abrir(t, tela: const Size(393, 699));
    await t.pump(const Duration(seconds: 3));
    expect(vao(), 24);
    conta.logada = false;
    await t.pumpWidget(const SizedBox());
    await _abrir(t);
    await t.pump();
    expect(vao(), 24);
  });
}
