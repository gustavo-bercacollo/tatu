import 'package:flutter/material.dart';

import '../../../data/prazos.dart';
import '../../../data/profissional.dart';
import '../../../shared/formatadores.dart';
import '../cadastro/pix_page.dart';

/// Para onde vai o dinheiro do serviço (RN-35). Sem chave Pix, ele espera
/// a pessoa cadastrar, e o toque abre a tela do Pix (RN-277).
class FrasePix extends StatelessWidget {
  const FrasePix(
    this.liquido, {
    super.key,
    this.complemento = '',
    required this.style,
    this.textAlign,
  });

  final double liquido;

  /// Depois de "em 24 horas" (ex.: " (taxa de 10%).").
  final String complemento;
  final TextStyle style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: profissional,
    builder: (context, _) {
      if (profissional.temPix || profissional.soGuardado) {
        return Text(
          '${reais(liquido)} no seu Pix em '
          '${Prazos.repasse.inHours} horas$complemento',
          textAlign: textAlign,
          style: style,
        );
      }
      return Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () =>
              Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const PixPage())),
          child: Text(
            '${reais(liquido)} esperando por você. Cadastre onde receber.',
            textAlign: textAlign,
            style: style,
          ),
        ),
      );
    },
  );
}
