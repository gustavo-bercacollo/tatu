import 'package:flutter/foundation.dart';

import '../shared/formatadores.dart' show reaisInteiros;
import 'foto_perfil.dart';
import 'plano_fixo.dart' show diaLongo, diaMes;
import 'retorno.dart' show OpcaoHorario, PeriodoDia, nomeDoDia, textoOpcao;

/// Retorno em um card só (regras v98, #296): o estado que o servidor manda
/// (RN-368) e **todos** os textos do card e da página (RN-369), para
/// cliente e profissional. Nenhuma tela escreve texto de retorno à mão.

/// `retornos.situacao` (migração 20261222000002).
enum EstadoRetorno {
  aguardando('aguardando'),
  dinheiroPedido('dinheiro_pedido'),
  escolhendo('escolhendo'),
  marcado('marcado'),
  aCaminho('a_caminho'),
  noLocal('no_local'),
  arrumando('arrumando'),
  conferindo('conferindo'),
  tatuDecide('tatu_decide'),
  resolvido('resolvido'),
  devolvido('devolvido'),
  tatuPaga('tatu_paga'),
  ausente('ausente'),
  encerrado('encerrado'),
  cancelado('cancelado'),
  decidido('decidido');

  const EstadoRetorno(this.noServidor);

  final String noServidor;

  bool get terminou => index >= resolvido.index;

  static EstadoRetorno? de(Object? s) =>
      values.where((e) => e.noServidor == s).firstOrNull;
}

/// RN-266: as três respostas do Tatu.
enum DecisaoRetorno {
  temDefeito('tem_defeito'),
  naoDaParaSaber('nao_da_para_saber'),
  semDefeito('sem_defeito');

  const DecisaoRetorno(this.noServidor);

  final String noServidor;

  static DecisaoRetorno? de(Object? s) =>
      values.where((e) => e.noServidor == s).firstOrNull;
}

/// Uma linha de "O que aconteceu".
@immutable
class EventoRetorno {
  const EventoRetorno(this.tipo, this.em, {this.meu = false, this.quando});

  final String tipo;
  final DateTime em;

  /// Quem está olhando foi quem fez.
  final bool meu;

  /// O horário marcado ('marcou' e 'mudou').
  final DateTime? quando;
}

/// Foto de prova guardada na pasta do retorno.
@immutable
class FotoRetorno {
  const FotoRetorno({this.caminho, required this.em});

  /// Nulo nas fotos do fluxo antigo, que só guardava a data.
  final String? caminho;
  final DateTime em;

  static FotoRetorno? de(Object? j) {
    final em = j is Map ? _hora(j['em']) : null;
    return em == null
        ? null
        : FotoRetorno(caminho: (j as Map)['caminho'] as String?, em: em);
  }
}

/// RN-214: pedido de mudança esperando resposta.
@immutable
class MudancaRetorno {
  const MudancaRetorno({
    required this.doCliente,
    required this.horarios,
    this.resposta = false,
  });

  final bool doCliente;
  final List<OpcaoHorario> horarios;

  /// O profissional não pôde nos horários do cliente e mandou os dele.
  final bool resposta;
}

DateTime? _hora(Object? s) =>
    s is String ? DateTime.tryParse(s)?.toLocal() : null;

List<OpcaoHorario> _horarios(Object? j) => [
  if (j is List)
    for (final h in j)
      if (h is Map)
        if ((DateTime.tryParse('${h['dia']}'), h['periodo']) case (
          final DateTime d,
          final String p,
        ))
          for (final periodo in PeriodoDia.values)
            if (periodo.name == p) OpcaoHorario(d, periodo),
];

/// O retorno como o servidor manda em `ver_retornos` (só leitura).
@immutable
class Retorno {
  const Retorno({
    required this.id,
    required this.pedidoId,
    required this.versao,
    required this.souCliente,
    required this.estado,
    required this.outroNome,
    required this.profissao,
    required this.valor,
    required this.pedidoEm,
    this.outroId,
    this.outroGenero,
    this.outroFoto,
    this.prazo,
    this.fim,
    this.terminadoEm,
    this.contouFalta = false,
    this.cobre = false,
    this.pix = false,
    this.motivo = '',
    this.descricao = '',
    this.fotos = const [],
    this.horarios = const [],
    this.horariosProfissional = const [],
    this.voltaExtra = false,
    this.marcadoPara,
    this.mudanca,
    this.possoMudar = false,
    this.sairDesde,
    this.atrasado = false,
    this.vaiEsperar = false,
    this.esperaAte,
    this.terminouEm,
    this.codigo,
    this.codigoBloqueado = false,
    this.rua,
    this.fotoPronto,
    this.fotosAgora = const [],
    this.decisao,
    this.desfazerAte,
    this.podePedirRevisao = false,
    this.notaAte,
    this.nota,
    this.seloVoltou = false,
    this.eventos = const [],
    this.descricaoServico = '',
    this.anexosServico = const [],
    this.aviso,
  });

  /// RN-360: a última novidade para mim e quando foi (o mesmo título da
  /// notificação do celular).
  final (String, DateTime)? aviso;

