import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_texto.dart';

/// Etapas de um pedido: as feitas com ✓ verde, as próximas com círculo
/// vazio ligado por um traço.
class LinhaDoTempo extends StatelessWidget {
  const LinhaDoTempo({super.key, required this.etapas, required this.feitas});

  final List<String> etapas;
  final int feitas;

  static const _altura = 38.0;
  static const _alturaDupla = 56.0;
  static const _bola = 22.0;

  @override
  Widget build(BuildContext context) {
    // Uma etapa pode ter uma linha de detalhe depois de "\n".
    final altura = etapas.any((e) => e.contains('\n')) ? _alturaDupla : _altura;
    return Column(
      children: [
        for (var i = 0; i < etapas.length; i++)
          SizedBox(
            height: altura,
            child: Row(
              children: [
                SizedBox(
                  width: _bola,
                  height: altura,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      // Traço entre etapas que ainda não aconteceram.
                      if (i >= feitas && i < etapas.length - 1)
                        Positioned(
                          top: altura / 2,
                          bottom: -altura / 2,
                          child: Container(
                            width: 1.5,
                            color: TatuColors.chevron,
                          ),
                        ),
                      _Bola(feita: i < feitas),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        etapas[i].split('\n').first,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: altura == _altura ? 17 : 15,
                          color: i <= feitas && altura != _altura || i < feitas
                              ? TatuColors.textPrimary
                              : TatuColors.textSecondary,
                        ),
                      ),
                      if (etapas[i].contains('\n'))
                        Text(
                          etapas[i].split('\n').last,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: TatuColors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Bola extends StatelessWidget {
  const _Bola({required this.feita});

  final bool feita;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: LinhaDoTempo._bola,
      height: LinhaDoTempo._bola,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: feita ? TatuColors.online : TatuColors.bg,
        border: feita
            ? null
            : Border.all(color: TatuColors.chevron, width: 1.5),
      ),
      child: feita
          ? const Icon(TablerIcons.check, size: 14, color: TatuColors.onAction)
          : null,
    );
  }
}

/// Selo verde claro com a situação (ex.: "A caminho").
class SeloVerde extends StatelessWidget {
  const SeloVerde(
    this.texto, {
    super.key,
    this.aviso = false,
    this.pequeno = false,
    this.mini = false,
    this.cinza = false,
    this.icone,
  });

  final String texto;

  /// Ícone antes do texto (ex.: ✓ em "A Ana escolheu você", RN-304).
  final IconData? icone;

  /// Cinza neutro (ex.: "Por fora").
  final bool cinza;

  /// Laranja de atenção (ex.: "Pago direto ao profissional").
  final bool aviso;

  /// Menor, para cartões de lista (ex.: "Buscando").
  final bool pequeno;

  /// Bem pequeno, ao lado de um texto na mesma linha (ex.: "SMS enviado"
  /// ao lado do celular, RN-329).
  final bool mini;

  Color get _cor => cinza
      ? TatuColors.textSecondary
      : aviso
      ? TatuColors.warningTexto
      : TatuColors.onlineTexto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: mini ? 7 : (pequeno ? 10 : 12),
        vertical: mini ? 2 : (pequeno ? 4 : 5),
      ),
      decoration: ShapeDecoration(
        color: cinza
            ? TatuColors.fill
            : aviso
            ? TatuColors.warningSoft
            : TatuColors.onlineSoft,
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icone != null) ...[
            Icon(icone, size: mini ? 11 : (pequeno ? 14 : 18), color: _cor),
            SizedBox(width: mini ? 3 : 6),
          ],
          Flexible(
            child: Text(
              texto,
              style: TextStyle(
                fontSize: mini ? 11 : (pequeno ? 13 : 15),
                fontWeight: FontWeight.w600,
                color: _cor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Selo preto pequeno (ex.: tempo de chegada "12 min"). Com [claro],
/// cinza claro com texto preto (RN-206: "Hoje, 9h").
class SeloPreto extends StatelessWidget {
  const SeloPreto(this.texto, {super.key, this.claro = false});

  final String texto;
  final bool claro;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(
        color: claro ? TatuColors.fill : TatuColors.action,
        shape: const StadiumBorder(),
      ),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: claro ? TatuColors.textPrimary : TatuColors.onAction,
        ),
      ),
    );
  }
}

/// Etapas na horizontal: bolinhas ligadas por uma linha, nomes embaixo.
/// A etapa atual (a última feita) ganha um anel.
class LinhaDoTempoHorizontal extends StatelessWidget {
  const LinhaDoTempoHorizontal({
    super.key,
    required this.etapas,
    required this.feitas,
  });

  final List<String> etapas;
  final int feitas;

  @override
  Widget build(BuildContext context) {
    final atual = feitas - 1;
    return Semantics(
      label: 'Etapa atual: ${etapas[atual.clamp(0, etapas.length - 1)]}',
      child: ExcludeSemantics(
        child: Column(
          children: [
            SizedBox(
              height: 20,
              child: CustomPaint(
                size: Size.infinite,
                painter: _Trilho(total: etapas.length, atual: atual),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (var i = 0; i < etapas.length; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          etapas[i],
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: i == atual
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: i <= atual
                                ? TatuColors.textPrimary
                                : TatuColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Trilho extends CustomPainter {
  const _Trilho({required this.total, required this.atual});

  final int total;
  final int atual;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    double x(int i) => size.width * (i + 0.5) / total;
    final feito = Paint()
      ..color = TatuColors.action
      ..strokeWidth = 2;
    final falta = Paint()
      ..color = TatuColors.chevron
      ..strokeWidth = 2;
    for (var i = 0; i < total - 1; i++) {
      canvas.drawLine(
        Offset(x(i), y),
        Offset(x(i + 1), y),
        i < atual ? feito : falta,
      );
    }
    for (var i = 0; i < total; i++) {
      final c = Offset(x(i), y);
      if (i == atual) {
        canvas.drawCircle(c, 9, Paint()..color = TatuColors.action);
        canvas.drawCircle(c, 7, Paint()..color = TatuColors.bg);
        canvas.drawCircle(c, 5, Paint()..color = TatuColors.action);
      } else {
        canvas.drawCircle(c, 5.5, i < atual ? feito : falta);
      }
    }
  }

  @override
  bool shouldRepaint(_Trilho oldDelegate) =>
      oldDelegate.total != total || oldDelegate.atual != atual;
}

/// Como terminou "O que aconteceu": cancelado (X cinza) ou pago (✓ verde).
enum FimHistorico { cancelado, pago }

/// RN-322/RN-323/RN-324: "O que aconteceu" no detalhe do pedido. Pontos
/// pretos ligados por um traço, hora à direita; a última etapa em negrito
/// com X cinza (cancelado) ou ✓ verde (pago).
class HistoricoPedido extends StatelessWidget {
  const HistoricoPedido({super.key, required this.etapas, required this.fim});

  /// Texto e hora ("09:41") de cada etapa, na ordem.
  final List<(String, String)> etapas;
  final FimHistorico fim;

  static const _altura = 40.0;
  static const _coluna = 16.0;
  static const _ponto = 8.0;
  static const _icone = 16.0;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final (i, (texto, hora)) in etapas.indexed)
          SizedBox(
            height: _altura,
            child: Row(
              children: [
                SizedBox(
                  width: _coluna,
                  height: _altura,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      if (i < etapas.length - 1)
                        Positioned(
                          top: _altura / 2,
                          bottom: -_altura / 2,
                          child: Container(
                            width: 1.5,
                            color: TatuColors.textPrimary,
                          ),
                        ),
                      if (i < etapas.length - 1)
                        Container(
                          width: _ponto,
                          height: _ponto,
                          decoration: const BoxDecoration(
                            color: TatuColors.textPrimary,
                            shape: BoxShape.circle,
                          ),
                        )
                      else
                        Container(
                          width: _icone,
                          height: _icone,
                          decoration: BoxDecoration(
                            color: fim == FimHistorico.pago
                                ? TatuColors.onlineTexto
                                : TatuColors.textSecondary,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            fim == FimHistorico.pago
                                ? TablerIcons.check
                                : TablerIcons.x,
                            size: 11,
                            color: TatuColors.onAction,
                            semanticLabel: fim == FimHistorico.pago
                                ? 'Pago'
                                : 'Cancelado',
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    texto,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: i == etapas.length - 1
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                ),
                Text(hora, style: TatuTexto.nota),
              ],
            ),
          ),
      ],
    );
  }
}
