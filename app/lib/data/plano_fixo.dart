import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import 'canal_tatu.dart';
import 'limites.dart';
import 'pagamento.dart';
import 'pagamentos.dart';
import 'profissional.dart' as pro;

/// RN-144 a RN-149: plano fixo (cliente "torna" um profissional fixo).

/// RN-144: período do plano.
enum FrequenciaPlano { semanal, mensal }

/// RN-144/RN-148: situação do plano.
enum StatusPlano {
  /// Pedido feito; esperando o valor do profissional ou o aceite do
  /// cliente.
  pendente,
  ativo,
  pausado,
  cancelado,
}

/// O que aconteceu com uma visita do plano.
enum SituacaoVisita {
  agendada,

  /// RN-206: a profissional saiu para a visita.
  aCaminho,

  /// RN-206: a visita começou (código na porta).
  emServico,
  feita,

  /// RN-147: o profissional avisou "Não vou nesta semana" (sem
  /// penalidade, não cobrada).
  naoVai,

  /// RN-147: faltou sem avisar (abandono, RN-76 a RN-79; não cobrada).
  faltou,

  /// RN-225: a reserva da véspera foi recusada; o cliente pode atualizar
  /// o pagamento até a véspera, às 20h.
  suspensa,

  /// RN-225: não resolvido no prazo: a visita não acontece, sem cobrança
  /// e sem falta para ninguém.
  semPagamento,
}

/// #147 · RN-206: o que o profissional faz no dia da visita. O nome no
/// servidor é o de `agir_na_visita`.
enum PassoVisita {
  sair('sair'),
  cheguei('cheguei'),
  codigo('codigo'),
  ninguemAtende('ninguem_atende'),
  concluir('concluir');

  const PassoVisita(this.noServidor);
  final String noServidor;
}