  /// Nulo se faltar o essencial ou vier um estado que este app não conhece.
  static Retorno? de(Object? j) {
    if (j is! Map) return null;
    final estado = EstadoRetorno.de(j['situacao']);
    final pedidoEm = _hora(j['pedido_em']);
    final id = j['id'], pedido = j['pedido_id'];
    if (estado == null || pedidoEm == null || id is! String) return null;
    if (pedido is! String) return null;
    final m = j['mudanca'];
    final e = j['endereco'];
    List<FotoRetorno> fotos(Object? l) => [
      if (l is List)
        for (final f in l) ?FotoRetorno.de(f),
    ];
    return Retorno(
      id: id,
      pedidoId: pedido,
      versao: (j['versao'] as num?)?.toInt() ?? 0,
      souCliente: j['sou_cliente'] == true,
      estado: estado,
      outroId: j['outro_id'] as String?,
      outroNome: (j['outro_nome'] as String?) ?? '',
      outroGenero: j['outro_genero'] as String?,
      outroFoto: FotoPerfil.de({
        'caminho': j['outro_foto'],
        'avatar': j['outro_avatar'],
      }),
      profissao: (j['profissao'] as String?) ?? '',
      valor: ((j['valor_centavos'] as num?) ?? 0) / 100,
      pedidoEm: pedidoEm,
      prazo: _hora(j['prazo']),
      fim: j['fim'] as String?,
      terminadoEm: _hora(j['terminado_em']),
      contouFalta: j['contou_falta'] == true,
      cobre: j['cobre'] == true,
      pix: j['forma_pagamento'] == 'pix',
      motivo: (j['motivo'] as String?) ?? '',
      descricao: (j['descricao'] as String?) ?? '',
      fotos: fotos(j['fotos']),
      horarios: _horarios(j['horarios']),
      horariosProfissional: _horarios(j['horarios_profissional']),
      voltaExtra: j['volta_extra'] == true,
      marcadoPara: _hora(j['marcado_para']),
      mudanca: m is Map
          ? MudancaRetorno(
              doCliente: m['do_cliente'] == true,
              resposta: m['resposta'] == true,
              horarios: _horarios(m['horarios']),
            )
          : null,
      possoMudar: j['posso_mudar'] == true,
      sairDesde: _hora(j['sair_desde']),
      atrasado: j['atrasado'] == true,
      vaiEsperar: j['vai_esperar'] == true,
      esperaAte: _hora(j['espera_ate']),
      terminouEm: _hora(j['terminou_em']),
      codigo: j['codigo'] as String?,
      codigoBloqueado: j['codigo_bloqueado'] == true,
      rua: e is Map ? e['rua'] as String? : null,
      fotoPronto: FotoRetorno.de(j['foto_pronto']),
      fotosAgora: fotos([
        if (j['fotos_agora'] case final List l)
          for (final f in l)
            if (f is Map && f['do_cliente'] == (j['sou_cliente'] == true)) f,
      ]),
      decisao: DecisaoRetorno.de(j['decisao']),
      desfazerAte: _hora(j['desfazer_ate']),
      podePedirRevisao: j['pode_pedir_revisao'] == true,
      notaAte: _hora(j['nota_ate']),
      nota: (j['nota'] as num?)?.toInt(),
      seloVoltou: j['selo_voltou'] == true,
      descricaoServico: (j['descricao_servico'] as String?) ?? '',
      aviso: switch (j['aviso']) {
        {'titulo': final String t, 'em': final em} => switch (_hora(em)) {
          final h? => (t, h),
          null => null,
        },
        _ => null,
      },
      anexosServico: [
        if (j['anexos_servico'] case final List l)
          for (final a in l)
            if (a is Map)
              if ((a['nome'], a['caminho']) case (
                final String nome,
                final String caminho,
              ))
                (nome, caminho),
      ],
      eventos: [
        if (j['eventos'] case final List l)
          for (final v in l)
            if (v is Map)
              if (_hora(v['em']) case final em?)
                EventoRetorno(
                  '${v['tipo']}',
                  em,
                  meu: v['meu'] == true,
                  quando: v['dados'] is Map
                      ? _hora((v['dados'] as Map)['quando'])
                      : null,
                ),
      ],
    );
  }

  final String id;

  /// O retorno é sempre achado por aqui, nunca pelo nome (RN-368, #293).
  final String pedidoId;

  /// Vai em toda ação: se o estado mudou, o servidor recusa (RN-368).
  final int versao;
  final bool souCliente;
  final EstadoRetorno estado;
  final String? outroId;
  final String outroNome;
  final String? outroGenero;
  final FotoPerfil? outroFoto;
  final String profissao;
  final double valor;
  final DateTime pedidoEm;
  final DateTime? prazo;
  final String? fim;
  final DateTime? terminadoEm;
  final bool contouFalta;

  /// RN-188: o dinheiro preso cobre o serviço. Só aí se promete devolver.
  final bool cobre;

  /// RN-36: pagou com Pix, então a devolução volta pelo Pix.
  final bool pix;

  /// RN-269: por onde o dinheiro volta e em quanto tempo.
  String get comoVolta =>
      'O dinheiro volta no ${pix ? 'seu Pix' : 'cartão'} em até 7 dias.';
  final String motivo;
  final String descricao;
  final List<FotoRetorno> fotos;
  final List<OpcaoHorario> horarios;
  final List<OpcaoHorario> horariosProfissional;
  final bool voltaExtra;
  final DateTime? marcadoPara;
  final MudancaRetorno? mudanca;
  final bool possoMudar;
  final DateTime? sairDesde;
  final bool atrasado;
  final bool vaiEsperar;
  final DateTime? esperaAte;
  final DateTime? terminouEm;

  /// RN-39: só o cliente recebe.
  final String? codigo;
  final bool codigoBloqueado;
  final String? rua;
  final FotoRetorno? fotoPronto;

  /// RN-265: as fotos de agora que **eu** mandei (o servidor não manda as
  /// do outro).
  final List<FotoRetorno> fotosAgora;
  final DecisaoRetorno? decisao;
  final DateTime? desfazerAte;
  final bool podePedirRevisao;
  final DateTime? notaAte;
  final int? nota;
  final bool seloVoltou;
  final List<EventoRetorno> eventos;

  /// Para "Chamar outro …" (RN-366): a descrição e as fotos do pedido
  /// (nome e caminho; só o cliente recebe).
  final String descricaoServico;
  final List<(String, String)> anexosServico;

  bool aconteceu(String tipo) => eventos.any((e) => e.tipo == tipo);

  /// O outro pediu para mudar e espera a minha resposta.
  bool get pediramParaMudar =>
      estado == EstadoRetorno.marcado &&
      mudanca != null &&
      mudanca!.doCliente != souCliente;
}

/// O que os botões do retorno fazem (o texto vem em [BotaoRetorno]).
enum AcaoRetorno {
  marcarHorario,
  escolherHorario,
  mudarHorario,
  naoPossoOuNaoConcordo,
  devolver,
  servicoCerto,
  estouACaminho,
  cheguei,
  ninguemAtende,
  terminei,
  voltarOutroDia,
  ficou,
  aindaNao,
  vouEsperar,
  queroDinheiro,
  cancelar,
  mandarFoto,
  pedirRevisao,
  chamarOutro,
}

