import '../plano_fixo/plano_fixo.dart' show PlanoFixoPage;
import '../../../data/guardado/guardados.dart';
import '../../../shared/widgets/esqueleto.dart';
import '../../../shared/widgets/ponto_buscando.dart';
import '../../../shared/widgets/selo_plano_fixo.dart';
import '../../../data/plano_fixo.dart';
import '../../../data/retorno.dart';
import '../../../data/conta.dart';
import '../../../data/conversas.dart';
import '../mensagens/chat_page.dart';

import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/pedidos.dart';
import '../../../shared/formatadores.dart';
import '../../../data/profissional.dart' show profissaoNoGenero;
import '../../../shared/widgets/abas_cliente.dart';
import '../../../shared/widgets/avatar_iniciais.dart';
import '../../../shared/widgets/estado_vazio.dart';
import '../../../shared/widgets/dica.dart';
import '../../../data/dicas.dart' show RegrasDicas;
import '../../entrada/dicas/dicas_page.dart' show abrirSecaoDicas;
import '../../../shared/widgets/estrelas.dart';
import '../../../shared/widgets/linha_do_tempo.dart';
import '../../../shared/widgets/abas_deslizantes.dart';
import '../../../shared/widgets/tatu_chip.dart';
import '../abas.dart';
import '../chamar/procurando_page.dart';
import 'pedido_andamento_page.dart';
import 'avaliar_page.dart';
import 'pedido_concluido_page.dart';
import 'pedir_de_novo_sheet.dart';
import 'recibo_page.dart';

/// Volta para a Home ("Pedir um serviço", "Pedir de novo").
void voltarParaHome(BuildContext context) =>
    irParaAba(context, AbaCliente.inicio);

/// Aba Atividade: pedidos em andamento e concluídos.
class AtividadePage extends StatefulWidget {
  const AtividadePage({super.key, this.aba = 0});

  /// 0 = Em andamento, 1 = Concluídos.
  final int aba;

  @override
  State<AtividadePage> createState() => _AtividadePageState();
}

class _AtividadePageState extends State<AtividadePage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TatuColors.surfaceGrouped,
      bottomNavigationBar: const AbasDoCliente(ativa: AbaCliente.atividade),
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
                      paginas: const [_EmAndamento(), _Concluidos()],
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

class _EmAndamento extends StatelessWidget {
  const _EmAndamento();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([pedidos, retornos, planosFixos, guardados]),
    builder: (context, _) => _lista(context),
  );

  /// RN-201/RN-203: visitas do plano marcadas para hoje.
  List<(PlanoFixo, VisitaPlano)> get _visitasHoje => [
    for (final p in planosFixos.planos)
      if (p.cliente == conta.nomeCompleto)
        if (p.visitaDeHoje() case final v?) (p, v),
  ];

  /// RN-187: retornos aceitos do cliente (card "Retorno · sem custo").
  List<PedidoRetorno> get _retornos => [
    for (final r in retornos.retornos)
      if (r.cliente == conta.nomeCompleto &&
          r.situacao == SituacaoRetorno.aceito)
        r,
  ];

  Widget _lista(BuildContext context) {
    final retornosMarcados = _retornos;
    final visitas = _visitasHoje;
    if (pedidos.semNadaEmAndamento &&
        retornosMarcados.isEmpty &&
        visitas.isEmpty) {
      // RN-355: 1ª vez, ainda sem nada: o esqueleto, nunca vazio.
      if (!guardados.pronto('andamento')) {
        return const AindaNaoChegou(
          texto: 'Seus pedidos aparecem aqui\nquando ela voltar.',
        );
      }
      final vazio = EstadoVazio(
        icone: TablerIcons.clock,
        titulo: 'Nenhum pedido agora',
        texto: 'Quando você pedir um serviço,\nele aparece aqui.',
        acao: FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, TatuMedidas.alturaBusca),
            padding: const EdgeInsets.symmetric(horizontal: 32),
          ),
          onPressed: () => voltarParaHome(context),
          child: const Text('Pedir um serviço'),
        ),
      );
      // 23b · RN-326: quem ainda não fez nenhum pedido vê a dica embaixo.
      if (pedidos.concluidos.isNotEmpty) return vazio;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: vazio),
          CartaoDica(
            titulo: 'Primeiro pedido?',
            detalhe: 'Veja como descrever e escolher bem',
            onTap: () => abrirSecaoDicas(
              context,
              RegrasDicas.secaoPrimeiroPedido,
              doCliente: true,
            ),
          ),
          const SizedBox(height: TatuMedidas.entreSecoes),
        ],
      );
    }
    // RN-90: todos os pedidos em andamento e todas as buscas.
    final lista = pedidos.andamentos;
    final buscas = pedidos.buscas;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: TatuMedidas.entreSecoes),
      children: [
        // C222/C223 · RN-206: visita do plano, no mesmo formato dos outros
        // cards (sem valor).
        for (final (p, v) in visitas) ...[
          _CartaoVisitaPlano(plano: p, visita: v),
          const SizedBox(height: TatuMedidas.entreItens),
        ],
        for (final (i, p) in lista.indexed) ...[
          if (i > 0) const SizedBox(height: TatuMedidas.entreItens),
          _CartaoAndamento(pedido: p),
        ],
        for (final (i, b) in buscas.indexed) ...[
          if (lista.isNotEmpty || i > 0)
            SizedBox(
              height: i == 0
                  ? TatuMedidas.entreSecoes - 4
                  : TatuMedidas.entreItens,
            ),
          _LinhaBuscando(busca: b),
        ],
        for (final r in retornosMarcados) ...[
          const SizedBox(height: TatuMedidas.entreItens),
          // C234/C235 · RN-207: mesmo formato dos outros cards.
          _CartaoRetornoCliente(
            retorno: r,
            onTap: () {
              final c = conversas.conversas
                  .where((c) => c.nome == r.profissional)
                  .firstOrNull;
              if (c == null) return;
              Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => ChatPage(conversa: c)));
            },
          ),
        ],
      ],
    );
  }
}

