import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';

/// Um item do menu de contexto.
@immutable
class ItemMenuContexto<T> {
  const ItemMenuContexto(this.valor, this.icone, this.texto, {this.cor});

  final T valor;
  final IconData icone;
  final String texto;
  final Color? cor;
}

/// Menu ao segurar um item (ex.: uma conversa, RN-208): a tela escurece,
/// o item fica em destaque no mesmo lugar ([destaque], na posição de
/// [alvo]) e as opções abrem logo abaixo (ou acima, sem espaço).
/// [iconeADireita]: texto à esquerda e ícone à direita (ex.: conversa do
/// Tatu, RN-326).
Future<T?> mostrarMenuContexto<T>(
  BuildContext context, {
  required GlobalKey alvo,
  required Widget destaque,
  required List<ItemMenuContexto<T>> itens,
  bool iconeADireita = false,
}) {
  final caixa = alvo.currentContext?.findRenderObject() as RenderBox?;
  final rect = caixa == null
      ? Rect.zero
      : caixa.localToGlobal(Offset.zero) & caixa.size;
  final alturaMenu = TatuMedidas.alturaLinha * itens.length;
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Fechar',
    barrierColor: TatuColors.scrim,
    transitionDuration: const Duration(milliseconds: 150),
    pageBuilder: (ctx, _, _) {
      final altura = MediaQuery.sizeOf(ctx).height;
      final embaixo = rect.bottom + 10 + alturaMenu < altura - 24;
      return Stack(
        children: [
          Positioned.fromRect(
            rect: rect,
            child: IgnorePointer(
              child: Material(
                color: TatuColors.bg,
                borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
                clipBehavior: Clip.antiAlias,
                child: destaque,
              ),
            ),
          ),
          Positioned(
            left: rect.left + TatuMedidas.margem / 2,
            top: embaixo ? rect.bottom + 10 : null,
            bottom: embaixo ? null : altura - rect.top + 10,
            child: _Menu<T>(
              itens: itens,
              iconeADireita: iconeADireita,
              onEscolher: (v) => Navigator.of(ctx).pop(v),
            ),
          ),
        ],
      );
    },
  );
}

class _Menu<T> extends StatelessWidget {
  const _Menu({
    required this.itens,
    required this.onEscolher,
    this.iconeADireita = false,
  });

  final List<ItemMenuContexto<T>> itens;
  final ValueChanged<T> onEscolher;
  final bool iconeADireita;

  static const largura = 250.0;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: TatuColors.bg,
      borderRadius: BorderRadius.circular(TatuMedidas.raioCaixa),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: largura,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, it) in itens.indexed) ...[
              if (i > 0)
                const Divider(
                  height: 0.5,
                  thickness: 0.5,
                  color: TatuColors.tabBarLine,
                ),
              InkWell(
                onTap: () => onEscolher(it.valor),
                child: SizedBox(
                  height: TatuMedidas.alturaLinha,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        if (!iconeADireita) ...[
                          Icon(
                            it.icone,
                            size: 18,
                            color: it.cor ?? TatuColors.textPrimary,
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: Text(
                            it.texto,
                            style: TextStyle(
                              fontSize: 16,
                              color: it.cor ?? TatuColors.textPrimary,
                            ),
                          ),
                        ),
                        if (iconeADireita) ...[
                          const SizedBox(width: 12),
                          Icon(
                            it.icone,
                            size: 18,
                            color: it.cor ?? TatuColors.textPrimary,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// RN-319: botão ⋯ (círculo cinza) no canto direito do topo do chat.
/// Passe [chave] para o menu abrir logo abaixo dele.
class BotaoMais extends StatelessWidget {
  const BotaoMais({
    super.key,
    required this.onTap,
    this.rotulo = 'Opções da conversa',
  });

  final VoidCallback onTap;
  final String rotulo;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: rotulo,
    child: Material(
      color: TatuColors.surfaceGrouped,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: const SizedBox.square(
          dimension: TatuMedidas.botaoTopo,
          child: Icon(
            TablerIcons.dots,
            size: 20,
            color: TatuColors.textPrimary,
          ),
        ),
      ),
    ),
  );
}

/// RN-319: menu suspenso que abre logo abaixo de [alvo] (o ⋯), alinhado
/// à direita. Itens com o texto à esquerda e o ícone à direita; os
/// [grupos] ficam separados por uma faixa cinza.
Future<T?> mostrarMenuSuspenso<T>(
  BuildContext context, {
  required GlobalKey alvo,
  required List<List<ItemMenuContexto<T>>> grupos,
}) {
  final caixa = alvo.currentContext?.findRenderObject() as RenderBox?;
  final rect = caixa == null
      ? Rect.zero
      : caixa.localToGlobal(Offset.zero) & caixa.size;
  final visiveis = [
    for (final g in grupos)
      if (g.isNotEmpty) g,
  ];
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Fechar',
    barrierColor: TatuColors.scrimLeve,
    transitionDuration: const Duration(milliseconds: 150),
    pageBuilder: (ctx, _, _) {
      final largura = MediaQuery.sizeOf(ctx).width;
      return Stack(
        children: [
          Positioned(
            right: largura - rect.right,
            top: rect.bottom + 10,
            child: _MenuSuspenso<T>(
              grupos: visiveis,
              onEscolher: (v) => Navigator.of(ctx).pop(v),
            ),
          ),
        ],
      );
    },
  );
}

class _MenuSuspenso<T> extends StatelessWidget {
  const _MenuSuspenso({required this.grupos, required this.onEscolher});

  final List<List<ItemMenuContexto<T>>> grupos;
  final ValueChanged<T> onEscolher;

  @override
  Widget build(BuildContext context) => Material(
    color: TatuColors.bg,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(TatuMedidas.raioCampo),
      side: const BorderSide(color: TatuColors.trilho),
    ),
    clipBehavior: Clip.antiAlias,
    child: SizedBox(
      width: TatuMedidas.larguraMenu,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (g, itens) in grupos.indexed) ...[
            if (g > 0)
              const ColoredBox(
                color: TatuColors.surfaceGrouped,
                child: SizedBox(
                  height: TatuMedidas.separadorMenu,
                  width: double.infinity,
                ),
              ),
            for (final (i, it) in itens.indexed) ...[
              if (i > 0)
                const Divider(
                  height: 0.5,
                  thickness: 0.5,
                  color: TatuColors.trilho,
                ),
              InkWell(
                onTap: () => onEscolher(it.valor),
                child: SizedBox(
                  height: TatuMedidas.alturaOpcaoLista,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            it.texto,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: it.cor ?? TatuColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Icon(
                          it.icone,
                          size: 20,
                          color: it.cor ?? TatuColors.textPrimary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    ),
  );
}
