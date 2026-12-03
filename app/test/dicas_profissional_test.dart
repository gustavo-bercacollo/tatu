import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/dicas.dart';
import 'package:tatu/data/dicas_cliente.dart';
import 'package:tatu/data/dicas_profissional.dart';
import 'package:tatu/features/entrada/dicas/dicas_page.dart';
import 'package:tatu/features/entrada/dicas/ilustracoes.dart';

/// Dicas do profissional (RN-279, RN-280).

Future<void> _abrir(WidgetTester t, Widget tela) async {
  t.view.physicalSize = const Size(393, 852);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: tela));
  await t.pump();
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
    IlustracaoDica.animar = false;
    votosDicas.restaurar();
  });
  tearDown(() => IlustracaoDica.animar = true);

  final artigos = [for (final s in secoesDicasProfissional) ...s.artigos];

  test('RN-280: 4 seções, 10 artigos, texto igual ao do documento', () {
    expect(secoesDicasProfissional, hasLength(4));
    expect(artigos, hasLength(10));
    final doc = File('../docs/dicas-profissional.md').readAsStringSync();
    for (final a in artigos) {
      expect(doc, contains('### ${a.titulo}'));
      expect(doc, contains(a.resumo));
      for (final (i, d) in a.dicas.indexed) {
        expect(doc, contains('${i + 1}. $d'), reason: a.titulo);
      }
      expect([a.titulo, a.resumo, ...a.dicas].join(), isNot(contains('RN-')));
    }
  });

  testWidgets('início → seção → artigo → "Isso ajudou?"', (t) async {
    await _abrir(t, const DicasPage.profissional());
    expect(find.text('Dicas para você'), findsOneWidget);
    expect(find.text('Ser escolhido pelo cliente · 2 dicas'), findsOneWidget);
    await t.tap(find.text('Ganhar mais chamados'));
    await t.pumpAndSettle();
    expect(find.text('1 min de leitura'), findsNWidgets(2));
    await t.tap(find.text('Quem aceita primeiro, leva'));
    await t.pumpAndSettle();
    expect(find.text('Aceitou: 8 s'), findsOneWidget);
    await t.tap(find.text('Sim'));
    await t.pump();
    expect(find.text('Obrigado!'), findsOneWidget);
    expect(votosDicas.contagem('aceita', ajudou: true), 1);
    // Uma resposta por pessoa.
    await t.tap(find.text('Não'));
    await t.pump();
    expect(votosDicas.contagem('aceita', ajudou: false), 0);
  });

  testWidgets('os 10 artigos abrem sem estourar a tela', (t) async {
    for (final s in secoesDicasProfissional) {
      for (final a in s.artigos) {
        await _abrir(t, ArtigoDicaPage(secao: s, artigo: a));
        expect(t.takeException(), isNull, reason: a.titulo);
      }
    }
  });

  testWidgets('as animações rodam em ciclo', (t) async {
    IlustracaoDica.animar = true;
    for (final tipo in IlustracaoDica.animadas) {
      await _abrir(t, Scaffold(body: IlustracaoDica(tipo)));
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 250));
        expect(t.takeException(), isNull, reason: '$tipo');
      }
      await t.pumpWidget(const SizedBox());
    }
  });

  test('RN-281: 10 artigos do cliente, iguais ao documento', () {
    final doc = File('../docs/dicas-cliente.md').readAsStringSync();
    final todos = [for (final s in secoesDicasCliente) ...s.artigos];
    expect(secoesDicasCliente, hasLength(4));
    expect(todos, hasLength(10));
    for (final a in todos) {
      expect(doc, contains('### ${a.titulo}'));
      expect(doc, contains(a.resumo));
      for (final (i, d) in a.dicas.indexed) {
        expect(doc, contains('${i + 1}. $d'), reason: a.titulo);
      }
      expect([a.titulo, a.resumo, ...a.dicas].join(), isNot(contains('RN-')));
    }
  });

  testWidgets('cliente: início e os 10 artigos sem estourar', (t) async {
    await _abrir(t, const DicasPage.cliente());
    expect(
      find.text('Para ser bem atendido e não pagar a mais.'),
      findsOneWidget,
    );
    expect(find.text('Seu dinheiro protegido · 2 dicas'), findsOneWidget);
    for (final s in secoesDicasCliente) {
      for (final a in s.artigos) {
        await _abrir(t, ArtigoDicaPage(secao: s, artigo: a, doCliente: true));
        expect(t.takeException(), isNull, reason: a.titulo);
      }
    }
  });
}
