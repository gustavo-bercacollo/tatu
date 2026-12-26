import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../shared/formatadores.dart';
import '../../../shared/widgets/abas_cliente.dart';
import '../../../shared/widgets/tela_permissao.dart';
import '../abas.dart';

/// Pedido cancelado: profissional avisado, nada cobrado.
class PedidoCanceladoPage extends StatelessWidget {
  const PedidoCanceladoPage({
    super.key,
    required this.profissional,
    this.cobrado = 0,
    this.sinal = 0,
    this.sinalVolta = false,
    this.pago = 0,
    this.feminino = true,
  });

  final bool feminino;

  /// Primeiro nome de quem foi avisado.
  final String profissional;

  /// RN-252: deslocamento cobrado ao cancelar com ela a caminho.
  final double cobrado;

  /// RN-103: à distância, o sinal e se ele voltou.
  final double sinal;
  final bool sinalVolta;

  /// #451: o que ele já tinha pago no Pix (0 = cartão): o que não é do
  /// profissional volta.
  final double pago;

  String get _sinal {
    final valor = reaisInteiros(sinal);
    if (sinalVolta) {
      return pago > 0
          ? 'Os ${reaisInteiros(pago)} do Pix voltam para você.'
          : 'O sinal de $valor volta para você.';
    }
    return 'O sinal de $valor ficou com ${feminino ? 'ela' : 'ele'}. '
        '${pago > 0 ? 'Os outros ${reaisInteiros(pago - sinal)} voltam para você.' : 'O resto não é cobrado.'}';
  }

  @override
  Widget build(BuildContext context) {
    return TelaPermissao(
      voltar: false,
      icone: const IconePermissao(TablerIcons.x, cor: TatuColors.textPrimary),
      titulo: 'Pedido cancelado',
      texto: sinal > 0
          ? '${feminino ? 'A' : 'O'} $profissional foi ${feminino ? 'avisada' : 'avisado'}.\n'
                '$_sinal'
          : cobrado > 0
          ? '${feminino ? 'A' : 'O'} $profissional foi ${feminino ? 'avisada' : 'avisado'}.\nCobramos ${reais(cobrado)} de '
                'deslocamento; o resto foi liberado no seu cartão.'
          : '${feminino ? 'A' : 'O'} $profissional foi ${feminino ? 'avisada' : 'avisado'}.\nNada foi cobrado.',
      principal: 'Pedir outro serviço',
      onPrincipal: () => irParaAba(context, AbaCliente.inicio),
      alternativa: 'Voltar para Atividade',
      onAlternativa: () => Navigator.of(context).pop(),
    );
  }
}