/// Cartão branco padrão desta aba.
class _Cartao extends StatelessWidget {
  const _Cartao({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: TatuColors.bg,
      borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    );
  }
}

/// C222/C223 · RN-206: card da visita do plano. Agendada: pílula clara
/// "Hoje, 9h" e a barra do mês. A caminho em diante: pílula escura com o
/// tempo e as etapas Agendada → A caminho → Serviço → Feita. A parte de
/// baixo tem a mesma altura nos dois estados.
class _CartaoVisitaPlano extends StatelessWidget {
  const _CartaoVisitaPlano({required this.plano, required this.visita});

  final PlanoFixo plano;
  final VisitaPlano visita;

  @override
  Widget build(BuildContext context) {
    final p = plano;
    final v = visita;
    final agendada = v.situacao == SituacaoVisita.agendada;
    final feitas = switch (v.situacao) {
      SituacaoVisita.aCaminho => 2,
      SituacaoVisita.emServico => 3,
      SituacaoVisita.feita => 4,
      _ => 1,
    };
    return _Cartao(
      onTap: () =>
          Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => PlanoFixoPage(plano: p))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              FotoComSeloPlano(nome: p.profissional),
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
                    Text(
                      agendada
                          ? '${p.profissao} · Plano fixo'
                          : '${p.profissao} · visita ${p.numeroDa(v)} de '
                                '${p.visitas.length}',
                      style: TatuTexto.nota,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (agendada)
                SeloPreto('Hoje, ${horaCurta(p.horario)}', claro: true)
              else
                SeloPreto(
                  v.situacao == SituacaoVisita.aCaminho
                      ? '${v.minutosParaChegar} min'
                      : 'Trabalhando',
                ),
            ],
          ),
          const SizedBox(height: TatuMedidas.entreSecoes - 4),
          SizedBox(
            height: TatuMedidas.progressoCartao,
            child: agendada
                ? BarraVisitasDoMes(plano: p, hoje: v)
                : LinhaDoTempoHorizontal(
                    etapas: etapasVisitaPlano,
                    feitas: feitas,
                  ),
          ),
        ],
      ),
    );
  }
}

/// C253/C255 · RN-207: card do retorno (cliente). Subtítulo só com a
/// profissão. Agendado: pílula clara "Agendado", data e hora com
/// calendário e o código com cadeado. A caminho em diante: pílula escura
/// com o tempo e as etapas Agendado → A caminho → Retorno → Feito. Nos dois
/// estados, o rodapé "Retorno · sem custo" e "do serviço de [data]". O
/// meio tem a mesma altura.
class _CartaoRetornoCliente extends StatelessWidget {
  const _CartaoRetornoCliente({required this.retorno, required this.onTap});

