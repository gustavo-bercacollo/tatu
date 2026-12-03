import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../core/theme/tatu_theme.dart';
import '../../../data/conta.dart';
import '../../../data/conversas.dart';
import '../../../data/pedidos.dart';
import '../../../data/plano_fixo.dart' show diaMes, diaLongo;
import '../../../data/retorno.dart';
import '../../../shared/formatadores.dart';
import '../../../shared/widgets/aviso_topo.dart';
import '../../../shared/widgets/cadastro_scaffold.dart';
import '../../../shared/widgets/chat.dart';
import '../../../shared/widgets/folha.dart';
import '../../../shared/widgets/grupo_cartao.dart';
import '../../../shared/widgets/horarios_retorno.dart';
import '../../../shared/widgets/nota_icone.dart';
import '../../../shared/widgets/retorno.dart';
import '../atividade/contestar_page.dart';
import 'caso_page.dart';
import '../mensagens/chat_page.dart';
import '../../../shared/widgets/icone_profissao.dart';
import '../../../shared/widgets/linha_do_tempo.dart';
import '../../../data/profissional.dart' show profissaoNoGenero;

/// Protótipo: o profissional aceita o retorno sozinho depois disso (nulo
/// nos testes, que controlam cada resposta).
Duration? simularAceiteRetorno = const Duration(seconds: 4);

/// Protótipo: depois do aceite, o profissional sai para o retorno (RN-207:
/// o card da Atividade muda para "a caminho").
Duration simularSaidaRetorno = const Duration(seconds: 20);

/// RN-45/RN-184: o cliente pede o retorno de [p]. Nas primeiras 24 horas
/// o valor continua retido (RN-46). Devolve nulo se já houver um pedido.
PedidoRetorno? pedirRetornoCliente(
  PedidoConcluido p, {
  required String descricao,
  required List<FotoProva> fotos,
  String? motivo,
}) {
  final agora = clock.now();
  final concluido = p.concluidoEm;
  final r = retornos.pedir(
    PedidoRetorno(
      servico: p.numero,
      servicoNome: p.servico,
      descricaoServico: p.descricao,
      diaServico: p.dia,
      profissional: p.profissional,
      profissionalFeminino: p.feminino,
      cliente: conta.nomeCompleto,
      // Protótipo: a conta não guarda gênero; a demo é a Ana.
      clienteFeminina: true,
      valorServico: p.servicoParaDevolver,
      descricao: descricao,
      fotos: List.of(fotos),
      pedidoEm: agora,
      retido:
          concluido == null || RegrasRetorno.protegidoAgora(concluido, agora),
      motivo: motivo,
      pagamento: p.pagamento.isEmpty ? 'Visa 4242' : p.pagamento,
    ),
  );
  if (r != null) simularRespostaDoProfissional(r);
  return r;
}

/// Número do caso de um serviço que ainda espera a confirmação.
String casoDoAndamento(PedidoAndamento p) => 'andamento-${p.id}-${p.profissional}';

/// RN-262: "Algo errado" antes de confirmar: o valor continua retido.
PedidoRetorno? pedirRetornoDoAndamento(
  PedidoAndamento p, {
  required String descricao,
  required List<FotoProva> fotos,
  String? motivo,
}) {
  final agora = clock.now();
  final feminino = p.profissao.endsWith('a');
  final r = retornos.pedir(
    PedidoRetorno(
      servico: casoDoAndamento(p),
      servicoNome: p.profissao,
      descricaoServico: p.descricao,
      diaServico: diaMes(agora),
      profissional: p.profissional,
      profissionalFeminino: feminino,
      cliente: conta.nomeCompleto,
      clienteFeminina: true,
      valorServico: lerReais(p.valor),
      descricao: descricao,
      fotos: List.of(fotos),
      pedidoEm: agora,
      retido: true,
      motivo: motivo,
      pagamento: p.pagamento.isEmpty ? 'Visa 4242' : p.pagamento,
    ),
  );
  if (r != null) simularRespostaDoProfissional(r);
  return r;
}

/// Protótipo: o profissional responde "Volto e arrumo" sozinho.
void simularRespostaDoProfissional(PedidoRetorno r) {
  final espera = simularAceiteRetorno;
  if (espera != null) Timer(espera, () => retornos.voltoEArrumo(r));
}

