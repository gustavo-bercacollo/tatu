import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';

/// Grupo da lista agrupada (estilo Ajustes do iPhone): título opcional em
/// maiúsculas e um cartão branco com as linhas separadas por divisores.
class GrupoLista extends StatelessWidget {
  const GrupoLista({
    super.key,
    this.titulo,
    required this.itens,
    this.fundo = TatuColors.bg,
    this.nota,
  });

  final String? titulo;
  final List<ItemLista> itens;

  /// Cor do cartão (cinza dentro de folhas brancas).
  final Color fundo;

  /// Texto cinza pequeno abaixo do cartão.
  final String? nota;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (titulo != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              16,
              0,
              16,
              TatuMedidas.tituloSecao,
            ),
            child: Text(titulo!.toUpperCase(), style: TatuTexto.secao),
          ),
        Material(
          color: fundo,
          borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < itens.length; i++) ...[
                if (i > 0)
                  const Padding(
                    padding: EdgeInsets.only(left: 54),
                    child: Divider(height: 0.5),
                  ),
                itens[i],
              ],
            ],
          ),
        ),
        if (nota != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 0, 0),
            child: Text(nota!, style: TatuTexto.nota),
          ),
      ],
    );
  }
}

/// Linha da lista: ícone de traço, texto, valor atual à direita e seta.
class ItemLista extends StatelessWidget {
  const ItemLista({
    super.key,
    this.icone,
    this.iconeWidget,
    required this.texto,
    required this.onTap,
    this.valor,
    this.cor,
    this.seta = true,
    this.detalhe,
    this.etiqueta,
    this.semIcone = false,
    this.selo,
    this.valorSufixo,
  });

  /// Fim do valor que nunca é cortado (ex.: "+2" em "Designer de
  /// sobrancelhas +2": o nome ganha "…", o "+2" fica).
  final String? valorSufixo;

  /// Selo à direita, antes da seta (ex.: "Novo" em "Dicas Tatu", RN-326).
  final Widget? selo;

  /// Só o texto (ex.: segmentos em "Escolha o serviço").
  final bool semIcone;

  /// Pílula cinza à direita (ex.: "À distância", RN-228).
  final String? etiqueta;

  final IconData? icone;

  /// No lugar de [icone] (ex.: ícone da profissão, RN-227).
  final Widget? iconeWidget;
  final String texto;

  /// Linha cinza embaixo do texto (a linha fica mais alta).
  final String? detalhe;
  final String? valor;
  final VoidCallback onTap;

  /// Cor do ícone e do texto (ex.: vermelho em "Sair da conta").
  final Color? cor;
  final bool seta;

  /// O rótulo cabe inteiro e o valor fica com o resto da linha (nunca
  /// menos que [TatuMedidas.fracaoValorLinha] dela).
  double _larguraValor(BuildContext context, double linha) {
    final rotulo = TextPainter(
      text: TextSpan(
        text: texto,
        style: DefaultTextStyle.of(context).style.merge(_estiloTexto),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final resto =
        linha -
        rotulo.width -
        (semIcone ? 0 : _icone + _depoisIcone) -
        (seta ? _espaco + _seta : 0) -
        _espaco;
    rotulo.dispose();
    return resto.clamp(linha * TatuMedidas.fracaoValorLinha, linha);
  }

  static const _icone = 22.0;
  static const _depoisIcone = 16.0;
  static const _espaco = 8.0;
  static const _seta = 16.0;
  static const _estiloTexto = TextStyle(fontSize: 17);

  @override
  Widget build(BuildContext context) {
    final c = cor ?? TatuColors.textPrimary;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: TatuMedidas.alturaLinha),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 16,
            vertical: detalhe == null ? 0 : 12,
          ),
          child: LayoutBuilder(
            builder: (context, limites) => Row(
              children: [
                if (!semIcone) ...[
                  iconeWidget ?? Icon(icone, size: _icone, color: c),
                  const SizedBox(width: _depoisIcone),
                ],
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        texto,
                        overflow: TextOverflow.ellipsis,
                        style: _estiloTexto.copyWith(color: c),
                      ),
                      if (detalhe != null) ...[
                        const SizedBox(height: 2),
                        Text(detalhe!, style: TatuTexto.nota),
                      ],
                    ],
                  ),
                ),
                if (etiqueta != null) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: const ShapeDecoration(
                      color: TatuColors.fill,
                      shape: StadiumBorder(),
                    ),
                    child: Text(
                      etiqueta!,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: TatuColors.textSecondary,
                      ),
                    ),
                  ),
                ],
                if (selo != null) ...[const SizedBox(width: 8), selo!],
                if (valor != null) ...[
                  const SizedBox(width: 8),
                  // Valor longo é cortado com "…"; o rótulo sempre aparece.
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: _larguraValor(context, limites.maxWidth),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            valor!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              color: TatuColors.textSecondary,
                            ),
                          ),
                        ),
                        if (valorSufixo != null)
                          Text(
                            valorSufixo!,
                            style: const TextStyle(
                              fontSize: 17,
                              color: TatuColors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                if (seta) ...[
                  const SizedBox(width: 8),
                  const Icon(
                    TablerIcons.chevron_right,
                    size: 16,
                    color: TatuColors.chevron,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
