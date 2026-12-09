import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:google_maps/google_maps.dart' as gm;
import 'package:google_maps/google_maps_geocoding.dart' as geo;
import 'package:web/web.dart' as web;

/// Issue #98: carrega o Maps JavaScript do Google uma vez (mapa do pino
/// e rua pela posição). A chave presa ao site do app não serve para o
/// Geocoding por REST; pelo Maps JavaScript serve.
Future<bool>? _carregando;

Future<bool> carregarMapsJs(String chave) {
  if (chave.isEmpty) return Future.value(false);
  return _carregando ??= _carregar(chave).then((ok) {
    if (!ok) _carregando = null; // tenta de novo na próxima vez
    return ok;
  });
}

bool get _pronto {
  final google = globalContext['google'];
  return google != null && (google as JSObject)['maps'] != null;
}

Future<bool> _carregar(String chave) {
  if (_pronto) return Future.value(true);
  final pronto = Completer<bool>();
  globalContext['tatuMapsPronto'] = (() {
    if (!pronto.isCompleted) pronto.complete(true);
  }).toJS;
  final script = web.HTMLScriptElement()
    ..src =
        'https://maps.googleapis.com/maps/api/js'
        '?key=${Uri.encodeComponent(chave)}'
        '&language=pt-BR&region=BR&callback=tatuMapsPronto'
    ..async = true;
  script.onerror = ((web.Event _) {
    if (!pronto.isCompleted) pronto.complete(false);
  }).toJS;
  web.document.head!.append(script);
  return pronto.future.timeout(
    const Duration(seconds: 15),
    onTimeout: () => false,
  );
}

/// Partes do endereço mais próximo da posição (rua com número primeiro).
Future<List<(List<String>, String)>?> partesDaPosicao(
  double lat,
  double lng,
) async {
  try {
    final r = await geo.Geocoder().geocode(
      geo.GeocoderRequest(location: gm.LatLng(lat, lng), language: 'pt-BR'),
    );
    final lista = r.results;
    if (lista.isEmpty) return null;
    bool tem(geo.GeocoderResult x, String t) => x.types.contains(t);
    final melhor =
        lista
            .where((x) => tem(x, 'street_address') || tem(x, 'premise'))
            .firstOrNull ??
        lista.where((x) => tem(x, 'route')).firstOrNull ??
        lista.first;
    return [for (final c in melhor.addressComponents) (c.types, c.longName)];
  } catch (_) {
    return null;
  }
}
