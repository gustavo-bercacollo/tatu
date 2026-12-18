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
