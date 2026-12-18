import 'package:flutter/material.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';

/// Pessoa no mapa: a foto dela ([avatar]) com aro branco e sombra,
/// centralizada em [centro]. Vai dentro de um [Stack].
class MarcadorMapa extends StatelessWidget {
  const MarcadorMapa({super.key, required this.centro, required this.avatar});

  final Offset centro;

  /// `AvatarIniciais` ou `AvatarUsuario` com [TatuMedidas.marcadorMapa].
  final Widget avatar;

  static const _aro = 3.0;

  @override
  Widget build(BuildContext context) {
    const lado = TatuMedidas.marcadorMapa + _aro * 2;
    return Positioned(
      left: centro.dx - lado / 2,
      top: centro.dy - lado / 2,
      width: lado,
      height: lado,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: TatuColors.bg,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: TatuColors.action.withValues(alpha: 0.2),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Center(child: avatar),
      ),
    );
  }
}

/// Pílula preta em cima da foto de quem está em [centro] ("6 min").
class EtiquetaMapa extends StatelessWidget {
  const EtiquetaMapa({super.key, required this.centro, required this.texto});

  final Offset centro;
  final String texto;

  @override
  Widget build(BuildContext context) => Positioned(
    left: centro.dx - 60,
    top: centro.dy - TatuMedidas.marcadorMapa / 2 - 40,
    width: 120,
    child: Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        decoration: const ShapeDecoration(
          color: TatuColors.action,
          shape: StadiumBorder(),
        ),
        child: Text(
          texto,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: TatuColors.onAction,
          ),
        ),
      ),
    ),
  );
}