const _diasSemana = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];
const _diasLongos = [
  'segunda',
  'terça',
  'quarta',
  'quinta',
  'sexta',
  'sábado',
  'domingo',
];
const _meses = [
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

/// "Seg" a "Sáb" para escolher o dia (1 = segunda).
String diaCurto(int weekday) => _diasSemana[weekday - 1];

/// "terça".
String diaLongo(int weekday) => _diasLongos[weekday - 1];

/// "25 nov".
String diaMes(DateTime d) => '${d.day} ${_meses[d.month - 1]}';

/// "9h" ou "9h30".
String horaCurta(String horario) {
  final p = horario.split(':');
  return p.length < 2 || p[1] == '00' ? '${p[0]}h' : '${p[0]}h${p[1]}';
}

abstract final class RegrasPlanoFixo {
  /// RN-145: a mesma profissional vai no máximo isso por semana ao mesmo
  /// endereço pelo Tatu, somando plano e pedidos avulsos (Lei
  /// Complementar 150: acima disso, carteira assinada).
  static const maxVisitasSemana = 2;

  /// Semanas de um período mensal (exemplo: 4 visitas por mês com 1 por
  /// semana).
  static const semanasPorMes = 4;

  /// RN-210: até 3 propostas de valor por visita (como no avulso, RN-27).
  static const maxPropostas = 3;

  /// RN-167: erros do código da porta até bloquear.
  static const maxErrosCodigo = 3;

  /// RN-145: aviso da 3ª visita na semana.
  static const avisoLimite =
      'Pelo Tatu, a mesma profissional pode vir até 2 vezes por semana. '
      'Para mais que isso, a lei exige contratação com carteira assinada.';

  /// Visitas previstas num período.
  static int visitasNoPeriodo(FrequenciaPlano f, int porSemana) =>
      f == FrequenciaPlano.semanal ? porSemana : porSemana * semanasPorMes;

  /// RN-146: valor por visita × visitas feitas.
  static double cobranca(double porVisita, int feitas) => porVisita * feitas;

  /// RN-146: comissão normal do Tatu em cada cobrança.
  static double comissao(double total) => total * pro.taxaTatu;
}

/// RN-205: estado do plano, do jeito que o selo e a barra mostram.
enum EstadoPlano {
  aguardandoValor,
  valorEnviado,

  /// RN-210: o cliente pediu outro valor; a vez é do profissional.
  outroValorPedido,
  ativo,
  semVisitaNaSemana,
  pausado,
  cancelado,
  encerrado,
}

/// RN-202/RN-205: barra fixa no chat ("Plano fixo · toda terça, 9h ·
/// Próxima: 25 nov ›"). [laranja] só quando o cliente precisa agir.
@immutable
class BarraPlano {
  const BarraPlano(this.texto, {this.direita, this.laranja = false});

  final String texto;
  final String? direita;
  final bool laranja;
}

/// Uma visita do plano.
class VisitaPlano {
  VisitaPlano(this.dia, {this.idServidor});

  final DateTime dia;

  /// Id no servidor (`visitas_plano`, #93). Nulo nos testes.
  final String? idServidor;
  SituacaoVisita situacao = SituacaoVisita.agendada;

  /// #147 · RN-206: previsão de chegada (nula = sem a posição ainda).
  DateTime? chegaEm;

  /// O profissional tocou em "Cheguei": falta o código da porta.
  DateTime? chegouEm;
  DateTime? iniciadoEm;

  /// RN-39: só vem no aparelho do cliente.
  String? codigo;

  /// RN-167: 3 erros bloqueiam.
  int codigoErros = 0;

  /// RN-146/RN-250: o que esta visita valeu (nulo = não cobrada): o
  /// combinado ou, com [ausente], só o deslocamento.
  double? cobrado;

  /// RN-81: o profissional esteve lá e ninguém atendeu.
  bool ausente = false;

  bool get naPorta => situacao == SituacaoVisita.aCaminho && chegouEm != null;

  /// A visita começou a andar e não acabou.
  bool get andando =>
      situacao == SituacaoVisita.aCaminho ||
      situacao == SituacaoVisita.emServico;

  /// RN-206: minutos até chegar (pílula escura "8 min").
  int? get minutosParaChegar {
    final c = chegaEm;
    if (c == null || chegouEm != null) return null;
    final s = c.difference(clock.now()).inSeconds;
    return s <= 60 ? 1 : (s / 60).ceil();
  }

  /// RN-206: a situação em poucas palavras ("8 min", "Na porta").
  String get resumo => switch (situacao) {
    SituacaoVisita.aCaminho when naPorta => 'Na porta',
    SituacaoVisita.aCaminho =>
      minutosParaChegar == null ? 'A caminho' : '$minutosParaChegar min',
    SituacaoVisita.emServico => 'Trabalhando',
    _ => '',
  };

  /// O que o servidor diz agora desta visita.
  void _copiar(VisitaPlano v) {
    situacao = v.situacao;
    chegaEm = v.chegaEm;
    chegouEm = v.chegouEm;
    iniciadoEm = v.iniciadoEm;
    codigo = v.codigo;
    codigoErros = v.codigoErros;
    cobrado = v.cobrado;
    ausente = v.ausente;
  }

  /// RN-146/RN-225: valor reservado na véspera.
  bool reservada = false;

  /// RN-225: suspensa: o cliente resolve até aqui (véspera, 20h).
  DateTime? atualizarAte;

  /// Visita de hoje ainda acontecendo (agendada, a caminho ou em serviço).
  bool get emAberto =>
      situacao == SituacaoVisita.agendada ||
      situacao == SituacaoVisita.aCaminho ||
      situacao == SituacaoVisita.emServico;
}

/// RN-206: etapas da visita do plano (sem Pagamento: a cobrança é no fim
/// do mês).
const etapasVisitaPlano = ['Agendada', 'A caminho', 'Serviço', 'Feita'];

const _mesesLongos = [
  'janeiro',
  'fevereiro',
  'março',
  'abril',
  'maio',
  'junho',
  'julho',
  'agosto',
  'setembro',
  'outubro',
  'novembro',
  'dezembro',
];

/// "novembro".
String mesLongo(DateTime d) => _mesesLongos[d.month - 1];

/// RN-146: cobrança automática no fim de um período.
@immutable
class CobrancaPlano {
  const CobrancaPlano({
    required this.visitasFeitas,
    required this.total,
    required this.comissao,
    this.visitas = const [],
  });

  final int visitasFeitas;
  final double total;
  final double comissao;

  /// RN-233: cada visita do período, com o valor pago (nulo quando a
  /// visita foi suspensa ou não aconteceu).
  final List<VisitaCobrada> visitas;

  /// O que vai para o Pix do profissional.
  double get repasse => total - comissao;
}

/// RN-233: uma visita do período fechado ("07 nov" · "✓ R$ 150").
@immutable
class VisitaCobrada {
  const VisitaCobrada(this.dia, {this.valor, this.deslocamento = false});

  final DateTime dia;

  /// Nulo: suspensa ou não feita (aparece apagada, sem valor).
  final double? valor;

  /// RN-250: ninguém atendeu; [valor] é só o deslocamento.
  final bool deslocamento;
}

/// RN-210: uma proposta de valor por visita.
@immutable
class PropostaPlano {
  const PropostaPlano(
    this.porVisita, {
    required this.doCliente,
    this.aceite = false,
  });

  final double porVisita;
  final bool doCliente;

  /// O profissional aceitou o valor que o cliente pediu (não é proposta
  /// nova: não conta no "Proposta X de 3").
  final bool aceite;
}

/// RN-210: negociação do valor por visita, igual ao avulso (RN-27): (1) o
/// profissional envia, (2) o cliente pode pedir outro, (3) o profissional
/// aceita ou envia o último. Também vale para mudar o valor de um plano
/// ativo (RN-148).
class NegociacaoPlano {
  final propostas = <PropostaPlano>[];

  /// O cliente recusou a última proposta: sem acordo.
  bool recusada = false;

  PropostaPlano? get ultima => propostas.lastOrNull;

  /// Valor na mesa agora (por visita).
  double? get valor => ultima?.porVisita;

  /// "Proposta X de 3".
  int get numero => propostas.where((p) => !p.aceite).length;

  /// Último valor que o profissional pediu (antes da proposta do cliente).
  double? get doProfissional =>
      propostas.where((p) => !p.doCliente).lastOrNull?.porVisita;

  bool get vezDoCliente => !recusada && ultima != null && !ultima!.doCliente;
  bool get vezDoProfissional =>
      !recusada && (ultima == null || ultima!.doCliente);

  /// O profissional aceitou o valor do cliente: falta só confirmar.
  bool get aceita => ultima?.aceite ?? false;

  /// Já foi a 3ª proposta.
  bool get ultimaProposta => numero >= RegrasPlanoFixo.maxPropostas;

  /// O cliente só pede outro valor na 1ª proposta (a 2ª é dele).
  bool get clientePodePedirOutro => vezDoCliente && !aceita && !ultimaProposta;

  /// Na última proposta, o cliente confirma ou recusa.
  bool get clientePodeRecusar => vezDoCliente && !aceita && ultimaProposta;
}

/// RN-144: plano fixo entre um cliente e um profissional, num endereço.
class PlanoFixo {
  PlanoFixo({
    required this.cliente,
    required this.profissional,
    required this.endereco,
    required this.frequencia,
    required this.visitasPorSemana,
    required this.dias,
    required this.horario,
    this.profissao = 'Encanadora',
    this.feminino = true,
    this.clienteFeminina = true,
  });

  /// Id no servidor (`planos_fixos`, #92). Nulo nos testes e enquanto o
  /// pedido ainda não chegou ao servidor.
  String? idServidor;

  /// Este aparelho é o do cliente do plano (o servidor diz).
  bool souCliente = true;

  /// Complemento e cidade, para quem vai à visita (RN-28).
  String complemento = '';
  String cidade = '';

  /// Quando o cliente confirmou (o servidor marca; base da agenda).
  DateTime? ativadoEm;

  final String cliente;

  /// Para "da Ana" / "do Carlos".
  final bool clienteFeminina;
  final String profissional;
  final String profissao;
  final bool feminino;
  final String endereco;
  FrequenciaPlano frequencia;

  /// 1 ou 2 (RN-145).
  int visitasPorSemana;

  /// Dias da semana (1 = segunda … 6 = sábado).
  List<int> dias;

  /// "9:00".
  String horario;

  /// RN-144: valor por visita (nulo = ainda não). Pendente: o valor na
  /// mesa da negociação (RN-210); ativo: o valor combinado.
  double? valorPorVisita;

  /// RN-210: negociação do valor antes de o plano começar.
  final negociacao = NegociacaoPlano();

  /// RN-148/RN-210: negociação de um novo valor com o plano ativo (nula
  /// quando não há).
  NegociacaoPlano? novoValor;

  /// RN-210: o cliente recusou a última proposta; o plano não começou.
  bool get semAcordo => negociacao.recusada;
  StatusPlano status = StatusPlano.pendente;

  /// Cartão onde é cobrado (o padrão, ao confirmar).
  String? cartao;

  /// RN-149: quando o cliente aceitou os Termos do plano fixo (ao
  /// confirmar: serviço autônomo, o Tatu intermedia, até 2 visitas por
  /// semana).
  DateTime? aceitouTermosEm;

  /// RN-148: o que muda a partir do próximo período (pausar, cancelar).
  StatusPlano? noProximoPeriodo;

  /// RN-148: novo valor proposto pelo profissional, esperando o aceite.
  double? get valorProposto =>
      novoValor?.vezDoCliente ?? false ? novoValor!.valor : null;

  /// Negociação em andamento (do plano pendente ou do novo valor).
  NegociacaoPlano? get negociacaoAberta => switch (status) {
    StatusPlano.pendente => negociacao,
    StatusPlano.ativo => novoValor,
    _ => null,
  };

  /// Visitas do período atual.
  final visitas = <VisitaPlano>[];

  /// Começo do período atual.
  DateTime? inicioPeriodo;

  /// RN-146: cobrança automática no fim do período (último dia do mês ou
  /// domingo da semana).
  DateTime? get proximaCobranca {
    final i = inicioPeriodo;
    if (i == null) return null;
    if (mensal) return DateTime(i.year, i.month + 1, 0);
    return DateTime(i.year, i.month, i.day + (7 - i.weekday));
  }

  /// Cobranças já feitas (RN-146).
  final cobrancas = <CobrancaPlano>[];

  /// RN-205: quando o plano acabou de vez (cancelado e fora do período).
  DateTime? encerradoEm;

  /// RN-238: quando o cliente recusou a última proposta (sem acordo).
  DateTime? semAcordoEm;

  /// RN-242: semanas seguidas com "Não vou nesta semana" e o dia da
  /// última.
  int semanasSemVisita = 0;
  DateTime? ultimoNaoVou;

  /// RN-242: quando o plano pausou (a pausa dura no máximo 60 dias) e se
  /// os dois já receberam o aviso do fim.
  DateTime? pausadoEm;
  bool avisoFimPausa = false;

  /// RN-242: até quando a pausa vale (nulo se não está pausado).
  DateTime? get fimDaPausa => status == StatusPlano.pausado && pausadoEm != null
      ? pausadoEm!.add(Limites.pausaPlanoMaxima)
      : null;

  /// RN-205: estado para o selo e a barra.
  EstadoPlano estado([DateTime? agora]) {
    final hoje = agora ?? clock.now();
    switch (status) {
      case StatusPlano.pendente:
        if (negociacao.propostas.isEmpty) return EstadoPlano.aguardandoValor;
        return negociacao.vezDoCliente
            ? EstadoPlano.valorEnviado
            : EstadoPlano.outroValorPedido;
      case StatusPlano.pausado:
        return EstadoPlano.pausado;
      case StatusPlano.cancelado:
        return EstadoPlano.encerrado;
      case StatusPlano.ativo:
        if (noProximoPeriodo == StatusPlano.cancelado) {
          return EstadoPlano.cancelado;
        }
        final semana = visitas.where((v) => _mesmaSemanaDe(v.dia, hoje));
        final temNaSemana = semana.any(
          (v) => v.emAberto || v.situacao == SituacaoVisita.feita,
        );
        return temNaSemana ? EstadoPlano.ativo : EstadoPlano.semVisitaNaSemana;
    }
  }

  static bool _mesmaSemanaDe(DateTime a, DateTime b) {
    DateTime inicio(DateTime d) => DateTime(
      d.year,
      d.month,
      d.day,
    ).subtract(Duration(days: d.weekday - 1));
    return inicio(a) == inicio(b);
  }

  /// RN-200/RN-205: texto do selo (nulo = sem selo).
  String? selo([DateTime? agora]) => switch (estado(agora)) {
    EstadoPlano.ativo || EstadoPlano.semVisitaNaSemana => 'Plano fixo',
    EstadoPlano.pausado => 'Plano pausado',
    EstadoPlano.cancelado =>
      'Plano até ${diaMes(proximaCobranca ?? clock.now())}',
    _ => null,
  };

  /// RN-205: "Plano pausado" fica cinza apagado.
  bool get seloApagado => status == StatusPlano.pausado;

  /// Próxima visita marcada (nula se não houver).
  VisitaPlano? get proximaVisita => proximas.firstOrNull;

  /// RN-203: "visita 3 de 4" (posição no período).
  int numeroDa(VisitaPlano v) => visitas.indexOf(v) + 1;

  /// RN-204: visita marcada para hoje, ou a que ainda está acontecendo
  /// (nula se não houver).
  VisitaPlano? visitaDeHoje([DateTime? agora]) {
    final hoje = agora ?? clock.now();
    if (status != StatusPlano.ativo) return null;
    final agoraMesmo = visitas.where((v) => v.andando).firstOrNull;
    if (agoraMesmo != null) return agoraMesmo;
    return visitas
        .where(
          (v) =>
              v.emAberto &&
              v.dia.year == hoje.year &&
              v.dia.month == hoje.month &&
              v.dia.day == hoje.day,
        )
        .firstOrNull;
  }

  /// RN-225: visita suspensa por pagamento (nula = nenhuma).
  VisitaPlano? get visitaSuspensa =>
      visitas.where((v) => v.situacao == SituacaoVisita.suspensa).firstOrNull;

  /// RN-202/RN-205: barra do chat para quem está vendo ([cliente] ou
  /// profissional). Nula quando o plano está encerrado.
  BarraPlano? barra({required bool cliente, DateTime? agora}) {
    // RN-225: visita suspensa: laranja para o cliente agir; cinza para o
    // profissional ("Não precisa ir").
    final suspensa = visitaSuspensa;
    if (suspensa != null) {
      final dia = diaLongo(suspensa.dia.weekday);
      return cliente
          ? BarraPlano(
              'Visita de $dia suspensa',
              direita: 'Atualizar',
              laranja: true,
            )
          : BarraPlano('Visita de $dia suspensa', direita: 'Não precisa ir');
    }
    final proxima = proximaVisita;
    final prox = proxima == null ? null : 'Próxima: ${diaMes(proxima.dia)}';
    return switch (estado(agora)) {
      EstadoPlano.aguardandoValor => BarraPlano(
        cliente
            ? 'Plano fixo · aguardando o valor ${feminino ? 'da' : 'do'} '
                  '$primeiroNome'
            : 'Plano fixo · envie o valor por visita',
      ),
      EstadoPlano.valorEnviado =>
        cliente
            ? BarraPlano(
                'Plano fixo · confirme o valor',
                direita: 'R\$ ${valorPorVisita!.round()}/visita',
                laranja: true,
              )
            : BarraPlano(
                'Plano fixo · aguardando ${clienteFeminina ? 'a' : 'o'} '
                '$primeiroCliente confirmar',
              ),
      // RN-210: o cliente pediu outro valor; o profissional responde.
      EstadoPlano.outroValorPedido =>
        cliente
            ? BarraPlano(
                'Plano fixo · aguardando ${feminino ? 'a' : 'o'} $primeiroNome',
                direita: 'R\$ ${valorPorVisita!.round()}/visita',
              )
            : BarraPlano(
                'Plano fixo · responda',
                direita: 'R\$ ${valorPorVisita!.round()}/visita',
                laranja: true,
              ),
      EstadoPlano.ativo => BarraPlano('Plano fixo · $quando', direita: prox),
      EstadoPlano.semVisitaNaSemana => BarraPlano(
        'Sem visita nesta semana',
        direita: prox,
      ),
      EstadoPlano.pausado => const BarraPlano(
        'Plano pausado · volta quando quiser',
      ),
      EstadoPlano.cancelado => BarraPlano(
        'Plano termina em ${diaMes(proximaCobranca ?? clock.now())}',
      ),
      EstadoPlano.encerrado => null,
    };
  }

  String get primeiroNome => profissional.split(' ').first;
  String get primeiroCliente => cliente.split(' ').first;
  bool get mensal => frequencia == FrequenciaPlano.mensal;
  int get visitasNoPeriodo =>
      RegrasPlanoFixo.visitasNoPeriodo(frequencia, visitasPorSemana);

  /// "R$ 600 por mês" antes das faltas: valor × visitas previstas.
  double get valorDoPeriodo => (valorPorVisita ?? 0) * visitasNoPeriodo;

  int get feitas =>
      visitas.where((v) => v.situacao == SituacaoVisita.feita).length;

  /// RN-146: o que o período já somou.
  double get cobradoNoPeriodo =>
      visitas.fold(0, (soma, v) => soma + (v.cobrado ?? 0));

  Iterable<VisitaPlano> get proximas =>
      visitas.where((v) => v.situacao == SituacaoVisita.agendada);

  /// "toda terça, 9h" / "toda terça e quinta, 9h".
  String get quando =>
      'toda ${dias.map(diaLongo).join(' e ')}, ${horaCurta(horario)}';

  String get periodo => mensal ? 'mês' : 'semana';

  /// RN-211: "Sex e sáb".
  String get diasCurtos {
    final nomes = [for (final d in dias) diaCurto(d).toLowerCase()];
    final t = nomes.length < 2
        ? nomes.join()
        : '${nomes.sublist(0, nomes.length - 1).join(', ')} e ${nomes.last}';
    return t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);
  }

  /// RN-211: 1ª visita: a marcada ou, antes de começar, o próximo dia do
  /// plano no horário escolhido.
  DateTime primeiraVisita([DateTime? agora]) {
    if (visitas.isNotEmpty) return visitas.first.dia;
    final hoje = agora ?? clock.now();
    final partes = horario.split(':');
    final h = int.tryParse(partes.first) ?? 9;
    final m = partes.length > 1 ? int.tryParse(partes[1]) ?? 0 : 0;
    for (var i = 0; i < 8; i++) {
      final d = DateTime(hoje.year, hoje.month, hoje.day + i, h, m);
      if (dias.contains(d.weekday) && d.isAfter(hoje)) return d;
    }
    return hoje;
  }
}

