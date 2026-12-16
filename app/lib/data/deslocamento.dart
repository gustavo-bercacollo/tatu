import 'package:flutter/foundation.dart';

import '../shared/formatadores.dart';
import 'limites.dart';

/// RN-250: taxa de deslocamento calculada com os km da rota guardados no
/// aceite (do ponto onde o profissional estava até o endereço; não
/// mudam depois).
@immutable
class Deslocamento {
  const Deslocamento({required this.km, this.visita = 0});

  /// Km da rota no aceite.
  final double km;

  /// Visita combinada (se for maior que zero e menor que a taxa, vale a
  /// visita).
  final num visita;

  /// Km inteiros cobrados ("8 km").
  int get kmCobrados => km.round();

  double get base => Limites.deslocamentoBase;
  double get porKm => Limites.deslocamentoPorKm * kmCobrados;

  /// R$ 5 + R$ 1 por km, até R$ 25; visita menor que isso vale a visita.
  double get valor {
    final t = RegrasDeslocamento.taxa(km);
    return visita > 0 && visita < t ? visita.toDouble() : t;
  }

  /// "R$ 5 + 8 km".
  String get conta => '${reaisInteiros(base)} + $kmCobrados km';
}

abstract final class RegrasDeslocamento {
  /// RN-250: R$ 5 + R$ 1 por km, até R$ 25 (configurável).
  static double taxa(double km) {
    final t = Limites.deslocamentoBase + Limites.deslocamentoPorKm * km.round();
    return t > Limites.deslocamentoTeto ? Limites.deslocamentoTeto : t;
  }

  /// RN-252: quanto custa cancelar agora (nulo = grátis). [desdeQueSaiu]
  /// é o tempo desde "Estou a caminho"; [kmInicial], a rota do aceite;
  /// [kmFaltando], a que falta.
  static double? custoCancelar({
    required Duration desdeQueSaiu,
    required double kmInicial,
    required double kmFaltando,
  }) {
    if (desdeQueSaiu < Limites.cancelarGratis) return null;
    final andou = kmAndados(kmInicial, kmFaltando);
    if (andou < Limites.aproximacaoMinimaKm) return null;
    return taxa(andou);
  }

  /// RN-252: km já percorridos (rota inicial menos a que falta).
  static double kmAndados(double kmInicial, double kmFaltando) {
    final a = kmInicial - kmFaltando;
    return a < 0 ? 0 : a;
  }

  /// RN-252: quanto falta da janela grátis (zero = acabou).
  static Duration gratisPor(Duration desdeQueSaiu) {
    final r = Limites.cancelarGratis - desdeQueSaiu;
    return r.isNegative ? Duration.zero : r;
  }

  /// RN-254: o valor está abaixo do mínimo? (zero ainda não conta).
  static bool abaixoDoMinimo(num total) =>
      total > 0 && total < Limites.valorMinimo;

  /// "O valor mínimo no Tatu é R$ 30,00."
  static String get textoMinimo =>
      'O valor mínimo no Tatu é ${reais(Limites.valorMinimo)}.';
}

/// "1:24".
String minSeg(Duration d) =>
    '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
