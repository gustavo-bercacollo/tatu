import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tatu/data/mapas.dart';

/// Issue #158: no app do Android o mapa do pino é de verdade quando há a
/// chave do Android; sem ela, segue o desenho e a chave do site.
void main() {
  test('Android com a chave do app: mapa de verdade', () async {
    final g = MapasGoogle(
      chave: 'site',
      chaveAndroid: 'android',
      noAndroid: true,
    );
    expect(g.mapaDeVerdade, isTrue);
    expect(await g.prepararMapa(), isTrue);
  });

  test('Android sem a chave do app: continua o desenho', () async {
    final g = MapasGoogle(chave: 'site', chaveAndroid: '', noAndroid: true);
    expect(g.mapaDeVerdade, isFalse);
    expect(await g.prepararMapa(), isFalse);
  });

  test('fora do Android a chave do app não liga o mapa', () {
    final g = MapasGoogle(
      chave: 'site',
      chaveAndroid: 'android',
      noAndroid: false,
    );
    expect(g.mapaDeVerdade, isFalse);
  });

  test(
    'busca no Android usa a chave do app e o pacote e a assinatura',
    () async {
      late http.Request pedido;
      final g = MapasGoogle(
        chave: 'site',
        chaveAndroid: 'android',
        sha1Android: 'AABB',
        noAndroid: true,
        cliente: MockClient((r) async {
          pedido = r;
          return http.Response(jsonEncode({'suggestions': []}), 200);
        }),
      );
      await g.buscar('Rua Augusta');
      expect(pedido.headers['X-Goog-Api-Key'], 'android');
      expect(pedido.headers['X-Android-Package'], 'com.tatu.tatu');
      expect(pedido.headers['X-Android-Cert'], 'AABB');
    },
  );

  test('sem chave do app, a busca segue com a chave do site', () async {
    late http.Request pedido;
    final g = MapasGoogle(
      chave: 'site',
      chaveAndroid: '',
      noAndroid: true,
      cliente: MockClient((r) async {
        pedido = r;
        return http.Response(jsonEncode({'suggestions': []}), 200);
      }),
    );
    await g.buscar('Rua Augusta');
    expect(pedido.headers['X-Goog-Api-Key'], 'site');
    expect(pedido.headers.containsKey('X-Android-Package'), isFalse);
  });
}
