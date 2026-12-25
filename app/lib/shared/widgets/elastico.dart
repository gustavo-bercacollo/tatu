import 'package:flutter/material.dart';

import 'abas_deslizantes.dart';

/// #433: a tela reage ao dedo mesmo quando o conteúdo cabe inteiro nela.
/// Os elementos dão uma esticadinha suave e voltam, igual à aba Mensagens
/// (é o mesmo efeito do Android); a página não sai do lugar nem abre espaço
/// em branco. Se não couber, rola normalmente.
class Elastico extends StatelessWidget {
  const Elastico({
    super.key,
    this.padding,
    this.encher = false,
    required this.child,
  });

  final EdgeInsetsGeometry? padding;

  /// O conteúdo ocupa a altura toda (para `Spacer` e centralizar).
  final bool encher;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final emPe = _Estica(
        direcao: AxisDirection.down,
        padding: padding,
        child: encher
            ? ConstrainedBox(
                constraints: BoxConstraints(minHeight: c.maxHeight),
                child: IntrinsicHeight(child: child),
              )
            : child,
      );
      // Nas abas que trocam deslizando, o lado é da troca de aba.
      if (context.findAncestorWidgetOfExactType<AbasDeslizantes>() != null) {
        return emPe;
      }
      return _Estica(
        direcao: AxisDirection.right,
        // Ocupa só a largura da tela: não há para onde rolar, só estica.
        child: SizedBox(width: c.maxWidth, height: c.maxHeight, child: emPe),
      );
    },
  );
}

class _Estica extends StatelessWidget {
  const _Estica({required this.direcao, this.padding, required this.child});

  final AxisDirection direcao;
  final EdgeInsetsGeometry? padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => StretchingOverscrollIndicator(
    axisDirection: direcao,
    child: ScrollConfiguration(
      // Só o nosso efeito: sem o do celular por cima.
      behavior: ScrollConfiguration.of(context)
          .copyWith(overscroll: false, scrollbars: false),
      child: SingleChildScrollView(
        scrollDirection: axisDirectionToAxis(direcao),
        padding: padding,
        // Clamping também no iPhone: lá o padrão move a página inteira.
        physics: const AlwaysScrollableScrollPhysics(
          parent: ClampingScrollPhysics(),
        ),
        child: child,
      ),
    ),
  );
}