/// RN-264: o cliente marca até 3 horários; o profissional escolhe um.
Future<void> escolherHorariosDaVolta(
  BuildContext context,
  PedidoRetorno r,
) async {
  final e = await Navigator.of(context).push<(List<OpcaoHorario>, bool)>(
    MaterialPageRoute(
      builder: (_) => EscolherHorariosRetornoPage(
        nome: r.primeiroProfissional,
        feminino: r.profissionalFeminino,
        botao: 'Enviar horários',
      ),
    ),
  );
  if (e == null || !retornos.novosHorarios(r, e.$1, urgente: e.$2)) return;
  final espera = simularAceiteRetorno;
  if (espera == null) return;
  Timer(espera, () {
    final opcao = r.horarios.where((o) => !o.passou(clock.now())).firstOrNull;
    if (opcao == null) return;
    retornos.aceitar(r, opcao.as(opcao.periodo.inicio + 1));
    Timer(simularSaidaRetorno, () => retornos.saiuParaRetorno(r));
  });
}

/// Abre o chat com o profissional do retorno (ou volta, se não houver).
void abrirChatDoRetorno(
  BuildContext context,
  PedidoConcluido p, {
  bool substituir = false,
}) {
  final c = conversas.conversas
      .where((c) => c.nome == p.profissional)
      .firstOrNull;
  final nav = Navigator.of(context);
  if (c == null) {
    mostrarAvisoTopo(
      context,
      titulo: 'Pedido de retorno enviado',
      texto: '${p.feminino ? 'Ela' : 'Ele'} tem 48 horas para responder.',
    );
    if (substituir) nav.pop();
    return;
  }
  final rota = MaterialPageRoute(builder: (_) => ChatPage(conversa: c));
  substituir ? nav.pushReplacement(rota) : nav.push(rota);
}

/// C223/C224 · RN-45/RN-183: cartão no detalhe do pedido concluído.
/// Nas primeiras 24 horas, "Pagamento protegido"; depois, "O problema
/// voltou?" até o fim do prazo. Com pedido aberto, mostra a situação.
class CartaoAlgoErrado extends StatelessWidget {
  const CartaoAlgoErrado({super.key, required this.pedido});

  final PedidoConcluido pedido;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: retornos,
      builder: (context, _) {
        final p = pedido;
        final concluido = p.concluidoEm;
        if (p.cancelado || concluido == null) return const SizedBox.shrink();
        final agora = clock.now();
        final r = retornos.doServico(p.numero);
        Widget cartao;
        if (r != null) {
          cartao = CartaoAcao(
            icone: const IconeCirculo(TablerIcons.refresh),
            titulo: 'Algo errado',
            detalhe: textoSituacaoCliente(r),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => CasoClientePage(retorno: r)),
            ),
          );
        } else if (RegrasRetorno.protegidoAgora(concluido, agora)) {
          final ate = concluido.add(RegrasRetorno.protegido);
          final hoje = ate.day == agora.day && ate.month == agora.month;
          cartao = CartaoAcao(
            icone: const IconeCirculo(
              TablerIcons.shield_check,
              cor: TatuColors.onlineTexto,
              fundo: TatuColors.onlineSoft,
            ),
            titulo: 'Pagamento protegido por 24h',
            detalhe:
                'Algo errado? Avise até ${hoje ? 'hoje' : diaMes(ate)}, '
                '${ate.hour.toString().padLeft(2, '0')}:'
                '${ate.minute.toString().padLeft(2, '0')}.',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ContestarServicoPage(pedido: p),
              ),
            ),
          );
        } else if (agora.isBefore(p.retornoAte!)) {
          // RN-262: depois das 24 h, o mesmo fluxo até o fim do prazo.
          cartao = CartaoAcao(
            icone: const IconeCirculo(TablerIcons.refresh),
            titulo: 'O problema voltou?',
            detalhe: 'Avise sem custo até ${dataCurta(p.retornoAte!)}.',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ContestarServicoPage(pedido: p),
              ),
            ),
          );
        } else {
          // RN-183: depois do prazo, vício oculto vai pela Ajuda.
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(top: TatuMedidas.entreItens + 4),
          child: cartao,
        );
      },
    );
  }
}

