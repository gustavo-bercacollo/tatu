import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';

/// Selo azul de verificado: um desenho só no app inteiro (Tatu,
/// profissionais e clientes). Nunca usar outro ícone para isso.
class SeloVerificado extends StatelessWidget {
  const SeloVerificado({super.key, this.tamanho = 18});

  final double tamanho;

  @override
  Widget build(BuildContext context) => Icon(
    TablerIcons.rosette_discount_check_filled,
    size: tamanho,
    color: TatuColors.verified,
    semanticLabel: 'Verificado',
  );
}
