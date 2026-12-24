import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/regiao.dart';
import 'package:tatu/data/sugestao_servico.dart';
import 'package:tatu/features/cliente/home_page.dart';
import 'package:tatu/shared/widgets/chips_duas_linhas.dart';
import 'package:tatu/shared/widgets/tatu_chip.dart';

/// RN-318: chips de serviço da Home sempre em 2 linhas, "Outros" no fim
/// da 2ª, sem diminuir a fonte, sem "…" e sem 3ª linha.

/// Larguras de mentira: 10 px por letra.
double _medir(String n) => n.length * 10.0;

Future<void> _abrir(WidgetTester t, double largura, {bool distancia = false}) {
  t.view.physicalSize = Size(largura, 900);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  return t.pumpWidget(
    MaterialApp(
      theme: tatuTheme(),
      home: HomeClientePage(distancia: distancia),
    ),
  );
}

/// Rótulos dos chips por linha (linhas = posição vertical dos chips).
List<List<String>> _linhas(WidgetTester t) {
  final porY = <double, List<(double, String)>>{};
  for (final e in find.byType(TatuChip).evaluate()) {
    final chip = e.widget as TatuChip;
    final r = t.getRect(find.byWidget(chip));
    (porY[r.top] ??= []).add((r.left, chip.label));
  }
  final ys = porY.keys.toList()..sort();
  return [
    for (final y in ys)
      [for (final (_, l) in porY[y]!..sort((a, b) => a.$1.compareTo(b.$1))) l],
  ];
}

void _semCortes(WidgetTester t) {
  for (final e
      in find
          .descendant(of: find.byType(TatuChip), matching: find.byType(Text))
          .evaluate()) {
    final p = e.renderObject! as RenderParagraph;
    expect(p.didExceedMaxLines, isFalse, reason: (e.widget as Text).data);
    expect(p.text.style?.fontSize, 15);
  }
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
    regiao.restaurar();
  });

  group('distribuirChips', () {
    test('pula o que não cabe e entra o próximo, menor', () {
      // Linha de 200: "Aaaaaaaaaa" (100) + 12 + "Bbbbbbbbbbbb" (120) não
      // cabe; "Cc" (20) cabe.
      final (l1, l2) = distribuirChips(
        prioridade: ['Aaaaaaaaaa', 'Bbbbbbbbbbbb', 'Cc', 'Dddd'],
        largura: 200,
        medir: _medir,
        larguraOutros: 60,
      );
      expect(l1, ['Aaaaaaaaaa', 'Cc', 'Dddd']);
      // 2ª linha: 120 + 12 + 60 (Outros) = 192 <= 200.
      expect(l2, ['Bbbbbbbbbbbb']);
    });

    test('reserva o espaço do "Outros" na 2ª linha', () {
      final (l1, l2) = distribuirChips(
        prioridade: ['Aaaaaaaaaaaaaaaaaaa', 'Bbbbbbbbbbbbbb', 'Cccc'],
        largura: 200,
        medir: _medir,
        larguraOutros: 60,
      );
      expect(l1, ['Aaaaaaaaaaaaaaaaaaa']);
      // "Bbb…" (140) + 12 + 60 = 212 > 200: fica de fora.
      expect(l2, ['Cccc']);
    });

    test('escolhido entra no lugar da última da 2ª linha', () {
      final (l1, l2) = distribuirChips(
        prioridade: ['Aaaaa', 'Bbbbb', 'Ccccc', 'Ddddd', 'Eeeee', 'Fffff'],
        largura: 175,
        medir: _medir,
        larguraOutros: 50,
        escolhido: 'Xxxxx',
      );
      expect(l1, ['Aaaaa', 'Bbbbb', 'Ccccc']);
      // Sem escolhido seria [Ddddd, Eeeee]; o Xxxxx fica no lugar da Eeeee.
      expect(l2, ['Ddddd', 'Xxxxx']);
    });

    test('escolhido que já aparece não muda nada', () {
      final (_, l2) = distribuirChips(
        prioridade: ['Aaaaa', 'Bbbbb', 'Ccccc', 'Ddddd', 'Eeeee'],
        largura: 175,
        medir: _medir,
        larguraOutros: 50,
        escolhido: 'Ddddd',
      );
      expect(l2, ['Ddddd', 'Eeeee']);
    });
  });

  for (final (nome, largura) in [
    ('iPhone SE (320)', 320.0),
    ('iPhone 16 (393)', 393.0),
    ('iPhone 16 Pro Max (440)', 440.0),
  ]) {
    for (final distancia in [false, true]) {
      testWidgets('$nome · ${distancia ? 'À distância' : 'No local'}', (
        t,
      ) async {
        await _abrir(t, largura, distancia: distancia);
        final linhas = _linhas(t);
        expect(linhas, hasLength(2));
        expect(linhas.last.last, 'Outros');
        // Na ordem de prioridade (só quem coube).
        final lista = [
          for (final s in distancia ? servicosDistanciaHome : servicosHome)
            nomeNaHome(s),
        ];
        final vistas = [...linhas.first, ...linhas.last]..remove('Outros');
        expect(vistas, isNotEmpty);
        for (final v in vistas) {
          expect(lista, contains(v));
        }
        _semCortes(t);
        expect(t.takeException(), isNull);
      });
    }
  }

  testWidgets('À distância, tela grande: a ordem da RN-318', (t) async {
    await _abrir(t, 440, distancia: true);
    final vistas = [..._linhas(t).expand((l) => l)]..remove('Outros');
    final ordem = [
      for (final s in servicosDistanciaHome)
        if (vistas.contains(nomeNaHome(s))) nomeNaHome(s),
    ];
    expect(ordem.first, 'Designer');
    expect(vistas.toSet(), ordem.toSet());
  });

  testWidgets('escolhido em "Outros" fica antes do "Outros"', (t) async {
    await _abrir(t, 393);
    await t.tap(find.text('Outros'));
    await t.pumpAndSettle();
    await t.tap(find.text('Marceneiro').last);
    await t.pumpAndSettle();
    final linhas = _linhas(t);
    expect(linhas, hasLength(2));
    expect(linhas.last.last, 'Outros');
    expect(linhas.last[linhas.last.length - 2], 'Marceneiro');
    _semCortes(t);
  });
}
