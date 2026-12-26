import '../mensagens/mensagens_profissional_page.dart';
import '../../../data/conversas_profissional.dart';
import '../../../data/guardado/guardados.dart';
import '../../../shared/widgets/esqueleto.dart';
import '../plano_fixo/plano_fixo_profissional.dart'
    show PlanoFixoProfissionalPage;
import '../plano_fixo/visita_de_hoje.dart' show textoVisitaAndando;
import '../../../shared/widgets/selo_plano_fixo.dart';
import '../../../data/plano_fixo.dart';
import '../../../data/profissional.dart';
import '../../../data/meus_retornos.dart';
import '../../../data/retorno_v98.dart' show Retorno;
import '../../entrada/retorno_ligado.dart';

import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/ganhos.dart';
import '../servico/andamento_page.dart';
import '../chamado/chat_profissional_page.dart';
import '../../../data/servico_profissional.dart';
import '../../../data/atendimento_profissional.dart';
import '../../../shared/widgets/abas_cliente.dart';
import '../../../shared/widgets/avatar_iniciais.dart';
import '../../../shared/widgets/estado_vazio.dart';
import '../../../shared/widgets/linha_do_tempo.dart';
import '../../../shared/widgets/abas_deslizantes.dart';
import '../abas.dart';
import '../../../shared/formatadores.dart';
import 'detalhes_chamado_page.dart';

/// P29 · Atividade do profissional: os serviços (em andamento e
/// concluídos). Os ganhos ficam na aba Ganhos.
class AtividadeProfissionalPage extends StatefulWidget {
  const AtividadeProfissionalPage({super.key, this.aba = 0});

  /// 0 = Em andamento (padrão: os serviços ativos primeiro), 1 = Concluídos.
  final int aba;

  @override
  State<AtividadeProfissionalPage> createState() =>
      _AtividadeProfissionalPageState();
}

