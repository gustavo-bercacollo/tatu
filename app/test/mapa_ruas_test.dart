import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/localizacao.dart';
import 'package:tatu/shared/widgets/mapa_ruas.dart';

void main() {
  const casa = Posicao(-22.9500, -43.7000);
  const tela = Size(393, 500);
  const margens = EdgeInsets.fromLTRB(60, 130, 60, 50);

  test('o estilo do mapa é um JSON válido', () {
    expect(jsonDecode(estiloMapaTatu), isA<List>());
  });

  test('ida e volta entre o ponto e o mapa', () {
    final p = ContaMapa.doMundo(ContaMapa.mundo(casa));
    expect(p.lat, closeTo(casa.lat, 1e-9));
    expect(p.lng, closeTo(casa.lng, 1e-9));
  });

  test('os dois cabem na tela, perto, longe ou no mesmo lugar', () {
    for (final p in const [
      Posicao(-22.9300, -43.7600),
      Posicao(-22.9510, -43.7005),
      Posicao(-22.6000, -43.7000),
      casa,
    ]) {
      final (c, z) = ContaMapa.enquadrar([casa, p], tela, margens);
      for (final q in [casa, p]) {
        final o = ContaMapa.naTela(q, c, z, tela);
        expect(o.dx, inInclusiveRange(59.9, 333.1));
        expect(o.dy, inInclusiveRange(129.9, 450.1));
      }
    }
  });

  test('ao norte fica em cima e a leste, à direita', () {
    final o = ContaMapa.naTela(const Posicao(-22.94, -43.69), casa, 14, tela);
    expect(o.dx, greaterThan(tela.width / 2));
    expect(o.dy, lessThan(tela.height / 2));
  });
}