/// Uma linha com a situação do caso (cartão do detalhe).
String textoSituacaoCliente(PedidoRetorno r) => switch (r.situacao) {
  SituacaoRetorno.aguardando =>
    'Aguardando ${r.oProfissional} · até ${diaHora(r.respondaAte)}',
  SituacaoRetorno.aceito when r.marcadoPara != null =>
    'Volta marcada · ${quandoRetorno(r.marcadoPara!)}',
  SituacaoRetorno.aceito when r.horarios.isEmpty => 'Escolha o horário',
  SituacaoRetorno.aceito => 'Aguardando ${r.oProfissional} escolher',
  SituacaoRetorno.dinheiroPedido => 'Você pediu o dinheiro de volta',
  SituacaoRetorno.feito => 'Resolveu?',
  SituacaoRetorno.cumpridoAusente => 'Encerrado · você não estava',
  SituacaoRetorno.resolvidoAutomatico ||
  SituacaoRetorno.devolvido => 'Devolvemos ${reais(r.valorServico)}',
  SituacaoRetorno.emMediacao => 'O Tatu está decidindo',
  SituacaoRetorno.encerrado => 'Encerrado',
};

/// O caso dentro do chat do cliente: o card e o que dá para fazer agora.
List<Widget> secaoRetornoCliente(
  BuildContext context,
  PedidoRetorno r, {
  required String endereco,
}) {
  final depois = <Widget>[
    if (r.situacao == SituacaoRetorno.aceito &&
        r.marcadoPara == null &&
        r.horarios.isEmpty)
      FilledButton(
        onPressed: () => escolherHorariosDaVolta(context, r),
        child: const Text('Escolher horário'),
      ),
    // RN-214: o outro lado pediu para remarcar.
    if (r.remarcacao case final rem?)
      rem.doCliente
          ? CartaoSituacaoRetorno(
              aviso: true,
              titulo: 'Remarcação pedida',
              nota:
                  '${textoOpcao(rem.opcao, clock.now())}. '
                  '${_maiuscula(r.oProfissional)} escolhe a hora e confirma.',
            )
          : CartaoConfirmarRemarcar(
              titulo: '${_maiuscula(r.oProfissional)} pediu para remarcar',
              remarcacao: rem,
              onConfirmar: (h) => retornos.confirmarRemarcar(r, h),
            ),
    if (r.situacao == SituacaoRetorno.cumpridoAusente)
      CartaoSituacaoRetorno(
        aviso: true,
        titulo: 'Você não estava no retorno',
        nota:
            '${_maiuscula(r.oProfissional)} esperou '
            '${RegrasRetorno.esperaNaPorta.inMinutes} min. O caso foi '
            'encerrado.',
      ),
    if (r.situacao == SituacaoRetorno.feito)
      CartaoTatuRetorno(
        escudo: true,
        titulo: '${_maiuscula(r.oProfissional)} voltou',
        texto: 'O problema foi resolvido?',
        botao: 'Sim',
        onBotao: () => retornos.resolveu(r, true),
        segundo: 'Não',
        onSegundo: () => retornos.resolveu(r, false),
      ),
    FilledButton(
      style: tatuBotaoSecundario(),
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => CasoClientePage(retorno: r)),
      ),
      child: const Text('Ver o que está acontecendo'),
    ),
    // RN-198: decisão só do sistema pode ser revista em 7 dias.
    if (r.decisaoAutomatica case final d? when r.decididoEm != null)
      PedirRevisao(
        decisao: d,
        quem: r.cliente,
        decididoEm: r.decididoEm!,
        servico: r.servico,
      ),
  ];
  return [
    const SizedBox(height: 18),
    if (r.situacao == SituacaoRetorno.feito) ...[
      MarcoConcluido(
        'Volta feita · ${diaMes(r.feitoEm!)} · sem custo',
        nota: false,
      ),
      const SizedBox(height: 18),
    ],
    // C250/C252 · RN-231: um card só, que muda de estado.
    CartaoRetornoChat(
      retorno: r,
      onRemarcar: retornos.podeRemarcar(r, cliente: true)
          ? () => remarcarRetorno(context, r, cliente: true)
          : null,
    ),
    for (final w in depois) ...[const SizedBox(height: 18), w],
  ];
}

