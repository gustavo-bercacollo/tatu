import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import 'base_tecnica.dart';
import 'catalogo_servicos.dart';
import 'codigo_porta.dart';
import 'plano_fixo.dart' show diaMes, diaLongo, diaCurto;
import 'profissional.dart' show taxaTatu;

/// RN-183 a RN-196: "Algo errado?" e retorno depois do serviço.
///
/// Todos os números marcados como exemplo nas regras ficam aqui. Mudou um
/// número, muda só aqui (ver "Números do retorno" em Decisões em aberto).
abstract final class RegrasRetorno {
  /// RN-45/RN-46: pagamento protegido (valor ainda retido).
  static const protegido = Duration(hours: 24);

  /// RN-186: tempo do profissional para responder ao pedido.
  static const respostaProfissional = Duration(hours: 48);

  /// RN-186/RN-213: o retorno precisa ser marcado em até 7 dias depois
  /// do pedido.
  static const marcarEm = Duration(days: 7);

  /// RN-213: até 3 horários que o cliente pode.
  static const maxHorarios = 3;

  /// RN-214: remarcar só até 12 horas antes (uma vez cada lado).
  static const antecedenciaRemarcar = Duration(hours: 12);

  /// RN-215: lembretes para os dois: na véspera (24 horas antes) e 1 hora
  /// antes.
  static const lembretes = [Duration(hours: 24), Duration(hours: 1)];

  /// RN-213: último dia para o retorno (7 dias depois do pedido, até o
  /// fim do dia).
  static DateTime limiteMarcar(DateTime pedidoEm) =>
      DateTime(pedidoEm.year, pedidoEm.month, pedidoEm.day + 7, 23, 59);

  /// RN-187: tempo do cliente para responder "Resolveu?".
  static const resolveuEm = Duration(hours: 48);

  /// RN-264: prazo do cliente para marcar os horários da volta e do
  /// profissional para responder a quem prefere o dinheiro.
  static const marcarHorarios = Duration(hours: 48);
  static const responderDinheiro = Duration(hours: 48);

  /// RN-191: prazo da mediação humana.
  static const mediacaoDiasUteis = 3;

  /// RN-187/RN-80: espera do profissional na porta no dia do retorno.
  static const esperaNaPorta = Duration(minutes: 15);

  /// RN-188: passou disso da hora marcada sem código na porta, o
  /// profissional "não veio" (exemplo).
  static const toleranciaNaoVeio = Duration(hours: 2);

  /// RN-193: faltas do profissional que pausam a conta.
  static const faltasParaPausar = 3;
  static const janelaFaltas = Duration(days: 90);

  /// RN-268: 2 decisões "Não tem defeito" em 6 meses tiram a decisão do
  /// Tatu por 6 meses.
  static const semDefeitoLimite = 2;
  static const janelaSemDefeito = Duration(days: 182);
  static const semDecisaoDoTatu = Duration(days: 182);

  /// RN-198: prazo para pedir revisão de uma decisão automática.
  static const prazoRevisao = Duration(days: 7);

  /// RN-198: resposta da revisão, em dias úteis.
  static const revisaoDiasUteis = 3;

  /// RN-199: guarda das fotos e provas (exemplo: 5 anos, CDC art. 27).
  /// Depois disso são apagadas.
  static const guardaFotos = Duration(days: 365 * 5);

  /// RN-199: a foto ainda pode ficar guardada?
  static bool fotoGuardada(DateTime tiradaEm, DateTime agora) =>
      agora.difference(tiradaEm) < guardaFotos;

  /// RN-198: ainda dá para pedir revisão de uma decisão de [em]?
  static bool podePedirRevisao(DateTime em, DateTime agora) =>
      agora.difference(em) <= prazoRevisao;

  /// RN-196: reserva mensal para os serviços que o Tatu paga.
  static const reservaDaComissao = 0.01;

  /// RN-183: "Na dúvida, 90."
  static const prazoPadraoDias = retornoPadraoDias;

  /// RN-183: prazo da profissão, pelo catálogo (o pedido usa o nome do
  /// serviço: "Encanador").
  static int prazoDias(String servico) =>
      catalogoServicos.encontrar(servico)?.retornoDias ?? prazoPadraoDias;

  /// RN-183: até quando dá para pedir retorno (conta da conclusão).
  static DateTime retornoAte(String servico, DateTime concluidoEm) =>
      concluidoEm.add(Duration(days: prazoDias(servico)));

  /// RN-45: nas primeiras 24 horas, "Pagamento protegido".
  static bool protegidoAgora(DateTime concluidoEm, DateTime agora) =>
      agora.isBefore(concluidoEm.add(protegido));

  /// RN-192: só o valor do serviço volta. Do profissional sai o que ele
  /// recebeu; a comissão o Tatu devolve do próprio caixa.
  static Devolucao devolucao(double valorServico, {double fracao = 1}) {
    final total = valorServico * fracao;
    final doTatu = total * taxaTatu;
    return Devolucao(
      total: total,
      doProfissional: total - doTatu,
      doTatu: doTatu,
    );
  }

  /// RN-193: faltas dentro da janela pausam a conta.
  static bool pausaPorFaltas(List<DateTime> faltas, DateTime agora) =>
      faltas.where((f) => agora.difference(f) < janelaFaltas).length >=
      faltasParaPausar;

  /// RN-268: até quando o cliente fica sem a decisão do Tatu (nulo =
  /// pode ter).
  static DateTime? semDecisaoAte(List<DateTime> semDefeito, DateTime agora) {
    final recentes =
        semDefeito.where((d) => agora.difference(d) < janelaSemDefeito).toList()
          ..sort();
    if (recentes.length < semDefeitoLimite) return null;
    final ate = recentes.last.add(semDecisaoDoTatu);
    return agora.isBefore(ate) ? ate : null;
  }

  /// RN-191: prazo da mediação em dias úteis (pula sábado e domingo).
  static DateTime prazoMediacao(DateTime desde) =>
      somarDiasUteis(desde, mediacaoDiasUteis);

