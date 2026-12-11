import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import '../../data/deslocamento.dart';
import '../formatadores.dart';
import '../campo_texto.dart';

/// Campo de valor em reais grande, com rótulo cinza em cima, fundo cinza e
/// contorno preto (ex.: "Total (visita + serviço)", "Sua proposta por
/// visita").
class CampoValorGrande extends StatelessWidget {
  const CampoValorGrande({
    super.key,
    required this.rotulo,
    required this.controller,
    required this.onChanged,
    this.autofocus = true,
    this.erro = false,
  });

  final String rotulo;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final bool autofocus;

  /// RN-254: contorno vermelho (abaixo do valor mínimo).
  final bool erro;

  static const _estilo = TextStyle(
    fontSize: 30,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.6,
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: TatuColors.fill,
        borderRadius: BorderRadius.circular(TatuMedidas.raioCampo),
        border: Border.all(
          color: erro ? TatuColors.danger : TatuColors.textPrimary,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(rotulo, style: TatuTexto.nota),
          TextField(
            controller: controller,
            // RN-354: dado, sem correção.
            spellCheckConfiguration: CampoTexto.dado.correcao,
            autocorrect: CampoTexto.dado.autocorrige,
            enableSuggestions: CampoTexto.dado.sugestoes,
            autofocus: autofocus,
            keyboardType: TextInputType.number,
            inputFormatters: [ReaisFormatter()],
            onChanged: onChanged,
            cursorColor: TatuColors.textPrimary,
            style: _estilo,
            decoration: InputDecoration.collapsed(
              hintText: 'R\$ 0',
              hintStyle: _estilo.copyWith(color: TatuColors.textDisabled),
            ),
          ),
        ],
      ),
    );
  }
}

/// RN-254: "⚠ O valor mínimo no Tatu é R$ 30,00." em vermelho.
class AvisoValorMinimo extends StatelessWidget {
  const AvisoValorMinimo({super.key});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Icon(
        TablerIcons.alert_triangle,
        size: 18,
        color: TatuColors.danger,
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          RegrasDeslocamento.textoMinimo,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: TatuColors.danger,
          ),
        ),
      ),
    ],
  );
}