/// principal = preto; secundario = cinza; link = só texto; linkCinza.
enum EstiloBotaoRetorno { principal, secundario, link, linkCinza }

@immutable
class BotaoRetorno {
  const BotaoRetorno(
    this.acao,
    this.texto, [
    this.estilo = EstiloBotaoRetorno.principal,
    this.camera = false,
  ]);

  final AcaoRetorno acao;
  final String texto;
  final EstiloBotaoRetorno estilo;
  final bool camera;
}

/// RN-363: as etapas e até onde o retorno andou: [posicao] + 1 barrinhas
/// cheias (2.5 = três e meia).
@immutable
class EtapasRetorno {
  const EtapasRetorno(this.nomes, this.posicao, {this.verde = false});

  final List<String> nomes;
  final double posicao;
  final bool verde;

  /// A etapa de agora: a última barrinha com algum preenchimento.
  int get atual => posicao.ceil();
}

/// Tudo o que o card e a página escrevem num estado.
@immutable
class FrasesRetorno {
  const FrasesRetorno({
    required this.titulo,
    this.texto = '',
    this.responda,
    this.nota,
    this.legal,
    this.botoes = const [],
    this.naPagina = const [],
    this.embaixo = const [],
    this.mostrarProblema = false,
    this.digitarCodigo = false,
  });

  final String titulo;
  final String texto;

  /// "Responda até quinta, 14:30" (laranja, com relógio).
  final String? responda;

  /// Linha com o escudo, só na página (o que acontece com o dinheiro).
  final String? nota;

  /// Embaixo do cartão, nas decisões (RN-266).
  final String? legal;

  /// No card e na página.
  final List<BotaoRetorno> botoes;

  /// Só na página, no mesmo cartão.
  final List<BotaoRetorno> naPagina;

  /// Só na página, depois de "O que aconteceu".
  final List<BotaoRetorno> embaixo;

  /// O card do profissional mostra o problema e a foto antes de responder.
  final bool mostrarProblema;

  /// O profissional digita o código aqui.
  final bool digitarCodigo;

  /// RN-367: ponto vermelho na aba Atividade.
  bool get minhaVez =>
      digitarCodigo ||
      botoes.any(
        (b) =>
            b.estilo == EstiloBotaoRetorno.principal &&
            b.acao != AcaoRetorno.chamarOutro,
      );
}

/// Como falar de alguém: "A Luiza", "ela". Quem não é mulher nem homem é
/// chamado só pelo nome, sem adivinhar.
class PessoaRetorno {
  PessoaRetorno(String nome, this._genero)
    : nome = nome.trim().split(RegExp(r'\s+')).first;

  final String nome;
  final String? _genero;

  bool get _ela => _genero == 'mulher';
  bool get _ele => _genero == 'homem';

  /// "A Luiza" / "a Luiza".
  String get oNome => _ela
      ? 'A $nome'
      : _ele
      ? 'O $nome'
      : nome;
  String get aoMeio => _ela
      ? 'a $nome'
      : _ele
      ? 'o $nome'
      : nome;

  /// "da Ana".
  String get doMeio => _ela || _ele ? 'd$aoMeio' : 'de $nome';

  /// "Ela" / "ela" (sem gênero: o nome).
  String get ela => _ela
      ? 'ela'
      : _ele
      ? 'ele'
      : nome;
  String get elaInicio => ela[0].toUpperCase() + ela.substring(1);
  String get dela => _ela
      ? 'dela'
      : _ele
      ? 'dele'
      : 'de $nome';
}

String _m(String s) => s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);

/// "9h" / "9:40".
String horaRetorno(DateTime d) => d.minute == 0 ? '${d.hour}h' : _relogio(d);

String _relogio(DateTime d) =>
    '${d.hour}:${d.minute.toString().padLeft(2, '0')}';

/// Dias de calendário entre os dois (sem errar no horário de verão).
int _dias(DateTime de, DateTime ate) => DateTime.utc(
  ate.year,
  ate.month,
  ate.day,
).difference(DateTime.utc(de.year, de.month, de.day)).inDays;

/// "Hoje", "Ontem", "Quarta" ou "10 nov".
String diaRetorno(DateTime d, DateTime agora) {
  final n = _dias(agora, d);
  if (n == -1) return 'Ontem';
  return n.abs() < 7 ? nomeDoDia(d, agora) : diaMes(d);
}

/// "quinta, 14:30" (prazos).
String ateQuando(DateTime d, DateTime agora) =>
    '${_m(diaRetorno(d, agora))}, ${_relogio(d)}';

/// "quinta, 15:10": prazo que já passou, sempre pelo dia da semana.
String _passou(DateTime d, DateTime agora) =>
    '${_dias(agora, d).abs() < 7 ? diaLongo(d.weekday) : diaMes(d)}, '
    '${_relogio(d)}';

/// "amanhã, 9h" (o retorno marcado).
String quandoVolta(DateTime d, DateTime agora) =>
    '${_m(diaRetorno(d, agora))}, ${horaRetorno(d)}';

/// "Hoje, 14:30" (O que aconteceu, fotos).
String quandoFoi(DateTime d, DateTime agora) =>
    '${diaRetorno(d, agora)}, ${_relogio(d)}';

// ---------------------------------------------------------------- horários

/// RN-213: os 7 dias do calendário.
List<DateTime> diasDoRetorno(DateTime agora) => [
  for (var i = 0; i < 7; i++) DateTime(agora.year, agora.month, agora.day + i),
];

/// RN-213: horas que ainda dá para marcar no período; hoje, só da próxima
/// hora cheia em diante. Vazio = o período já passou.
List<int> horasLivres(OpcaoHorario o, DateTime agora) => [
  for (final h in o.periodo.horas)
    if (o.as(h).isAfter(agora)) h,
];