/// Planos fixos e pedidos avulsos. Nos testes, só na memória. No app de
/// verdade, a negociação vai ao servidor (`planos_servidor.dart`, #92):
/// cada ação avisa por [aoMudar] e o que vem do servidor entra por
/// [doServidor]. Agenda e visitas ainda são do aparelho (#93).
class PlanosFixosRepo extends ChangeNotifier {
  final planos = <PlanoFixo>[];

  /// Aviso ao servidor (nulo nos testes): 'pedir', 'enviar_valor',
  /// 'pedir_outro', 'aceitar_do_cliente', 'recusar', 'confirmar',
  /// 'cancelar', 'pausar' ou 'nao_vou' (com a [visita]).
  static void Function(String acao, PlanoFixo p, [VisitaPlano? visita])?
  aoMudar;

  /// No app de verdade, os avisos do Tatu sobre o plano vêm do servidor
  /// (o aparelho não cria os seus).
  static bool get _avisosNoAparelho => aoMudar == null;

  /// O que veio do servidor: atualiza (ou cria) cada plano.
  void doServidor(List<PlanoServidor> lista) {
    for (final s in lista) {
      var p = planos.where((x) => x.idServidor == s.id).firstOrNull;
      // Pedido feito agora neste aparelho, antes de o id voltar.
      p ??= planos
          .where(
            (x) =>
                x.idServidor == null &&
                x.status == StatusPlano.pendente &&
                x.profissional == s.profissional &&
                x.cliente == s.cliente,
          )
          .firstOrNull;
      if (p == null) {
        p = PlanoFixo(
          cliente: s.cliente,
          profissional: s.profissional,
          endereco: s.endereco,
          frequencia: s.frequencia,
          visitasPorSemana: s.visitasPorSemana,
          dias: s.dias,
          horario: s.horario,
          profissao: s.profissao,
          feminino: s.feminino,
          clienteFeminina: s.clienteFeminina,
        );
        planos.add(p);
      }
      p
        ..idServidor = s.id
        ..souCliente = s.souCliente
        ..complemento = s.complemento
        ..cidade = s.cidade
        ..frequencia = s.frequencia
        ..visitasPorSemana = s.visitasPorSemana
        ..dias = s.dias
        ..horario = s.horario
        ..valorPorVisita = s.valorPorVisita
        ..semAcordoEm = s.semAcordoEm
        ..aceitouTermosEm = s.aceitouTermosEm
        ..ativadoEm = s.ativadoEm
        ..encerradoEm = s.encerradoEm
        ..cartao = s.cartao ?? p.cartao;
      p.negociacao
        ..recusada = s.recusada
        ..propostas.clear()
        ..propostas.addAll(s.propostas);
      // Parte 1 (#92): o servidor só guarda pendente, ativo e cancelado;
      // a pausa ainda é do aparelho (#93).
      p
        ..status = s.status
        ..noProximoPeriodo = s.noProximoPeriodo
        ..pausadoEm = s.pausadoEm
        ..avisoFimPausa = s.avisoFimPausa
        ..semanasSemVisita = s.semanasSemVisita
        ..ultimoNaoVou = s.ultimoNaoVou
        ..inicioPeriodo = s.inicioPeriodo ?? p.inicioPeriodo;
      final visitas = s.visitas;
      if (visitas != null) {
        // #93: as visitas vêm do servidor (mesmos objetos, se já existiam).
        final antes = {
          for (final v in p.visitas)
            if (v.idServidor != null) v.idServidor!: v,
        };
        p.visitas
          ..clear()
          ..addAll([
            for (final v in visitas) (antes[v.idServidor] ?? v).._copiar(v),
          ]);
      } else if (p.status == StatusPlano.ativo && p.visitas.isEmpty) {
        _agendar(p, s.ativadoEm ?? clock.now());
      }
      if (s.cobrancas case final c?) {
        p.cobrancas
          ..clear()
          ..addAll(c);
      }
    }
    notifyListeners();
  }