  final PedidoRetorno retorno;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final r = retorno;
    final caminho = r.aCaminho;
    final m = r.marcadoPara;
    return _Cartao(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AvatarIniciais(
                nome: r.profissional,
                tamanho: 44,
                foto: conversas.fotoDe(r.profissional),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.profissional,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      profissaoNoGenero(
                        r.servicoNome,
                        feminino: r.profissionalFeminino,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TatuTexto.nota,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (caminho)
                SeloPreto('${r.minutosParaChegar} min')
              else
                const SeloPreto('Agendado', claro: true),
            ],
          ),
          const SizedBox(height: TatuMedidas.entreItens + 4),
          SizedBox(
            height: TatuMedidas.progressoRetorno,
            child: caminho
                ? Center(
                    child: LinhaDoTempoHorizontal(
                      etapas: etapasRetorno,
                      feitas: 2,
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          const Icon(TablerIcons.calendar, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              m == null ? 'Dia a combinar' : quandoRetorno(m),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(
                            TablerIcons.lock,
                            size: 16,
                            color: TatuColors.textSecondary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              // RN-214: remarcação esperando o outro lado.
                              r.remarcacao != null
                                  ? 'Remarcação pedida · aguardando '
                                        '${r.oProfissional}'
                                  : 'Código ${r.codigo} · passe para '
                                        '${r.oProfissional} na hora',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TatuTexto.nota,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
          // RN-207: rodapé nos dois estados.
          const SizedBox(height: TatuMedidas.entreItens),
          const Divider(height: 1),
          const SizedBox(height: TatuMedidas.entreItens),
          Row(
            children: [
              const SeloVerde('Retorno · sem custo', pequeno: true),
              const Spacer(),
              Text('do serviço de ${r.diaServico}', style: TatuTexto.legenda),
            ],
          ),
        ],
      ),
    );
  }
}

class _CartaoAndamento extends StatelessWidget {
  const _CartaoAndamento({required this.pedido});

  final PedidoAndamento pedido;

  @override
  Widget build(BuildContext context) {
    return _Cartao(
      onTap: () {
        pedidos.abrir(pedido);
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const PedidoAndamentoPage()));
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AvatarIniciais(
                nome: pedido.profissional,
                tamanho: 44,
                foto: conversas.fotoDe(pedido.profissional),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pedido.profissional,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      // RN-203: com plano fixo, o serviço do chat é avulso.
                      planosFixos
                                  .ultimoCom(profissional: pedido.profissional)
                                  ?.selo() ==
                              null
                          ? [
                              pedido.servico,
                              if (pedido.descricao.trim().isNotEmpty)
                                pedido.descricao,
                            ].join(' · ')
                          : '${pedido.servico} · avulso · ${pedido.descricao}',
                      style: TatuTexto.nota,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SeloPreto(pedido.selo),
            ],
          ),
          const SizedBox(height: TatuMedidas.entreSecoes),
          LinhaDoTempoHorizontal(
            etapas: pedido.etapasCurtasDoPedido,
            feitas: pedido.etapasFeitas,
          ),
          // RN-45: contestação enviada: o problema está em análise.
          if (pedido.emAnalise) ...[
            const SizedBox(height: TatuMedidas.entreItens + 4),
            const Row(
              children: [
                Icon(
                  TablerIcons.clock,
                  size: 18,
                  color: TatuColors.warningTexto,
                ),
                SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Aguardando a resposta do profissional',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: TatuColors.warningTexto,
                    ),
                  ),
                ),
              ],
            ),
          ],
          // RN-172: a conclusão espera o cliente; o toque abre a tela.
          if (pedido.aguardandoConfirmacao) ...[
            const SizedBox(height: TatuMedidas.entreItens + 4),
            const Row(
              children: [
                Icon(
                  TablerIcons.circle_check,
                  size: 18,
                  color: TatuColors.onlineTexto,
                ),
                SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Aguardando sua confirmação',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: TatuColors.onlineTexto,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// C40 · RN-311: busca em segundo plano numa linha só, sem botões. Um
/// toque abre a tela da busca (mapa com o raio), onde fica "Cancelar
/// pedido"; não existe "Tentar de novo" (a busca continua sozinha).
class _LinhaBuscando extends StatelessWidget {
  const _LinhaBuscando({required this.busca});

  final BuscaSegundoPlano busca;

  // A busca volta para a tela; ao sair dela, volta para cá (RN-20).
  void _abrir(BuildContext context) => abrirBuscaSegundoPlano(context, busca);

  @override
  Widget build(BuildContext context) {
    final titulo = 'Buscando ${busca.servico.toLowerCase()}';
    return Semantics(
      button: true,
      label: '$titulo · Avisamos quando alguém aceitar',
      excludeSemantics: true,
      child: _Cartao(
        onTap: () => _abrir(context),
        child: Row(
          children: [
            const PontoBuscando(),
            const SizedBox(width: TatuMedidas.entreItens),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Avisamos quando alguém aceitar',
                    style: TatuTexto.nota,
                  ),
                ],
              ),
            ),
            const Icon(
              TablerIcons.chevron_right,
              size: 20,
              color: TatuColors.chevron,
            ),
          ],
        ),
      ),
    );
  }
}