/// Todos os períodos que ainda dá para marcar.
List<OpcaoHorario> horariosLivres(DateTime agora) => [
  for (final d in diasDoRetorno(agora))
    for (final p in PeriodoDia.values)
      if (horasLivres(OpcaoHorario(d, p), agora).isNotEmpty) OpcaoHorario(d, p),
];

/// RN-213: a linha "Escolher horários" depois de escolher:
/// ("2 horários", "Amanhã de manhã, quinta à tarde").
(String, String) resumoHorarios(List<OpcaoHorario> l, DateTime agora) {
  if (l.isEmpty) return ('Escolher horários', '');
  if (l.length > 2 && horariosLivres(agora).every(l.contains)) {
    return ('Qualquer horário', 'Nos próximos 7 dias');
  }
  final primeiro = textoOpcao(l.first, agora);
  return (
    l.length == 1 ? '1 horário' : '${l.length} horários',
    switch (l.length) {
      1 => primeiro,
      2 => '$primeiro, ${_m(textoOpcao(l[1], agora))}',
      _ => '$primeiro e mais ${l.length - 1}',
    },
  );
}

// ------------------------------------------------------------------ etapas

/// RN-363. [caminho] é a parte do trajeto já feita em "a caminho" (0 a 1);
/// sem saber, a barrinha fica pela metade.
EtapasRetorno etapasDoRetorno(Retorno r, {double? caminho}) {
  const todas = ['Aviso', 'Marcado', 'No local', 'Resolvido'];
  switch (r.estado) {
    case EstadoRetorno.aguardando:
      return const EtapasRetorno(todas, 0);
    case EstadoRetorno.dinheiroPedido:
      return const EtapasRetorno(['Aviso', 'Resposta', 'Resolvido'], 0);
    case EstadoRetorno.escolhendo:
      return EtapasRetorno(todas, r.voltaExtra ? 1 : 0.5);
    case EstadoRetorno.marcado:
      return const EtapasRetorno(todas, 1);
    case EstadoRetorno.aCaminho:
      return EtapasRetorno(todas, 1 + (caminho ?? 0.5).clamp(0.0, 1.0));
    case EstadoRetorno.noLocal || EstadoRetorno.arrumando:
      return const EtapasRetorno(todas, 2);
    case EstadoRetorno.conferindo:
      return const EtapasRetorno(todas, 2.5);
    case EstadoRetorno.tatuDecide:
      return r.aconteceu('explicou')
          ? const EtapasRetorno(['Aviso', 'O Tatu olha', 'Decisão'], 1)
          : const EtapasRetorno([
              'Aviso',
              'Marcado',
              'No local',
              'Decisão',
            ], 2.5);
    case EstadoRetorno.resolvido:
      return const EtapasRetorno(todas, 3, verde: true);
    default:
  }
  // Terminou por outro caminho: só as etapas que existiram.
  final nomes = [
    'Aviso',
    if (r.aconteceu('marcou')) 'Marcado',
    if (r.aconteceu('chegou')) 'No local',
    if (r.aconteceu('explicou')) 'O Tatu olha',
    switch (r.estado) {
      EstadoRetorno.devolvido => 'Devolvido',
      EstadoRetorno.cancelado => 'Cancelado',
      EstadoRetorno.decidido => 'Decidido',
      _ => 'Encerrado',
    },
  ];
  return EtapasRetorno(nomes, nomes.length - 1);
}

// ------------------------------------------------------------------ frases

const _legal =
    'Vale para o valor no app. Seus direitos no Procon e na Justiça continuam.';

const _revisao = BotaoRetorno(
  AcaoRetorno.pedirRevisao,
  'Pedir revisão',
  EstiloBotaoRetorno.link,
);

/// RN-369: as frases de [r] para quem está olhando. [minutos]: tempo até
/// chegar, em "a caminho" (nulo = não sabemos, e aí não aparece).
FrasesRetorno frasesDoRetorno(Retorno r, DateTime agora, {int? minutos}) =>
    r.souCliente ? _cliente(r, agora, minutos) : _profissional(r, agora);