  /// RN-145: pedidos avulsos (profissional, endereço, dia).
  final _avulsos = <(String, String, DateTime)>[];

  void restaurar() {
    planos.clear();
    _avulsos.clear();
    notifyListeners();
  }

  static DateTime _inicioDaSemana(DateTime d) {
    final dia = DateTime(d.year, d.month, d.day);
    return dia.subtract(Duration(days: dia.weekday - 1));
  }

  static bool _mesmaSemana(DateTime a, DateTime b) =>
      _inicioDaSemana(a) == _inicioDaSemana(b);

  /// RN-145: visitas da [pessoa] em [endereco] na semana de [dia],
  /// somando plano (exceto as que não vão acontecer) e avulsos.
  int visitasNaSemana(String pessoa, String endereco, DateTime dia) {
    var n = 0;
    for (final p in planos) {
      if (p.profissional != pessoa || p.endereco != endereco) continue;
      if (p.status != StatusPlano.ativo) continue;
      n += p.visitas
          .where(
            (v) =>
                _mesmaSemana(v.dia, dia) &&
                v.situacao != SituacaoVisita.naoVai &&
                v.situacao != SituacaoVisita.faltou,
          )
          .length;
    }
    n += _avulsos
        .where(
          (a) => a.$1 == pessoa && a.$2 == endereco && _mesmaSemana(a.$3, dia),
        )
        .length;
    return n;
  }

