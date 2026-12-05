import 'package:flutter/material.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';

/// RN-311: ponto verde pulsando da busca em segundo plano. [pulsar] =
/// false nos testes e nas capturas (imagem parada).
class PontoBuscando extends StatefulWidget {
  const PontoBuscando({super.key});

  static bool pulsar = true;

  @override
  State<PontoBuscando> createState() => _PontoBuscandoState();
}

class _PontoBuscandoState extends State<PontoBuscando>
    with SingleTickerProviderStateMixin {
  late final _pulso = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
    value: 0.5,
  );

  @override
  void initState() {
    super.initState();
    if (PontoBuscando.pulsar) _pulso.repeat();
  }

  @override
  void dispose() {
    _pulso.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Buscando',
    child: SizedBox.square(
      dimension: TatuMedidas.pontoBuscando,
      child: AnimatedBuilder(
        animation: _pulso,
        builder: (context, _) {
          final v = Curves.easeOut.transform(_pulso.value);
          return Stack(
            alignment: Alignment.center,
            children: [
              // Onda que cresce e some.
              Container(
                width: TatuMedidas.pontoBuscando * (0.5 + 0.5 * v),
                height: TatuMedidas.pontoBuscando * (0.5 + 0.5 * v),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: TatuColors.online.withValues(alpha: 0.35 * (1 - v)),
                ),
              ),
              Container(
                width: TatuMedidas.pontoBuscando * 0.62,
                height: TatuMedidas.pontoBuscando * 0.62,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: TatuColors.onlineSoft,
                ),
              ),
              Container(
                width: TatuMedidas.pontoBuscando * 0.36,
                height: TatuMedidas.pontoBuscando * 0.36,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: TatuColors.online,
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}