class _Concluidos extends StatelessWidget {
  const _Concluidos();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([pedidos, planosFixos, guardados]),
    builder: (context, _) => _lista(context),
  );

  Widget _lista(BuildContext context) {
    final lista = pedidos.concluidos;
    // RN-233: um card por plano e por mês (cobrança do período).
    final cobrancas = [
      for (final p in planosFixos.planos)
        if (p.cliente == conta.nomeCompleto)
          for (final c in p.cobrancas.reversed) (p, c),
    ];
    if (lista.isEmpty && cobrancas.isEmpty) {
      // RN-355: 1ª vez, ainda sem nada: o esqueleto, nunca vazio.
      if (!guardados.pronto('concluidos')) {
        return const AindaNaoChegou(
          texto: 'Seus pedidos aparecem aqui\nquando ela voltar.',
        );
      }
      return const EstadoVazio(
        icone: TablerIcons.clock,
        titulo: 'Nada por aqui ainda',
        texto: 'Seus pedidos concluídos\nficam guardados aqui.',
      );
    }
    final itens = <Widget>[];
    String? mes;
    if (cobrancas.isNotEmpty) {
      mes = lista.firstOrNull?.mes ?? 'Este mês';
      itens.add(
        Padding(
          padding: const EdgeInsets.only(
            top: TatuMedidas.entreSecoes,
            bottom: TatuMedidas.entreItens,
          ),
          child: Text(mes, style: TatuTexto.grupo),
        ),
      );
      for (final (i, (p, c)) in cobrancas.indexed) {
        if (i > 0) {
          itens.add(const SizedBox(height: TatuMedidas.entreItens + 4));
        }
        itens.add(_CartaoPlanoConcluido(plano: p, cobranca: c));
      }
    }
    for (final p in lista) {
      if (p.mes != mes) {
        mes = p.mes;
        itens.add(
          Padding(
            padding: const EdgeInsets.only(
              top: TatuMedidas.entreSecoes,
              bottom: TatuMedidas.entreItens,
            ),
            child: Text(p.mes, style: TatuTexto.grupo),
          ),
        );
      } else {
        itens.add(const SizedBox(height: TatuMedidas.entreItens + 4));
      }
      itens.add(_CartaoConcluido(pedido: p));
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: TatuMedidas.entreSecoes),
      children: itens,
    );
  }
}

/// C238 · RN-233: o mês do plano fixo em Concluídos. Topo: foto com o
/// selo do plano, nome, "[profissão] · Plano fixo", total e "N visitas
/// pagas". Meio: um quadradinho por visita ("07 nov" · "✓ R$ 150"; suspensa
/// ou não feita, apagada e sem valor). Embaixo: "Ver plano" e "Recibos".
class _CartaoPlanoConcluido extends StatelessWidget {
  const _CartaoPlanoConcluido({required this.plano, required this.cobranca});

  final PlanoFixo plano;
  final CobrancaPlano cobranca;

