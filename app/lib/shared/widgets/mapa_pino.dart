import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../data/mapas.dart';
import 'mapa_falso.dart';

/// Issue #98: mapa para escolher o ponto do endereço. O pino fica parado
/// no centro (desenhado por cima, por quem usa) e o mapa arrasta por
/// baixo; ao parar, [aoParar] recebe o ponto do centro. Sem mapa de
/// verdade (testes, sem chave), mostra o mapa ilustrado.
class MapaPino extends StatefulWidget {
  const MapaPino({
    super.key,
    required this.lat,
    required this.lng,
    required this.aoParar,
  });

  final double lat;
  final double lng;
  final void Function(double lat, double lng) aoParar;

  @override
  State<MapaPino> createState() => _MapaPinoState();
}

class _MapaPinoState extends State<MapaPino> {
  late final Future<bool> _pronto = mapas.prepararMapa();
  late LatLng _centro = LatLng(widget.lat, widget.lng);
  GoogleMapController? _controle;

  @override
  void didUpdateWidget(MapaPino antes) {
    super.didUpdateWidget(antes);
    // O ponto mudou por fora (ex.: chegou a posição do lugar): leva o mapa.
    if (antes.lat != widget.lat || antes.lng != widget.lng) {
      final novo = LatLng(widget.lat, widget.lng);
      if (_longe(novo, _centro)) {
        _centro = novo;
        _controle?.moveCamera(CameraUpdate.newLatLng(novo));
      }
    }
  }

  /// Mais de uns 5 metros.
  static bool _longe(LatLng a, LatLng b) =>
      (a.latitude - b.latitude).abs() > 0.00005 ||
      (a.longitude - b.longitude).abs() > 0.00005;

  @override
  void dispose() {
    // O próprio GoogleMap fecha o controle: fechar aqui também dava erro
    // no navegador.
    _controle = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!mapas.mapaDeVerdade) return const CustomPaint(painter: MapaFalso());
    return FutureBuilder<bool>(
      future: _pronto,
      builder: (context, s) {
        if (s.data != true) return const CustomPaint(painter: MapaFalso());
        return GoogleMap(
          initialCameraPosition: CameraPosition(target: _centro, zoom: 17),
          onMapCreated: (c) => _controle = c,
          onCameraMove: (p) => _centro = p.target,
          onCameraIdle: () =>
              widget.aoParar(_centro.latitude, _centro.longitude),
          myLocationButtonEnabled: false,
          zoomControlsEnabled: false,
          mapToolbarEnabled: false,
          compassEnabled: false,
          rotateGesturesEnabled: false,
          tiltGesturesEnabled: false,
        );
      },
    );
  }
}
