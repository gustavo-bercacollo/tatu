import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_theme.dart';
import '../../../data/ajuda.dart';
import '../../../data/pedidos.dart';
import '../../../shared/formatadores.dart';
import '../../../shared/widgets/anexo_chat.dart' show abrirDocumento;
import '../../../shared/widgets/detalhe_pedido.dart';
import '../../../shared/widgets/grupo_cartao.dart';
import '../../../shared/widgets/linha_do_tempo.dart';
import '../../../shared/widgets/tela_interna.dart';
import '../ajuda/chat_suporte_page.dart';
import '../mensagens/cartao_valor.dart' show horaMinuto;
import '../retorno/o_que_deu_errado_page.dart' show CartaoAlgoErrado;
import 'pedir_de_novo_sheet.dart';

/// "O que aconteceu" com as horas ("09:41").
List<(String, String)> _etapas(PedidoConcluido p) => [
  for (final e in p.etapas) (e.texto, horaMinuto(e.em)),
];

/// 143/143b · RN-323: pedido concluído. Foto, nome e sua avaliação; logo
/// abaixo, o "Algo errado" (verde nas primeiras 24 h, "O problema
/// voltou?" depois, RN-45); "O que aconteceu", endereço, pagamento e
/// total.
class PedidoConcluidoPage extends StatelessWidget {
  const PedidoConcluidoPage({super.key, required this.pedido});

  final PedidoConcluido pedido;

  @override
  Widget build(BuildContext context) {
    final p = pedido;
    return TelaInterna(
      titulo: 'Pedido concluído',
      fundoCinza: true,
      corpo: ListView(
        padding: const EdgeInsets.symmetric(vertical: TatuMedidas.entreSecoes),
        children: [
          CartaoPessoaPedido(
            nome: p.profissional,
            foto: p.foto,
            detalhe: '${p.profissao} · ${p.dia}, ${p.hora}',
            avaliacao: p.avaliacao,
          ),
          // RN-45/RN-323: "Pagamento protegido" ou "Algo deu errado?".
          CartaoAlgoErrado(pedido: p),
          SecaoOQueAconteceu(etapas: _etapas(p), fim: FimHistorico.pago),
          // RN-96: os arquivos da entrega à distância.
          for (final a in p.entregas) ...[
            const SizedBox(height: TatuMedidas.entreItens + 4),
            CartaoAcao(
              icone: const Icon(TablerIcons.file_text, size: 22),
              titulo: a.nome,
              detalhe: 'Entrega ${a.numero} · ${a.detalhe}',
              onTap: () => abrirDocumento(context, 'entregas', a.caminho),
            ),
          ],
          const SizedBox(height: TatuMedidas.entreItens + 4),
          GrupoCartao(
            linhas: [
              LinhaRotuloValor(
                rotulo: 'Endereço',
                valor: p.endereco,
                compacta: true,
              ),
              if (p.pagamento.isNotEmpty)
                LinhaRotuloValor(
                  rotulo: 'Pagamento',
                  valor: p.pagamento,
                  compacta: true,
                ),
              if (p.devolvido > 0)
                LinhaRotuloValor(
                  rotulo: 'Voltou para você',
                  valor: reais(p.devolvido),
                  compacta: true,
                ),
              LinhaRotuloValor(
                rotulo: 'Total',
                valor: p.valor,
                destaque: true,
                compacta: true,
              ),
            ],
          ),
        ],
      ),
      rodape: _Botoes(pedido: p),
    );
  }
}

/// 142 · RN-322: pedido cancelado. "O que aconteceu" até "Você cancelou",
/// serviço riscado, deslocamento (se houve), pagamento e total. Sem
/// "Algo errado": não houve serviço.
class PedidoCanceladoDetalhePage extends StatelessWidget {
  const PedidoCanceladoDetalhePage({super.key, required this.pedido});

  final PedidoConcluido pedido;

  @override
  Widget build(BuildContext context) {
    final p = pedido;
    final km = p.kmDeslocamento;
    return TelaInterna(
      titulo: 'Pedido cancelado',
      fundoCinza: true,
      corpo: ListView(
        padding: const EdgeInsets.symmetric(vertical: TatuMedidas.entreSecoes),
        children: [
          CartaoPessoaPedido(
            nome: p.profissional,
            foto: p.foto,
            detalhe: '${p.profissao} · ${p.dia}, ${p.hora}',
          ),
          SecaoOQueAconteceu(etapas: _etapas(p), fim: FimHistorico.cancelado),
          const SizedBox(height: TatuMedidas.entreItens + 4),
          GrupoCartao(
            linhas: [
              if (p.valor.isNotEmpty)
                LinhaRotuloValor(
                  rotulo: 'Serviço',
                  valor: p.valor,
                  riscado: true,
                  compacta: true,
                ),
              if (p.deslocamento > 0)
                LinhaRotuloValor(
                  rotulo: km == null
                      ? 'Deslocamento'
                      : 'Deslocamento · ${km.round()} km',
                  valor: reais(p.deslocamento),
                  compacta: true,
                ),
              // RN-103: à distância, o sinal ficou com o profissional.
              if (p.sinalPago > 0)
                LinhaRotuloValor(
                  rotulo: 'Sinal',
                  valor: reais(p.sinalPago),
                  compacta: true,
                ),
              // RN-33: não houve serviço; a visita combinada foi cobrada.
              if (p.visitaCobrada > 0)
                LinhaRotuloValor(
                  rotulo: 'Visita',
                  valor: reais(p.visitaCobrada),
                  compacta: true,
                ),
              if (p.cobrado && p.pagamento.isNotEmpty)
                LinhaRotuloValor(
                  rotulo: 'Pagamento',
                  valor: p.pagamento,
                  compacta: true,
                ),
              LinhaRotuloValor(
                rotulo: 'Total',
                valor: p.totalCobrado,
                destaque: true,
                compacta: true,
              ),
            ],
          ),
        ],
      ),
      rodape: _Botoes(pedido: p),
    );
  }
}

/// "Pedir de novo" e "Preciso de ajuda com este pedido".
class _Botoes extends StatelessWidget {
  const _Botoes({required this.pedido});

  final PedidoConcluido pedido;

  @override
  Widget build(BuildContext context) {
    final p = pedido;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          // RN-176: abre o pedido já preenchido (mesma pessoa ou qualquer).
          onPressed: () => abrirPedirDeNovo(context, p),
          child: const Text('Pedir de novo'),
        ),
        const SizedBox(height: 10),
        FilledButton(
          style: tatuBotaoSecundario(),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ChatSuportePage(
                pedido: PedidoRecente(
                  servico: p.servico,
                  profissional: p.primeiroNome,
                  resumo: p.descricao,
                  descricao: p.descricao,
                  quando: p.dia,
                ),
              ),
            ),
          ),
          child: const Text('Preciso de ajuda com este pedido'),
        ),
      ],
    );
  }
}