FrasesRetorno _cliente(Retorno r, DateTime agora, int? minutos) {
  final p = PessoaRetorno(r.outroNome, r.outroGenero);
  final valor = reaisInteiros(r.valor);
  final prof = _m(r.profissao);
  final ate = r.prazo == null ? '' : ateQuando(r.prazo!, agora);
  final quando = r.marcadoPara == null
      ? ''
      : quandoVolta(r.marcadoPara!, agora);

  // RN-188: só promete o que vai acontecer.
  String seNao(String oQue) => r.cobre
      ? 'Se ${p.ela} não $oQue, seus $valor voltam para você.'
      : 'Se ${p.ela} não $oQue, o Tatu paga outro $prof, até $valor.';
  const cancelar = BotaoRetorno(
    AcaoRetorno.cancelar,
    'Não preciso mais do retorno',
    EstiloBotaoRetorno.linkCinza,
  );
  const dinheiro = BotaoRetorno(
    AcaoRetorno.queroDinheiro,
    'Prefiro meu dinheiro de volta',
    EstiloBotaoRetorno.linkCinza,
  );
  const escolher = BotaoRetorno(
    AcaoRetorno.escolherHorario,
    'Escolher horário',
  );
  final chamarOutro = [
    BotaoRetorno(AcaoRetorno.chamarOutro, 'Chamar outro $prof'),
  ];

  switch (r.estado) {
    case EstadoRetorno.aguardando:
      return FrasesRetorno(
        titulo: 'Avisamos ${p.aoMeio}',
        texto:
            '${p.elaInicio} responde até $ate. '
            'Você não precisa fazer nada agora.',
        nota: seNao('responder'),
        embaixo: const [dinheiro, cancelar],
      );
    case EstadoRetorno.dinheiroPedido:
      return FrasesRetorno(
        titulo: 'Pedimos seu dinheiro de volta',
        texto:
            '${p.oNome} responde até $ate. '
            'Você não precisa fazer nada agora.',
        nota: seNao('responder'),
        embaixo: const [cancelar],
      );
    case EstadoRetorno.escolhendo:
      return FrasesRetorno(
        titulo: r.voltaExtra
            ? '${p.oNome} precisa voltar'
            : '${p.oNome} mandou outros horários',
        responda: 'Responda até $ate',
        texto: r.voltaExtra
            ? 'Não deu para terminar hoje.'
            : 'Os seus não deram para ${p.ela}.',
        nota:
            'Se nenhum servir, '
            '${r.cobre ? 'seus $valor voltam para você' : 'o Tatu paga outro $prof, até $valor'}. '
            'Sem resposta, o retorno se encerra.',
        botoes: const [escolher],
        embaixo: const [cancelar],
      );
    case EstadoRetorno.marcado:
      if (r.atrasado) {
        return FrasesRetorno(
          titulo: p._ela
              ? '${p.oNome} está atrasada'
              : p._ele
              ? '${p.oNome} está atrasado'
              : '${p.oNome} se atrasou',
          texto:
              'Era às ${horaRetorno(r.marcadoPara!)}. '
              'Já avisamos que você está esperando.',
          botoes: [
            if (!r.vaiEsperar)
              const BotaoRetorno(AcaoRetorno.vouEsperar, 'Vou esperar'),
            dinheiro,
          ],
          embaixo: const [cancelar],
        );
      }
      if (r.pediramParaMudar) {
        return FrasesRetorno(
          titulo: '${p.oNome} pediu para mudar',
          texto: 'Até você responder, vale $quando.',
          botoes: const [escolher],
          nota: seNao('vier'),
          embaixo: const [dinheiro, cancelar],
        );
      }
      final hoje = _dias(agora, r.marcadoPara!) == 0;
      return FrasesRetorno(
        titulo: '${p.oNome} volta $quando',
        texto: r.mudanca != null
            ? 'Você pediu para mudar. Até ${p.ela} responder, '
                  'este horário vale.'
            : hoje
            ? 'A gente te avisa quando ${p.ela} sair.'
            : 'Sem custo. A gente te lembra antes.',
        naPagina: [
          if (r.possoMudar)
            const BotaoRetorno(
              AcaoRetorno.mudarHorario,
              'Mudar horário',
              EstiloBotaoRetorno.link,
            ),
        ],
        nota: seNao('vier'),
        embaixo: const [dinheiro, cancelar],
      );
    case EstadoRetorno.aCaminho:
      return FrasesRetorno(
        titulo: '${p.oNome} está a caminho',
        texto:
            '${minutos == null ? '' : 'Chega em $minutos min. '}'
            'Na porta, passe este código:',
      );
    case EstadoRetorno.noLocal:
      final espera = r.esperaAte;
      return FrasesRetorno(
        titulo: '${p.oNome} chegou',
        texto: espera == null || !agora.isBefore(espera)
            ? 'Passe este código:'
            : '${p.elaInicio} te espera até ${_relogio(espera)}. '
                  'Passe este código:',
      );
    case EstadoRetorno.arrumando:
      return FrasesRetorno(
        titulo: '${p.oNome} está arrumando',
        texto: 'Quando ${p.ela} terminar, você confere.',
      );
    case EstadoRetorno.conferindo:
      final t = r.terminouEm;
      return FrasesRetorno(
        titulo: 'Ficou bom agora?',
        texto:
            '${p.oNome} terminou${t == null ? '' : ' às ${_relogio(t)}'}. '
            'Se não ficou, uma pessoa do Tatu decide.',
        botoes: const [
          BotaoRetorno(AcaoRetorno.ficou, 'Ficou'),
          BotaoRetorno(
            AcaoRetorno.aindaNao,
            'Ainda não',
            EstiloBotaoRetorno.secundario,
          ),
        ],
        nota: 'Sem resposta até $ate, conta como resolvido.',
      );
    case EstadoRetorno.tatuDecide:
      final dia = r.prazo == null ? '' : _m(diaRetorno(r.prazo!, agora));
      return FrasesRetorno(
        titulo: 'Agora o Tatu decide',
        texto: r.aconteceu('explicou')
            ? '${p.oNome} acha que o serviço está certo. '
                  'Uma pessoa vai ver as fotos e responde até $dia.'
            : 'Uma pessoa vai ver as fotos e a conversa. '
                  'A resposta chega até $dia.',
        naPagina: const [_fotoDeAgora],
      );
    case EstadoRetorno.resolvido:
      if (r.fim == 'sem_resposta') {
        final ate = r.terminadoEm == null
            ? ''
            : ' até ${_passou(r.terminadoEm!, agora)}';
        return FrasesRetorno(
          titulo: 'Resolvido',
          texto:
              'Você não respondeu$ate.'
              '${r.podePedirRevisao ? ' Se ainda não ficou bom, '
                        'peça revisão em até 7 dias.' : ''}',
          naPagina: [if (r.podePedirRevisao) _revisao],
        );
      }
      final podeNota = r.notaAte != null && agora.isBefore(r.notaAte!);
      return FrasesRetorno(
        titulo: 'Resolvido',
        texto:
            'Que bom que deu certo.'
            '${podeNota ? ' Quer mudar sua nota para ${p.aoMeio}?' : ''}',
      );
    case EstadoRetorno.devolvido || EstadoRetorno.tatuPaga:
      final porque = switch (r.fim) {
        'devolveu' => '${p.oNome} devolveu.',
        'nao_veio' => '${p.oNome} não veio.',
        'sem_horario' => 'Não deu horário para os dois.',
        'suspenso' => '${p.oNome} não pode mais atender pelo Tatu.',
        _ => '${p.oNome} não respondeu${r.cobre ? ' a tempo' : ''}.',
      };
      if (r.estado == EstadoRetorno.tatuPaga) {
        return FrasesRetorno(
          titulo: 'O Tatu paga outro $prof',
          texto: '$porque Chame outra pessoa e o Tatu paga até $valor.',
          botoes: chamarOutro,
        );
      }
      // Caso do fluxo antigo, sem saldo: diz o que aconteceu e não promete
      // dinheiro (RN-188). Nos novos, vem "tatu_paga".
      if (!r.cobre) {
        return FrasesRetorno(
          titulo: porque.substring(0, porque.length - 1),
          botoes: chamarOutro,
        );
      }
      return FrasesRetorno(
        titulo: '$valor estão voltando',
        texto: '$porque ${r.comoVolta}',
        botoes: chamarOutro,
      );
    case EstadoRetorno.ausente:
      return FrasesRetorno(
        titulo: '${p.oNome} foi e não te achou',
        texto:
            '${p.elaInicio} esperou 10 minutos. O retorno foi encerrado e '
            'os $valor ficam com ${p.ela}.${_engano(r)}',
        naPagina: [if (r.podePedirRevisao) _revisao],
      );
    case EstadoRetorno.encerrado:
      final ate = r.terminadoEm == null
          ? ''
          : ' até ${_passou(r.terminadoEm!, agora)}';
      return FrasesRetorno(
        titulo: 'O retorno foi encerrado',
        texto:
            'Você não escolheu um horário$ate. '
            'Os $valor ficam com ${p.aoMeio}.${_engano(r)}',
        naPagina: [if (r.podePedirRevisao) _revisao],
      );
    case EstadoRetorno.cancelado:
      return FrasesRetorno(
        titulo: 'Você cancelou o retorno',
        texto:
            'Os $valor ficam com ${p.aoMeio}. Se o problema voltar, '
            'fale com a gente pela Ajuda.',
      );
    case EstadoRetorno.decidido:
      return switch (r.decisao) {
        DecisaoRetorno.semDefeito => FrasesRetorno(
          titulo: 'O serviço está certo',
          texto:
              'Vimos as fotos e não achamos defeito. '
              'O valor fica com ${p.aoMeio}.',
          legal: _legal,
        ),
        // RN-188: sem saldo, o Tatu paga outro.
        DecisaoRetorno.temDefeito when !r.cobre => FrasesRetorno(
          titulo: 'O Tatu paga outro $prof',
          texto:
              'Vimos as fotos e ainda tem defeito. '
              'Chame outra pessoa e o Tatu paga até $valor.',
          botoes: chamarOutro,
          legal: _legal,
        ),
        // Metade sem saldo: não promete dinheiro.
        _ when !r.cobre => const FrasesRetorno(
          titulo: 'O Tatu decidiu',
          texto: 'As fotos não mostraram com certeza o que aconteceu.',
          legal: _legal,
        ),
        DecisaoRetorno.temDefeito => FrasesRetorno(
          titulo: '$valor estão voltando',
          texto:
              'Vimos as fotos e ainda tem defeito. '
              '${r.comoVolta}',
          botoes: chamarOutro,
          legal: _legal,
        ),
        _ => FrasesRetorno(
          titulo: '${reaisInteiros(r.valor / 2)} voltam para você',
          texto:
              'As fotos não mostraram com certeza o que aconteceu. '
              'Dividimos no meio.',
          legal: _legal,
        ),
      };
  }
}

