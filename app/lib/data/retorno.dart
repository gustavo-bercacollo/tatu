import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import 'catalogo_servicos.dart';
import 'plano_fixo.dart' show diaMes, diaLongo;

/// RN-183 a RN-196: "Algo errado?" e retorno depois do serviço.
///
/// Todos os números marcados como exemplo nas regras ficam aqui. Mudou um
/// número, muda só aqui (ver "Números do retorno" em Decisões em aberto).
abstract final class RegrasRetorno {
  /// RN-265: fotos de agora por pessoa, enquanto o Tatu decide.
  static const maxFotosAgora = 5;

  /// RN-45/RN-46: pagamento protegido (valor ainda retido).
  static const protegido = Duration(hours: 24);

  /// RN-193: faltas do profissional que pausam a conta.
  static const faltasParaPausar = 3;
  static const janelaFaltas = Duration(days: 90);

  /// RN-198: prazo para pedir revisão de uma decisão automática.
  static const prazoRevisao = Duration(days: 7);

  /// RN-198: resposta da revisão, em dias úteis.
  static const revisaoDiasUteis = 3;

  /// RN-198: ainda dá para pedir revisão de uma decisão de [em]?
  static bool podePedirRevisao(DateTime em, DateTime agora) =>
      agora.difference(em) <= prazoRevisao;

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

  /// RN-193: faltas dentro da janela pausam a conta.
  static bool pausaPorFaltas(List<DateTime> faltas, DateTime agora) =>
      faltas.where((f) => agora.difference(f) < janelaFaltas).length >=
      faltasParaPausar;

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
/// "26 nov, 21:00".
String diaHora(DateTime d) =>
    '${diaMes(d)}, ${d.hour.toString().padLeft(2, '0')}:'
    '${d.minute.toString().padLeft(2, '0')}';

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

/// RN-198: decisões tomadas só pelo sistema, que podem ser revistas.
enum DecisaoAutomatica {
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

/// O que sobra do serviço no aparelho: provas (RN-194), dívida (RN-192) e
/// pedidos de revisão da pausa da conta (RN-198). O retorno em si vem do
/// servidor (`meusRetornos`).
class ProvasServico extends ChangeNotifier {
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

  void limpar() {
    revisoes.clear();
    provas.clear();
    dividasPorCpf.clear();
    fotoServicoPronto = null;
    notifyListeners();
  }

  /// RN-194: guarda o pacote de provas ao confirmar a conclusão.
  void guardarProvas(PacoteProvas p) {
    provas[p.servico] = p;
    notifyListeners();
  }
}

final provasServico = ProvasServico();
