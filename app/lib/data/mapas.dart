import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'conexao.dart';
import 'enderecos.dart';
import 'mapas_js.dart' if (dart.library.js_interop) 'mapas_js_web.dart';
import '../core/localizacao.dart' show Posicao;
import 'rota.dart';

/// Issue #168: a busca não chegou a acontecer (sem internet ou o serviço
/// de mapas fora do ar). Diferente de não achar nada.
class ErroMapas implements Exception {
  const ErroMapas();
}

/// Fase 3: busca de endereço e endereço de uma posição, numa camada
/// separada (trocar de serviço não mexe nas telas). Decidido com o
/// Gustavo em 05/12/2026: Google Maps.
abstract class ServicoMapas {
  /// Endereços parecidos com o texto digitado (rua e número). Vazio = não
  /// achou; não deu para buscar = [ErroMapas].
  Future<List<ResultadoEndereco>> buscar(String texto);

  /// O lugar escolhido com a posição (nulo se não deu).
  Future<ResultadoEndereco?> detalhar(ResultadoEndereco r);

  /// O endereço de uma posição (ex.: a localização atual ou o pino).
  /// A rua pode vir sem número (ver [temNumero]).
  Future<ResultadoEndereco?> enderecoDe(double lat, double lng);

  /// Issue #98: há mapa de verdade para arrastar o pino? Sem ele, o
  /// "Confirme o endereço" mostra o mapa ilustrado.
  bool get mapaDeVerdade => false;

  /// #262: o caminho de carro entre dois pontos (nulo = não deu).
  Future<Rota?> rota(Posicao de, Posicao ate) async => null;

  /// Prepara o mapa de verdade (no navegador, carrega o Maps JavaScript).
  Future<bool> prepararMapa() async => false;
}

/// "Rua Bruno Lobo, 29" tem número; "Rua Bruno Lobo" não.
bool temNumero(String rua) => RegExp(r',\s*\d').hasMatch(rua);

/// Centro de São Paulo: onde o pino começa sem nenhuma pista.
const posicaoPadrao = (lat: -23.5505, lng: -46.6333);

/// Testes e capturas: a lista fixa de antes, sem posição.
class MapasExemplo extends ServicoMapas {
  static const _base = [
    ResultadoEndereco('Rua Bruno Lobo, 29', 'Centro', 'São Paulo'),
    ResultadoEndereco('Rua Bruno Lobo, 120', 'Centro', 'São Paulo'),
    ResultadoEndereco('Rua Bruno Lobo, 300', 'Vila Nova', 'São Paulo'),
    ResultadoEndereco('Rua das Flores, 120', 'Jardim Primavera', 'São Paulo'),
    ResultadoEndereco('Rua das Flores, 45', 'Centro', 'São Paulo'),
    ResultadoEndereco('Av. Paulista, 1000', 'Bela Vista', 'São Paulo'),
    ResultadoEndereco('Av. Paulista, 1500', 'Bela Vista', 'São Paulo'),
  ];

