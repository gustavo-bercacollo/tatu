import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_texto.dart';
import 'grupo_cartao.dart';
import 'linha_do_tempo.dart';

/// RN-326: link "na hora certa" (no máximo um por tela): brilho, texto em
/// negrito e seta. Abre o artigo da dica direto.
class LinkDica extends StatelessWidget {
  const LinkDica(this.texto, {super.key, required this.onTap});

  final String texto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              TablerIcons.sparkles,
              size: 16,
              color: TatuColors.textPrimary,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                texto,
                style: TatuTexto.nota.copyWith(
                  fontWeight: FontWeight.w600,
                  color: TatuColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              TablerIcons.chevron_right,
              size: 14,
              color: TatuColors.chevron,
            ),
          ],
        ),
      ),
    ),
  );
}

/// RN-326: card de dica nas telas vazias ("Primeiro pedido?"). [cinza]
/// quando fica dentro de um painel branco (Início do profissional).
class CartaoDica extends StatelessWidget {
  const CartaoDica({
    super.key,
    required this.titulo,
    required this.detalhe,
    required this.onTap,
    this.cinza = false,
  });

  final String titulo;
  final String detalhe;
  final VoidCallback onTap;
  final bool cinza;

  @override
  Widget build(BuildContext context) => CartaoAcao(
    icone: IconeCirculo(
      TablerIcons.sparkles,
      fundo: cinza ? TatuColors.bg : TatuColors.fill,
    ),
    titulo: titulo,
    detalhe: detalhe,
    fundo: cinza ? TatuColors.surfaceGrouped : TatuColors.bg,
    onTap: onTap,
  );
}

/// RN-326: selo verde "Novo" (linha "Dicas Tatu" nos primeiros 7 dias).
class SeloNovo extends StatelessWidget {
  const SeloNovo({super.key});

  @override
  Widget build(BuildContext context) => const SeloVerde('Novo', pequeno: true);
}
