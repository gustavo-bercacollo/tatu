import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import '../../core/theme/tatu_theme.dart';
import '../../data/sugestao_servico.dart';
import 'icone_profissao.dart';

/// Peças de quando a IA não tem certeza da profissão (RN-256 a RN-260).

/// ✦ + título e a linha cinza ("Qual destes resolve?").
class PerguntaIa extends StatelessWidget {
  const PerguntaIa({super.key, required this.titulo, required this.texto});

  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          const Icon(TablerIcons.sparkles, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(titulo, style: TatuTexto.pergunta)),
        ],
      ),
      const SizedBox(height: 6),
      Text(texto, style: TatuTexto.detalhe),
    ],
  );
}

/// RN-257: cartão com as profissões possíveis; a [escolhida] ganha borda
/// e check.
class ListaPalpites extends StatelessWidget {
  const ListaPalpites({
    super.key,
    required this.palpites,
    required this.onTap,
    this.escolhida,
  });

  final List<Palpite> palpites;
  final String? escolhida;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final raio = BorderRadius.circular(TatuMedidas.raioCartao);
    return Material(
      color: TatuColors.surfaceGrouped,
      borderRadius: raio,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (i, p) in palpites.indexed) ...[
            if (i > 0)
              const Padding(
                padding: EdgeInsets.only(left: 56),
                child: Divider(height: 0.5),
              ),
            Semantics(
              button: true,
              selected: escolhida == p.servico,
              child: InkWell(
                onTap: () => onTap(p.servico),
                borderRadius: raio,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 11, 12, 11),
                  decoration: BoxDecoration(
                    borderRadius: raio,
                    border: Border.all(
                      color: escolhida == p.servico
                          ? TatuColors.action
                          : Colors.transparent,
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    children: [
                      IconeProfissaoCirculo(p.servico),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p.servico, style: TatuTexto.opcao),
                            if (p.motivo.isNotEmpty)
                              Text(p.motivo, style: TatuTexto.nota),
                          ],
                        ),
                      ),
                      if (escolhida == p.servico)
                        const CircleAvatar(
                          radius: 11,
                          backgroundColor: TatuColors.action,
                          child: Icon(
                            TablerIcons.check,
                            size: 14,
                            color: TatuColors.onAction,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Cartão com ícone, título e linha cinza (foto do problema; faz-tudo).
class CartaoOpcaoIa extends StatelessWidget {
  const CartaoOpcaoIa({
    super.key,
    required this.icone,
    required this.titulo,
    required this.texto,
    required this.onTap,
    this.contorno = false,
  });

  final Widget icone;
  final String titulo;
  final String texto;
  final VoidCallback onTap;

  /// Fundo branco com borda cinza em vez de cartão cinza.
  final bool contorno;

  @override
  Widget build(BuildContext context) => Material(
    color: contorno ? TatuColors.bg : TatuColors.surfaceGrouped,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
      side: contorno
          ? const BorderSide(color: TatuColors.contornoClaro)
          : BorderSide.none,
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            icone,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titulo, style: TatuTexto.opcao),
                  const SizedBox(height: 2),
                  Text(texto, style: TatuTexto.nota),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// RN-260: aviso vermelho e o botão "Ligar" com o número da autoridade
/// certa (193, 192, 190 ou 199).
class AvisoPerigo extends StatelessWidget {
  const AvisoPerigo({super.key, required this.risco, required this.onLigar});

  final Risco risco;
  final VoidCallback onLigar;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: TatuColors.dangerSoft,
          borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              TablerIcons.alert_triangle,
              size: 20,
              color: TatuColors.dangerTexto,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    risco.titulo,
                    style: TatuTexto.opcao.copyWith(
                      fontWeight: FontWeight.w700,
                      color: TatuColors.dangerTexto,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    risco.orientacao,
                    style: TatuTexto.corpo.copyWith(
                      color: TatuColors.dangerTexto,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: TatuMedidas.entreItens),
      OutlinedButton.icon(
        style: tatuBotaoPerigoContorno(),
        onPressed: onLigar,
        icon: const Icon(TablerIcons.phone, size: 18),
        label: Text('Ligar ${risco.numero}'),
      ),
    ],
  );
}