  /// RN-145: ainda cabe mais uma visita nessa semana?
  bool cabeVisita(String pessoa, String endereco, DateTime dia) =>
      visitasNaSemana(pessoa, endereco, dia) < RegrasPlanoFixo.maxVisitasSemana;

  /// RN-145: pedido avulso com a mesma profissional. Devolve falso (e não
  /// registra) se seria a 3ª visita na semana.
  bool pedirAvulso(String pessoa, String endereco, DateTime dia) {
    if (!cabeVisita(pessoa, endereco, dia)) return false;
    _avulsos.add((pessoa, endereco, dia));
    notifyListeners();
    return true;
  }

  /// RN-205: o plano mais recente com [profissional] (cliente) ou com
  /// [cliente] (profissional), mesmo encerrado (para o divisor no chat).
  PlanoFixo? ultimoCom({String? profissional, String? cliente}) => planos
      .where(
        (p) =>
            (profissional == null || p.profissional == profissional) &&
            (cliente == null || p.cliente == cliente),
      )
      .lastOrNull;

  /// Plano (não cancelado) de [cliente], do lado do profissional.
  PlanoFixo? planoDoCliente(String cliente) => planos
      .where((p) => p.cliente == cliente && p.status != StatusPlano.cancelado)
      .firstOrNull;

  /// RN-238: depois de "Sem acordo" no plano, nova proposta para a mesma
  /// pessoa só a partir desta data (nulo = já pode propor). Avulsos com
  /// ela continuam.
  DateTime? proporDeNovoEm(String pessoa, {DateTime? agora}) {
    DateTime? ultimo;
    for (final p in planos) {
      final em = p.semAcordoEm;
      if (p.profissional != pessoa || em == null) continue;
      if (ultimo == null || em.isAfter(ultimo)) ultimo = em;
    }
    if (ultimo == null) return null;
    final libera = ultimo.add(Limites.esperaPropostaPlano);
    return libera.isAfter(agora ?? clock.now()) ? libera : null;
  }

  PlanoFixo? planoCom(String pessoa) => planos
      .where(
        (p) => p.profissional == pessoa && p.status != StatusPlano.cancelado,
      )
      .firstOrNull;

  /// RN-144/RN-145: "Tornar [nome] fixa". Nulo se passaria do limite de
  /// visitas na semana (somando os avulsos).
  PlanoFixo? pedir({
    required String cliente,
    required String profissional,
    required String endereco,
    required FrequenciaPlano frequencia,
    required int visitasPorSemana,
    required List<int> dias,
    required String horario,
    String profissao = 'Encanadora',
    bool feminino = true,
    bool clienteFeminina = true,
    DateTime? agora,
  }) {
    if (visitasPorSemana < 1 ||
        visitasPorSemana > RegrasPlanoFixo.maxVisitasSemana ||
        dias.length != visitasPorSemana) {
      return null;
    }
    final hoje = agora ?? clock.now();
    final avulsos = _avulsos
        .where(
          (a) =>
              a.$1 == profissional &&
              a.$2 == endereco &&
              _mesmaSemana(a.$3, hoje),
        )
        .length;
    if (avulsos + visitasPorSemana > RegrasPlanoFixo.maxVisitasSemana) {
      return null;
    }
    final p = PlanoFixo(
      cliente: cliente,
      profissional: profissional,
      endereco: endereco,
      frequencia: frequencia,
      visitasPorSemana: visitasPorSemana,
      dias: [...dias]..sort(),
      horario: horario,
      profissao: profissao,
      feminino: feminino,
      clienteFeminina: clienteFeminina,
    );
    planos.add(p);
    aoMudar?.call('pedir', p);
    notifyListeners();
    return p;
  }

  /// O servidor não aceitou o pedido: some do aparelho.
  void descartar(PlanoFixo p) {
    if (planos.remove(p)) notifyListeners();
  }

  /// Pendente: o valor na mesa acompanha a negociação.
  void _mesa(PlanoFixo p, NegociacaoPlano n) {
    if (p.status == StatusPlano.pendente) p.valorPorVisita = n.valor;
  }

  /// RN-210: o profissional envia o valor por visita (1ª proposta) ou o
  /// último (3ª, depois do pedido do cliente).
  bool enviarValor(PlanoFixo p, double porVisita) {
    final n = p.negociacaoAberta;
    if (n == null || !n.vezDoProfissional || n.ultimaProposta) return false;
    if (porVisita <= 0) return false;
    n.propostas.add(PropostaPlano(porVisita, doCliente: false));
    _mesa(p, n);
    if (p.status == StatusPlano.pendente) aoMudar?.call('enviar_valor', p);
    notifyListeners();
    return true;
  }

  /// RN-210: o cliente pede outro valor por visita (2ª proposta).
  bool pedirOutroValor(PlanoFixo p, double porVisita) {
    final n = p.negociacaoAberta;
    if (n == null || !n.clientePodePedirOutro || porVisita <= 0) return false;
    n.propostas.add(PropostaPlano(porVisita, doCliente: true));
    _mesa(p, n);
    if (p.status == StatusPlano.pendente) aoMudar?.call('pedir_outro', p);
    notifyListeners();
    return true;
  }

  /// RN-210: o profissional aceita o valor que o cliente pediu; falta o
  /// cliente confirmar.
  bool aceitarValorDoCliente(PlanoFixo p) {
    final n = p.negociacaoAberta;
    final v = n?.valor;
    if (n == null || !n.vezDoProfissional || v == null) return false;
    n.propostas.add(PropostaPlano(v, doCliente: false, aceite: true));
    _mesa(p, n);
    if (p.status == StatusPlano.pendente) {
      aoMudar?.call('aceitar_do_cliente', p);
    }
    notifyListeners();
    return true;
  }

  /// RN-210: o cliente recusa a última proposta. Sem acordo, o plano não
  /// começa (os avulsos continuam valendo); num plano ativo, fica o valor
  /// de antes (RN-148).
  void recusarValor(PlanoFixo p) {
    final n = p.negociacaoAberta;
    if (n == null || !n.vezDoCliente) return;
    n.recusada = true;
    p.semAcordoEm = clock.now();
    if (p.status == StatusPlano.pendente) {
      p
        ..status = StatusPlano.cancelado
        ..encerradoEm = clock.now();
      aoMudar?.call('recusar', p);
    } else {
      p.novoValor = null;
    }
    notifyListeners();
  }

