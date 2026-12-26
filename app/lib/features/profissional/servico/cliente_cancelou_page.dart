import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/atendimento_profissional.dart';
import '../../../data/profissional.dart';
import '../../../shared/formatadores.dart';
import '../../../shared/widgets/tela_permissao.dart';

/// 23d · RN-321: o cliente cancelou com o profissional a caminho. Tela
/// cheia com quanto ele recebe (o deslocamento, sem taxa do Tatu,
/// RN-250), "Não conta contra você. Você continua online." e um botão só.
class ClienteCancelouPage extends StatelessWidget {
  const ClienteCancelouPage({super.key, required this.cancelamento});

  final ClienteCancelou cancelamento;

  @override
  Widget build(BuildContext context) {
    final x = cancelamento;
    final km = x.km;
    return TelaPermissao(
      voltar: false,
      icone: const IconePermissao(TablerIcons.x),
      titulo: '${x.feminino ? 'A' : 'O'} ${x.primeiroNome} cancelou',
      texto: x.distancia
          ? 'Pode parar o trabalho.'
          : 'Pode parar o deslocamento.',
      principal: 'Voltar ao início',
      onPrincipal: () => Navigator.of(context).popUntil((r) => r.isFirst),
      extra: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: TatuColors.surfaceGrouped,
              borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Você recebe', style: TatuTexto.nota),
                const SizedBox(height: 4),
                Text(
                  reais(x.recebe),
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.6,
                    color: TatuColors.onlineTexto,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  x.distancia
                      ? (x.recebe > 0
                            ? 'O sinal, já sem a taxa do Tatu'
                            : 'O sinal voltou para o cliente')
                      : x.recebe > 0 && km != null
                      ? 'Deslocamento de ${km.round()} km · sem taxa do Tatu'
                      : 'Dentro do tempo grátis para cancelar',
                  style: TatuTexto.nota,
                ),
              ],
            ),
          ),
          const SizedBox(height: TatuMedidas.entreItens + 8),
          Text(
            'Não conta contra você.'
            '${profissional.online ? ' Você continua online.' : ''}',
            textAlign: TextAlign.center,
            style: TatuTexto.nota,
          ),
        ],
      ),
    );
  }
}
