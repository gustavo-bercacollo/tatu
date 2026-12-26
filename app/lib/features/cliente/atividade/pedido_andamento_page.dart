import '../../../data/aviso_mensagem.dart';
import '../retorno/o_que_deu_errado_page.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/conversas.dart';
import '../../../data/pedido_servidor.dart' show pedidoEmConversa;
import '../../../data/pedidos.dart';
import '../../../data/plano_fixo.dart' show diaMes;
import '../../../data/seguranca.dart';
import '../../../data/trabalho_distancia.dart';
import '../../../shared/formatadores.dart';
import '../../../shared/widgets/avatar_iniciais.dart';
import '../../../shared/widgets/aviso_topo.dart';
import '../../../shared/widgets/grupo_cartao.dart';
import '../../../shared/widgets/linha_do_tempo.dart';
import '../../../shared/widgets/tela_interna.dart';
import '../../entrada/seguranca.dart';
import '../chamar/procurando_page.dart';
import '../mensagens/chat_page.dart';
import 'acompanhar.dart';
import 'avaliar_page.dart';
import 'servico_em_andamento.dart';
import 'na_porta_page.dart' show mostrarAusencia;
import 'pedido_concluido_page.dart' show PedidoCanceladoDetalhePage;
import 'pedido_cancelado_page.dart';
import '../../entrada/ligacao_page.dart';
import '../../../data/ligacao.dart';
import '../chamar/imprevisto_page.dart';
import '../../../data/cancelar_distancia.dart';
import 'cancelar_pedido_sheet.dart';

/// Pedido em andamento: profissional, etapas, dados e "Cancelar pedido".
/// RN-165: do valor confirmado até o código, vira o acompanhamento no
/// mapa ([AcompanharPedido]). Mostra também quando o profissional não
/// aparece: "Ainda não saiu" (RN-76), a volta à busca (RN-77) e o aviso
/// de atraso no mapa (RN-78). RN-169: depois do código, "está
/// trabalhando"; RN-31: quando o profissional conclui, o cliente
/// confirma (ou "Algo errado") e segue para a avaliação.
class PedidoAndamentoPage extends StatefulWidget {
  const PedidoAndamentoPage({super.key});

  @override
  State<PedidoAndamentoPage> createState() => _PedidoAndamentoPageState();
}

class _PedidoAndamentoPageState extends State<PedidoAndamentoPage> {
  /// #285: o aviso do topo não repete o que esta tela já mostra.
  bool _naFrente() => mounted && ModalRoute.of(context)?.isCurrent == true;

  Timer? _relogio;

