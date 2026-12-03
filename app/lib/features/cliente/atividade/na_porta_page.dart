import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/ajuda.dart';
import '../../../data/deslocamento.dart';
import '../../../data/pedidos.dart';
import '../../../data/prazos.dart';
import '../../../shared/formatadores.dart';
import '../../../shared/widgets/abas_cliente.dart';
import '../../../shared/widgets/tela_permissao.dart';
import '../abas.dart';
import '../ajuda/abrir_ajuda.dart';

/// Abre "Você não estava no local" no lugar da tela atual (RN-81).
void mostrarAusencia(BuildContext context) {
  final p = pedidos.ausente;
  if (p == null) return;
  pedidos.consumirAusente();
  Navigator.of(context).pushReplacement(
    MaterialPageRoute(builder: (_) => VoceNaoEstavaPage(pedido: p)),
  );
}

/// C95 · D04 · O cliente não apareceu: o profissional esperou e encerrou
/// o chamado. RN-81/RN-250: só a taxa de deslocamento é cobrada (base +
/// km); o resto da reserva é liberado no cartão na hora. A visita e o
/// serviço não são cobrados.
class VoceNaoEstavaPage extends StatelessWidget {
  const VoceNaoEstavaPage({super.key, required this.pedido});

  final PedidoAndamento pedido;

  @override
  Widget build(BuildContext context) {
    final p = pedido;
    final d = Deslocamento(km: p.km, visita: p.visita);
    final reservado = lerReais(p.valor);
    final liberado = reservado - d.valor < 0 ? 0.0 : reservado - d.valor;
    final daVisita = d.valor < RegrasDeslocamento.taxa(p.km);
    return TelaPermissao(
      voltar: false,
      aviso: true,
      icone: const Icon(
        TablerIcons.clock,
        size: 40,
        color: TatuColors.warningTexto,
      ),
      titulo: 'Você não estava no local',
      texto:
          '${p.artigoNome} esperou ${Prazos.esperaCliente.inMinutes} min na '
          'porta.',
      extra: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            decoration: BoxDecoration(
              color: TatuColors.surfaceGrouped,
              borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
            ),
            child: Column(
              children: [
                if (daVisita)
                  _Linha('Visita (menor que o deslocamento)', reais(d.valor))
                else ...[
                  _Linha('Base', reais(d.base)),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  _Linha('${d.kmCobrados} km até você', reais(d.porKm)),
                ],
                const Divider(height: 1, indent: 16, endIndent: 16),
                _Linha('Deslocamento cobrado', reais(d.valor), forte: true),
                const Divider(height: 1, indent: 16, endIndent: 16),
                _Linha('Liberado no seu cartão', reais(liberado), verde: true),
              ],
            ),
          ),
          const SizedBox(height: TatuMedidas.entreItens + 4),
          const Text(
            'O serviço e a visita não foram cobrados.',
            style: TatuTexto.nota,
          ),
        ],
      ),
      principal: 'Pedir de novo',
      onPrincipal: () => irParaAba(context, AbaCliente.inicio),
      // RN-81: discordou? Avisa o suporte em até 24 h (RN-108).
      link: 'Algo errado? Fale com a gente',
      onLink: () => abrirSuporte(context, conteudoCliente),
    );
  }
}

/// Uma linha da conta do deslocamento.
class _Linha extends StatelessWidget {
  const _Linha(
    this.rotulo,
    this.valor, {
    this.forte = false,
    this.verde = false,
  });

  final String rotulo;
  final String valor;
  final bool forte;
  final bool verde;

  @override
  Widget build(BuildContext context) {
    final cor = verde
        ? TatuColors.onlineTexto
        : forte
        ? TatuColors.textPrimary
        : TatuColors.textSecondary;
    return SizedBox(
      height: TatuMedidas.alturaLinha - 4,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Expanded(
              child: Text(
                rotulo,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: forte ? FontWeight.w600 : FontWeight.w400,
                  color: cor,
                ),
              ),
            ),
            Text(
              valor,
              style: TextStyle(
                fontSize: 16,
                fontWeight: forte || verde ? FontWeight.w700 : FontWeight.w400,
                color: verde ? TatuColors.onlineTexto : TatuColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
