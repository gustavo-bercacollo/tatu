import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../data/retorno_v98.dart';

/// RN-363: a linha do retorno com a bolinha do Tatu na etapa atual. Mudou
/// de etapa, a bolinha rola até a nova, uma vez; com "reduzir movimento",
/// só troca de lugar.
class TrilhaRetorno extends StatefulWidget {
  const TrilhaRetorno({
    super.key,
    required this.etapas,
    this.nomes = false,
    this.raio = TatuMedidas.raioBolinha,
  });

  final EtapasRetorno etapas;

  /// Na página, os nomes das etapas embaixo.
  final bool nomes;
  final double raio;

  static const arquivo = 'assets/icone/bolinha-trilha.svg';

  /// 420 a 1100 ms, conforme a distância (fração da linha).
  static Duration duracao(double distancia) => Duration(
    milliseconds: (420 + 680 * distancia.abs().clamp(0.0, 1.0)).round(),
  );

  @override
  State<TrilhaRetorno> createState() => _TrilhaRetornoState();
}

class _TrilhaRetornoState extends State<TrilhaRetorno>
    with SingleTickerProviderStateMixin {
  late final _rolar = AnimationController(vsync: this, value: 1);
  late double _de = _fracao(widget.etapas);

  static double _fracao(EtapasRetorno e) =>
      e.nomes.length < 2 ? 0 : (e.posicao / (e.nomes.length - 1)).clamp(0, 1);

  double get _para => _fracao(widget.etapas);
  double get _agora =>
      _de + (_para - _de) * Curves.easeInOutCubic.transform(_rolar.value);

  @override
  void didUpdateWidget(TrilhaRetorno antes) {
    super.didUpdateWidget(antes);
    final velho = _fracao(antes.etapas);
    if (velho == _para) return;
    // De onde ela está agora, mesmo no meio do caminho.
    final aqui =
        _de + (velho - _de) * Curves.easeInOutCubic.transform(_rolar.value);
    if (MediaQuery.disableAnimationsOf(context)) {
      _de = _para;
      _rolar.value = 1;
      return;
    }
    _de = aqui;
    _rolar
      ..duration = TrilhaRetorno.duracao(_para - aqui)
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _rolar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.etapas;
    final raio = widget.raio;
    return Semantics(
      label: 'Etapa ${e.atual + 1} de ${e.nomes.length}, ${e.nomes[e.atual]}',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, c) {
                final linha = c.maxWidth - raio * 2;
                return SizedBox(
                  height: raio * 2,
                  child: AnimatedBuilder(
                    animation: _rolar,
                    builder: (context, bolinha) => Stack(
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _Linha(
                              etapas: e.nomes.length,
                              ate: _agora,
                              raio: raio,
                              cor: e.verde
                                  ? TatuColors.online
                                  : TatuColors.action,
                            ),
                          ),
                        ),
                        Positioned(
                          key: const ValueKey('bolinha'),
                          left: linha * _agora,
                          // Rola de verdade: gira o que anda.
                          child: Transform.rotate(
                            angle: linha * (_agora - _para) / raio % (2 * pi),
                            child: bolinha,
                          ),
                        ),
                      ],
                    ),
                    child: SvgPicture.asset(
                      TrilhaRetorno.arquivo,
                      width: raio * 2,
                      height: raio * 2,
                    ),
                  ),
                );
              },
            ),
            if (widget.nomes) ...[
              const SizedBox(height: 5),
              _Nomes(etapas: e, raio: raio),
            ],
          ],
        ),
      ),
    );
  }
}

/// Os nomes: o primeiro e o último nas pontas, os do meio embaixo da
/// etapa. Com letra grande, param de crescer antes de se encostar (o
/// leitor de tela diz a etapa inteira).
class _Nomes extends StatelessWidget {
  const _Nomes({required this.etapas, required this.raio});

  final EtapasRetorno etapas;
  final double raio;

  @override
  Widget build(BuildContext context) {
    final n = etapas.nomes.length;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Stack(
        children: [
          for (final (i, nome) in etapas.nomes.indexed)
            LayoutBuilder(
              builder: (context, c) {
                final x = raio + (c.maxWidth - raio * 2) * i / (n - 1);
                final texto = Text(
                  nome,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: i == etapas.atual
                        ? FontWeight.w600
                        : FontWeight.w500,
                    color: i == etapas.atual
                        ? TatuColors.textPrimary
                        : TatuColors.textSecondary,
                  ),
                );
                if (i == 0) return texto;
                if (i == n - 1) {
                  return Align(
                    alignment: Alignment.topRight,
                    heightFactor: 1,
                    child: texto,
                  );
                }
                return Padding(
                  padding: EdgeInsets.only(left: x),
                  child: FractionalTranslation(
                    translation: const Offset(-0.5, 0),
                    child: texto,
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _Linha extends CustomPainter {
  _Linha({
    required this.etapas,
    required this.ate,
    required this.raio,
    required this.cor,
  });

  final int etapas;
  final double ate;
  final double raio;
  final Color cor;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final linha = size.width - raio * 2;
    void traco(double fim, Color c) => canvas.drawRRect(
      RRect.fromLTRBR(
        raio,
        y - 2,
        raio + linha * fim,
        y + 2,
        const Radius.circular(2),
      ),
      Paint()..color = c,
    );
    traco(1, TatuColors.trilho);
    if (ate > 0) traco(ate, cor);
    for (var i = 0; i < etapas; i++) {
      final f = etapas < 2 ? 0.0 : i / (etapas - 1);
      canvas.drawCircle(
        Offset(raio + linha * f, y),
        4.5,
        Paint()..color = f <= ate + 0.001 ? cor : TatuColors.contornoClaro,
      );
    }
  }

  @override
  bool shouldRepaint(_Linha a) =>
      a.ate != ate || a.etapas != etapas || a.cor != cor || a.raio != raio;
}