String _maiuscula(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

String _minuscula(String s) =>
    s.isEmpty ? s : '${s[0].toLowerCase()}${s.substring(1)}';

/// C239 · RN-213: "Quando você pode receber a [nome]?": até 3 horários
/// nos próximos 7 dias (manhã, tarde, noite) e "É urgente?". Devolve os
/// horários e se é urgente.
class EscolherHorariosRetornoPage extends StatefulWidget {
  const EscolherHorariosRetornoPage({
    super.key,
    required this.nome,
    required this.feminino,
    this.contador,
    this.botao = 'Pedir retorno',
    this.iniciais = const [],
    this.urgente = false,
  });

  final String nome;
  final bool feminino;

  /// "2 de 2" no pedido; nulo ao escolher de novo.
  final String? contador;
  final String botao;
  final List<OpcaoHorario> iniciais;
  final bool urgente;

  @override
  State<EscolherHorariosRetornoPage> createState() =>
      _EscolherHorariosRetornoPageState();
}

class _EscolherHorariosRetornoPageState
    extends State<EscolherHorariosRetornoPage> {
  late final _agora = clock.now();
  late var _escolhidos = [
    for (final o in widget.iniciais)
      if (!o.passou(_agora)) o,
  ];
  late var _urgente = widget.urgente;

  @override
  Widget build(BuildContext context) {
    final n = _escolhidos.length;
    final resumo = n == 0
        ? 'Escolha até ${RegrasRetorno.maxHorarios} horários'
        : '$n de ${RegrasRetorno.maxHorarios} · '
              '${_escolhidos.map((o) => textoOpcao(o, _agora)).join(' · ')}';
    return CadastroScaffold(
      contador: widget.contador,
      titulo:
          'Quando você pode receber ${widget.feminino ? 'a' : 'o'} '
          '${widget.nome}?',
      subtitulo:
          'Escolha até ${RegrasRetorno.maxHorarios} horários nos próximos '
          '7 dias.',
      botao: widget.botao,
      onBotao: n == 0
          ? null
          : () => Navigator.of(context).pop((_escolhidos, _urgente)),
      acimaBotao: Text(
        resumo,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      children: [
        // RN-213/RN-215: pedido urgente aparece em destaque para ela.
        _ChaveUrgente(
          valor: _urgente,
          onMudar: (v) => setState(() => _urgente = v),
        ),
        const SizedBox(height: TatuMedidas.entreSecoes),
        GradeHorarios(
          agora: _agora,
          escolhidos: _escolhidos,
          onMudar: (l) => setState(() => _escolhidos = l),
        ),
      ],
    );
  }
}

/// C239 · RN-213/RN-215: caixa cinza com raio laranja, "É urgente?",
/// "Pedir para hoje, se der" e o interruptor.
class _ChaveUrgente extends StatelessWidget {
  const _ChaveUrgente({required this.valor, required this.onMudar});

  final bool valor;
  final ValueChanged<bool> onMudar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'É urgente? Pedir para hoje, se der',
      toggled: valor,
      child: ExcludeSemantics(
        child: Material(
          color: TatuColors.surfaceGrouped,
          borderRadius: BorderRadius.circular(TatuMedidas.raioCaixa),
          child: InkWell(
            borderRadius: BorderRadius.circular(TatuMedidas.raioCaixa),
            onTap: () => onMudar(!valor),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Row(
                children: [
                  const Icon(
                    TablerIcons.bolt,
                    size: 20,
                    color: TatuColors.warningTexto,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'É urgente?',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          'Pedir para hoje, se der',
                          style: TatuTexto.legenda,
                        ),
                      ],
                    ),
                  ),
                  CupertinoSwitch(
                    value: valor,
                    activeTrackColor: TatuColors.online,
                    inactiveTrackColor: TatuColors.trilho,
                    onChanged: onMudar,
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

/// RN-214: o outro lado pediu para remarcar: escolha a hora e confirme.
class CartaoConfirmarRemarcar extends StatefulWidget {
  const CartaoConfirmarRemarcar({
    super.key,
    required this.titulo,
    required this.remarcacao,
    required this.onConfirmar,
  });

  final String titulo;
  final Remarcacao remarcacao;
  final ValueChanged<int> onConfirmar;

  @override
  State<CartaoConfirmarRemarcar> createState() =>
      _CartaoConfirmarRemarcarState();
}

class _CartaoConfirmarRemarcarState extends State<CartaoConfirmarRemarcar> {
  int? _hora;

  @override
  Widget build(BuildContext context) {
    final rem = widget.remarcacao;
    final h = _hora;
    return FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: 0.91,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
          border: Border.all(color: TatuColors.action, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.titulo,
              style: TatuTexto.nota.copyWith(fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            Text(
              textoOpcao(rem.opcao, clock.now()),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            const Text('Que horas?', style: TatuTexto.nota),
            const SizedBox(height: 8),
            SeletorHora(
              horas: rem.periodo.horas,
              selecionada: h,
              onEscolher: (v) => setState(() => _hora = v),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: h == null ? null : () => widget.onConfirmar(h),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(
                  TatuMedidas.alturaBotaoCartao,
                ),
              ),
              child: Text(
                h == null
                    ? 'Confirmar'
                    : 'Confirmar · ${quandoCurto(rem.opcao.as(h))}',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// C244 · RN-214: "Remarcar retorno" (uma vez, até 12 horas antes):
/// quem pede escolhe o dia e o período; o outro escolhe a hora.
Future<void> remarcarRetorno(
  BuildContext context,
  PedidoRetorno r, {
  required bool cliente,
}) async {
  final e = await mostrarFolha<(DateTime, PeriodoDia)>(
    context,
    builder: (_) => _FolhaRemarcar(retorno: r, cliente: cliente),
  );
  if (e == null) return;
  final ok = retornos.pedirRemarcar(
    r,
    cliente: cliente,
    dia: e.$1,
    periodo: e.$2,
  );
  // Protótipo: a outra pessoa escolhe a hora (1 hora depois do começo).
  final espera = simularAceiteRetorno;
  if (ok && espera != null) {
    Timer(espera, () => retornos.confirmarRemarcar(r, e.$2.inicio + 1));
  }
}

class _FolhaRemarcar extends StatefulWidget {
  const _FolhaRemarcar({required this.retorno, required this.cliente});

  final PedidoRetorno retorno;
  final bool cliente;

  @override
  State<_FolhaRemarcar> createState() => _FolhaRemarcarState();
}

class _FolhaRemarcarState extends State<_FolhaRemarcar> {
  late final _agora = clock.now();
  DateTime? _dia;
  PeriodoDia? _periodo;

  @override
  Widget build(BuildContext context) {
    final r = widget.retorno;
    final ate = r.marcarAte;
    final dias = [
      for (var i = 1; i <= RegrasRetorno.marcarEm.inDays; i++)
        DateTime(_agora.year, _agora.month, _agora.day + i),
    ].where((d) => !d.isAfter(ate)).toList();
    final outro = widget.cliente ? r.oProfissional : r.oCliente;
    final pronto =
        _dia != null &&
        _periodo != null &&
        !OpcaoHorario(_dia!, _periodo!).passou(_agora);
    final limite = '${diaLongo(ate.weekday)}, ${diaMes(ate)}';
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          TatuMedidas.margem,
          10,
          TatuMedidas.margem,
          TatuMedidas.base,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AlcaFolha(),
            const SizedBox(height: TatuMedidas.entreSecoes),
            const Text('Remarcar retorno', style: TatuTexto.tituloFolha),
            const SizedBox(height: 6),
            Text(
              'Marcado: ${_minuscula(quandoRetorno(r.marcadoPara!))}',
              style: TatuTexto.detalhe,
            ),
            const SizedBox(height: TatuMedidas.entreItens + 4),
            CaixaAviso(
              'Dá para remarcar uma vez, até '
              '${RegrasRetorno.antecedenciaRemarcar.inHours} horas antes. '
              'Novo dia até $limite.',
              icone: TablerIcons.info_circle,
            ),
            const SizedBox(height: TatuMedidas.entreItens + 4),
            SeletorDiasRetorno(
              dias: dias,
              selecionado: _dia,
              onEscolher: (d) => setState(() => _dia = d),
            ),
            const SizedBox(height: TatuMedidas.entreItens),
            SeletorPeriodo(
              selecionado: _periodo,
              onEscolher: (p) => setState(() => _periodo = p),
            ),
            const SizedBox(height: TatuMedidas.entreSecoes),
            FilledButton(
              onPressed: pronto
                  ? () => Navigator.of(context).pop((_dia!, _periodo!))
                  : null,
              child: const Text('Pedir para remarcar'),
            ),
            const SizedBox(height: 10),
            Text(
              '${_maiuscula(outro)} escolhe a hora e confirma.',
              textAlign: TextAlign.center,
              style: TatuTexto.nota,
            ),
          ],
        ),
      ),
    );
  }
}

/// C234 · RN-187: folha "A Luiza fez o retorno · O problema foi resolvido?".
Future<void> perguntarResolveu(BuildContext context, PedidoRetorno r) async {
  final sim = await perguntar(
    context,
    icone: TablerIcons.refresh,
    iconeAviso: false,
    titulo:
        '${r.oProfissional[0].toUpperCase()}${r.oProfissional.substring(1)} '
        'fez o retorno',
    texto: 'O problema foi resolvido?',
    confirmar: 'Sim, resolveu',
    cancelar: 'Não, continua o problema',
    nota:
        'Sem resposta em ${RegrasRetorno.resolveuEm.inHours} horas, damos '
        'como resolvido.',
  );
  if (sim == null || !context.mounted) return;
  if (sim) return retornos.resolveu(r, true);
  retornos.resolveu(r, false);
}

/// C250/C252 · RN-231: o pedido de retorno no chat do cliente, num card
/// só que muda de estado. Topo: ícone do serviço, "Pedido de retorno",
/// profissão e data do serviço e a pílula de status. Meio: a descrição
/// entre aspas e as fotos. Embaixo: o que vale agora. Contorno preto
/// enquanto aguarda; cinza depois.
class CartaoRetornoChat extends StatelessWidget {
  const CartaoRetornoChat({
    super.key,
    required this.retorno,
    this.onRemarcar,
  });

  final PedidoRetorno retorno;

  final VoidCallback? onRemarcar;

  /// (texto, cor do texto, fundo) da pílula.
  (String, Color, Color) get _pilula => switch (retorno.situacao) {
    SituacaoRetorno.aguardando => (
      'Aguardando',
      TatuColors.warningTexto,
      TatuColors.warningSoft,
    ),
    SituacaoRetorno.aceito => (
      'Volta aceita',
      TatuColors.onlineTexto,
      TatuColors.onlineSoft,
    ),
    SituacaoRetorno.feito => (
      'Feito',
      TatuColors.onlineTexto,
      TatuColors.onlineSoft,
    ),
    SituacaoRetorno.resolvidoAutomatico || SituacaoRetorno.devolvido => (
      'Devolvido',
      TatuColors.onlineTexto,
      TatuColors.onlineSoft,
    ),
    SituacaoRetorno.emMediacao => (
      'Em análise',
      TatuColors.textSecondary,
      TatuColors.fill,
    ),
    _ => ('Encerrado', TatuColors.textSecondary, TatuColors.fill),
  };

  @override
  Widget build(BuildContext context) {
    final r = retorno;
    final (txt, cor, fundo) = _pilula;
    final aguardando = r.situacao == SituacaoRetorno.aguardando;
    final marcado = r.situacao == SituacaoRetorno.aceito ? r.marcadoPara : null;
    final cinza = const TextStyle(
      fontSize: 13,
      color: TatuColors.textSecondary,
    );
    final embaixo = <Widget>[
      if (aguardando) ...[
        Text(
          '${_maiuscula(r.oProfissional)} responde até '
          '${diaHora(r.respondaAte)}',
          style: cinza,
        ),
      ] else if (marcado != null) ...[
        Text(
          quandoRetorno(marcado),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text.rich(
          TextSpan(
            style: cinza,
            children: [
              const TextSpan(text: 'Código '),
              TextSpan(
                text: r.codigo,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: TatuColors.textPrimary,
                ),
              ),
              const TextSpan(text: ' · passe na hora'),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const SeloVerde('Sem custo', pequeno: true),
            const Spacer(),
            if (onRemarcar != null)
              GestureDetector(
                onTap: onRemarcar,
                behavior: HitTestBehavior.opaque,
                child: const Text(
                  'Remarcar',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: TatuColors.verified,
                  ),
                ),
              ),
          ],
        ),
      ] else if (r.semHorario) ...[
        Text(
          r.horarios.isEmpty
              ? 'Escolha o horário até ${diaHora(r.marqueAte!)}.'
              : '${_maiuscula(r.oProfissional)} vai escolher um dos seus '
                    'horários.',
          style: cinza,
        ),
      ] else
        Text(textoSituacaoCliente(r), style: cinza),
    ];
    return Align(
      alignment: Alignment.centerRight,
      child: FractionallySizedBox(
        widthFactor: 0.91,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            color: TatuColors.bg,
            borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
            border: Border.all(
              color: aguardando ? TatuColors.action : TatuColors.chevron,
              width: 1.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconeProfissaoCirculo(r.servicoNome),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Algo errado',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${profissaoNoGenero(r.servicoNome, feminino: r.profissionalFeminino)}'
                          ' · serviço de ${r.diaServico}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TatuTexto.legenda,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: ShapeDecoration(
                      color: fundo,
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      txt,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: cor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text('“${r.descricao}”', style: const TextStyle(fontSize: 14)),
              if (r.fotos.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final f in r.fotos)
                      MiniaturaProva(foto: f, pequena: true),
                  ],
                ),
              ],
              if (embaixo.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Divider(height: 1, color: TatuColors.trilho),
                const SizedBox(height: 12),
                ...embaixo,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
