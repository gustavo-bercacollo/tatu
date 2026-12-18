import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tatu/core/localizacao.dart';
import 'package:tatu/data/atendimento_profissional.dart';
import 'package:tatu/data/mapas.dart';
import 'package:tatu/data/navegacao.dart';
import 'package:tatu/data/rota.dart';

/// #262: a rota pelas ruas (RN-37/RN-165).
void main() {
  // Exemplo da documentação do Google.
  const doGoogle = '_p~iF~ps|U_ulLnnqC_mqNvxq`@';
  // L: 1 km para o norte e 1 km para o leste (perto do equador).
  final l = Rota(linha: '???_ibE', metros: 1, segundos: 1);

  /// Codifica (só para montar os casos).
  String codificar(List<Posicao> ps) {
    final b = StringBuffer();
    var a = 0, o = 0;
    void n(int v) {
      var x = v < 0 ? ~(v << 1) : v << 1;
      while (x >= 0x20) {
        b.writeCharCode((0x20 | (x & 0x1f)) + 63);
        x >>= 5;
      }
      b.writeCharCode(x + 63);
    }

    for (final p in ps) {
      final la = (p.lat * 1e5).round(), lo = (p.lng * 1e5).round();
      n(la - a);
      n(lo - o);
      a = la;
      o = lo;
    }
    return b.toString();
  }

  const canto = Posicao(-22.93, -43.70);
  final emL = Rota(
    linha: codificar(const [
      Posicao(-22.94, -43.70),
      canto,
      Posicao(-22.93, -43.69),
    ]),
    metros: 2100,
    segundos: 420,
  );

  test('decodifica a linha do Google', () {
    final ps = Rota(linha: doGoogle, metros: 1, segundos: 1).pontos;
    expect(ps, const [
      Posicao(38.5, -120.2),
      Posicao(40.7, -120.95),
      Posicao(43.252, -126.453),
    ]);
    expect(l.pontos, hasLength(2));
    expect(Rota.decodificar('_p~i'), isEmpty, reason: 'cortada: não quebra');
  });

  test('a linha encurta conforme ele anda', () {
    final inicio = emL.daqui(const Posicao(-22.94, -43.70));
    expect(inicio.metros, 2100);
    expect(inicio.minutos, 7);
    expect(inicio.pontos, hasLength(3));
    final noCanto = emL.daqui(canto);
    expect(noCanto.metros, inInclusiveRange(950, 1100));
    final perto = emL.daqui(const Posicao(-22.93, -43.6901));
    expect(perto.metros, lessThan(30));
    expect(perto.minutos, 1);
    expect(perto.pontos.last, const Posicao(-22.93, -43.69));
  });

  test('erro do GPS não é sair do caminho; outra rua é', () {
    // ~20 m ao lado.
    expect(emL.daqui(const Posicao(-22.935, -43.7002)).fora, isFalse);
    expect(emL.daqui(const Posicao(-22.935, -43.702)).fora, isTrue);
  });

  test('busca uma vez; refaz só fora do caminho, com espera e limite', () {
    final c = CuidaRota();
    var t = DateTime(2026);
    const fora = Posicao(-22.935, -43.71);
    expect(c.precisa(null, canto, t), isTrue);
    expect(c.precisa(null, canto, t), isFalse, reason: 'espera');
    t = t.add(const Duration(minutes: 1));
    expect(c.precisa(emL, canto, t), isFalse);
    expect(c.precisa(emL, fora, t), isFalse, reason: '1 leitura só');
    expect(c.precisa(emL, fora, t), isTrue);
    var buscas = 2;
    for (var i = 0; i < 100; i++) {
      t = t.add(const Duration(minutes: 1));
      if (c.precisa(emL, fora, t)) buscas++;
    }
    expect(buscas, RegrasRota.maximo);
    c
      ..recomecar()
      ..jaTem(RegrasRota.maximo);
    expect(c.precisa(null, canto, t), isFalse);
  });

  test('Google: pede a rota no tipo mais barato', () async {
    late http.Request pedido;
    final m = MapasGoogle(
      chave: 'c',
      noAndroid: false,
      cliente: MockClient((r) async {
        pedido = r;
        return http.Response(
          jsonEncode({
            'routes': [
              {
                'distanceMeters': 772,
                'duration': '165s',
                'polyline': {'encodedPolyline': emL.linha},
              },
            ],
          }),
          200,
        );
      }),
    );
    final r = await m.rota(canto, const Posicao(-22.95, -43.7));
    expect(r!.metros, 772);
    expect(r.segundos, 165);
    expect(r.pontos, hasLength(3));
    expect(jsonDecode(pedido.body)['routingPreference'], 'TRAFFIC_UNAWARE');
    expect(
      pedido.headers['X-Goog-FieldMask'],
      'routes.distanceMeters,routes.duration,routes.polyline.encodedPolyline',
    );
  });

  test('Google recusou ou não achou caminho: segue sem a linha', () async {
    for (final r in [http.Response('{}', 403), http.Response('{}', 200)]) {
      final m = MapasGoogle(chave: 'c', cliente: MockClient((_) async => r));
      expect(await m.rota(canto, canto), isNull);
    }
  });

  test('fora do caminho, a linha some até refazer', () {
    final a = atendimentoProfissional;
    addTearDown(a.restaurar);
    a
      ..noMapa(eu: canto)
      ..comRota(emL);
    expect(a.trecho, isNotNull);
    a.noMapa(eu: const Posicao(-22.935, -43.71));
    expect(a.trecho, isNull);
  });

  test('abrir em outro app vai no ponto certo', () {
    final u = AppNavegacao.waze.link('Rua A, 1', lugar: canto);
    expect(u.queryParameters['ll'], '-22.93,-43.7');
    // #264: direto no app, sem passar pelo navegador.
    expect(u.scheme, 'waze');
    expect(
      AppNavegacao.google
          .link('Rua A, 1', lugar: canto)
          .queryParameters['destination'],
      '-22.93,-43.7',
    );
  });
}
