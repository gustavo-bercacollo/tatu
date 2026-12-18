import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Um ponto no mapa (graus).
@immutable
class Posicao {
  const Posicao(this.lat, this.lng);
  final double lat;
  final double lng;

  @override
  bool operator ==(Object other) =>
      other is Posicao && other.lat == lat && other.lng == lng;

  @override
  int get hashCode => Object.hash(lat, lng);
}

/// Posição do aparelho pelo GPS (no navegador, a localização do
/// navegador; precisa de HTTPS). Nulo se a pessoa negar ou não der.
/// Trocado nos testes.
Future<Posicao?> Function() pegarPosicao = _gps;

Future<Posicao?> _gps() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var permissao = await Geolocator.checkPermission();
    if (permissao == LocationPermission.denied) {
      permissao = await Geolocator.requestPermission();
    }
    if (permissao == LocationPermission.denied ||
        permissao == LocationPermission.deniedForever) {
      return null;
    }
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
    return Posicao(p.latitude, p.longitude);
  } catch (_) {
    return null;
  }
}
