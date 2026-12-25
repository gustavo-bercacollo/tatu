import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../core/theme/tatu_medidas.dart';

/// #433: a tela reage ao dedo mesmo quando o conteúdo cabe inteiro nela.
/// Arrastar para cima ou para baixo estica e volta (como no iPhone, também
/// no Android); para os lados, cede um pouco e volta. Se não couber, rola
/// normalmente.
class Elastico extends StatefulWidget {
  const Elastico({super.key, this.padding, required this.child});

  final EdgeInsetsGeometry? padding;
  final Widget child;

  @override
  State<Elastico> createState() => _ElasticoState();
}

class _ElasticoState extends State<Elastico>
    with SingleTickerProviderStateMixin {
  /// A mola do Flutter para o fim da rolagem no iPhone.
  static final _mola = SpringDescription.withDampingRatio(
    mass: 0.5,
    stiffness: 100,
    ratio: 1.1,
  );

  late final _lado = AnimationController.unbounded(vsync: this, value: 0);

  /// Quanto o dedo andou para o lado, sem a resistência.
  double _dedo = 0;

  @override
  void dispose() {
    _lado.dispose();
    super.dispose();
  }

  /// Quanto mais longe o dedo, menos a tela cede: nunca passa do limite.
  static double _ceder(double dedo) {
    const limite = TatuMedidas.elasticoLado;
    final x = dedo.abs() * 0.55;
    return dedo.sign * limite * x / (limite + x);
  }

  /// O inverso de [_ceder]: pegar a tela no meio da volta não dá salto.
  static double _dedoEm(double lado) {
    const limite = TatuMedidas.elasticoLado;
    final y = lado.abs().clamp(0, limite * 0.95);
    return lado.sign * limite * y / (limite - y) / 0.55;
  }

  void _soltar([DragEndDetails? _]) {
    if (_lado.value == 0) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _lado.value = 0;
      return;
    }
    _lado.animateWith(
      SpringSimulation(_mola, _lado.value, 0, 0, snapToEnd: true),
    );
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    excludeFromSemantics: true,
    onHorizontalDragStart: (_) {
      _lado.stop();
      _dedo = _dedoEm(_lado.value);
    },
    onHorizontalDragUpdate: (d) =>
        _lado.value = _ceder(_dedo += d.primaryDelta ?? 0),
    onHorizontalDragEnd: _soltar,
    onHorizontalDragCancel: _soltar,
    child: AnimatedBuilder(
      animation: _lado,
      builder: (_, filho) =>
          Transform.translate(offset: Offset(_lado.value, 0), child: filho),
      child: SingleChildScrollView(
        padding: widget.padding,
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        child: widget.child,
      ),
    ),
  );
}