  /// Protótipo: a profissional aceita até 5% abaixo do que pediu; senão
  /// manda a última proposta, no meio do caminho (de 10 em 10).
  void simularRespostaDoProfissional(PlanoFixo p) {
    final n = p.negociacaoAberta;
    final cliente = n?.valor;
    final pediu = n?.doProfissional;
    if (n == null || !n.vezDoProfissional || cliente == null || pediu == null) {
      return;
    }
    if (cliente >= pediu * 0.95) {
      aceitarValorDoCliente(p);
    } else {
      enviarValor(p, ((pediu + cliente) / 2 / 10).round() * 10.0);
    }
  }

  /// Protótipo: o cliente pede uns 13% a menos (de 10 em 10).
  void simularPedidoDoCliente(PlanoFixo p) {
    final v = p.negociacaoAberta?.valor;
    if (v == null) return;
    pedirOutroValor(p, (v * 0.87 / 10).round() * 10.0);
  }

  /// RN-144/RN-210: o cliente confirma no cartão padrão; o plano fica
  /// ativo e as visitas do período são marcadas a partir de [inicio].
  void confirmar(PlanoFixo p, {required String cartao, DateTime? inicio}) {
    if (p.status != StatusPlano.pendente || !p.negociacao.vezDoCliente) {
      return;
    }
    p
      ..cartao = cartao
      ..aceitouTermosEm = clock.now()
      ..status = StatusPlano.ativo;
    _agendar(p, inicio ?? clock.now());
    aoMudar?.call('confirmar', p);
    notifyListeners();
  }

  /// Marca as visitas do período: os dias escolhidos, semana a semana.
  void _agendar(PlanoFixo p, DateTime inicio) {
    p.visitas.clear();
    p.inicioPeriodo = inicio;
    final semanas = p.mensal ? RegrasPlanoFixo.semanasPorMes : 1;
    final base = _inicioDaSemana(inicio);
    final partes = p.horario.split(':');
    final h = int.tryParse(partes.first) ?? 9;
    final m = partes.length > 1 ? int.tryParse(partes[1]) ?? 0 : 0;
    // Começa na semana em que ainda dá tempo da primeira visita.
    var s = 0;
    while (p.visitas.length < p.visitasNoPeriodo) {
      for (final d in p.dias) {
        final dia = base.add(
          Duration(days: 7 * s + d - 1, hours: h, minutes: m),
        );
        if (dia.isBefore(inicio) && s == 0) continue;
        if (p.visitas.length < p.visitasNoPeriodo) {
          p.visitas.add(VisitaPlano(dia));
        }
      }
      s++;
      if (s > semanas + 1) break;
    }
  }

  /// RN-206: a profissional saiu para a visita do plano.
  void saiuParaVisita(VisitaPlano v, {int minutos = 8}) {
    if (v.situacao != SituacaoVisita.agendada) return;
    v
      ..situacao = SituacaoVisita.aCaminho
      ..chegaEm = clock.now().add(Duration(minutes: minutos));
    notifyListeners();
  }

  /// #147: o servidor aceitou o passo da visita: a tela anda na hora, sem
  /// esperar a próxima consulta.
  void passoDaVisita(VisitaPlano v, PassoVisita passo) {
    final agora = clock.now();
    switch (passo) {
      case PassoVisita.sair:
        v.situacao = SituacaoVisita.aCaminho;
      case PassoVisita.cheguei:
        v.chegouEm ??= agora;
      case PassoVisita.codigo:
        v
          ..situacao = SituacaoVisita.emServico
          ..iniciadoEm ??= agora;
      case PassoVisita.ninguemAtende:
        v.situacao = SituacaoVisita.naoVai;
      case PassoVisita.concluir:
        v.situacao = SituacaoVisita.feita;
    }
    notifyListeners();
  }

  /// RN-167: o servidor não aceitou o código.
  void codigoErrado(VisitaPlano v, {required bool bloqueou}) {
    v.codigoErros = bloqueou
        ? RegrasPlanoFixo.maxErrosCodigo
        : v.codigoErros + 1;
    notifyListeners();
  }

  /// RN-206: a visita começou (código na porta).
  void comecouVisita(VisitaPlano v) {
    if (v.situacao != SituacaoVisita.aCaminho) return;
    v.situacao = SituacaoVisita.emServico;
    notifyListeners();
  }

  /// RN-146: a visita feita é cobrada (a reserva da véspera é capturada).
  void visitaFeita(VisitaPlano v) {
    v.situacao = SituacaoVisita.feita;
    notifyListeners();
  }

  /// RN-146/RN-225: na véspera, reserva o valor da visita no cartão do
  /// cliente. Recusada: a visita fica suspensa até a véspera, às 20h.
  /// Devolve se reservou.
  bool reservarVespera(PlanoFixo p, VisitaPlano v) {
    if (v.situacao != SituacaoVisita.agendada) return false;
    if (pagamentos.reservar(pagamentos.padrao)) {
      v.reservada = true;
      notifyListeners();
      return true;
    }
    v
      ..situacao = SituacaoVisita.suspensa
      ..atualizarAte = DateTime(
        v.dia.year,
        v.dia.month,
        v.dia.day - 1,
        RegrasPagamento.horaLimiteVespera,
      );
    notifyListeners();
    return false;
  }

  /// RN-225: o cliente atualizou o pagamento no prazo: a visita volta e a
  /// profissional é avisada. Devolve se deu certo.
  bool atualizarPagamentoVisita(PlanoFixo p, VisitaPlano v, {DateTime? agora}) {
    if (v.situacao != SituacaoVisita.suspensa) return false;
    final hoje = agora ?? clock.now();
    if (v.atualizarAte != null && hoje.isAfter(v.atualizarAte!)) return false;
    if (!pagamentos.reservar(pagamentos.padrao)) return false;
    v
      ..situacao = SituacaoVisita.agendada
      ..reservada = true
      ..atualizarAte = null;
    canalTatu.profissional.receber(
      MensagemTatu(
        id: 'fixo-volta-${v.dia.toIso8601String()}',
        em: hoje,
        resumo: 'A visita de ${diaLongo(v.dia.weekday)} voltou',
        texto:
            '${p.clienteFeminina ? 'A' : 'O'} ${p.primeiroCliente} resolveu o '
            'pagamento. A visita de ${diaLongo(v.dia.weekday)}, '
            '${diaMes(v.dia)}, às ${horaCurta(p.horario)}, está de pé.',
      ),
    );
    notifyListeners();
    return true;
  }

  /// RN-225: sem resolver no prazo, a visita não acontece: sem cobrança e
  /// sem falta para ninguém.
  void conferirSuspensas({DateTime? agora}) {
    final hoje = agora ?? clock.now();
    var mudou = false;
    for (final p in planos) {
      for (final v in p.visitas) {
        if (v.situacao == SituacaoVisita.suspensa &&
            v.atualizarAte != null &&
            hoje.isAfter(v.atualizarAte!)) {
          v.situacao = SituacaoVisita.semPagamento;
          mudou = true;
        }
      }
    }
    if (mudou) notifyListeners();
  }

