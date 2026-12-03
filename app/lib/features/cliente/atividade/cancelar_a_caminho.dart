import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../core/theme/tatu_theme.dart';
import '../../../data/deslocamento.dart';
import '../../../data/limites.dart';
import '../../../data/pedidos.dart';
import '../../../shared/formatadores.dart';
import '../../../shared/widgets/folha.dart';

/// C02/C03 · RN-252: cancelar com o profissional a caminho. Grátis até 2
/// min depois de "Estou a caminho" ("Ainda é grátis por m:ss") ou se ele
/// não se aproximou 0,5 km; depois, R$ 5 + R$ 1 por km já percorrido,
/// até a taxa cheia. Devolve o valor cobrado (0 = grátis) ou nulo se
/// manteve o pedido.
Future<double?> cancelarACaminho(BuildContext context, PedidoAndamento p) =>
    mostrarFolha<double>(context, builder: (_) => _FolhaCancelar(pedido: p));

class _FolhaCancelar extends StatefulWidget {
  const _FolhaCancelar({required this.pedido});

  final PedidoAndamento pedido;

  @override
  State<_FolhaCancelar> createState() => _FolhaCancelarState();
}

class _FolhaCancelarState extends State<_FolhaCancelar> {
  Timer? _relogio;

  @override
  void initState() {
    super.initState();
    _relogio = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _relogio?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.pedido;
    final saiu = p.desdeQueSaiu();
    final andou = RegrasDeslocamento.kmAndados(p.km, p.kmFaltando());
    final custo = RegrasDeslocamento.custoCancelar(
      desdeQueSaiu: saiu,
      kmInicial: p.km,
      kmFaltando: p.kmFaltando(),
    );
    final gratisPor = RegrasDeslocamento.gratisPor(saiu);
    final ela = p.profissao.endsWith('a');
    final nome = '${ela ? 'A' : 'O'} ${p.primeiroNome}';
    final km = andou.round() < 1 ? 1 : andou.round();
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          TatuMedidas.margem,
          10,
          TatuMedidas.margem,
          TatuMedidas.base,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AlcaFolha(),
            const SizedBox(height: 26),
            Text(
              custo == null
                  ? 'Cancelar pedido?'
                  : 'Cancelar agora custa ${reais(custo)}',
              textAlign: TextAlign.center,
              style: TatuTexto.tituloFolha,
            ),
            const SizedBox(height: TatuMedidas.entreItens),
            if (custo == null) ...[
              // Dentro dos 2 min: o relógio do grátis.
              if (gratisPor > Duration.zero)
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    decoration: const ShapeDecoration(
                      color: TatuColors.onlineSoft,
                      shape: StadiumBorder(),
                    ),
                    child: Text(
                      'Ainda é grátis por ${minSeg(gratisPor)}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        fontFeatures: [FontFeature.tabularFigures()],
                        color: TatuColors.onlineTexto,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: TatuMedidas.entreItens + 4),
              Text(
                gratisPor > Duration.zero
                    ? '$nome saiu há ${_tempo(saiu)} e será '
                          '${ela ? 'avisada' : 'avisado'}.'
                    : '$nome ainda não se aproximou e será '
                          '${ela ? 'avisada' : 'avisado'}.',
                textAlign: TextAlign.center,
                style: TatuTexto.corpo,
              ),
            ] else
              Text(
                '$nome já andou $km km até você.\n'
                '${reaisInteiros(Limites.deslocamentoBase)} + '
                '${reaisInteiros(Limites.deslocamentoPorKm)} por km · vai '
                'todo para ${ela ? 'ela' : 'ele'}.',
                textAlign: TextAlign.center,
                style: TatuTexto.corpo,
              ),
            const SizedBox(height: TatuMedidas.entreSecoes),
            FilledButton(
              style: tatuBotaoPerigo(),
              onPressed: () => Navigator.of(context).pop(custo ?? 0.0),
              child: Text(
                custo == null
                    ? 'Cancelar sem custo'
                    : 'Cancelar e pagar ${reais(custo)}',
              ),
            ),
            const SizedBox(height: 10),
            FilledButton(
              style: tatuBotaoSecundario(),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Manter pedido'),
            ),
          ],
        ),
      ),
    );
  }

  /// "36 s" / "1 min".
  static String _tempo(Duration d) =>
      d.inMinutes < 1 ? '${d.inSeconds} s' : '${d.inMinutes} min';
}