  @override
  Widget build(BuildContext context) {
    final p = plano;
    final c = cobranca;
    void verPlano() =>
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => PlanoFixoPage(plano: p)));
    return _Cartao(
      onTap: verPlano,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FotoComSeloPlano(nome: p.profissional),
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
                    Text('${p.profissao} · Plano fixo', style: TatuTexto.nota),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    reais(c.total),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  _Pago(
                    '${c.visitasFeitas} '
                    '${c.visitasFeitas == 1 ? 'visita paga' : 'visitas pagas'}',
                  ),
                ],
              ),
            ],
          ),
          if (c.visitas.isNotEmpty) ...[
            const SizedBox(height: TatuMedidas.entreItens + 4),
            Row(
              spacing: 8,
              children: [
                for (final v in c.visitas) Expanded(child: _VisitaPaga(v)),
              ],
            ),
          ],
          const SizedBox(height: TatuMedidas.entreItens),
          const Divider(height: 0.5),
          const SizedBox(height: TatuMedidas.entreItens),
          Row(
            spacing: 8,
            children: [
              TatuChip(
                label: 'Ver plano',
                iconeFixo: TablerIcons.repeat,
                selecionado: true,
                pequeno: true,
                onTap: verPlano,
              ),
              TatuChip(
                label: 'Recibos',
                iconeFixo: TablerIcons.receipt,
                pequeno: true,
                onTap: () => ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    const SnackBar(content: Text('Recibos do plano: em breve')),
                  ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// RN-233: quadradinho de uma visita do mês do plano.
class _VisitaPaga extends StatelessWidget {
  const _VisitaPaga(this.visita);

  final VisitaCobrada visita;

  @override
  Widget build(BuildContext context) {
    final valor = visita.valor;
    return Opacity(
      opacity: valor == null ? 0.4 : 1,
      child: Container(
        height: TatuMedidas.alturaVisitaPlano,
        decoration: BoxDecoration(
          color: TatuColors.surfaceGrouped,
          borderRadius: BorderRadius.circular(TatuMedidas.raioVisitaPlano),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              dataCurta(visita.dia),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            if (valor != null) ...[
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    TablerIcons.check,
                    size: 12,
                    color: TatuColors.onlineTexto,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    reaisInteiros(valor),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: TatuColors.onlineTexto,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CartaoConcluido extends StatelessWidget {
  const _CartaoConcluido({required this.pedido});

  final PedidoConcluido pedido;

  @override
  Widget build(BuildContext context) {
    final p = pedido;
    void abrir(Widget tela) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => tela));
    final nota = p.avaliacao;
    return _Cartao(
      // RN-322: o cancelado também abre o detalhe.
      onTap: () => abrir(
        p.cancelado
            ? PedidoCanceladoDetalhePage(pedido: p)
            : PedidoConcluidoPage(pedido: p),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AvatarIniciais(nome: p.profissional, tamanho: 40, foto: p.foto),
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
                    Text(
                      // RN-203: com plano fixo, o serviço do chat é avulso.
                      planosFixos.ultimoCom(profissional: p.profissional) ==
                              null
                          ? '${p.profissao} · ${p.dia}'
                          : '${p.profissao} · avulso · ${p.dia}',
                      style: TatuTexto.nota,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    // RN-322: cancelado sem custo "—"; com deslocamento, o
                    // valor cobrado.
                    p.cancelado
                        ? (p.deslocamento > 0
                              ? reaisInteiros(p.deslocamento)
                              : '—')
                        : reaisInteiros(lerReais(p.valor)),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  if (p.cancelado)
                    const Text('Cancelado', style: TatuTexto.detalhe)
                  else
                    const _Pago(),
                ],
              ),
            ],
          ),
          const SizedBox(height: TatuMedidas.entreItens),
          const Divider(height: 0.5),
          const SizedBox(height: TatuMedidas.entreItens),
          Row(
            children: [
              // Uma linha só; em telas estreitas os botões encolhem um pouco.
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    spacing: 8,
                    children: [
                      TatuChip(
                        label: 'Pedir de novo',
                        iconeFixo: TablerIcons.refresh,
                        selecionado: true,
                        pequeno: true,
                        onTap: () => abrirPedirDeNovo(context, p),
                      ),
                      // RN-322 (substitui a RN-209): sem "Tornar fixa";
                      // recibo só se houve cobrança.
                      if (p.cobrado)
                        TatuChip(
                          label: 'Recibo',
                          iconeFixo: TablerIcons.receipt,
                          pequeno: true,
                          onTap: () => abrir(ReciboPage(pedido: p)),
                        ),
                      if (!p.cancelado && nota == null)
                        TatuChip(
                          label: 'Avaliar',
                          iconeFixo: TablerIcons.star,
                          pequeno: true,
                          onTap: () => abrir(AvaliarPage(pedido: p)),
                        ),
                    ],
                  ),
                ),
              ),
              if (!p.cancelado && nota != null) const SizedBox(width: 8),
              if (!p.cancelado && nota != null)
                Semantics(
                  button: true,
                  label: 'Sua avaliação',
                  child: GestureDetector(
                    onTap: () => abrir(SuaAvaliacaoPage(pedido: p)),
                    child: Estrelas(nota: nota),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Pago extends StatelessWidget {
  const _Pago([this.texto = 'Pago']);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(
            color: TatuColors.online,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          texto,
          style: const TextStyle(fontSize: 15, color: TatuColors.onlineTexto),
        ),
      ],
    );
  }
}