  /// RN-147: "Não vou nesta semana": sem penalidade, não cobrada; o
  /// Tatu avisa o cliente pelo canal oficial.
  /// Já a caminho, também dá para desistir até o "Cheguei".
  void naoVou(PlanoFixo p, VisitaPlano v) {
    final aCaminho = v.situacao == SituacaoVisita.aCaminho && !v.naPorta;
    if (v.situacao != SituacaoVisita.agendada && !aCaminho) return;
    v.situacao = SituacaoVisita.naoVai;
    // RN-242: conta as semanas seguidas (a semana de antes, sem visita).
    final antes = p.ultimoNaoVou;
    final seguida =
        antes != null &&
        v.dia.difference(antes).inDays > 0 &&
        v.dia.difference(antes).inDays <= 9;
    p
      ..semanasSemVisita = seguida ? p.semanasSemVisita + 1 : 1
      ..ultimoNaoVou = v.dia;
    aoMudar?.call('nao_vou', p, v);
    final proxima = p.proximas.firstOrNull;
    final artigo = p.feminino ? 'A' : 'O';
    final texto =
        '$artigo ${p.primeiroNome} avisou que não vem na '
        '${diaLongo(v.dia.weekday)}, ${diaMes(v.dia)}. Essa visita não será '
        'cobrada.${proxima == null ? '' : ' A próxima é '
                  '${diaLongo(proxima.dia.weekday)}, ${diaMes(proxima.dia)}, '
                  'às ${horaCurta(p.horario)}.'}';
    if (_avisosNoAparelho) {
      canalTatu.cliente.receber(
        MensagemTatu(
          id: 'fixo-nao-vai-${v.dia.toIso8601String()}',
          em: clock.now(),
          resumo: '$artigo ${p.primeiroNome} não vem nesta semana',
          texto: texto,
        ),
      );
    }
    _semVisitas(p);
    notifyListeners();
  }

  /// RN-242: 2 semanas seguidas sem visita, avisa o cliente com "Pausar
  /// plano" e "Encerrar plano"; na 3ª, o plano pausa sozinho e avisa os
  /// dois.
  void _semVisitas(PlanoFixo p) {
    final artigo = p.feminino ? 'A' : 'O';
    final agora = clock.now();
    if (p.semanasSemVisita >= Limites.semanasSemVisitaPausa) {
      p
        ..status = StatusPlano.pausado
        ..noProximoPeriodo = null
        ..pausadoEm = agora
        ..avisoFimPausa = false;
      p.visitas.removeWhere((v) => v.situacao == SituacaoVisita.agendada);
      if (!_avisosNoAparelho) return;
      final texto =
          'Foram ${p.semanasSemVisita} semanas seguidas sem visita, então o '
          'plano pausou sozinho. Nada é cobrado enquanto estiver pausado.';
      canalTatu.cliente.receber(
        MensagemTatu(
          id: 'fixo-pausou-${p.profissional}-${agora.toIso8601String()}',
          em: agora,
          resumo: 'Seu plano com $artigo ${p.primeiroNome} pausou',
          texto: texto,
          link: LinkTatu('Ver plano', DestinoTatu.plano(p.profissional)),
        ),
      );
      canalTatu.profissional.receber(
        MensagemTatu(
          id: 'fixo-pausou-${p.cliente}-${agora.toIso8601String()}',
          em: agora,
          resumo:
              'O plano com ${p.clienteFeminina ? 'a' : 'o'} '
              '${p.primeiroCliente} pausou',
          texto: texto,
        ),
      );
    } else if (p.semanasSemVisita == Limites.semanasSemVisitaAviso &&
        _avisosNoAparelho) {
      canalTatu.cliente.receber(
        MensagemTatu(
          id: 'fixo-sem-visita-${p.profissional}-${agora.toIso8601String()}',
          em: agora,
          resumo:
              '$artigo ${p.primeiroNome} não vem há '
              '${p.semanasSemVisita} semanas',
          texto:
              '$artigo ${p.primeiroNome} não vem há ${p.semanasSemVisita} '
              'semanas. Quer pausar ou encerrar o plano?',
          cartao: CartaoTatu(
            titulo: 'Plano fixo com $artigo ${p.primeiroNome}',
            botao: 'Pausar plano',
            link: DestinoTatu.pausarPlano(p.profissional),
          ),
          link: LinkTatu(
            'Encerrar plano',
            DestinoTatu.encerrarPlano(p.profissional),
          ),
        ),
      );
    }
  }

  /// RN-242: a pausa dura no máximo 60 dias. 7 dias antes do fim, os dois
  /// recebem "O plano pausado termina em [data]"; sem retomar, encerra.
  void conferirPausas({DateTime? agora}) {
    final hoje = agora ?? clock.now();
    var mudou = false;
    for (final p in planos) {
      final fim = p.fimDaPausa;
      if (fim == null) continue;
      if (!hoje.isBefore(fim)) {
        p
          ..status = StatusPlano.cancelado
          ..encerradoEm = fim;
        mudou = true;
      } else if (!p.avisoFimPausa &&
          !hoje.isBefore(fim.subtract(Limites.avisoFimPausaPlano))) {
        p.avisoFimPausa = true;
        final texto = 'O plano pausado termina em ${diaMes(fim)}';
        for (final (canal, quem) in [
          (canalTatu.cliente, p.profissional),
          (canalTatu.profissional, p.cliente),
        ]) {
          canal.receber(
            MensagemTatu(
              id: 'fixo-fim-pausa-$quem-${fim.toIso8601String()}',
              em: hoje,
              resumo: texto,
              texto: '$texto. Para continuar, retome o plano antes disso.',
            ),
          );
        }
        mudou = true;
      }
    }
    if (mudou) notifyListeners();
  }

  /// RN-147: faltou sem avisar: vale a regra de abandono (RN-76 a RN-79).
  void faltou(VisitaPlano v) {
    if (v.situacao != SituacaoVisita.agendada) return;
    v.situacao = SituacaoVisita.faltou;
    pro.profissional.registrarAbandono();
    notifyListeners();
  }

  /// RN-146: fim do período: cobra só as visitas feitas, com a comissão
  /// normal; depois vale o que foi pedido para o próximo período (RN-148).
  CobrancaPlano? fecharPeriodo(PlanoFixo p, {DateTime? proximoInicio}) {
    if (p.status != StatusPlano.ativo || p.valorPorVisita == null) return null;
    final total = RegrasPlanoFixo.cobranca(p.valorPorVisita!, p.feitas);
    final c = CobrancaPlano(
      visitasFeitas: p.feitas,
      total: total,
      comissao: RegrasPlanoFixo.comissao(total),
      visitas: [
        for (final v in p.visitas)
          VisitaCobrada(
            v.dia,
            valor: v.situacao == SituacaoVisita.feita ? p.valorPorVisita : null,
          ),
      ],
    );
    p.cobrancas.add(c);
    // RN-236: uma avaliação por mês, pedida depois da última visita.
    if (c.visitasFeitas > 0) {
      final artigo = p.feminino ? 'a' : 'o';
      final agora = clock.now();
      canalTatu.cliente.receber(
        MensagemTatu(
          id: 'fixo-avaliar-${p.profissional}-${agora.toIso8601String()}',
          em: agora,
          resumo: 'Como foi o mês com $artigo ${p.primeiroNome}?',
          texto:
              'O mês do plano fixo com $artigo ${p.primeiroNome} terminou '
              '(${c.visitasFeitas} '
              '${c.visitasFeitas == 1 ? 'visita' : 'visitas'}). Uma '
              'avaliação vale pelo mês todo.',
          link: LinkTatu('Ver plano', DestinoTatu.plano(p.profissional)),
        ),
      );
    }
    // RN-148: novo valor aceito vale do próximo período em diante.
    final muda = p.noProximoPeriodo;
    if (muda != null) {
      p
        ..status = muda
        ..noProximoPeriodo = null;
      // RN-242: a pausa começa a contar aqui (no máximo 60 dias).
      if (muda == StatusPlano.pausado) {
        p
          ..pausadoEm = clock.now()
          ..avisoFimPausa = false;
      }
      // RN-205: cancelado no fim do período vira "encerrado".
      if (muda == StatusPlano.cancelado) {
        p.encerradoEm = p.proximaCobranca ?? clock.now();
      }
    }
    if (p.status == StatusPlano.ativo) {
      _agendar(
        p,
        proximoInicio ??
            (p.visitas.isEmpty
                ? clock.now()
                : p.visitas.last.dia.add(const Duration(days: 1))),
      );
    } else {
      p.visitas.clear();
    }
    notifyListeners();
    return c;
  }

  /// RN-148: pausar vale a partir do próximo período (os dois lados).
  void pausar(PlanoFixo p) {
    if (p.status != StatusPlano.ativo) return;
    p.noProximoPeriodo = StatusPlano.pausado;
    aoMudar?.call('pausar', p);
    notifyListeners();
  }

  /// RN-148: cancelar vale a partir do próximo período (os dois lados).
  /// Pendente ainda não tem período: cancela na hora.
  void cancelar(PlanoFixo p) {
    if (p.status == StatusPlano.pendente || p.status == StatusPlano.pausado) {
      // RN-205: sem período em andamento, encerra na hora.
      aoMudar?.call('cancelar', p);
      p
        ..status = StatusPlano.cancelado
        ..encerradoEm = clock.now();
    } else {
      p.noProximoPeriodo = StatusPlano.cancelado;
      aoMudar?.call('cancelar', p);
    }
    notifyListeners();
  }

  /// Volta um plano pausado (no próximo período).
  void retomar(PlanoFixo p, {DateTime? inicio}) {
    if (p.status != StatusPlano.pausado) return;
    p
      ..status = StatusPlano.ativo
      ..pausadoEm = null
      ..semanasSemVisita = 0;
    _agendar(p, inicio ?? clock.now());
    notifyListeners();
  }

  /// RN-148/RN-210: mudar o valor abre a mesma negociação (até 3
  /// propostas), começando pelo profissional…
  void proporNovoValor(PlanoFixo p, double porVisita) {
    if (p.status != StatusPlano.ativo || porVisita <= 0) return;
    if (p.novoValor != null) return;
    p.novoValor = NegociacaoPlano();
    enviarValor(p, porVisita);
  }

  /// …e só vale quando o cliente confirma o valor na mesa.
  void aceitarNovoValor(PlanoFixo p) {
    final n = p.novoValor;
    final v = n?.valor;
    if (n == null || !n.vezDoCliente || v == null) return;
    p
      ..valorPorVisita = v
      ..novoValor = null;
    notifyListeners();
  }

  /// Demonstração: plano mensal da Luiza toda terça, 9h, com 2 de 4
  /// visitas feitas (C197/P132).
  PlanoFixo demo({DateTime? inicio}) {
    final p = pedir(
      cliente: 'Ana Martins',
      profissional: 'Luiza Souza',
      endereco: 'Rua das Flores, 120',
      frequencia: FrequenciaPlano.mensal,
      visitasPorSemana: 1,
      dias: const [2],
      horario: '9:00',
    )!;
    enviarValor(p, 150);
    confirmar(p, cartao: 'Visa 4242', inicio: inicio ?? DateTime(2026, 11, 10));
    for (final v in p.visitas.take(2)) {
      v.situacao = SituacaoVisita.feita;
    }
    notifyListeners();
    return p;
  }
}

