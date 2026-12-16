import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/guia_selfie.dart';

/// #200: dicas de enquadramento da selfie.
void main() {
  DicaSelfie dica(List<Rect> r, {double? giro}) =>
      dicaDoEnquadramento(rostos: r, largura: 480, altura: 640, giro: giro);
  Rect rosto(double cx, double cy, double larg) =>
      Rect.fromCenter(center: Offset(cx, cy), width: larg, height: larg * 1.2);

  test('sem rosto e mais de um rosto', () {
    expect(dica([]), DicaSelfie.semRosto);
    expect(
      dica([rosto(200, 320, 200), rosto(300, 320, 200)]),
      DicaSelfie.variosRostos,
    );
  });

  test('perto, longe e centralizar', () {
    expect(dica([rosto(240, 320, 100)]), DicaSelfie.maisPerto);
    expect(dica([rosto(240, 320, 400)]), DicaSelfie.maisLonge);
    expect(dica([rosto(120, 320, 250)]), DicaSelfie.centralize);
  });

  test('olhar de frente e tudo certo', () {
    expect(dica([rosto(240, 320, 250)], giro: 30), DicaSelfie.olheDeFrente);
    expect(dica([rosto(240, 320, 250)], giro: 5), DicaSelfie.ok);
  });
}