const _fotoDeAgora = BotaoRetorno(
  AcaoRetorno.mandarFoto,
  'Mandar foto de agora',
  EstiloBotaoRetorno.secundario,
  true,
);

String _engano(Retorno r) =>
    r.podePedirRevisao ? ' Foi engano? Peça revisão em até 7 dias.' : '';

FrasesRetorno _profissional(Retorno r, DateTime agora) {
  final p = PessoaRetorno(r.outroNome, r.outroGenero);
  final valor = reaisInteiros(r.valor);
  final ate = r.prazo == null ? '' : ateQuando(r.prazo!, agora);
  final quando = r.marcadoPara == null
      ? ''
      : quandoVolta(r.marcadoPara!, agora);
  final liberado = '$valor liberados e nenhuma falta.';
  final volta = 'Os $valor voltam para ${p.aoMeio}';
  final divida =
      'O Tatu vai pagar outra pessoa para ${p.aoMeio}. '
      'Você fica devendo até $valor';
  final revisao = [if (r.podePedirRevisao) _revisao];
  final semResposta = r.cobre
      ? 'Sem resposta, os $valor voltam para ${p.aoMeio} e conta 1 falta.'
      : 'Sem resposta, conta 1 falta.';
  const sair = BotaoRetorno(AcaoRetorno.estouACaminho, 'Estou a caminho');

  switch (r.estado) {
    case EstadoRetorno.aguardando:
      return FrasesRetorno(
        titulo: '${p.oNome} pediu um retorno',
        responda: 'Responda até $ate',
        // Só na página: no card entra o problema no lugar.
        nota: semResposta,
        mostrarProblema: true,
        botoes: const [
          BotaoRetorno(AcaoRetorno.marcarHorario, 'Marcar horário'),
        ],
        naPagina: const [
          BotaoRetorno(
            AcaoRetorno.naoPossoOuNaoConcordo,
            'Não posso ou não concordo',
            EstiloBotaoRetorno.link,
          ),
        ],
      );
    case EstadoRetorno.dinheiroPedido:
      return FrasesRetorno(
        titulo: '${p.oNome} quer o dinheiro de volta',
        responda: 'Responda até $ate',
        nota: semResposta,
        mostrarProblema: true,
        botoes: [
          BotaoRetorno(AcaoRetorno.devolver, 'Devolver $valor'),
          const BotaoRetorno(
            AcaoRetorno.servicoCerto,
            'O serviço está certo',
            EstiloBotaoRetorno.link,
          ),
        ],
      );
    case EstadoRetorno.escolhendo:
      return FrasesRetorno(
        titulo: 'Perguntamos para ${p.aoMeio}',
        texto: 'Quando ${p.ela} escolher, a gente te avisa.',
      );
    case EstadoRetorno.marcado:
      if (r.atrasado) {
        return FrasesRetorno(
          titulo: 'Era para ser às ${horaRetorno(r.marcadoPara!)}',
          texto:
              '${p.oNome} está esperando. Se você não for, '
              '${r.cobre ? 'os $valor voltam para ${p.ela} e ' : ''}'
              'conta 1 falta.',
          botoes: const [sair],
        );
      }
      final podeSair = r.sairDesde != null && !agora.isBefore(r.sairDesde!);
      if (r.pediramParaMudar) {
        return FrasesRetorno(
          titulo: '${p.oNome} pediu para mudar',
          texto: 'Até você responder, vale $quando.',
          botoes: [
            const BotaoRetorno(AcaoRetorno.escolherHorario, 'Escolher horário'),
            // Chegou a hora de sair e o horário antigo ainda vale (RN-214).
            if (podeSair)
              const BotaoRetorno(
                AcaoRetorno.estouACaminho,
                'Estou a caminho',
                EstiloBotaoRetorno.link,
              ),
          ],
        );
      }
      final rua = r.rua == null ? '' : r.rua!;
      return FrasesRetorno(
        titulo: 'Você volta $quando',
        texto: r.mudanca != null
            ? 'Você pediu para mudar. Até ${p.aoMeio} responder, '
                  'este horário vale.'
            : podeSair
            ? rua
            : '${rua.isEmpty ? '' : '$rua. '}A gente te lembra antes.',
        botoes: [if (podeSair) sair],
        naPagina: [
          if (r.possoMudar)
            const BotaoRetorno(
              AcaoRetorno.mudarHorario,
              'Mudar horário',
              EstiloBotaoRetorno.link,
            ),
        ],
      );
    case EstadoRetorno.aCaminho:
      return FrasesRetorno(
        titulo: '${p.oNome} está te esperando',
        texto: r.rua ?? '',
        botoes: const [BotaoRetorno(AcaoRetorno.cheguei, 'Cheguei')],
      );
    case EstadoRetorno.noLocal:
      final faltam = r.esperaAte == null
          ? 0
          : (r.esperaAte!.difference(agora).inSeconds / 60).ceil();
      return FrasesRetorno(
        titulo: 'Peça o código para ${p.aoMeio}',
        texto: 'Ele aparece no celular ${p.dela}.',
        digitarCodigo: true,
        botoes: [
          BotaoRetorno(
            AcaoRetorno.ninguemAtende,
            faltam > 0
                ? 'Ninguém atende? Encerre em $faltam min'
                : 'Ninguém atende?',
            faltam > 0 ? EstiloBotaoRetorno.linkCinza : EstiloBotaoRetorno.link,
          ),
        ],
      );
    case EstadoRetorno.arrumando:
      return FrasesRetorno(
        titulo: 'Mãos à obra',
        texto: 'No fim, tire uma foto e ${p.aoMeio} confere.',
        botoes: [
          const BotaoRetorno(
            AcaoRetorno.terminei,
            'Terminei',
            EstiloBotaoRetorno.principal,
            true,
          ),
          if (!r.voltaExtra)
            const BotaoRetorno(
              AcaoRetorno.voltarOutroDia,
              'Preciso voltar outro dia',
              EstiloBotaoRetorno.link,
            ),
        ],
      );
    case EstadoRetorno.conferindo:
      return FrasesRetorno(
        titulo: 'Falta ${p.aoMeio} conferir',
        texto: 'Se ${p.ela} não responder até $ate, conta como resolvido.',
      );
    case EstadoRetorno.tatuDecide:
      final dia = r.prazo == null ? '' : _m(diaRetorno(r.prazo!, agora));
      final explicou = r.aconteceu('explicou');
      return FrasesRetorno(
        titulo: 'Agora o Tatu decide',
        texto: explicou
            ? 'Uma pessoa vai ver as fotos e a conversa. '
                  'A resposta chega até $dia.'
            : '${p.oNome} disse que ainda não ficou bom. '
                  'Uma pessoa vai ver as fotos e responde até $dia.',
        naPagina: [if (!explicou) _fotoDeAgora],
      );
    case EstadoRetorno.resolvido:
      return FrasesRetorno(
        titulo: 'Resolvido',
        texto: r.fim == 'sem_resposta'
            ? '${p.oNome} não respondeu em 48 horas. $liberado'
            : liberado,
      );
    case EstadoRetorno.devolvido || EstadoRetorno.tatuPaga:
      if (r.fim == 'devolveu') {
        return FrasesRetorno(
          titulo: 'Você devolveu $valor',
          texto: r.estado == EstadoRetorno.tatuPaga
              ? '$divida. Você não leva falta.'
              : '${p.oNome} já sabe. Você não leva falta.',
        );
      }
      final outraPessoa = r.estado == EstadoRetorno.tatuPaga;
      return FrasesRetorno(
        titulo: switch (r.fim) {
          'nao_veio' => 'Você não foi ao retorno',
          'sem_horario' => 'Não deu horário para os dois',
          'suspenso' => 'O retorno foi encerrado',
          _ => 'O prazo passou',
        },
        texto: r.contouFalta
            ? '${outraPessoa ? divida : volta} e conta 1 falta.'
            : '${outraPessoa ? divida : volta}.'
                  '${r.fim == 'sem_horario' ? ' Você não leva falta.' : ''}',
        naPagina: revisao,
      );
    case EstadoRetorno.ausente:
      return FrasesRetorno(
        titulo: 'Você cumpriu o retorno',
        texto: '${p.oNome} não estava. $liberado',
      );
    case EstadoRetorno.encerrado:
      return FrasesRetorno(
        titulo: 'O retorno foi encerrado',
        texto: '${p.oNome} não escolheu um horário. $liberado',
      );
    case EstadoRetorno.cancelado:
      return FrasesRetorno(
        titulo: '${p.oNome} cancelou o retorno',
        texto: liberado,
      );
    case EstadoRetorno.decidido:
      return switch (r.decisao) {
        DecisaoRetorno.semDefeito => FrasesRetorno(
          titulo: 'O serviço está certo',
          texto: 'Vimos as fotos e não achamos defeito. $liberado',
          legal: _legal,
        ),
        DecisaoRetorno.temDefeito => FrasesRetorno(
          titulo: r.cobre ? 'Os $valor vão para ${p.aoMeio}' : 'O Tatu decidiu',
          texto:
              'Vimos as fotos e ainda tem defeito. '
              '${r.cobre ? 'Conta 1 falta.' : '$divida e conta 1 falta.'}',
          legal: _legal,
        ),
        _ => FrasesRetorno(
          titulo: '${reaisInteiros(r.valor / 2)} ficam com você',
          texto:
              'As fotos não mostraram com certeza o que aconteceu. '
              'Dividimos no meio, sem falta.',
          legal: _legal,
        ),
      };
  }
}

