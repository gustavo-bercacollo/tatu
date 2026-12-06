import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/avisos_chegada.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/regiao.dart';
import 'package:tatu/features/cliente/home_page.dart';
import 'package:tatu/shared/widgets/perto_de_voce.dart';

/// RN-313 a RN-315: Home e profissão sem profissionais ativos, e
/// "Avisar quando chegar". Mais o card do profissional (nota e km).

Future<void> _abrir(WidgetTester t, Widget tela) async {
  t.view.physicalSize = const Size(430, 932);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: tela));
  await t.pump();
}

Future<void> _escrever(WidgetTester t, String texto) async {
  await t.enterText(find.byType(TextField).first, texto);
  await t.pump(const Duration(milliseconds: 600));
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
    pedidos
      ..restaurar()
      ..cancelarAndamento();
    conta.restaurar();
    conta.semConta();
    regiao.restaurar();
    avisosChegada.restaurar();
  });

  tearDown(() {
    conta.restaurar();
    regiao.restaurar();
    avisosChegada.restaurar();
  });

  testWidgets('RN-313 (1): ninguém ativo, mas a região tem profissionais', (
    t,
  ) async {
    regiao
      ..ativosForcados = 0
      ..atendemForcados = 42;
    await _abrir(t, const HomeClientePage());
    expect(find.text('Ninguém ativo neste momento'), findsOneWidget);
    expect(find.text('42 profissionais atendem sua região.'), findsOneWidget);
    expect(find.textContaining('Peça mesmo assim'), findsOneWidget);
    expect(find.textContaining('0 profissionais'), findsNothing);
  });

  testWidgets('RN-313 (2) e RN-315: região sem cobertura', (t) async {
    regiao
      ..ativosForcados = 0
      ..atendemForcados = 0;
    await _abrir(t, const HomeClientePage());
    expect(find.text('O Tatu ainda não chegou aqui'), findsOneWidget);
    expect(
      find.text('Serviços à distância funcionam em qualquer cidade.'),
      findsOneWidget,
    );
    expect(find.textContaining('0 profissionais'), findsNothing);
    await t.tap(find.text('Avisar quando chegar'));
    await t.pump();
    expect(avisosChegada.avisos, hasLength(1));
    expect(avisosChegada.avisos.single.profissao, isNull);
    expect(find.text('Vamos te avisar'), findsOneWidget);
  });

  testWidgets('RN-314 (1): profissão sem ativos, "Chamar" continua', (t) async {
    regiao
      ..ativosForcados = 0
      ..atendemForcados = 12;
    await _abrir(t, const HomeClientePage());
    await _escrever(t, 'a torneira da cozinha não para de pingar');
    expect(find.text('Nenhum encanador ativo agora'), findsOneWidget);
    expect(find.text('12 encanadores atendem sua região.'), findsOneWidget);
    expect(find.text('+9'), findsOneWidget); // 3 iniciais e +9
    expect(
      find.text('Peça mesmo assim: avisamos quem ficar online.'),
      findsOneWidget,
    );
    expect(find.text('Chamar encanador'), findsOneWidget);
    expect(find.text('Chamar mesmo assim'), findsNothing);
  });

  testWidgets('RN-314 (2) e RN-315: profissão sem cobertura', (t) async {
    regiao
      ..ativosForcados = 0
      ..atendemForcados = 0;
    await _abrir(t, const HomeClientePage());
    await _escrever(t, 'a torneira da cozinha não para de pingar');
    expect(find.text('Ainda sem encanador na sua região'), findsOneWidget);
    expect(find.text('Chamar encanador'), findsNothing);
    await t.tap(find.text('Avisar quando chegar'));
    await t.pump();
    expect(
      avisosChegada.pediu(regiao: regiaoDoAviso(), profissao: 'Encanador'),
      isTrue,
    );
    expect(find.text('Vamos te avisar'), findsWidgets);
    await t.pump(const Duration(seconds: 4)); // o aviso do topo some
  });

  // RN-273 (v70): "★ nota · X km" numa linha só (a nota nunca fica por
  // cima da distância).
  testWidgets('cards de quem atende: nota e km numa linha só', (t) async {
    await _abrir(t, const Scaffold(body: QuemAtende(servico: 'Encanador')));
    expect(find.text('4,9 · 1,2 km'), findsOneWidget);
    final nome = t.getRect(find.text('Luiza'));
    final linha = t.getRect(find.text('4,9 · 1,2 km'));
    expect(linha.top, greaterThanOrEqualTo(nome.bottom));
  });
}
