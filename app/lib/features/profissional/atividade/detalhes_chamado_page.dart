import 'package:flutter/material.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_theme.dart';
import '../../../data/ajuda.dart';
import '../../../data/ganhos.dart';
import '../../../data/profissional.dart' show taxaTatu;
import '../../../data/servico_profissional.dart';
import '../../../shared/formatadores.dart';
import '../../../shared/widgets/detalhe_pedido.dart';
import '../../../shared/widgets/grupo_cartao.dart';
import '../../../shared/widgets/linha_do_tempo.dart';
import '../../../shared/widgets/tela_interna.dart';
import '../../entrada/retorno_ligado.dart' show LinhaRetornoAcabou;
import '../../cliente/ajuda/ajuda_page.dart';
import '../../cliente/mensagens/cartao_valor.dart' show horaMinuto;
import '../servico/avaliar_cliente_page.dart';
import '../../../data/conversas_profissional.dart';

/// 29b · RN-324: selo da linha de Concluídos: "Pago" e "Deslocamento"
/// (verdes), "Aguardando" (laranja) ou "Cancelado" (cinza).
class SeloGanho extends StatelessWidget {
  const SeloGanho(this.situacao, {super.key});

  final SituacaoGanho situacao;

  @override
  Widget build(BuildContext context) => switch (situacao) {
    SituacaoGanho.aguardando => const SeloVerde(
      'Aguardando',
      aviso: true,
      pequeno: true,
    ),
    SituacaoGanho.pago => const SeloVerde('Pago', pequeno: true),
    SituacaoGanho.deslocamento => const SeloVerde(
      'Deslocamento',
      pequeno: true,
    ),
    SituacaoGanho.cancelado => const SeloVerde(
      'Cancelado',
      cinza: true,
      pequeno: true,
    ),
  };
}

/// 29c/29d · RN-324: "Detalhes do chamado". Foto e nome, "O que
/// aconteceu", serviços, gorjetas (100% suas) ou deslocamento, taxa do
/// Tatu e "Recebido" ou "A receber" em verde, com a data do Pix (e "não
/// conta contra você" no cancelado). Botões: "Avaliar cliente" (só se não
/// avaliou e houve serviço) e "Preciso de ajuda com este chamado".
class DetalhesChamadoPage extends StatelessWidget {
  const DetalhesChamadoPage({super.key, required this.servico});

  final ServicoFeito servico;

  @override
  Widget build(BuildContext context) {
    final s = servico;
    final recebido = s.pix != null;
    final km = s.km;
    final nota = [
      if (s.situacao == SituacaoGanho.cancelado)
        'Sem custo para o cliente'
      else if (recebido)
        'No Pix de ${s.pix}'
      else
        'Vai no próximo Pix',
      // RN-321: cancelamento do cliente não conta contra o profissional.
      if (s.cancelado && !s.canceladoPorMim) 'não conta contra você',
    ].join(' · ');
    return TelaInterna(
      titulo: 'Detalhes do chamado',
      fundoCinza: true,
      corpo: ListView(
        padding: const EdgeInsets.symmetric(vertical: TatuMedidas.entreSecoes),
        children: [
          CartaoPessoaPedido(
            nome: s.cliente,
            foto: s.foto ?? conversasProfissional.fotoDe(s.cliente),
            detalhe: '${s.profissao} · ${s.quando}',
          ),
          // RN-324: "Retorno resolvido em 11 nov ›".
          LinhaRetornoAcabou(pedido: s.id, cartao: true),
          SecaoOQueAconteceu(
            etapas: [for (final e in s.etapas) (e.texto, horaMinuto(e.em))],
            fim: s.cancelado ? FimHistorico.cancelado : FimHistorico.pago,
          ),
          const SizedBox(height: TatuMedidas.entreItens + 4),
          GrupoCartao(
            nota: nota,
            linhas: [
              LinhaRotuloValor(
                rotulo: s.soVisita
                    ? 'Visita'
                    : s.soSinal
                    ? 'Sinal'
                    : 'Serviços',
                valor: reais(s.servicos),
                riscado: s.cancelado,
                compacta: true,
              ),
              if (s.situacao == SituacaoGanho.deslocamento)
                LinhaRotuloValor(
                  rotulo: km == null
                      ? 'Deslocamento'
                      : 'Deslocamento · ${km.round()} km',
                  valor: reais(s.valor),
                  compacta: true,
                )
              else if (!s.cancelado && !s.soVisita && !s.soSinal)
                // RN-141/RN-143: gorjeta sem taxa.
                LinhaRotuloValor(
                  rotulo: 'Gorjetas (100% suas)',
                  valor: reais(s.gorjeta),
                  compacta: true,
                ),
              LinhaRotuloValor(
                rotulo: s.cancelado
                    ? 'Taxa do Tatu'
                    : 'Taxa do Tatu (${(taxaTatu * 100).round()}%)',
                valor: s.taxa == 0 ? reais(0) : '− ${reais(s.taxa)}',
                compacta: true,
              ),
              LinhaRotuloValor(
                rotulo: recebido ? 'Recebido' : 'A receber',
                valor: reais(s.recebido),
                destaque: true,
                compacta: true,
                corValor: TatuColors.onlineTexto,
              ),
            ],
          ),
        ],
      ),
      rodape: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!s.avaliado && !s.cancelado) ...[
            FilledButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AvaliarClientePage(
                    idPedido: s.id,
                    foto: s.foto,
                    servico: ServicoAceito(
                      cliente: s.cliente,
                      feminino: s.feminino,
                      valor: s.servicos,
                      visita: 0,
                    ),
                    liquido: s.recebido,
                  ),
                ),
              ),
              child: const Text('Avaliar cliente'),
            ),
            const SizedBox(height: 10),
          ],
          FilledButton(
            style: tatuBotaoSecundario(),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const AjudaPage(conteudo: conteudoProfissional),
              ),
            ),
            child: const Text('Preciso de ajuda com este chamado'),
          ),
        ],
      ),
    );
  }
}