  /// [dias] úteis depois de [desde] (pula sábado e domingo).
  static DateTime somarDiasUteis(DateTime desde, int dias) {
    var d = desde;
    var faltam = dias;
    while (faltam > 0) {
      d = d.add(const Duration(days: 1));
      if (d.weekday != DateTime.saturday && d.weekday != DateTime.sunday) {
        faltam--;
      }
    }
    return d;
  }
}

const _mesesCurtos = [
  'jan',
  'fev',
  'mar',
  'abr',
  'mai',
  'jun',
  'jul',
  'ago',
  'set',
  'out',
  'nov',
  'dez',
];

/// "02 fev" (dia com dois dígitos, como no recibo e no cartão do retorno).
String dataCurta(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')} ${_mesesCurtos[d.month - 1]}';

/// RN-321/RN-324: "hoje" ou "04 nov".
String diaDoPedido(DateTime d, [DateTime? agora]) {
  final h = agora ?? clock.now();
  return d.year == h.year && d.month == h.month && d.day == h.day
      ? 'hoje'
      : dataCurta(d);
}

/// RN-207: etapas do retorno no card da Atividade (cliente).
const etapasRetorno = ['Agendado', 'A caminho', 'Retorno', 'Feito'];

/// "26 nov, 21:00".
String diaHora(DateTime d) =>
    '${diaMes(d)}, ${d.hour.toString().padLeft(2, '0')}:'
    '${d.minute.toString().padLeft(2, '0')}';

/// "Sexta, 28 nov · 14h".
String quandoRetorno(DateTime d) {
  final dia = diaLongo(d.weekday);
  final h = d.minute == 0
      ? '${d.hour}h'
      : '${d.hour}h${d.minute.toString().padLeft(2, '0')}';
  return '${dia[0].toUpperCase()}${dia.substring(1)}, ${diaMes(d)} · $h';
}

/// RN-213: períodos do dia para o retorno.
enum PeriodoDia {
  manha('Manhã', 'de manhã', 8, 12),
  tarde('Tarde', 'à tarde', 12, 18),
  noite('Noite', 'à noite', 18, 21);

  const PeriodoDia(this.nome, this.expressao, this.inicio, this.fim);

  /// "Manhã".
  final String nome;

  /// "de manhã" / "à tarde".
  final String expressao;
  final int inicio;
  final int fim;

  /// "8h–12h".
  String get faixa => '${inicio}h–${fim}h';

  /// "8h às 12h".
  String get faixaLonga => '${inicio}h às ${fim}h';

  /// Horas cheias dentro do período (manhã: 8h a 11h).
  List<int> get horas => [for (var h = inicio; h < fim; h++) h];
}

/// RN-213: um dia e um período que o cliente pode.
@immutable
class OpcaoHorario {
  const OpcaoHorario(this.dia, this.periodo);

  /// Só a data (a hora é do período).
  final DateTime dia;
  final PeriodoDia periodo;

  /// Já começou: fica apagado na grade.
  bool passou(DateTime agora) =>
      !agora.isBefore(DateTime(dia.year, dia.month, dia.day, periodo.inicio));

  /// Dentro do período, na hora [h].
  DateTime as(int h) => DateTime(dia.year, dia.month, dia.day, h);

  @override
  bool operator ==(Object other) =>
      other is OpcaoHorario &&
      other.periodo == periodo &&
      other.dia.year == dia.year &&
      other.dia.month == dia.month &&
      other.dia.day == dia.day;

  @override
  int get hashCode => Object.hash(dia.year, dia.month, dia.day, periodo);
}

String _maiuscula(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

/// RN-213: "Hoje", "Amanhã", "Sexta".
String nomeDoDia(DateTime d, DateTime agora) {
  final hoje = DateTime(agora.year, agora.month, agora.day);
  final dia = DateTime(d.year, d.month, d.day);
  final dif = dia.difference(hoje).inDays;
  if (dif == 0) return 'Hoje';
  if (dif == 1) return 'Amanhã';
  return _maiuscula(diaLongo(d.weekday));
}

/// RN-213: "Sexta de manhã".
String textoOpcao(OpcaoHorario o, DateTime agora) =>
    '${nomeDoDia(o.dia, agora)} ${o.periodo.expressao}';

/// RN-213: "sex de manhã" (lista curta no card da sugestão).
String textoOpcaoCurto(OpcaoHorario o) =>
    '${diaCurto(o.dia.weekday).toLowerCase()} ${o.periodo.expressao}';

/// RN-213: "sexta, 27 nov, 9h" (botões das folhas).
String quandoCurto(DateTime d) {
  final h = d.minute == 0
      ? '${d.hour}h'
      : '${d.hour}h${d.minute.toString().padLeft(2, '0')}';
  return '${diaLongo(d.weekday)}, ${diaMes(d)}, $h';
}

/// RN-214: pedido de remarcação esperando o outro lado escolher a hora.
@immutable
class Remarcacao {
  const Remarcacao({
    required this.doCliente,
    required this.dia,
    required this.periodo,
  });

  final bool doCliente;
  final DateTime dia;
  final PeriodoDia periodo;

  OpcaoHorario get opcao => OpcaoHorario(dia, periodo);
}

/// RN-192: quanto volta ao cliente e de onde sai.
@immutable
class Devolucao {
  const Devolucao({
    required this.total,
    required this.doProfissional,
    required this.doTatu,
  });

  final double total;

  /// Descontado dos repasses presos e futuros do profissional.
  final double doProfissional;

  /// A comissão, devolvida pelo Tatu.
  final double doTatu;
}

/// RN-184: foto tirada na hora pela câmera do app (nunca da galeria).
@immutable
class FotoProva {
  const FotoProva({required this.tiradaEm, this.imagem});

  /// Nula no protótipo quando não há câmera (só a marca de data e hora).
  final Uint8List? imagem;
  final DateTime tiradaEm;
}

/// Motivos do cliente em "O que deu errado?" (nas primeiras 24 horas).
const motivosAlgoErrado = [
  'Ficou mal feito',
  'Não terminou o serviço',
  'Cobrou diferente do combinado',
  'Outro motivo',
];

/// RN-266: as 3 respostas da decisão do Tatu (uma vez por serviço).
enum DecisaoMediacao {
  temDefeito('Tem defeito'),
  semDefeito('Não tem defeito'),
  naoDaParaSaber('Não dá para saber');

  const DecisaoMediacao(this.rotulo);
  final String rotulo;

  /// Fração do valor do serviço que volta ao cliente (RN-269).
  double get fracao => switch (this) {
    DecisaoMediacao.temDefeito => 1,
    DecisaoMediacao.naoDaParaSaber => 0.5,
    DecisaoMediacao.semDefeito => 0,
  };
}

/// RN-190: o Tatu decide só em 2 casos.
enum MotivoMediacao { naoConcordou, naoResolveu }

/// Em que ponto está o caso.
enum SituacaoRetorno {
  /// RN-263: esperando o profissional (48 horas).
  aguardando,

  /// RN-264: "Volto e arrumo" (marcando ou marcado).
  aceito,

  /// RN-264: o cliente prefere o dinheiro; o profissional responde.
  dinheiroPedido,

  /// RN-265: a volta foi feita; falta "Resolveu?".
  feito,

  /// RN-264: cliente ausente na volta: a favor do profissional.
  cumpridoAusente,

  /// RN-188: devolução automática.
  resolvidoAutomatico,

  /// RN-266: na decisão do Tatu.
  emMediacao,

  /// RN-263/RN-264: o dinheiro do serviço voltou ao cliente.
  devolvido,

  /// Encerrado (resolveu, decisão do Tatu, prazos).
  encerrado,
}

/// RN-198: decisões tomadas só pelo sistema, que podem ser revistas.
enum DecisaoAutomatica {
  devolucaoAutomatica('Devolução automática'),
  falta('Falta'),
  cumpridoAusente('Retorno dado como cumprido'),
  resolvidoSemResposta('Resolvido por falta de resposta'),
  pausaPorFaltas('Pausa por faltas');

  const DecisaoAutomatica(this.rotulo);
  final String rotulo;
}

/// RN-198: pedido de revisão na fila do suporte.
@immutable
class PedidoRevisao {
  const PedidoRevisao({
    required this.decisao,
    required this.quem,
    required this.pedidoEm,
    this.servico,
  });

  final DecisaoAutomatica decisao;

  /// Nome de quem pediu (cliente ou profissional).
  final String quem;

  /// Número do serviço (nulo na pausa por faltas).
  final String? servico;
  final DateTime pedidoEm;

  /// Uma pessoa do Tatu responde até aqui.
  DateTime get respostaAte =>
      RegrasRetorno.somarDiasUteis(pedidoEm, RegrasRetorno.revisaoDiasUteis);
}

/// RN-188: por que a devolução automática aconteceu.
enum FalhaProfissional {
  naoRespondeu,

  /// Não escolheu nenhum dos horários do cliente no prazo.
  naoMarcou,
  naoVeio,

  /// RN-264: nenhum horário servia (sem falta).
  semHorarioQueSirva,

  /// RN-235: suspenso ou banido com o caso aberto.
  suspenso,
}

/// RN-194: o pacote de provas de um serviço, guardado sozinho para
/// responder a contestações no cartão (chargeback).
@immutable
class PacoteProvas {
  const PacoteProvas({
    required this.servico,
    required this.valorConfirmado,
    required this.confirmadoEm,
    required this.codigoPorta,
    required this.fotos,
    required this.chat,
    required this.conclusaoConfirmadaEm,
  });

  /// Número do pedido ("#TT-48213").
  final String servico;
  final double valorConfirmado;
  final DateTime confirmadoEm;
  final String? codigoPorta;
  final List<FotoProva> fotos;
  final List<String> chat;
  final DateTime conclusaoConfirmadaEm;
}

/// Pedido de retorno de um serviço (RN-184: um por serviço).
class PedidoRetorno {
  PedidoRetorno({
    required this.servico,
    required this.servicoNome,
    required this.descricaoServico,
    required this.diaServico,
    required this.profissional,
    required this.profissionalFeminino,
    required this.cliente,
    required this.clienteFeminina,
    required this.valorServico,
    required this.descricao,
    required this.fotos,
    required this.pedidoEm,
    required this.retido,
    this.motivo,
    this.pagamento = 'Visa 4242',
    List<OpcaoHorario>? horarios,
    this.urgente = false,
  }) : horarios = horarios ?? [];

  /// RN-266: as respostas que a decisão pode dar neste caso. "Não dá para
  /// saber" só com foto do problema tirada pela câmera.
  List<DecisaoMediacao> get decisoesPossiveis => [
    for (final d in DecisaoMediacao.values)
      if (!(fotos.isEmpty && d == DecisaoMediacao.naoDaParaSaber)) d,
  ];

  /// Histórico dos horários (vai no resumo da decisão).
  final historicoHorarios = <String>[];

  /// A devolução automática contou falta?
  bool contouFalta = true;

  /// Número do serviço ("#TT-48213").
  final String servico;

  /// "Encanador" (para "Chamar outro encanador").
  final String servicoNome;

  /// "Vazamento na pia".
  final String descricaoServico;

  /// "04 nov".
  final String diaServico;

  final String profissional;
  final bool profissionalFeminino;
  final String cliente;
  final bool clienteFeminina;

  /// RN-192: só o valor do serviço (sem visita nem gorjeta).
  final double valorServico;

  /// O que o cliente escreveu.
  final String descricao;

  /// RN-184: fotos tiradas na hora.
  final List<FotoProva> fotos;
  final DateTime pedidoEm;

  /// RN-46: pedido nas primeiras 24 horas: o valor continua retido.
  final bool retido;

  /// Motivo de "O que deu errado?" (nas primeiras 24 horas).
  final String? motivo;

  /// Onde a devolução cai ("Visa 4242").
  final String pagamento;

  SituacaoRetorno situacao = SituacaoRetorno.aguardando;

  /// RN-186: aceito e marcado para.
  DateTime? marcadoPara;

  /// RN-213: até 3 horários que o cliente pode.
  List<OpcaoHorario> horarios;

  /// RN-213/RN-215: "É urgente? Pedir para hoje, se der".
  bool urgente;

  /// RN-264: quando o profissional escolheu "Volto e arrumo".
  DateTime? aceitoEm;

  /// RN-264: quando o cliente pediu o dinheiro de volta.
  DateTime? dinheiroPedidoEm;

  /// RN-267: o profissional não concordou: explicação e foto.
  String? explicacao;

  /// RN-214: cada lado remarca uma vez.
  bool remarcouCliente = false;
  bool remarcouProfissional = false;

  /// RN-214: remarcação esperando o outro lado.
  Remarcacao? remarcacao;

  /// RN-215: lembretes já enviados (pela antecedência).
  final lembretesEnviados = <Duration>{};

  /// RN-213: último dia para o retorno.
  DateTime get marcarAte => RegrasRetorno.limiteMarcar(pedidoEm);

  /// RN-213: aceito, mas ainda sem horário combinado.
  bool get semHorario =>
      situacao == SituacaoRetorno.aceito && marcadoPara == null;

  /// RN-187: o retorno começa com o código na porta (RN-39).
  String codigo = RegrasCodigo.gerar();

  /// RN-207: o profissional saiu para o retorno (pílula "8 min").
  bool aCaminho = false;
  int minutosParaChegar = 8;

  /// RN-267: foto do serviço agora (só pela câmera).
  FotoProva? fotoNoLocal;

  /// RN-187: quando o retorno foi feito (conta o "Resolveu?").
  DateTime? feitoEm;

  /// RN-188.
  FalhaProfissional? falha;

  /// RN-190/RN-191.
  MotivoMediacao? motivoMediacao;
  DateTime? mediacaoDesde;
  DecisaoMediacao? decisao;

  /// RN-198: quando o sistema decidiu sozinho (resolução automática,
  /// cumprido por ausência ou "resolvido" sem resposta).
  DateTime? decididoEm;

  /// RN-187/RN-198: encerrado porque o cliente não respondeu "Resolveu?".
  bool resolvidoSemResposta = false;

  /// RN-198: decisão automática deste retorno (nula = nenhuma).
  DecisaoAutomatica? get decisaoAutomatica => switch (situacao) {
    SituacaoRetorno.resolvidoAutomatico =>
      DecisaoAutomatica.devolucaoAutomatica,
    SituacaoRetorno.cumpridoAusente => DecisaoAutomatica.cumpridoAusente,
    SituacaoRetorno.encerrado when resolvidoSemResposta =>
      DecisaoAutomatica.resolvidoSemResposta,
    _ => null,
  };

  String get primeiroProfissional => profissional.split(' ').first;
  String get primeiroCliente => cliente.split(' ').first;

  /// "a Luiza", "o Carlos".
  String get oProfissional =>
      '${profissionalFeminino ? 'a' : 'o'} $primeiroProfissional';
  String get oCliente => '${clienteFeminina ? 'a' : 'o'} $primeiroCliente';

  /// "à Ana", "ao Carlos".
  String get aoCliente => '${clienteFeminina ? 'à' : 'ao'} $primeiroCliente';

  /// RN-186: até quando o profissional responde.
  DateTime get respondaAte => pedidoEm.add(RegrasRetorno.respostaProfissional);

  /// RN-264: até quando o cliente marca os horários.
  DateTime? get marqueAte => aceitoEm?.add(RegrasRetorno.marcarHorarios);

  /// RN-264: até quando o profissional responde sobre o dinheiro.
  DateTime? get dinheiroAte =>
      dinheiroPedidoEm?.add(RegrasRetorno.responderDinheiro);

  /// RN-185: retorno aberto prende os repasses do profissional. RN-183:
  /// pedido aberto segue até terminar (mesmo na mediação), ainda que o
  /// prazo de retorno do serviço passe.
  bool get aberto =>
      situacao != SituacaoRetorno.encerrado &&
      situacao != SituacaoRetorno.devolvido &&
      situacao != SituacaoRetorno.resolvidoAutomatico &&
      situacao != SituacaoRetorno.cumpridoAusente;

  /// RN-266: uma decisão por serviço.
  bool get jaMediado => mediacaoDesde != null;

  /// Id no servidor (issue #94); nulo nos testes e enquanto é enviado.
  String? idServidor;
}

/// Um retorno como veio do servidor (`meus_retornos`, issue #94).
class RetornoServidor {
  const RetornoServidor({
    required this.id,
    required this.servico,
    required this.servicoNome,
    required this.descricaoServico,
    required this.diaServico,
    required this.profissional,
    required this.profissionalFeminino,
    required this.cliente,
    required this.clienteFeminina,
    required this.valorServico,
    required this.descricao,
    required this.fotos,
    required this.pedidoEm,
    required this.retido,
    required this.situacao,
    this.motivo,
    this.falha,
    this.contouFalta = true,
    this.aceitoEm,
    this.dinheiroPedidoEm,
    this.explicacao,
    this.mediacaoDesde,
    this.decididoEm,
    this.horarios = const [],
    this.urgente = false,
    this.marcadoPara,
    this.remarcouCliente = false,
    this.remarcouProfissional = false,
    this.remarcacao,
    this.historico = const [],
  });

  final String id;
  final String servico;
  final String servicoNome;
  final String descricaoServico;
  final String diaServico;
  final String profissional;
  final bool profissionalFeminino;
  final String cliente;
  final bool clienteFeminina;
  final double valorServico;
  final String descricao;
  final List<FotoProva> fotos;
  final DateTime pedidoEm;
  final bool retido;
  final SituacaoRetorno situacao;
  final String? motivo;
  final FalhaProfissional? falha;
  final bool contouFalta;
  final DateTime? aceitoEm;
  final DateTime? dinheiroPedidoEm;
  final String? explicacao;
  final DateTime? mediacaoDesde;
  final DateTime? decididoEm;
  final List<OpcaoHorario> horarios;
  final bool urgente;
  final DateTime? marcadoPara;
  final bool remarcouCliente;
  final bool remarcouProfissional;
  final Remarcacao? remarcacao;
  final List<String> historico;
}

/// Retornos do app (cliente e profissional). Versão simulada.
class RetornosRepo extends ChangeNotifier {
  RetornosRepo() {
    restaurar();
  }

  final retornos = <PedidoRetorno>[];

  /// App de verdade (issue #94): cada ação vai ao servidor. Nulo nos
  /// testes e no modo com exemplos.
  static void Function(String acao, PedidoRetorno r, [Object? dado])? aoMudar;

  /// Estados que só o servidor muda (o resto da volta ainda é do aparelho).
  static const _doServidor = {
    SituacaoRetorno.aguardando,
    SituacaoRetorno.aceito,
    SituacaoRetorno.dinheiroPedido,
  };

  /// Põe os retornos como estão no servidor. Os deste aparelho ainda sem
  /// id são adotados pelo serviço; os que sumiram do servidor saem.
  void doServidor(List<RetornoServidor> lista) {
    final ids = {for (final s in lista) s.id};
    retornos.removeWhere(
      (r) => r.idServidor != null && !ids.contains(r.idServidor),
    );
    for (final s in lista) {
      var r =
          retornos.where((r) => r.idServidor == s.id).firstOrNull ??
          retornos
              .where((r) => r.idServidor == null && r.servico == s.servico)
              .firstOrNull;
      if (r == null) {
        r = PedidoRetorno(
          servico: s.servico,
          servicoNome: s.servicoNome,
          descricaoServico: s.descricaoServico,
          diaServico: s.diaServico,
          profissional: s.profissional,
          profissionalFeminino: s.profissionalFeminino,
          cliente: s.cliente,
          clienteFeminina: s.clienteFeminina,
          valorServico: s.valorServico,
          descricao: s.descricao,
          fotos: s.fotos,
          pedidoEm: s.pedidoEm,
          retido: s.retido,
          motivo: s.motivo,
          pagamento: '',
        );
        retornos.add(r);
      }
      r.idServidor = s.id;
      // A volta (a caminho, feito, ausente) ainda é só deste aparelho:
      // o servidor em "aceito" não desfaz o que já passou daí.
      final adiante =
          s.situacao == SituacaoRetorno.aceito &&
          !_doServidor.contains(r.situacao);
      if (!adiante) r.situacao = s.situacao;
      r
        ..aceitoEm = s.aceitoEm
        ..dinheiroPedidoEm = s.dinheiroPedidoEm
        ..explicacao = s.explicacao ?? r.explicacao
        ..horarios = List.of(s.horarios)
        ..urgente = s.urgente
        ..remarcouCliente = s.remarcouCliente
        ..remarcouProfissional = s.remarcouProfissional
        ..remarcacao = s.remarcacao
        ..contouFalta = s.contouFalta;
      if (s.marcadoPara != r.marcadoPara) r.lembretesEnviados.clear();
      r.marcadoPara = s.marcadoPara;
      if (s.falha != null) r.falha = s.falha;
      if (s.decididoEm != null) r.decididoEm = s.decididoEm;
      if (s.mediacaoDesde != null) {
        r
          ..mediacaoDesde = s.mediacaoDesde
          ..motivoMediacao ??= MotivoMediacao.naoConcordou;
      }
      r.historicoHorarios
        ..clear()
        ..addAll(s.historico);
    }
    notifyListeners();
  }

  /// RN-268: decisões "Não tem defeito" do cliente da conta (datas).
  final semDefeitoCliente = <DateTime>[];

  /// RN-198: fila de revisões para o suporte.
  final revisoes = <PedidoRevisao>[];

  /// RN-198: [quem] já pediu revisão desta decisão?
  PedidoRevisao? revisaoDe(String quem, DecisaoAutomatica d, String? servico) =>
      revisoes
          .where(
            (r) => r.quem == quem && r.decisao == d && r.servico == servico,
          )
          .firstOrNull;

  /// RN-198: pede a revisão (até 7 dias da decisão; uma por decisão).
  /// Devolve o pedido, ou nulo se passou do prazo ou já pediu.
  PedidoRevisao? pedirRevisao({
    required DecisaoAutomatica decisao,
    required String quem,
    required DateTime decididoEm,
    String? servico,
    DateTime? agora,
  }) {
    final hoje = agora ?? clock.now();
    if (!RegrasRetorno.podePedirRevisao(decididoEm, hoje)) return null;
    if (revisaoDe(quem, decisao, servico) != null) return null;
    final p = PedidoRevisao(
      decisao: decisao,
      quem: quem,
      servico: servico,
      pedidoEm: hoje,
    );
    revisoes.add(p);
    notifyListeners();
    return p;
  }

  /// RN-199: apaga as fotos guardadas há mais do prazo.
  void apagarFotosAntigas({DateTime? agora}) {
    final hoje = agora ?? clock.now();
    bool velha(FotoProva f) => !RegrasRetorno.fotoGuardada(f.tiradaEm, hoje);
    for (final r in retornos) {
      r.fotos.removeWhere(velha);
      if (r.fotoNoLocal != null && velha(r.fotoNoLocal!)) r.fotoNoLocal = null;
    }
    for (final e in provas.entries.toList()) {
      final p = e.value;
      if (p.fotos.any(velha)) {
        provas[e.key] = PacoteProvas(
          servico: p.servico,
          valorConfirmado: p.valorConfirmado,
          confirmadoEm: p.confirmadoEm,
          codigoPorta: p.codigoPorta,
          fotos: [
            for (final f in p.fotos)
              if (!velha(f)) f,
          ],
          chat: p.chat,
          conclusaoConfirmadaEm: p.conclusaoConfirmadaEm,
        );
      }
    }
    final pronto = fotoServicoPronto;
    if (pronto != null && velha(pronto)) fotoServicoPronto = null;
    notifyListeners();
  }

  /// RN-194: pacote de provas de cada serviço, pelo número.
  final provas = <String, PacoteProvas>{};

  /// RN-192: dívidas sem saldo, ligadas à conta no Tatu (identificada
  /// pelo CPF, só dígitos; não é negativação). Com dívida, não recebe
  /// chamados nem abre outra conta até quitar.
  final dividasPorCpf = <String, double>{};

  bool cpfComDivida(String cpf) =>
      (dividasPorCpf[cpf.replaceAll(RegExp(r'\D'), '')] ?? 0) > 0;

  /// RN-40: a última foto do serviço pronto (protótipo: o profissional e o
  /// cliente estão no mesmo aparelho; no backend vai com o serviço).
  FotoProva? fotoServicoPronto;

  /// Fase real: nenhum pedido de retorno de exemplo.
  void limpar() {
    restaurar();
    retornos.clear();
    notifyListeners();
  }

  void restaurar() {
    retornos
      ..clear()
      // Protótipo: um pedido de retorno chegando para a profissional da
      // demo (Júlia, serviço de 04 nov).
      ..add(
        PedidoRetorno(
          servico: '#TT-47002',
          servicoNome: 'Encanador',
          descricaoServico: 'Troca de torneira',
          diaServico: '04 nov',
          profissional: 'Luiza Vilela',
          profissionalFeminino: true,
          cliente: 'Júlia Costa',
          clienteFeminina: true,
          valorServico: 120,
          descricao: 'A torneira voltou a pingar no mesmo lugar.',
          fotos: [
            FotoProva(tiradaEm: clock.now()),
            FotoProva(tiradaEm: clock.now()),
          ],
          pedidoEm: clock.now(),
          retido: false,
        ),
      );
    semDefeitoCliente.clear();
    revisoes.clear();
    provas.clear();
    dividasPorCpf.clear();
    fotoServicoPronto = null;
    notifyListeners();
  }

  /// O retorno de um serviço (pelo número).
  PedidoRetorno? doServico(String numero) =>
      retornos.where((r) => r.servico == numero).firstOrNull;

  /// O retorno mais recente com [profissional] (lado do cliente).
  PedidoRetorno? comProfissional(String profissional) => retornos.reversed
      .where((r) => r.profissional == profissional)
      .firstOrNull;

  /// O retorno mais recente de [cliente] (lado do profissional).
  PedidoRetorno? doCliente(String cliente) =>
      retornos.reversed.where((r) => r.cliente == cliente).firstOrNull;

  /// RN-185: retornos abertos de [profissional] (prendem repasses).
  Iterable<PedidoRetorno> abertosDe(String profissional) =>
      retornos.where((r) => r.profissional == profissional && r.aberto);

  /// RN-185: quanto fica preso dos repasses de [profissional].
  double presosDe(String profissional) =>
      abertosDe(profissional).fold(0, (s, r) => s + r.valorServico);

  /// RN-268: o cliente da conta está sem a decisão do Tatu?
  DateTime? semDecisaoAte([DateTime? agora]) =>
      RegrasRetorno.semDecisaoAte(semDefeitoCliente, agora ?? clock.now());

  /// RN-184: um pedido por serviço.
  bool podePedir(String numero) => doServico(numero) == null;

  /// RN-45/RN-184: o cliente pede o retorno.
  PedidoRetorno? pedir(PedidoRetorno r) {
    if (!podePedir(r.servico)) return null;
    retornos.add(r);
    aoMudar?.call('pedir', r);
    notifyListeners();
    return r;
  }

  // ---------- Profissional (RN-263) ----------

  /// "Volto e arrumo": agora o cliente marca os horários (RN-264).
  bool voltoEArrumo(PedidoRetorno r, {DateTime? agora}) {
    if (r.situacao != SituacaoRetorno.aguardando) return false;
    r
      ..situacao = SituacaoRetorno.aceito
      ..aceitoEm = agora ?? clock.now()
      ..horarios = [];
    aoMudar?.call('volto', r);
    notifyListeners();
    return true;
  }

  /// "Devolvo o dinheiro": o valor do serviço volta e o caso acaba.
  bool devolver(PedidoRetorno r, {DateTime? agora}) {
    if (r.situacao != SituacaoRetorno.aguardando &&
        r.situacao != SituacaoRetorno.dinheiroPedido) {
      return false;
    }
    r
      ..situacao = SituacaoRetorno.devolvido
      ..decididoEm = null;
    registroAtendimentos.registrar(
      r.servico,
      'devolveu o valor',
      quem: 'profissional',
    );
    aoMudar?.call('devolvo', r);
    notifyListeners();
    return true;
  }

  /// "Não concordo" (RN-267): vai para a decisão do Tatu. Cliente sem a
  /// decisão (RN-268): o caso fecha e o valor vai para o profissional.
  bool naoConcordo(
    PedidoRetorno r,
    String explicacao, {
    FotoProva? foto,
    DateTime? agora,
  }) {
    if (explicacao.trim().isEmpty ||
        (r.situacao != SituacaoRetorno.aguardando &&
            r.situacao != SituacaoRetorno.dinheiroPedido)) {
      return false;
    }
    r
      ..explicacao = explicacao.trim()
      ..fotoNoLocal = foto;
    aoMudar?.call('nao_concordo', r);
    if (!mediar(r, MotivoMediacao.naoConcordou, agora: agora)) {
      r.situacao = SituacaoRetorno.encerrado;
      notifyListeners();
    }
    return true;
  }

  /// RN-264: o profissional escolhe um dos horários do cliente.
  bool aceitar(PedidoRetorno r, DateTime? quando, {DateTime? agora}) {
    if (r.situacao == SituacaoRetorno.aguardando) {
      voltoEArrumo(r, agora: agora);
    }
    if (!r.semHorario) return false;
    if (quando == null) return true;
    if (quando.isAfter(r.marcarAte)) return false;
    r.historicoHorarios.add('Profissional marcou: ${quandoRetorno(quando)}');
    r.marcadoPara = quando;
    aoMudar?.call('aceitar', r, quando);
    notifyListeners();
    return true;
  }

  /// RN-264: nenhum horário serve: devolução, sem falta.
  bool nenhumHorarioServe(
    PedidoRetorno r, {
    double Function(String profissional)? presos,
    DateTime? agora,
  }) {
    if (!r.semHorario || r.horarios.isEmpty) return false;
    r.contouFalta = false;
    _resolverSozinho(
      r,
      FalhaProfissional.semHorarioQueSirva,
      null,
      agora: agora,
    );
    aoMudar?.call('nenhum', r);
    notifyListeners();
    return true;
  }

  /// RN-264: o cliente marca até 3 horários.
  bool novosHorarios(
    PedidoRetorno r,
    List<OpcaoHorario> horarios, {
    bool urgente = false,
  }) {
    if (!r.semHorario || horarios.isEmpty) return false;
    r.historicoHorarios.add(
      'Cliente marcou: ${horarios.map(textoOpcaoCurto).join(', ')}',
    );
    r
      ..horarios = horarios.take(RegrasRetorno.maxHorarios).toList()
      ..urgente = urgente;
    aoMudar?.call('horarios', r);
    notifyListeners();
    return true;
  }

  /// RN-264: "Prefiro o dinheiro de volta".
  bool preferirDinheiro(PedidoRetorno r, {DateTime? agora}) {
    if (!r.semHorario) return false;
    r
      ..situacao = SituacaoRetorno.dinheiroPedido
      ..dinheiroPedidoEm = agora ?? clock.now();
    aoMudar?.call('dinheiro', r);
    notifyListeners();
    return true;
  }

  // ---------- Remarcar (RN-214) ----------

  /// [cliente] ainda pode remarcar? Uma vez cada lado, até 12 horas antes.
  bool podeRemarcar(PedidoRetorno r, {required bool cliente, DateTime? agora}) {
    final m = r.marcadoPara;
    if (r.situacao != SituacaoRetorno.aceito || m == null || r.aCaminho) {
      return false;
    }
    if (r.remarcacao != null) return false;
    if (cliente ? r.remarcouCliente : r.remarcouProfissional) return false;
    final hoje = agora ?? clock.now();
    return !hoje.isAfter(m.subtract(RegrasRetorno.antecedenciaRemarcar));
  }

  /// RN-214: quem pede escolhe o dia e o período (dentro do prazo).
  bool pedirRemarcar(
    PedidoRetorno r, {
    required bool cliente,
    required DateTime dia,
    required PeriodoDia periodo,
    DateTime? agora,
  }) {
    if (!podeRemarcar(r, cliente: cliente, agora: agora)) return false;
    final o = OpcaoHorario(dia, periodo);
    if (o.as(periodo.inicio).isAfter(r.marcarAte)) return false;
    if (o.passou(agora ?? clock.now())) return false;
    r.remarcacao = Remarcacao(doCliente: cliente, dia: dia, periodo: periodo);
    if (cliente) {
      r.remarcouCliente = true;
    } else {
      r.remarcouProfissional = true;
    }
    aoMudar?.call('remarcar', r);
    notifyListeners();
    return true;
  }

  /// RN-214: o outro lado escolhe a hora e confirma.
  bool confirmarRemarcar(PedidoRetorno r, int hora) {
    final p = r.remarcacao;
    if (p == null || !p.periodo.horas.contains(hora)) return false;
    r
      ..marcadoPara = p.opcao.as(hora)
      ..remarcacao = null
      ..lembretesEnviados.clear();
    aoMudar?.call('confirmar_remarcar', r, hora);
    notifyListeners();
    return true;
  }

  /// RN-215: lembretes que já podem sair (e marca como enviados).
  List<Duration> lembretesDevidos(PedidoRetorno r, {DateTime? agora}) {
    final m = r.marcadoPara;
    if (r.situacao != SituacaoRetorno.aceito || m == null) return const [];
    final hoje = agora ?? clock.now();
    if (!hoje.isBefore(m)) return const [];
    final devidos = [
      for (final d in RegrasRetorno.lembretes)
        if (!r.lembretesEnviados.contains(d) && !hoje.isBefore(m.subtract(d)))
          d,
    ];
    r.lembretesEnviados.addAll(devidos);
    return devidos;
  }

  /// RN-207: o profissional saiu para o retorno marcado.
  void saiuParaRetorno(PedidoRetorno r, {int minutos = 8}) {
    if (r.situacao != SituacaoRetorno.aceito || r.marcadoPara == null) return;
    r
      ..aCaminho = true
      ..minutosParaChegar = minutos;
    notifyListeners();
  }

  /// RN-187: o código na porta foi digitado e o retorno terminou.
  /// Devolve falso com o código errado.
  bool digitarCodigo(PedidoRetorno r, String codigo, {DateTime? agora}) {
    if (r.situacao != SituacaoRetorno.aceito || codigo != r.codigo) {
      return false;
    }
    feito(r, agora: agora);
    return true;
  }

  void feito(PedidoRetorno r, {DateTime? agora}) {
    r
      ..situacao = SituacaoRetorno.feito
      ..feitoEm = agora ?? clock.now();
    notifyListeners();
  }

  /// RN-187: o cliente não estava no dia: dado como cumprido.
  void clienteAusente(PedidoRetorno r, {DateTime? agora}) {
    r
      ..situacao = SituacaoRetorno.cumpridoAusente
      ..decididoEm = agora ?? clock.now();
    notifyListeners();
  }

  // ---------- Cliente ----------

  /// RN-265: "Sim" fecha o caso; "Não" vai para a decisão do Tatu. Não
  /// existe segunda volta.
  void resolveu(PedidoRetorno r, bool sim, {DateTime? agora}) {
    if (r.situacao != SituacaoRetorno.feito) return;
    if (sim || !mediar(r, MotivoMediacao.naoResolveu, agora: agora)) {
      r.situacao = SituacaoRetorno.encerrado;
      notifyListeners();
    }
  }

  /// RN-266/RN-268: abre a decisão do Tatu (uma por serviço). Devolve se
  /// abriu.
  bool mediar(PedidoRetorno r, MotivoMediacao motivo, {DateTime? agora}) {
    final hoje = agora ?? clock.now();
    if (r.jaMediado || semDecisaoAte(hoje) != null) return false;
    r
      ..situacao = SituacaoRetorno.emMediacao
      ..motivoMediacao = motivo
      ..mediacaoDesde = hoje;
    notifyListeners();
    return true;
  }

  // ---------- Prazos (RN-187 a RN-189) ----------

  /// Confere os prazos de todos os retornos e resolve o que venceu.
  /// [falta] registra a falta do profissional (RN-193).
  void conferirPrazos({
    DateTime? agora,
    void Function(String profissional)? falta,
  }) {
    final hoje = agora ?? clock.now();
    var mudou = false;
    void devolucao(PedidoRetorno r, FalhaProfissional f) {
      _resolverSozinho(r, f, falta, agora: hoje);
      mudou = true;
    }

    for (final r in retornos) {
      switch (r.situacao) {
        // RN-263: quem não responde, perde.
        case SituacaoRetorno.aguardando when hoje.isAfter(r.respondaAte):
        case SituacaoRetorno.dinheiroPedido when hoje.isAfter(r.dinheiroAte!):
          devolucao(r, FalhaProfissional.naoRespondeu);
        // RN-264: o cliente não marcou em 48 h: fecha, valor do
        // profissional.
        case SituacaoRetorno.aceito
            when r.marcadoPara == null &&
                r.horarios.isEmpty &&
                hoje.isAfter(r.marqueAte!):
          r.situacao = SituacaoRetorno.encerrado;
          mudou = true;
        // RN-188: não escolheu nenhum horário no prazo.
        case SituacaoRetorno.aceito
            when r.marcadoPara == null &&
                r.horarios.isNotEmpty &&
                hoje.isAfter(r.marcarAte):
          devolucao(r, FalhaProfissional.naoMarcou);
        case SituacaoRetorno.aceito
            when r.marcadoPara != null &&
                hoje.isAfter(
                  r.marcadoPara!.add(RegrasRetorno.toleranciaNaoVeio),
                ):
          // RN-188: não apareceu (sem código na porta).
          devolucao(r, FalhaProfissional.naoVeio);
        case SituacaoRetorno.feito
            when hoje.difference(r.feitoEm!) > RegrasRetorno.resolveuEm:
          // RN-265: sem resposta em 48 horas, o caso fecha.
          r
            ..situacao = SituacaoRetorno.encerrado
            ..resolvidoSemResposta = true
            ..decididoEm = hoje;
          mudou = true;
        default:
      }
    }
    if (mudou) notifyListeners();
  }

  /// RN-235: profissional suspenso ou banido: cada retorno aberto dele
  /// vai na hora para a resolução automática (sem esperar as 48 horas).
  /// Conta só pausada continua fazendo o retorno (não chama isto).
  /// Devolve os retornos resolvidos.
  List<PedidoRetorno> profissionalSuspenso(
    String profissional, {
    DateTime? agora,
  }) {
    final resolvidos = <PedidoRetorno>[];
    for (final r in retornos.where((r) => r.profissional == profissional)) {
      final cabe = switch (r.situacao) {
        SituacaoRetorno.aguardando ||
        SituacaoRetorno.aceito ||
        SituacaoRetorno.dinheiroPedido => true,
        _ => false,
      };
      if (!cabe) continue;
      r.contouFalta = false;
      _resolverSozinho(r, FalhaProfissional.suspenso, null, agora: agora);
      resolvidos.add(r);
    }
    if (resolvidos.isNotEmpty) notifyListeners();
    return resolvidos;
  }

  /// RN-188: o profissional não veio (sem código na porta).
  void naoVeio(PedidoRetorno r, {void Function(String profissional)? falta}) {
    _resolverSozinho(r, FalhaProfissional.naoVeio, falta);
    notifyListeners();
  }

  /// RN-188: devolução automática do valor do serviço.
  void _resolverSozinho(
    PedidoRetorno r,
    FalhaProfissional motivo,
    void Function(String)? falta, {
    DateTime? agora,
  }) {
    r.decididoEm = agora ?? clock.now();
    registroAtendimentos.registrar(
      r.servico,
      'retorno resolvido sozinho (${motivo.name})',
      quem: 'sistema',
    );
    r
      ..falha = motivo
      ..situacao = SituacaoRetorno.resolvidoAutomatico;
    falta?.call(r.profissional);
  }

  // ---------- Mediação (RN-191) ----------

  /// RN-266: a pessoa do Tatu decide uma vez. "Tem defeito" conta 1 falta
  /// do profissional; "Não tem defeito", 1 marca do cliente.
  void decidir(
    PedidoRetorno r,
    DecisaoMediacao d, {
    DateTime? agora,
    void Function(String profissional)? falta,
  }) {
    if (r.situacao != SituacaoRetorno.emMediacao ||
        !r.decisoesPossiveis.contains(d)) {
      return;
    }
    r
      ..decisao = d
      ..situacao = SituacaoRetorno.encerrado;
    if (d == DecisaoMediacao.semDefeito) {
      semDefeitoCliente.add(agora ?? clock.now());
    } else if (d == DecisaoMediacao.temDefeito) {
      falta?.call(r.profissional);
    }
    notifyListeners();
  }

  /// RN-194: guarda o pacote de provas ao confirmar a conclusão.
  void guardarProvas(PacoteProvas p) {
    provas[p.servico] = p;
    notifyListeners();
  }
}

/// Instância única usada pelo app enquanto não há backend.
final retornos = RetornosRepo();