  static String _sem(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[áàâã]'), 'a')
      .replaceAll(RegExp('[éê]'), 'e')
      .replaceAll('í', 'i')
      .replaceAll(RegExp('[óôõ]'), 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ç', 'c');

  @override
  Future<List<ResultadoEndereco>> buscar(String texto) async {
    final q = _sem(texto.trim());
    if (q.length < 3) return const [];
    return _base.where((r) => _sem(r.rua).contains(q)).take(3).toList();
  }

  @override
  Future<ResultadoEndereco?> detalhar(ResultadoEndereco r) async => r;

  @override
  Future<ResultadoEndereco?> enderecoDe(double lat, double lng) async => null;
}

/// Google Maps: Places API (New) para buscar e Geocoding para a
/// localização atual. A chave vem do build
/// (`--dart-define=GOOGLE_MAPS_KEY=...`), presa ao site do app no Google
/// Cloud; sem chave, a busca não acha nada.
class MapasGoogle extends ServicoMapas {
  MapasGoogle({
    http.Client? cliente,
    String? chave,
    String? chaveAndroid,
    String? sha1Android,
    bool? noAndroid,
  }) : _cliente = cliente ?? http.Client(),
       _chaveWeb = chave ?? const String.fromEnvironment('GOOGLE_MAPS_KEY'),
       _chaveAndroid =
           chaveAndroid ??
           const String.fromEnvironment('GOOGLE_MAPS_KEY_ANDROID'),
       _sha1 = sha1Android ?? const String.fromEnvironment('GOOGLE_MAPS_SHA1'),
       _noAndroid =
           noAndroid ??
           (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  final http.Client _cliente;
  final String _chaveWeb;
  final String _chaveAndroid;
  final String _sha1;
  final bool _noAndroid;

  /// Issue #158: no app do Android vale a chave presa ao app (pacote e
  /// assinatura); sem ela, o mapa de verdade não liga e a chave do site
  /// segue nas buscas, como antes.
  String get _chave =>
      _noAndroid && _chaveAndroid.isNotEmpty ? _chaveAndroid : _chaveWeb;

  bool get temChave => _chave.isNotEmpty;

  /// Chave presa ao app Android: o Google confere o pacote e a assinatura
  /// nestes cabeçalhos (as chamadas por REST).
  Map<String, String> get _cabecalhosApp => {
    if (_noAndroid && _chaveAndroid.isNotEmpty) ...{
      'X-Android-Package': 'com.tatu.tatu',
      if (_sha1.isNotEmpty) 'X-Android-Cert': _sha1,
    },
  };

  /// Issue #98/#158: mapa de verdade no navegador e, com a chave do
  /// Android, no app.
  @override
  bool get mapaDeVerdade =>
      (kIsWeb && temChave) || (_noAndroid && _chaveAndroid.isNotEmpty);

  @override
  Future<bool> prepararMapa() => kIsWeb
      ? (mapaDeVerdade ? carregarMapsJs(_chave) : Future.value(false))
      : Future.value(mapaDeVerdade);

  /// Agrupa a busca e o detalhe numa cobrança só (sessão do Google).
  String _sessao = _novaSessao();

  static String _novaSessao() {
    final r = Random.secure();
    return List.generate(32, (_) => r.nextInt(16).toRadixString(16)).join();
  }

  @override
  Future<List<ResultadoEndereco>> buscar(String texto) async {
    final t = texto.trim();
    if (!temChave || t.length < 3) return const [];
    final http.Response r;
    try {
      r = await _cliente
          .post(
            Uri.parse('https://places.googleapis.com/v1/places:autocomplete'),
            headers: {
              'Content-Type': 'application/json',
              'X-Goog-Api-Key': _chave,
              ..._cabecalhosApp,
            },
            body: jsonEncode({
              'input': t,
              'includedRegionCodes': ['br'],
              'languageCode': 'pt-BR',
              'sessionToken': _sessao,
            }),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      conexao.falhou();
      throw const ErroMapas();
    }
    if (r.statusCode >= 400) throw const ErroMapas();
    final lista = (jsonDecode(r.body) as Map)['suggestions'] as List? ?? [];
    return [
      for (final s in lista)
        if ((s as Map)['placePrediction'] case final Map p) _daSugestao(p),
    ].take(5).toList();
  }

  static ResultadoEndereco _daSugestao(Map p) {
    final f = p['structuredFormat'] as Map? ?? const {};
    final principal =
        ((f['mainText'] as Map?)?['text'] as String?) ??
        ((p['text'] as Map?)?['text'] as String? ?? '');
    final resto = ((f['secondaryText'] as Map?)?['text'] as String?) ?? '';
    // "Centro, São Paulo - SP, Brasil" → bairro e cidade.
    final partes = resto.split(',').map((s) => s.trim()).toList();
    final bairro = partes.length >= 3 ? partes[0] : '';
    final cidade = partes.length >= 3
        ? partes[1].split(' - ').first
        : partes.first.split(' - ').first;
    return ResultadoEndereco(
      principal,
      bairro,
      cidade,
      idMapa: p['placeId'] as String?,
    );
  }

  @override
  Future<ResultadoEndereco?> detalhar(ResultadoEndereco res) async {
    if (res.lat != null) return res;
    final id = res.idMapa;
    if (!temChave || id == null) return null;
    final http.Response r;
    try {
      r = await _cliente
          .get(
            Uri.parse(
              'https://places.googleapis.com/v1/places/$id'
              '?languageCode=pt-BR&sessionToken=$_sessao',
            ),
            headers: {
              'X-Goog-Api-Key': _chave,
              'X-Goog-FieldMask': 'location,addressComponents',
              ..._cabecalhosApp,
            },
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      return null;
    }
    _sessao = _novaSessao();
    if (r.statusCode >= 400) return null;
    final j = jsonDecode(r.body) as Map;
    final local = j['location'] as Map?;
    if (local == null) return null;
    final partes = _Partes.places(j['addressComponents'] as List? ?? []);
    return ResultadoEndereco(
      partes.rua.isEmpty ? res.rua : partes.rua,
      partes.bairro.isEmpty ? res.bairro : partes.bairro,
      partes.cidade.isEmpty ? res.cidade : partes.cidade,
      idMapa: id,
      lat: (local['latitude'] as num).toDouble(),
      lng: (local['longitude'] as num).toDouble(),
    );
  }

  /// Routes API, no tipo mais barato (sem trânsito ao vivo).
  @override
  Future<Rota?> rota(Posicao de, Posicao ate) async {
    if (!temChave) return null;
    Map<String, Object> ponto(Posicao p) => {
      'location': {
        'latLng': {'latitude': p.lat, 'longitude': p.lng},
      },
    };
    try {
      final r = await _cliente
          .post(
            Uri.parse(
              'https://routes.googleapis.com/directions/v2:computeRoutes',
            ),
            headers: {
              'Content-Type': 'application/json',
              'X-Goog-Api-Key': _chave,
              'X-Goog-FieldMask':
                  'routes.distanceMeters,routes.duration,'
                  'routes.polyline.encodedPolyline',
              ..._cabecalhosApp,
            },
            body: jsonEncode({
              'origin': ponto(de),
              'destination': ponto(ate),
              'travelMode': 'DRIVE',
              'routingPreference': 'TRAFFIC_UNAWARE',
            }),
          )
          .timeout(const Duration(seconds: 10));
      if (r.statusCode >= 400) return null;
      final rotas = (jsonDecode(r.body) as Map)['routes'] as List? ?? const [];
      if (rotas.firstOrNull case {
        'polyline': {'encodedPolyline': final String linha},
        'duration': final String tempo,
      }) {
        return Rota(
          linha: linha,
          // O Google omite a distância quando é zero.
          metros: ((rotas.first as Map)['distanceMeters'] as num? ?? 0).toInt(),
          // "372s".
          segundos: double.parse(tempo.replaceAll('s', '')).round(),
        );
      }
    } catch (_) {
      // Sem rota: o mapa segue só com as duas fotos.
    }
    return null;
  }

  @override
  Future<ResultadoEndereco?> enderecoDe(double lat, double lng) async {
    if (!temChave) return null;
    // Issue #98: no navegador, pelo Maps JavaScript (o Geocoding por REST
    // recusa a chave presa ao site).
    if (kIsWeb) {
      if (!await carregarMapsJs(_chave)) return null;
      final c = await partesDaPosicao(lat, lng);
      if (c == null) return null;
      final p = _Partes._de(c);
      if (p.rua.isEmpty) return null;
      return ResultadoEndereco(p.rua, p.bairro, p.cidade, lat: lat, lng: lng);
    }
    final http.Response r;
    try {
      r = await _cliente
          .get(
            Uri.parse(
              'https://maps.googleapis.com/maps/api/geocode/json'
              '?latlng=$lat,$lng&language=pt-BR'
              '&result_type=street_address|premise|route&key=$_chave',
            ),
            headers: _cabecalhosApp,
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      return null;
    }
    if (r.statusCode >= 400) return null;
    final lista = (jsonDecode(r.body) as Map)['results'] as List? ?? [];
    if (lista.isEmpty) return null;
    final partes = _Partes.geocoding(
      (lista.first as Map)['address_components'] as List? ?? [],
    );
    if (partes.rua.isEmpty) return null;
    return ResultadoEndereco(
      partes.rua,
      partes.bairro,
      partes.cidade,
      lat: lat,
      lng: lng,
    );
  }
}

/// Rua com número, bairro e cidade a partir das partes do endereço.
class _Partes {
  _Partes(this.rua, this.bairro, this.cidade);

  final String rua;
  final String bairro;
  final String cidade;

  static _Partes _de(Iterable<(List, String)> partes) {
    String achar(List<String> tipos) {
      for (final t in tipos) {
        for (final (ts, nome) in partes) {
          if (ts.contains(t)) return nome;
        }
      }
      return '';
    }

    final via = achar(['route']);
    final numero = achar(['street_number']);
    return _Partes(
      [via, numero].where((s) => s.isNotEmpty).join(', '),
      achar(['sublocality_level_1', 'sublocality', 'neighborhood']),
      achar(['administrative_area_level_2', 'locality']),
    );
  }

  static _Partes places(List c) => _de([
    for (final p in c)
      ((p as Map)['types'] as List? ?? [], p['longText'] as String? ?? ''),
  ]);

  static _Partes geocoding(List c) => _de([
    for (final p in c)
      ((p as Map)['types'] as List? ?? [], p['long_name'] as String? ?? ''),
  ]);
}

/// Trocado no app de verdade (`comecarSemExemplos`) e nos testes.
ServicoMapas mapas = MapasExemplo();