// --------------------------------------------------------- O que aconteceu

/// RN-362: as linhas de "O que aconteceu", da mais nova para a mais
/// antiga. O que não ajuda ninguém (atraso, código) fica de fora.
List<(String, DateTime)> historicoDoRetorno(Retorno r) {
  final p = PessoaRetorno(r.outroNome, r.outroGenero);
  String quem(EventoRetorno e, String fez) =>
      e.meu ? 'Você $fez' : '${p.oNome} $fez';
  String? texto(EventoRetorno e) => switch (e.tipo) {
    'pediu' => quem(e, 'avisou'),
    'marcou' => 'Retorno marcado',
    'mandou_horarios' => quem(e, 'mandou outros horários'),
    'voltar_outro_dia' => quem(
      e,
      e.meu ? 'precisa voltar outro dia' : 'precisa voltar',
    ),
    'pediu_mudar' => quem(e, 'pediu para mudar'),
    'mudou' => 'Horário mudado',
    'manteve' => 'Horário mantido',
    'pediu_dinheiro' => quem(e, 'pediu o dinheiro'),
    'saiu' => quem(e, 'saiu'),
    'chegou' => quem(e, 'chegou'),
    'terminou' => quem(e, 'terminou'),
    'ficou' => quem(e, 'disse que ficou bom'),
    'ainda_nao' => quem(e, 'disse que ainda não'),
    'explicou' => quem(e, 'explicou o serviço'),
    'devolveu' => quem(e, 'devolveu'),
    'cancelou' => quem(e, 'cancelou'),
    'sem_horario' => 'Nenhum horário serviu',
    'nao_veio' => r.souCliente ? '${p.oNome} não veio' : 'Você não foi',
    'ausente' =>
      r.souCliente ? '${p.oNome} esperou 10 min' : 'Você esperou 10 min',
    'nao_respondeu' || 'nao_escolheu' => 'O prazo terminou',
    'decidiu' => 'O Tatu decidiu',
    'pediu_revisao' => quem(e, 'pediu revisão'),
    _ => null,
  };
  return [
    for (final e in r.eventos.reversed)
      if (texto(e) case final t?) (t, e.em),
  ];
}

