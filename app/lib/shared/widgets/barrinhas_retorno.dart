import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../data/retorno_v98.dart';

/// RN-363: uma barrinha para cada etapa do retorno, que enche conforme ele
/// anda. Mudou, enche até o novo ponto, uma vez; com "reduzir movimento",
/// muda direto.
class BarrinhasRetorno extends StatelessWidget {
  const BarrinhasRetorno({super.key, required this.etapas, this.nomes = false});

  final EtapasRetorno etapas;

  /// Na página, os nomes das etapas embaixo.
  final bool nomes;

  static const duracao = Duration(milliseconds: 400);

  /// Quanto da barra [i] está cheia (0 a 1). A que começou mostra pelo
  /// menos 10%.
  static double cheia(int i, double posicao) {
    final parte = (posicao + 1 - i).clamp(0.0, 1.0);
    return parte < 0.001 ? 0 : max(parte, 0.1);
  }

  @override
  Widget build(BuildContext context) {
    final e = etapas;
    return Semantics(
      container: true,
      label: 'Etapa ${e.atual + 1} de ${e.nomes.length}, ${e.nomes[e.atual]}',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(end: e.posicao),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : duracao,
            curve: Curves.easeInOutCubic,
            builder: (context, posicao, _) => SizedBox(
              height: TatuMedidas.alturaBarrinha,
              child: CustomPaint(
                painter: PinturaBarrinhas(
                  cheias: [
                    for (var i = 0; i < e.nomes.length; i++) cheia(i, posicao),
                  ],
                  cor: e.verde ? TatuColors.online : TatuColors.action,
                ),
              ),
            ),
          ),
          if (nomes) ...[const SizedBox(height: 6), _Nomes(etapas: e)],
        ],
      ),
    );
  }
}

/// Os nomes, à esquerda de cada barra. Com letra grande, param de crescer
/// antes de se encostar (o leitor de tela diz a etapa inteira).
class _Nomes extends StatelessWidget {
  const _Nomes({required this.etapas});

  final EtapasRetorno etapas;

  static const _estilo = TextStyle(
    fontSize: 12,
    letterSpacing: 0,
    fontWeight: FontWeight.w600,
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final n = etapas.nomes.length;
      final barra = (c.maxWidth - TatuMedidas.vaoBarrinhas * (n - 1)) / n;
      final padrao = DefaultTextStyle.of(context).style;
      var maior = 0.0;
      for (final nome in etapas.nomes) {
        final t = TextPainter(
          text: TextSpan(text: nome, style: padrao.merge(_estilo)),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout();
        maior = max(maior, t.width);
        t.dispose();
      }
      final pedida = MediaQuery.textScalerOf(context).scale(12) / 12;
      final letra = TextScaler.linear(min(pedida, barra / maior));
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, nome) in etapas.nomes.indexed) ...[
            if (i > 0) const SizedBox(width: TatuMedidas.vaoBarrinhas),
            Expanded(
              child: Text(
                nome,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.visible,
                textScaler: letra,
                style: i == etapas.atual
                    ? _estilo.copyWith(color: TatuColors.textPrimary)
                    : _estilo.copyWith(
                        fontWeight: FontWeight.w400,
                        color: TatuColors.textSecondary,
                      ),
              ),
            ),
          ],
        ],
      );
    },
  );
}

class PinturaBarrinhas extends CustomPainter {
  const PinturaBarrinhas({required this.cheias, required this.cor});

  /// Quanto de cada barra está cheia (0 a 1).
  final List<double> cheias;
  final Color cor;

  @override
  void paint(Canvas canvas, Size size) {
    const vao = TatuMedidas.vaoBarrinhas;
    final n = cheias.length;
    final largura = (size.width - vao * (n - 1)) / n;
    void barra(double x, double w, Color c) => canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, 0, w, size.height),
        Radius.circular(size.height / 2),
      ),
      Paint()..color = c,
    );
    for (final (i, parte) in cheias.indexed) {
      final x = i * (largura + vao);
      barra(x, largura, TatuColors.trilho);
      if (parte > 0) barra(x, largura * parte, cor);
    }
  }

  @override
  bool shouldRepaint(PinturaBarrinhas a) {
    if (a.cor != cor || a.cheias.length != cheias.length) return true;
    for (final (i, parte) in cheias.indexed) {
      if (a.cheias[i] != parte) return true;
    }
    return false;
  }
}