class _AtividadeProfissionalPageState extends State<AtividadeProfissionalPage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TatuColors.surfaceGrouped,
      bottomNavigationBar: const AbasDoProfissional(
        ativa: AbaCliente.atividade,
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: TatuMedidas.larguraMax),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                TatuMedidas.margem,
                TatuMedidas.entreSecoes + 8,
                TatuMedidas.margem,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Atividade', style: TatuTexto.tituloGrande),
                  const SizedBox(height: TatuMedidas.entreItens),
                  // Troca tocando na aba ou deslizando para os lados.
                  Expanded(
                    child: AbasDeslizantes(
                      opcoes: const ['Em andamento', 'Concluídos'],
                      inicial: widget.aba,
                      paginas: [
                        ListenableBuilder(
                          listenable: Listenable.merge([
                            atendimentoProfissional,
                            meusRetornos,
                            planosFixos,
                            guardados,
                          ]),
                          builder: (_, _) =>
                              _temAtendimento ||
                                  _retornos.isNotEmpty ||
                                  _planos.isNotEmpty
                              ? ListView(
                                  padding: const EdgeInsets.only(top: 16),
                                  children: [
                                    if (_temAtendimento)
                                      // Sem const: refaz a cada etapa.
                                      // ignore: prefer_const_constructors
                                      _CartaoAtendimento(),
                                    // RN-201/RN-203: visita do plano de
                                    // hoje, sem valor.
                                    for (final p in _planos)
                                      if (p.visitaDeHoje() case final v?) ...[
                                        const SizedBox(
                                          height: TatuMedidas.entreItens,
                                        ),
                                        CartaoPlanoFixo(
                                          nome: '${p.cliente} · ${p.profissao}',
                                          detalhe: v.andando
                                              ? textoVisitaAndando(v)
                                              : 'Hoje às ${horaCurta(p.horario)}',
                                          selo: SeloPlanoFixo.de(
                                            p,
                                            complemento:
                                                'visita ${p.numeroDa(v)} de '
                                                '${p.visitas.length}',
                                          ),
                                          onTap: () => _verPlano(context, p),
                                        ),
                                      ],
                                    // RN-207: um card por retorno, do
                                    // pedido até o fim.
                                    for (final (i, r) in _retornos.indexed) ...[
                                      if (i > 0 || _temAtendimento)
                                        const SizedBox(
                                          height: TatuMedidas.entreItens,
                                        ),
                                      CartaoRetornoLigado(
                                        key: ValueKey(r.id),
                                        pedido: r.pedidoId,
                                      ),
                                    ],
                                    // RN-204: "Próximas visitas do plano".
                                    if (_proximas.isNotEmpty) ...[
                                      const SizedBox(
                                        height: TatuMedidas.entreSecoes,
                                      ),
                                      const Text(
                                        'PRÓXIMAS VISITAS DO PLANO',
                                        style: TatuTexto.secao,
                                      ),
                                      for (final (p, detalhe) in _proximas) ...[
                                        const SizedBox(
                                          height: TatuMedidas.entreItens,
                                        ),
                                        CartaoPlanoFixo(
                                          nome: p.cliente,
                                          detalhe: detalhe,
                                          selo: SeloPlanoFixo.de(p),
                                          onTap: () => _verPlano(context, p),
                                        ),
                                      ],
                                    ],
                                  ],
                                )
                              // #168: "nenhum" só depois de conferir.
                              : !guardados.pronto('andamento')
                              ? const AindaNaoChegou(
                                  texto:
                                      'Seus serviços aparecem aqui\n'
                                      'quando ela voltar.',
                                )
                              : const EstadoVazio(
                                  icone: TablerIcons.clock,
                                  titulo: 'Nenhum serviço agora',
                                  texto:
                                      'Quando você aceitar um chamado,\n'
                                      'ele aparece aqui.',
                                ),
                        ),
                        const _Concluidos(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// RN-201: planos deste profissional que ainda aparecem (com selo).
List<PlanoFixo> get _planos => [
  for (final p in planosFixos.planos)
    if (p.profissional == profissional.nome && p.selo() != null) p,
];

/// "Terça, 2 dez · 9h", "Pausado" ou "Termina em 30 nov".
/// Os planos de "Próximas visitas", com o texto de cada um. A visita de hoje
/// já tem o cartão dela em cima: sem outra marcada, o plano não se repete.
List<(PlanoFixo, String)> get _proximas => [
  for (final p in _planos)
    if (_detalheProxima(p) case final detalhe?) (p, detalhe),
];

String? _detalheProxima(PlanoFixo p) {
  final hoje = p.visitaDeHoje();
  final v = p.proximas.where((v) => v != hoje).firstOrNull;
  return switch (p.estado()) {
    EstadoPlano.pausado => 'Pausado',
    EstadoPlano.cancelado =>
      'Termina em ${diaMes(p.proximaCobranca ?? DateTime.now())}',
    _ when v != null => quandoVisita(p, v),
    _ => hoje == null ? 'Sem visita marcada' : null,
  };
}

void _verPlano(BuildContext context, PlanoFixo p) => Navigator.of(
  context,
).push(MaterialPageRoute(builder: (_) => PlanoFixoProfissionalPage(plano: p)));

/// RN-207: os retornos deste profissional.
List<Retorno> get _retornos => meusRetornos.emAndamento(cliente: false);

/// Há um atendimento acontecendo. O que o cliente trocou por um retorno
/// aparece só no card do retorno.
bool get _temAtendimento {
  final a = atendimentoProfissional;
  if (!a.ativo) return false;
  // Dois clientes de mesmo nome: na dúvida, o atendimento aparece.
  final ids = {
    for (final c in conversasProfissional.conversas)
      if (c.chamado.cliente == a.chamado?.cliente) ?c.idPedido,
  };
  return ids.length != 1 || meusRetornos.doPedido(ids.single) == null;
}

/// Abre a tela da etapa do atendimento em curso (Atividade e "Ver
/// atendimento" do Início, #245). Reabriu o app e o valor ainda não veio
/// do servidor: abre pelo chat, que segue sozinho para a etapa.
void abrirAtendimento(BuildContext context) {
  final a = atendimentoProfissional;
  final s = a.servico;
  // Combinando o valor: a mesma conversa de Mensagens, com tudo o que já
  // foi dito (#290).
  // À distância, prévia e entrega saem da conversa.
  if (a.etapa == EtapaAtendimento.combinando ||
      (a.chamado?.distancia ?? false)) {
    final c = conversasProfissional.doCliente(a.chamado?.cliente);
    if (c != null && (c.aoVivo != null || c.historico != null)) {
      return abrirConversaProfissional(context, c);
    }
  }
  final Widget tela = switch (a.etapa) {
    _ when s == null => ChatProfissionalPage(
      chamado: a.chamado ?? chamadoExemplo,
      servidor: conversasProfissional.doCliente(a.chamado?.cliente),
      abrirAtendimento: a.etapa != EtapaAtendimento.combinando,
    ),
    EtapaAtendimento.combinando => ChatProfissionalPage(
      chamado: a.chamado ?? chamadoExemplo,
    ),
    EtapaAtendimento.aCaminho => ACaminhoPage(servico: s),
    EtapaAtendimento.noLocal => ACaminhoPage(
      servico: s,
      chegou: true,
      esperou: a.jaEsperou,
    ),
    EtapaAtendimento.emServico => EmAndamentoPage(
      servico: s,
      inicio: a.inicio ?? DateTime.now(),
    ),
  };
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => tela));
}

/// Chamado aceito: cliente, o que é, etapa e linha do tempo. Toque abre
/// a tela da etapa (chat, a caminho ou serviço em andamento).
class _CartaoAtendimento extends StatelessWidget {
  const _CartaoAtendimento();

  @override
  Widget build(BuildContext context) {
    final a = atendimentoProfissional;
    final cliente = a.servico?.cliente ?? a.chamado?.cliente ?? '';
    final descricao = a.servico?.descricao ?? a.chamado?.resumo ?? '';
    return Material(
      color: TatuColors.bg,
      borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => abrirAtendimento(context),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AvatarIniciais(
                    nome: cliente,
                    tamanho: 44,
                    foto: conversasProfissional.fotoDe(cliente),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cliente,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          descricao,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TatuTexto.nota,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  SeloPreto(a.selo),
                ],
              ),
              const SizedBox(height: TatuMedidas.entreSecoes),
              LinhaDoTempoHorizontal(
                etapas: etapasAtendimento,
                feitas: a.feitas,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 29b · RN-324: Concluídos agrupados por mês, com "R$ X recebidos". O
/// grupo "Aguardando pagamento" continua no topo quando houver.
class _Concluidos extends StatelessWidget {
  const _Concluidos();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([ganhos, guardados]),
    builder: _lista,
  );

  Widget _lista(BuildContext context, Widget? _) {
    final aguardando = ganhos.aguardando;
    final concluidos = ganhos.concluidos;
    if (aguardando.isEmpty && concluidos.isEmpty) {
      // #168: "nenhum" só depois de conferir.
      if (!guardados.pronto('servicos')) {
        return const AindaNaoChegou(
          texto: 'Seus serviços aparecem aqui\nquando ela voltar.',
        );
      }
      return const EstadoVazio(
        icone: TablerIcons.checks,
        titulo: 'Nenhum serviço ainda',
        texto: 'Os serviços que você fizer\naparecem aqui.',
      );
    }
    // Meses na ordem em que aparecem (o mais recente primeiro).
    final meses = <String, List<ServicoFeito>>{};
    for (final s in concluidos) {
      meses.putIfAbsent(s.mes.isEmpty ? 'Concluídos' : s.mes, () => []).add(s);
    }
    return ListView(
      padding: const EdgeInsets.only(
        top: TatuMedidas.entreItens + 4,
        bottom: TatuMedidas.entreSecoes,
      ),
      children: [
        if (aguardando.isNotEmpty) ...[
          const _Grupo('Aguardando pagamento'),
          _Lista(aguardando),
          const SizedBox(height: TatuMedidas.entreSecoes),
        ],
        for (final MapEntry(key: mes, value: itens) in meses.entries) ...[
          _Grupo(mes, total: itens.fold<double>(0, (t, s) => t + s.recebido)),
          _Lista(itens),
          const SizedBox(height: TatuMedidas.entreSecoes),
        ],
      ],
    );
  }
}

class _Grupo extends StatelessWidget {
  const _Grupo(this.texto, {this.total});

  final String texto;

  /// RN-324: "R$ 12 recebidos" à direita do mês.
  final double? total;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, TatuMedidas.tituloSecao + 2),
    child: Row(
      children: [
        Expanded(
          child: Text(
            texto,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
        if (total != null)
          Text(
            '${reaisInteiros(total!)} recebidos',
            style: TatuTexto.nota.copyWith(fontWeight: FontWeight.w500),
          ),
      ],
    ),
  );
}

class _Lista extends StatelessWidget {
  const _Lista(this.itens);

  final List<ServicoFeito> itens;

  @override
  Widget build(BuildContext context) => Material(
    color: TatuColors.bg,
    borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao - 2),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (var i = 0; i < itens.length; i++) ...[
          if (i > 0)
            const Padding(
              padding: EdgeInsets.only(left: 78),
              child: Divider(height: 0.5),
            ),
          _Linha(itens[i]),
        ],
      ],
    ),
  );
}

class _Linha extends StatelessWidget {
  const _Linha(this.s);

  final ServicoFeito s;

  @override
  Widget build(BuildContext context) {
    final cancelado = s.situacao == SituacaoGanho.cancelado;
    return InkWell(
      // RN-324: a linha abre "Detalhes do chamado".
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => DetalhesChamadoPage(servico: s)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 14, 14),
        child: Row(
          children: [
            AvatarIniciais(
              nome: s.cliente,
              tamanho: 44,
              foto: s.foto ?? conversasProfissional.fotoDe(s.cliente),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.cliente,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${s.profissao} · ${s.quando}',
                    overflow: TextOverflow.ellipsis,
                    style: TatuTexto.nota,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  reaisInteiros(s.recebido),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: cancelado
                        ? TatuColors.textSecondary
                        : TatuColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                SeloGanho(s.situacao),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