  @override
  void initState() {
    super.initState();
    telasDoAtendimento.add(_naFrente);
    pedidos.addListener(_mudou);
    // RN-165/RN-78: o mapa, a previsão e o atraso andam com o relógio.
    _relogio = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      pedidos.avisarChegando();
      setState(() {});
    });
  }

  @override
  void dispose() {
    telasDoAtendimento.remove(_naFrente);
    pedidos.removeListener(_mudou);
    _relogio?.cancel();
    super.dispose();
  }

  /// RN-31: "Sim, confirmar": cobra (captura a reserva) e vai para a
  /// avaliação com gorjeta.
  void _confirmar() {
    final feito = pedidos.confirmarConclusao();
    if (feito != null) _avaliar(feito);
  }

  /// RN-31/RN-45: "Algo errado" abre "O que deu errado?". RN-172: só ao
  /// enviar o valor fica retido; voltar sem enviar mantém a pendência.
  void _algoErrado() {
    final p = pedidos.andamento;
    if (p == null) return;
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => OQueDeuErradoPage.andamento(p)));
  }

  /// RN-31: 2 horas sem resposta: confirmou sozinho.
  void _confirmouSozinho() {
    final s = pedidos.confirmadoSozinho;
    if (!mounted || s == null) return;
    pedidos.confirmadoSozinho = null;
    _avaliar(s);
  }

  /// Troca esta tela pela avaliação (troca a própria rota).
  void _avaliar(PedidoConcluido feito) {
    if (_avaliando) return;
    _avaliando = true;
    // Depois do quadro (pode ter sido chamado durante uma notificação).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final rota = ModalRoute.of(context);
      if (rota == null || !rota.isActive) return;
      Navigator.of(context).replace(
        oldRoute: rota,
        newRoute: MaterialPageRoute<void>(
          builder: (_) => AvaliarPage(pedido: feito),
        ),
      );
    });
  }

  bool _avaliando = false;

  /// RN-77: o pedido voltou à busca; abre a busca com o aviso.
  void _mudou() {
    _confirmouSozinho();
    // RN-253/RN-44: o profissional saiu do endereço por mais de 5 min.
    final imp = pedidos.imprevisto;
    if (mounted && imp != null) {
      pedidos.consumirImprevisto();
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => ImprevistoPage(pedido: imp)),
      );
      return;
    }
    // RN-33: encerrou cobrando só a visita: o pedido, com o valor certo.
    final visita = pedidos.soVisita;
    if (mounted && visita != null) {
      pedidos.consumirSoVisita();
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => PedidoCanceladoDetalhePage(pedido: visita),
        ),
      );
      return;
    }
    // RN-81: o cliente não apareceu (se a porta não estiver aberta por cima).
    if (mounted &&
        pedidos.ausente != null &&
        (ModalRoute.of(context)?.isCurrent ?? true)) {
      return mostrarAusencia(context);
    }
    final d = pedidos.devolvido;
    if (!mounted || d == null) return;
    pedidos.consumirDevolvido();
    final busca = pedidos.busca;
    pedidos.cancelarBusca(); // a tela de busca assume daqui
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ProcurandoPage(
          servico: busca?.servico ?? d.servico,
          endereco: busca?.endereco ?? d.endereco,
          anterior: d,
          troca: TrocaProfissional.naoConfirmou,
        ),
      ),
    );
  }

  /// RN-78: passou do dobro do tempo previsto; pode chamar outro sem
  /// pagar nada, nem a visita.
  void _chamarOutro(PedidoAndamento p) {
    // RN-78: troca sem custo (nem a visita).
    pedidos.cancelarAndamento();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ProcurandoPage(
          servico: p.servico,
          endereco: p.endereco,
          anterior: p,
          troca: TrocaProfissional.atrasou,
        ),
      ),
    );
  }

  /// #445: a conversa deste pedido (com duas em andamento, nunca a outra).
  Conversa? _conversaDe(PedidoAndamento p) {
    final id = conversas.numeroDoPedido(p);
    final dela = conversas.conversas.where((c) => c.nome == p.profissional);
    return dela.where((c) => id != null && c.idPedido == id).firstOrNull ??
        dela.where((c) => c.emAndamento).firstOrNull;
  }

  void _abrirConversa(PedidoAndamento p) {
    final c = _conversaDe(p);
    if (c == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Abra a conversa pela aba Mensagens')),
        );
      return;
    }
    conversas.marcarLida(c);
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => ChatPage(conversa: c)));
  }

  Future<void> _cancelar(BuildContext context, PedidoAndamento p) async {
    // 16c/16d · RN-320: a folha mostra o custo antes de confirmar: grátis
    // até 2 min depois de "Estou a caminho" (ou sem se aproximar); depois,
    // o deslocamento já percorrido (RN-43, RN-250, RN-252).
    final conversa = _conversaDe(p);
    final v = conversa?.valor;
    final reserva = v != null && v.situacao == SituacaoValor.confirmado
        ? v.total
        : lerReais(p.valor);
    // RN-103: à distância com o valor confirmado, a folha é a do sinal.
    final id = conversas.numeroDoPedido(p) ?? pedidoEmConversa;
    CancelarDistancia? distancia;
    CancelamentoEscolhido? escolha;
    if (p.distancia &&
        id != null &&
        (v == null || v.situacao == SituacaoValor.confirmado)) {
      distancia = await mostrarCancelarDistancia(
        context,
        pedido: id,
        profissional: p.profissional,
        servico: p.servico,
        feminino: p.feminino,
        pago: (v?.pix ?? p.pix) ? reserva : 0,
      );
      if (distancia != null) escolha = (custo: 0, km: null, motivo: null);
    } else {
      escolha = await mostrarCancelarPedido(
        context,
        profissional: p.profissional,
        servico: p.servico,
        feminino: p.feminino,
        pedido: p,
        reserva: reserva > 0 ? reserva : null,
      );
    }
    if (escolha == null || !context.mounted) return;
    aplicarCancelamentoCliente(
      escolha: escolha,
      profissional: p.profissional,
      profissao: p.profissao,
      servico: p.servico,
      descricao: p.descricao,
      endereco: p.endereco,
      pedido: p,
      conversa: conversa,
      reserva: reserva > 0 ? reserva : null,
      distancia: distancia,
    );
    final custo = escolha.custo;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => PedidoCanceladoPage(
          profissional: p.primeiroNome,
          feminino: p.feminino,
          cobrado: custo,
          sinal: distancia?.sinal ?? 0,
          sinalVolta: distancia?.sinalVolta ?? false,
          pago: (v?.pix ?? p.pix) ? reserva : 0,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: pedidos,
      builder: (context, _) {
        final p = pedidos.andamento;
        final etapa = p?.acompanhar();
        final tela = p != null && etapa != null
            ? _acompanhar(context, p, etapa)
            // RN-172: concluído pelo profissional: a tela de confirmar.
            : p != null && p.aguardandoConfirmacao
            ? ConfirmarConclusao(
                pedido: p,
                onConfirmar: _confirmar,
                onAlgoErrado: _algoErrado,
              )
            // RN-169: depois do código, "está trabalhando".
            : p != null && p.trabalhando
            ? ServicoEmAndamento(
                pedido: p,
                direita: BotaoEscudo(servico: Atendimento.doPedido(p)),
                onMensagem: _mensagem,
                onLigar: () => ligarPeloTatu(context, p.profissional),
              )
            : _tela(context, p);
        if (p == null || !p.aindaNaoSaiu) return tela;
        // RN-76: aviso fixo no topo enquanto o profissional não sai.
        return Stack(
          children: [
            tela,
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  TatuMedidas.margem,
                  8,
                  TatuMedidas.margem,
                  0,
                ),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Material(
                    type: MaterialType.transparency,
                    child: AvisoEscuro(
                      icone: const CircleAvatar(
                        radius: 16,
                        backgroundColor: TatuColors.warning,
                        child: Icon(
                          TablerIcons.clock,
                          size: 18,
                          color: TatuColors.onAction,
                        ),
                      ),
                      titulo: '${p.artigoNome} ainda não saiu',
                      texto:
                          'Perguntamos se ${p.feminino ? 'ela' : 'ele'} '
                          'ainda vem.',
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _mensagem() {
    final p = pedidos.andamento;
    if (p != null) _abrirConversa(p);
  }

  /// RN-165: acompanhamento no mapa até o código ser digitado.
  Widget _acompanhar(
    BuildContext context,
    PedidoAndamento p,
    EtapaAcompanhar etapa,
  ) {
    final atraso = pedidos.minutosDeAtraso();
    return AcompanharPedido(
      pedido: p,
      etapa: etapa,
      direita: BotaoEscudo(servico: Atendimento.doPedido(p)),
      onMensagem: _mensagem,
      // RN-140: ligar pelo app do valor confirmado até concluir.
      onLigar: () => ligarPeloTatu(context, p.profissional),
      onCancelar: () => _cancelar(context, p),
      // RN-78: o aviso de atraso fica no próprio mapa.
      atraso: p.esperandoAtraso ? null : atraso,
      onChamarOutro: () => _chamarOutro(p),
      onEsperar: pedidos.esperarAtrasado,
    );
  }

  Widget _tela(BuildContext context, PedidoAndamento? p) {
    return TelaInterna(
      titulo: 'Pedido',
      fundoCinza: true,
      // RN-98: à distância não tem botão de segurança.
      direita: p == null || p.distancia
          ? null
          : BotaoEscudo(servico: Atendimento.doPedido(p)),
      corpo: p == null
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.symmetric(
                vertical: TatuMedidas.entreSecoes,
              ),
              children: [
                ListenableBuilder(
                  listenable: seguranca,
                  builder: (_, _) => seguranca.alertaCliente
                      ? const Padding(
                          padding: EdgeInsets.only(bottom: 14),
                          child: Center(child: SeloAlertaAtivo(cliente: true)),
                        )
                      : const SizedBox.shrink(),
                ),
                _CartaoBranco(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          AvatarIniciais(
                            nome: p.profissional,
                            tamanho: 44,
                            foto: conversas.fotoDe(p.profissional),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.profissional,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        [
                                          p.profissao,
                                          if (p.nota.isNotEmpty) p.nota,
                                        ].join(' · '),
                                        overflow: TextOverflow.ellipsis,
                                        style: TatuTexto.nota,
                                      ),
                                    ),
                                    if (p.nota.isNotEmpty) ...[
                                      const SizedBox(width: 6),
                                      const Icon(
                                        TablerIcons.star_filled,
                                        size: 13,
                                        color: TatuColors.warning,
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                          // RN-76: selo laranja enquanto não sai.
                          p.aindaNaoSaiu
                              ? const SeloVerde('Ainda não saiu', aviso: true)
                              : SeloVerde(p.etapasDeAgora[p.etapasAgora - 1]),
                        ],
                      ),
                      const SizedBox(height: TatuMedidas.entreItens + 4),
                      Row(
                        children: [
                          Expanded(
                            child: _BotaoContato(
                              icone: TablerIcons.message_circle,
                              texto: 'Mensagem',
                              onTap: () => _abrirConversa(p),
                            ),
                          ),
                          // RN-140: ligar só do valor confirmado até
                          // o serviço ser concluído.
                          if (!p.distancia &&
                              RegrasLigacao.disponivel(
                                valorConfirmado: p.etapasFeitas >= 2,
                                concluido: p.etapasFeitas >= 5,
                              )) ...[
                            const SizedBox(width: 8),
                            Expanded(
                              child: _BotaoContato(
                                icone: TablerIcons.phone,
                                texto: 'Ligar',
                                onTap: () =>
                                    ligarPeloTatu(context, p.profissional),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: TatuMedidas.entreItens + 4),
                // RN-100: a entrega se aprova pela conversa.
                if (p.entregaParaAprovar) ...[
                  FilledButton(
                    onPressed: () => _abrirConversa(p),
                    child: const Text('Ver entrega'),
                  ),
                  const SizedBox(height: TatuMedidas.entreItens + 4),
                ],
                _CartaoBranco(
                  child: LinhaDoTempo(
                    etapas: p.etapasDeAgora,
                    feitas: p.etapasAgora,
                  ),
                ),
                const SizedBox(height: TatuMedidas.entreItens + 4),
                GrupoCartao(
                  linhas: [
                    // RN-93: à distância, o endereço não conta.
                    if (p.distancia)
                      const LinhaRotuloValor(
                        rotulo: 'Atendimento',
                        valor: 'À distância',
                      )
                    else
                      LinhaRotuloValor(rotulo: 'Endereço', valor: p.endereco),
                    // RN-105 (#448): até quando a entrega precisa chegar.
                    if (p.trabalho?.entregaAte case final ate?)
                      LinhaRotuloValor(
                        rotulo: 'Entrega até',
                        valor: diaMes(ate),
                      ),
                    LinhaRotuloValor(rotulo: 'Valor combinado', valor: p.valor),
                    // RN-103: à distância com sinal, mostra o sinal pago.
                    if (p.distancia && p.pix)
                      const LinhaRotuloValor(
                        rotulo: 'Pagamento',
                        valor: 'Pago no Pix',
                      )
                    else if (p.distancia && p.sinal > 0)
                      LinhaRotuloValor(
                        rotulo: 'Sinal pago',
                        valor: reais(p.sinal),
                      )
                    else
                      LinhaRotuloValor(rotulo: 'Pagamento', valor: p.pagamento),
                  ],
                ),
                const SizedBox(height: TatuMedidas.entreSecoes),
                // RN-103: depois da 1ª entrega não cancela mais.
                if (p.trabalho?.podeCancelar ?? true)
                  Center(
                    child: TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: TatuColors.danger,
                        textStyle: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 17,
                        ),
                      ),
                      onPressed: () => _cancelar(context, p),
                      child: const Text('Cancelar pedido'),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _CartaoBranco extends StatelessWidget {
  const _CartaoBranco({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: TatuColors.bg,
        borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
      ),
      child: child,
    );
  }
}

class _BotaoContato extends StatelessWidget {
  const _BotaoContato({
    required this.icone,
    required this.texto,
    required this.onTap,
  });

  final IconData icone;
  final String texto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: TatuColors.fill,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icone, size: 20),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  texto,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
