import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';

/// RN-354: sublinhado da palavra errada no vermelho do Tatu.
const estiloPalavraErrada = TextStyle(
  decoration: TextDecoration.underline,
  decorationColor: TatuColors.danger,
  decorationStyle: TextDecorationStyle.wavy,
);

/// RN-354: caixinha de sugestões ao tocar na palavra sublinhada, no estilo
/// do Tatu (cartão branco arredondado, Inter, texto preto; "Excluir" em
/// vermelho), no Android e no iPhone. Usa as sugestões do corretor do
/// celular; nada sai do aparelho.
class SugestoesCorretor extends StatelessWidget {
  const SugestoesCorretor({super.key, required this.estado});

  final EditableTextState estado;

  /// Para `SpellCheckConfiguration.spellCheckSuggestionsToolbarBuilder`.
  static Widget construir(BuildContext context, EditableTextState estado) =>
      SugestoesCorretor(estado: estado);

  static const _largura = 200.0;
  static const _alturaItem = 46.0;

  @override
  Widget build(BuildContext context) {
    final itens = SpellCheckSuggestionsToolbar.buildButtonItems(estado);
    if (itens == null || itens.isEmpty) return const SizedBox.shrink();
    final anchor = SpellCheckSuggestionsToolbar.getToolbarAnchor(
      estado.contextMenuAnchors,
    );
    final mq = MediaQuery.of(context);
    const margem = CupertinoTextSelectionToolbar.kToolbarScreenPadding;
    final acima = mq.padding.top + margem;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        margem,
        acima,
        margem,
        margem + mq.viewInsets.bottom,
      ),
      child: CustomSingleChildLayout(
        delegate: SpellCheckSuggestionsToolbarLayoutDelegate(
          anchor: anchor - Offset(margem, acima),
        ),
        child: Container(
          width: _largura,
          decoration: BoxDecoration(
            color: TatuColors.bg,
            borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
            boxShadow: const [
              BoxShadow(
                color: Color(0x26000000),
                blurRadius: 24,
                offset: Offset(0, 8),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          // O toque (InkWell) precisa de um Material por baixo.
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, item) in itens.indexed) ...[
                  if (i > 0)
                    const Divider(height: 0.5, color: TatuColors.trilho),
                  _Item(item: item),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.item});

  final ContextMenuButtonItem item;

  @override
  Widget build(BuildContext context) {
    final apagar = item.type == ContextMenuButtonType.delete;
    return InkWell(
      onTap: item.onPressed,
      child: SizedBox(
        height: SugestoesCorretor._alturaItem,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              AdaptiveTextSelectionToolbar.getButtonLabel(context, item),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TatuTexto.corpo.copyWith(
                color: apagar ? TatuColors.danger : TatuColors.textPrimary,
                fontWeight: apagar ? FontWeight.w400 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
