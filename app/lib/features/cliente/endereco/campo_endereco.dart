import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/enderecos.dart';
import '../../../shared/campo_texto.dart';

/// RN-274: "Endereço do serviço" no cadastro: rua e número vindos do GPS
/// (nunca "Localização atual"), bairro e cidade embaixo, "Alterar" à
/// direita (abre a folha da RN-327) e o complemento opcional logo abaixo,
/// no mesmo bloco. Sem rua (o GPS não achou), "Confirme o endereço".
class CampoEndereco extends StatelessWidget {
  const CampoEndereco({
    super.key,
    required this.endereco,
    required this.complemento,
    required this.onAlterar,
  });

  /// Nulo ou sem rua = ainda falta confirmar.
  final Endereco? endereco;
  final TextEditingController complemento;
  final VoidCallback onAlterar;

  /// O endereço já tem rua e número.
  static bool pronto(Endereco? e) => e != null && e.rua.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final e = endereco;
    final ok = pronto(e);
    final embaixo = ok
        ? [e!.bairro, e.cidade].where((x) => x.isNotEmpty).join(' · ')
        : 'Toque para escolher onde vai ser';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Endereço do serviço', style: TatuTexto.nota),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: TatuColors.fill,
            borderRadius: BorderRadius.circular(TatuMedidas.raioCampo),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: onAlterar,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      Icon(
                        TablerIcons.map_pin,
                        size: 20,
                        color: ok
                            ? TatuColors.textPrimary
                            : TatuColors.warningTexto,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ok ? e!.rua : 'Confirme o endereço',
                              overflow: TextOverflow.ellipsis,
                              style: TatuTexto.opcao,
                            ),
                            if (embaixo.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                embaixo,
                                overflow: TextOverflow.ellipsis,
                                style: TatuTexto.nota,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        ok ? 'Alterar' : 'Confirmar',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1, color: TatuColors.hairline),
              TextField(
                controller: complemento,
                // RN-354: dado, sem correção.
                spellCheckConfiguration: CampoTexto.dado.correcao,
                autocorrect: CampoTexto.dado.autocorrige,
                enableSuggestions: CampoTexto.dado.sugestoes,
                textCapitalization: TextCapitalization.sentences,
                cursorColor: TatuColors.textPrimary,
                style: TatuTexto.opcao.copyWith(fontWeight: FontWeight.w400),
                decoration: const InputDecoration(
                  isCollapsed: true,
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 14),
                  hintText: 'Apto, bloco ou referência (opcional)',
                  hintStyle: TextStyle(color: TatuColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
