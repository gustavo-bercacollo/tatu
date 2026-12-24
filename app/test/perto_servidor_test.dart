import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tatu/core/localizacao.dart';
import 'package:tatu/data/enderecos.dart';
import 'package:tatu/data/exemplos.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/mapas.dart';
import 'package:tatu/data/a_distancia.dart';
import 'package:tatu/data/regiao.dart';
import 'package:tatu/shared/widgets/esqueleto.dart';
import 'package:tatu/shared/widgets/perto_de_voce.dart';

/// Fase 3: quem está perto vem do servidor (RN-272, RN-313, RN-314) e o
/// endereço vem do Google Maps.
class _LoginPerto implements Login {
  Map<String, Object?>? perto;
  Map<String, Object?>? pedido;
  bool semInternet = false;

  @override
  bool get ativo => true;

  @override
  Future<Object?> chamarPublica(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async {
    pedido = dados;
    if (semInternet) throw const ErroSemConexao();
    return perto;
  }

  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async => null;

  @override
  Future<void> confirmar(String destino, String codigo) async {}

  @override
  Future<void> enviarCodigo(String destino) async {}

  @override
  Future<PessoaServidor?> minhaPessoa() async => null;

  @override
  Future<bool> retomar() async => false;

  @override
  Future<void> sair() async {}
}

void main() {
  late Login original;
  late ServicoMapas mapasAntes;

  setUp(() {
    original = login;
    mapasAntes = mapas;
    Exemplos.ligados = false;
    regiao.restaurar();
  });

  tearDown(() {
    login = original;
    mapas = mapasAntes;
    Exemplos.ligados = true;
    regiao.restaurar();
    enderecos.restaurar();
    pegarPosicao = () async => null;
  });

  // Issue #119, RN-355 (2).
  testWidgets('sem internet: esqueleto, nunca "não chegou aqui"', (t) async {
    final falso = _LoginPerto()
      ..semInternet = true
      ..perto = {'total_ativos': 0, 'total_atendem': 0, 'profissoes': {}};
    login = falso;
    ADistanciaRepo.doServidor = true;
    addTearDown(() {
      ADistanciaRepo.doServidor = false;
      aDistancia.restaurar();
    });
    aDistancia.restaurar();
    await t.runAsync(() => regiao.carregar(-23.55, -46.63));
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                CartaoAgoraPerto(),
                QuemAtende(servico: 'Encanador'),
                CartaoOnlineDistancia(),
                QuemAtende(servico: 'Designer gráfico', distancia: true),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pump();
    expect(regiao.esperando, isTrue);
    expect(find.byType(BlocoEsqueleto), findsNWidgets(4));
    expect(find.text('O Tatu ainda não chegou aqui'), findsNothing);
    // A internet voltou e o servidor disse que não há ninguém: aí sim.
    falso.semInternet = false;
    await t.runAsync(() => regiao.carregar(-23.55, -46.63));
    await t.pump();
    expect(regiao.esperando, isFalse);
    expect(find.text('O Tatu ainda não chegou aqui'), findsOneWidget);
  });

  test('contagem do servidor e iniciais de alguns ativos (RN-272)', () async {
    final falso = _LoginPerto()
      ..perto = {
        'total_ativos': 3,
        'total_atendem': 5,
        'fotos': [
          {'nome': 'Marcos', 'iniciais': 'MS'},
          {'nome': 'Ana', 'iniciais': 'AL'},
        ],
        'profissoes': {
          'Encanador': {
            'ativos': 2,
            'atendem': 3,
            'distancia': 0,
            'minutos': 9,
          },
          'Eletricista': {
            'ativos': 1,
            'atendem': 2,
            'distancia': 1,
            'minutos': 14,
          },
          'Pintor': {
            'ativos': 0,
            'atendem': 1,
            'distancia': 0,
            'minutos': null,
          },
        },
      };
    login = falso;
    await regiao.carregar(-23.55, -46.63);
    expect(falso.pedido, {'p_lat': -23.55, 'p_lng': -46.63});
    expect(regiao.totalAtivos, 3);
    expect(regiao.atendemRegiao, 5);
    expect(regiao.ativos('Encanador'), 2);
    expect(regiao.atendem('Pintor'), 1);
    expect(regiao.ativos('Pintor'), 0);
    expect(regiao.ativosDistancia('Eletricista'), 1);
    expect(regiao.minutosDe('Encanador'), 9);
    expect(regiao.minutosAgora, 9);
    expect(regiao.resumo, [('Encanador', 2), ('Eletricista', 1)]);
    expect(regiao.outrasProfissoes, 0);
    expect(regiao.fotos, [('Marcos', 'MS', null), ('Ana', 'AL', null)]);
    expect(regiao.quemAtende('Encanador'), isEmpty);
    expect(regiao.perto('Encanador'), isEmpty);

    regiao.semPosicao();
    expect(regiao.totalAtivos, 0);
  });

  test('localização atual: GPS e o endereço pelo mapa', () async {
    pegarPosicao = () async => const Posicao(-23.55, -46.63);
    mapas = _MapasFixo();
    expect(await enderecos.usarLocalizacao(), isTrue);
    expect(enderecos.atual?.rua, 'Rua Augusta, 500');
    expect(enderecos.atual?.lat, -23.55);
  });

  test('localização negada não escolhe endereço', () async {
    pegarPosicao = () async => null;
    enderecos.limpar();
    expect(await enderecos.usarLocalizacao(), isFalse);
    expect(enderecos.atual, isNull);
  });

  group('Google Maps', () {
    test('sem chave, a busca não acha nada', () async {
      final g = MapasGoogle(
        chave: '',
        cliente: MockClient((_) async => http.Response('{}', 500)),
      );
      expect(await g.buscar('Rua Augusta'), isEmpty);
    });

    test('busca e detalhe com a posição', () async {
      final g = MapasGoogle(
        chave: 'teste',
        cliente: MockClient((r) async {
          if (r.url.path.endsWith('places:autocomplete')) {
            expect(r.headers['X-Goog-Api-Key'], 'teste');
            return http.Response(
              jsonEncode({
                'suggestions': [
                  {
                    'placePrediction': {
                      'placeId': 'abc',
                      'structuredFormat': {
                        'mainText': {'text': 'Rua Augusta, 500'},
                        'secondaryText': {
                          'text': 'Consolação, São Paulo - SP, Brasil',
                        },
                      },
                    },
                  },
                ],
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'location': {'latitude': -23.55, 'longitude': -46.65},
              'addressComponents': [
                {
                  'longText': 'Rua Augusta',
                  'types': ['route'],
                },
                {
                  'longText': '500',
                  'types': ['street_number'],
                },
                {
                  'longText': 'Consolação',
                  'types': ['sublocality_level_1'],
                },
                {
                  'longText': 'São Paulo',
                  'types': ['administrative_area_level_2'],
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      final r = await g.buscar('Rua Augusta 500');
      expect(r.single.rua, 'Rua Augusta, 500');
      expect(r.single.bairro, 'Consolação');
      expect(r.single.cidade, 'São Paulo');
      final d = await g.detalhar(r.single);
      expect(d?.lat, -23.55);
      expect(d?.lng, -46.65);
      expect(d?.rua, 'Rua Augusta, 500');
    });
  });
}

class _MapasFixo extends ServicoMapas {
  @override
  Future<List<ResultadoEndereco>> buscar(String texto) async => const [];

  @override
  Future<ResultadoEndereco?> detalhar(ResultadoEndereco r) async => r;

  @override
  Future<ResultadoEndereco?> enderecoDe(double lat, double lng) async =>
      ResultadoEndereco(
        'Rua Augusta, 500',
        'Consolação',
        'São Paulo',
        lat: lat,
        lng: lng,
      );
}
