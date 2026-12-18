import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../formatadores.dart';
import 'tatu_field.dart';

/// Campo de celular com a caixa "BR +55" ao lado; formata (11) 98888-7777.
class CampoCelular extends StatelessWidget {
  const CampoCelular({
    super.key,
    required this.controller,
    this.label = 'Celular',
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// Celular brasileiro: DDD + 9 + 8 dígitos. A mesma regra do servidor
  /// (`salvar_meu_celular`): antes o app aceitava quaisquer 11 números, o
  /// servidor recusava e a folha voltava a cada pedido (#266).
  static final _celular = RegExp(r'^[1-9]{2}9\d{8}$');
  static bool completo(String texto) => _celular.hasMatch(soDigitos(texto));

  /// Digitou tudo, mas não é celular.
  static bool errado(String texto) =>
      soDigitos(texto).length == 11 && !completo(texto);

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 86,
          height: TatuMedidas.alturaCampo,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: TatuColors.fill,
            borderRadius: BorderRadius.circular(TatuMedidas.raioCampo),
          ),
          child: const Text(
            'BR +55',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => TatuField(
              label: label,
              hintText: '(11) 98888-7777',
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                MascaraFormatter(moldeCelular),
              ],
              errorText: errado(controller.text)
                  ? 'Confira o número: DDD + 9 dígitos.'
                  : null,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
            ),
          ),
        ),
      ],
    );
  }
}
