import 'dart:math';

import '../core/localizacao.dart';

/// #262 (RN-37/RN-165): o caminho pelas ruas, do profissional até o
/// cliente. Buscado uma vez e refeito só se ele sair do caminho.
class Rota {
  Rota({required this.linha, required this.metros, required this.segundos})
    : pontos = decodificar(linha);

  /// No formato compacto do Google (polyline).
  final String linha;
  final List<Posicao> pontos;
  final int metros;
  final int segundos;

  static List<Posicao> decodificar(String s) {
    final pontos = <Posicao>[];
    var i = 0, lat = 0, lng = 0;
    int? proximo() {
      var valor = 0, desloca = 0;
      while (i < s.length) {
        final b = s.codeUnitAt(i++) - 63;
        valor += (b & 0x1f) << desloca;
        desloca += 5;
        if (b < 0x20) return valor.isOdd ? -(valor + 1) ~/ 2 : valor ~/ 2;
      }
      return null;
    }

    while (i < s.length) {
      final a = proximo(), b = proximo();
      if (a == null || b == null) break;
      lat += a;
      lng += b;
      pontos.add(Posicao(lat / 1e5, lng / 1e5));
    }
    return pontos;
  }

  /// O que falta da rota para quem está em [eu].
  TrechoRota daqui(Posicao eu) {
    if (pontos.length < 2) {
      return TrechoRota([eu], metros, segundos, double.infinity);
    }
    // Plano em metros em volta de [eu]: na cidade, o erro é desprezível.
    final mLng = 111320 * cos(eu.lat * pi / 180);
    Point<double> xy(Posicao p) =>
        Point((p.lng - eu.lng) * mLng, (p.lat - eu.lat) * 110574);
    final ps = pontos.map(xy).toList();
    var melhor = double.infinity, onde = 0;
    var pe = ps.first;
    for (var i = 0; i < ps.length - 1; i++) {
      final a = ps[i], d = ps[i + 1] - a;
      final l2 = d.x * d.x + d.y * d.y;
      final t = l2 == 0 ? 0.0 : (-(a.x * d.x + a.y * d.y) / l2).clamp(0.0, 1.0);
      final p = Point(a.x + d.x * t, a.y + d.y * t);
      if (p.magnitude < melhor) {
        melhor = p.magnitude;
        onde = i;
        pe = p;
      }
    }
    var total = 0.0;
    for (var i = 0; i < ps.length - 1; i++) {
      total += ps[i].distanceTo(ps[i + 1]);
    }
    var falta = pe.distanceTo(ps[onde + 1]);
    for (var i = onde + 1; i < ps.length - 1; i++) {
      falta += ps[i].distanceTo(ps[i + 1]);
    }
    final parte = total == 0 ? 0.0 : falta / total;
    return TrechoRota(
      [eu, ...pontos.skip(onde + 1)],
      (metros * parte).round(),
      (segundos * parte).round(),
      melhor,
    );
  }
}

class TrechoRota {
  const TrechoRota(this.pontos, this.metros, this.segundos, this.desvio);

  /// De onde ele está até o fim.
  final List<Posicao> pontos;
  final int metros;
  final int segundos;

  /// A quantos metros do caminho ele está.
  final double desvio;

  /// Longe demais para a linha e o tempo valerem.
  bool get fora => desvio > RegrasRota.foraDoCaminho;

  int get minutos => max(1, (segundos / 60).ceil());
}

abstract final class RegrasRota {
  /// Saiu do caminho (o GPS na cidade erra até uns 30 m).
  static const foraDoCaminho = 80.0;

  /// Leituras seguidas fora do caminho para refazer.
  static const leiturasFora = 2;

  /// Entre uma busca e outra.
  static const espera = Duration(seconds: 45);

  /// Buscas por atendimento (custo do Google). O servidor também barra.
  static const maximo = 10;
}

/// Decide quando buscar a rota: na saída e quando sai do caminho.
class CuidaRota {
  int _buscas = 0;
  int _fora = 0;
  DateTime? _ultima;

  void recomecar() {
    _buscas = 0;
    _fora = 0;
    _ultima = null;
  }

  /// A rota já guardada no servidor conta no limite.
  void jaTem(int versao) => _buscas = max(_buscas, versao);

  bool precisa(Rota? rota, Posicao eu, DateTime agora) {
    if (rota != null) {
      _fora = rota.daqui(eu).fora ? _fora + 1 : 0;
      if (_fora < RegrasRota.leiturasFora) return false;
    }
    final u = _ultima;
    if (_buscas >= RegrasRota.maximo ||
        (u != null && agora.difference(u) < RegrasRota.espera)) {
      return false;
    }
    _ultima = agora;
    _buscas++;
    _fora = 0;
    return true;
  }
}
