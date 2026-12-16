import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:tatu/data/verificacao_selfie.dart';

/// #216: a selfie grande do celular passava de 2 MB e o servidor recusava.
void main() {
  test('selfie grande é reduzida para caber no envio', () {
    final grande = img.encodeJpg(img.Image(width: 3000, height: 4000));
    final menor = img.decodeJpg(reduzirSelfie(grande))!;
    expect(menor.height, ladoMaiorSelfie);
    expect(menor.width, 768);
  });
}