/// Um plano como o servidor devolve (`meus_planos`), já com os nomes do
/// jeito que este lado mostra.
@immutable
class PlanoServidor {
  const PlanoServidor({
    required this.id,
    required this.cliente,
    required this.profissional,
    required this.endereco,
    required this.profissao,
    required this.frequencia,
    required this.visitasPorSemana,
    required this.dias,
    required this.horario,
    required this.status,
    required this.propostas,
    this.feminino = true,
    this.clienteFeminina = true,
    this.valorPorVisita,
    this.recusada = false,
    this.semAcordoEm,
    this.cartao,
    this.aceitouTermosEm,
    this.ativadoEm,
    this.encerradoEm,
    this.inicioPeriodo,
    this.noProximoPeriodo,
    this.pausadoEm,
    this.avisoFimPausa = false,
    this.semanasSemVisita = 0,
    this.ultimoNaoVou,
    this.visitas,
    this.cobrancas,
    this.souCliente = true,
    this.complemento = '',
    this.cidade = '',
  });

  final bool souCliente;
  final String complemento;
  final String cidade;

  /// #93: período atual, pausa e "Não vou" (RN-148, RN-242).
  final DateTime? inicioPeriodo;
  final StatusPlano? noProximoPeriodo;
  final DateTime? pausadoEm;
  final bool avisoFimPausa;
  final int semanasSemVisita;
  final DateTime? ultimoNaoVou;

  /// Visitas do período atual (id, dia, situação). Nulo = o servidor não
  /// mandou (o aparelho marca).
  final List<VisitaPlano>? visitas;
  final List<CobrancaPlano>? cobrancas;

  final String id;
  final String cliente;
  final String profissional;
  final String endereco;
  final String profissao;
  final FrequenciaPlano frequencia;
  final int visitasPorSemana;
  final List<int> dias;
  final String horario;
  final StatusPlano status;
  final List<PropostaPlano> propostas;
  final bool feminino;
  final bool clienteFeminina;
  final double? valorPorVisita;
  final bool recusada;
  final DateTime? semAcordoEm;
  final String? cartao;
  final DateTime? aceitouTermosEm;
  final DateTime? ativadoEm;
  final DateTime? encerradoEm;
}

/// Instância única usada pelo app.
final planosFixos = PlanosFixosRepo();