// -------------------------------------------------------------------- chat

/// RN-231: as linhas cinzas do chat, no lugar em que aconteceram.
List<(String, DateTime)> avisosDoRetornoNoChat(Retorno r, DateTime agora) {
  final p = PessoaRetorno(r.outroNome, r.outroGenero);
  final linhas = <(String, DateTime)>[];
  for (final e in r.eventos) {
    final quando = e.quando == null ? '' : quandoVolta(e.quando!, agora);
    final texto = switch (e.tipo) {
      'pediu' => '${e.meu ? 'Você' : p.oNome} pediu um retorno',
      'pediu_dinheiro' when linhas.isEmpty =>
        '${e.meu ? 'Você' : p.oNome} pediu o dinheiro',
      'marcou' when quando.isNotEmpty => 'Retorno marcado: $quando',
      'marcou' => 'Retorno marcado',
      'mudou' when quando.isNotEmpty => 'Horário mudou para $quando',
      'saiu' => '${e.meu ? 'Você' : p.oNome} está a caminho',
      _ => null,
    };
    if (texto != null) linhas.add((texto, e.em));
  }
  if (r.estado.terminou && r.terminadoEm != null) {
    linhas.add((_acabou(r), r.terminadoEm!));
  }
  return linhas;
}

String _acabou(Retorno r) => r.estado == EstadoRetorno.resolvido
    ? 'Retorno resolvido'
    : 'Retorno encerrado';

/// RN-322/RN-323: "Retorno resolvido em 11 nov".
String retornoAcabouEm(Retorno r) =>
    '${_acabou(r)} em ${diaMes(r.terminadoEm ?? r.pedidoEm)}';

// ------------------------------------------------------------------ pop-ups

/// RN-369: os textos dos pop-ups do retorno, para quem responde.
class TextosPopup {
  TextosPopup(this.r, this.agora)
    : _p = PessoaRetorno(r.outroNome, r.outroGenero);

  final Retorno r;
  final DateTime agora;
  final PessoaRetorno _p;

  String get _valor => reaisInteiros(r.valor);
  String get _quando =>
      r.marcadoPara == null ? '' : quandoVolta(r.marcadoPara!, agora);

  String get podeNestes => '${_p.oNome} pode nestes horários.';
  String get pediuParaMudar =>
      '${_p.oNome} pediu para mudar. ${_p.elaInicio} pode nestes horários.';
  String get marqueQuantos => 'Marque quantos quiser. ${_p.oNome} escolhe um.';
  String get exemploCerto =>
      'Ex.: a tomada ficou firme, ${_p.aoMeio} mexeu depois…';
  String get enviar => 'Enviar para ${_p.aoMeio}';
  String get manter => 'Manter $_quando';
  String get ateResponder => 'Até ${_p.aoMeio} responder, vale $_quando.';
  String get prefiroDevolver => 'Prefiro devolver os $_valor';

  // RN-188: só diz que o dinheiro volta quando ele cobre.
  String get _devendo => 'você fica devendo até $_valor';
  String get seNenhum => r.cobre
      ? 'Se nenhum servir, os $_valor voltam para ${_p.aoMeio} '
            'e você não leva falta.'
      : 'Se nenhum servir, $_devendo e não leva falta.';
  String get oQueVolta => r.cobre
      ? 'Os $_valor voltam para ${_p.aoMeio}'
      : 'Você fica devendo até $_valor';
  String get seAcharmos => r.cobre
      ? 'Se acharmos defeito, os $_valor voltam para ${_p.aoMeio} '
            'e conta 1 falta.'
      : 'Se acharmos defeito, $_devendo e conta 1 falta.';
}
