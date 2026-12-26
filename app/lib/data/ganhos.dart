import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import 'exemplos.dart';
import 'foto_perfil.dart';
import 'pedidos.dart' show EtapaFeita;
import 'prazos.dart';
import 'profissional.dart' show taxaTatu;

/// Como o serviço foi (ou vai ser) pago. RN-324: [deslocamento] = o
/// cliente cancelou depois que ele saiu (recebe só o deslocamento, sem
/// taxa); [cancelado] = cancelou sem custo (R$ 0).
enum SituacaoGanho { aguardando, pago, deslocamento, cancelado }

/// Serviço feito pelo profissional (lista da Atividade e dos Ganhos).
@immutable
class ServicoFeito {
  const ServicoFeito(
    this.cliente,
    this.profissao,
    this.quando,
    this.valor,
    this.situacao, {
    this.gorjeta = 0,
    this.mes = '',
    this.combinado,
    this.km,
    this.etapas = const [],
    this.pix,
    this.avaliado = true,
    this.feminino = true,
    this.id,
    this.em,
    this.foto,
    this.canceladoPorMim = false,
    this.soVisita = false,
    this.soSinal = false,
  });

  /// RN-103: o cliente cancelou à distância e o sinal ficou com ele (com a
  /// taxa do Tatu).
  final bool soSinal;

  /// RN-33: não houve serviço; recebeu só a visita (#335).
  final bool soVisita;

  /// O pedido no servidor (nulo nos exemplos).
  final String? id;

  /// Quando acabou (concluído ou cancelado).
  final DateTime? em;

  final FotoPerfil? foto;

  /// O profissional cancelou (aí conta contra ele, RN-321).
  final bool canceladoPorMim;

  /// RN-324: mês do grupo em Concluídos ("Dezembro"; vazio = sem grupo).
  final String mes;

  /// Valor combinado (serviços antes da taxa). Nulo = o [valor] mais a
  /// taxa do Tatu.
  final double? combinado;

  /// RN-250: km do deslocamento recebido.
  final double? km;

  /// RN-324: "O que aconteceu" (vazio = a seção não aparece).
  final List<EtapaFeita> etapas;

  /// RN-324: dia do Pix ("04 nov"); nulo = vai no próximo Pix.
  final String? pix;

  /// RN-324: já avaliou o cliente ("Avaliar cliente" some).
  final bool avaliado;

  /// "A Ana cancelou".
  final bool feminino;

  /// O cliente cancelou (com ou sem deslocamento).
  bool get cancelado =>
      situacao == SituacaoGanho.deslocamento ||
      situacao == SituacaoGanho.cancelado;

  /// Serviços antes da taxa (no cancelado, o que tinha sido combinado).
  double get servicos => combinado ?? valor / (1 - taxaTatu);

  /// RN-35/RN-250: taxa do Tatu (zero no deslocamento e no cancelado).
  double get taxa => cancelado ? 0 : servicos - valor;

  final String cliente;
  final String profissao;

  /// "hoje, 11:20", "ontem", "2 nov".
  final String quando;

  /// O que o profissional recebe pelo serviço (já sem a taxa).
  final double valor;
  final SituacaoGanho situacao;

  /// RN-141/RN-143: gorjeta do cliente, 100% do profissional (sem a taxa
  /// do Tatu).
  final double gorjeta;

  /// Serviço + gorjeta.
  double get recebido => valor + gorjeta;

  String get primeiroNome => cliente.split(' ').first;
}

/// Resumo de um período (Hoje, Semana, Mês).
@immutable
class ResumoGanhos {
  const ResumoGanhos({
    required this.nome,
    required this.bruto,
    required this.aReceber,
    required this.quantidade,
    required this.anterior,
    required this.comparacao,
    this.gorjetas = 0,
    this.deslocamentos = 0,
    this.esperandoCliente = 0,
    this.barras = const [],
    this.rotulos = const [],
    this.dias = const [],
    this.atual = -1,
  });

  /// "de hoje", "da semana", "do mês" (depois de "Total").
  final String nome;

  /// Valor dos serviços pagos, antes da taxa do Tatu.
  final double bruto;

  /// RN-141/RN-143: gorjetas do período (sem taxa).
  final double gorjetas;

  /// RN-250: deslocamentos de pedidos cancelados (sem taxa).
  final double deslocamentos;

  /// Ainda não caiu (serviço esperando o cliente confirmar, RN-171, ou
  /// dentro das 24 horas do repasse, RN-35). Não entra no total.
  final double aReceber;

  /// Quantos esperam o cliente confirmar a conclusão (RN-171).
  final int esperandoCliente;

  /// Serviços pagos no período.
  final int quantidade;

  /// Total do período anterior (para "R$ 52 a mais que …").
  final double anterior;

  /// "que ontem", "que na semana passada", "que no mês passado".
  final String comparacao;

  /// Ganhos por dia (só na semana).
  final List<double> barras;
  final List<String> rotulos;

  /// Nome por extenso de cada barra (aparece ao tocar nela).
  final List<String> dias;

  /// Índice do dia de hoje nas barras.
  final int atual;

  /// RN-35: taxa do Tatu, só sobre os serviços (a gorjeta não paga taxa).
  double get taxa => bruto * taxaTatu;

  /// Recebido: serviços menos a taxa, mais as gorjetas.
  double get total => bruto - taxa + gorjetas + deslocamentos;

  /// Diferença para o período anterior (positiva = ganhou mais).
  double get diferenca => total - anterior;

  /// Média por serviço (com a gorjeta).
  double get media => quantidade == 0 ? 0 : total / quantidade;
}

/// Próximo repasse para o Pix (RN-35: em até 24 horas).
@immutable
class ProximoPix {
  const ProximoPix({required this.valor, required this.quando});

  final double valor;

  /// "amanhã às 14:58".
  final String quando;
}

/// Ganhos e serviços do profissional: do servidor (`meus_servicos`) ou,
/// nos testes, os exemplos.
class GanhosRepo extends ChangeNotifier {
  List<ServicoFeito> _doServidor = const [];

  void doServidor(List<ServicoFeito> lista) {
    _doServidor = lista;
    notifyListeners();
  }

  /// Saiu da conta.
  void limpar() => doServidor(const []);

  /// Soma o que acabou entre [de] e [ate] (RN-35/RN-171).
  ResumoGanhos _resumo(
    String nome,
    String comparacao,
    DateTime de,
    DateTime ate,
    DateTime antes, {
    bool porDia = false,
  }) {
    Iterable<ServicoFeito> entre(DateTime a, DateTime b) => recebimentos.where(
      (s) => s.em != null && !s.em!.isBefore(a) && s.em!.isBefore(b),
    );
    double soma(Iterable<ServicoFeito> l, double Function(ServicoFeito) f) =>
        l.fold(0, (t, s) => t + f(s));
    final lista = entre(de, ate).toList();
    final pagos = lista.where((s) => s.situacao == SituacaoGanho.pago);
    return ResumoGanhos(
      nome: nome,
      comparacao: comparacao,
      bruto: soma(pagos, (s) => s.servicos),
      gorjetas: soma(lista, (s) => s.gorjeta),
      deslocamentos: soma(lista.where((s) => s.cancelado), (s) => s.valor),
      quantidade: pagos.length,
      aReceber: soma(aguardando, (s) => s.servicos),
      esperandoCliente: aguardando.length,
      anterior: soma(entre(antes, de), (s) => s.recebido),
      barras: [
        if (porDia)
          for (var i = 0; i < 7; i++)
            soma(entre(_dia(de, i), _dia(de, i + 1)), (s) => s.recebido),
      ],
      rotulos: porDia ? const ['S', 'T', 'Q', 'Q', 'S', 'S', 'D'] : const [],
      dias: porDia
          ? const [
              'Segunda',
              'Terça',
              'Quarta',
              'Quinta',
              'Sexta',
              'Sábado',
              'Domingo',
            ]
          : const [],
      atual: porDia ? clock.now().weekday - 1 : -1,
    );
  }

  static DateTime _dia(DateTime d, int mais) =>
      DateTime(d.year, d.month, d.day + mais);

  /// RN-326: ainda não fez nenhum serviço (cancelado e deslocamento não
  /// contam). Enquanto for verdade, o Início offline mostra a dica
  /// "Primeiros dias no Tatu?".
  bool get antesDoPrimeiroServico => !servicos.any(
    (s) =>
        s.situacao == SituacaoGanho.pago ||
        s.situacao == SituacaoGanho.aguardando,
  );

  List<ServicoFeito> get servicos => !Exemplos.ligados
      ? _doServidor
      : [
          const ServicoFeito(
            'Rafael Gomes',
            'Encanador',
            'hoje, 11:20',
            150,
            SituacaoGanho.aguardando,
            mes: 'Dezembro',
            feminino: false,
          ),
          const ServicoFeito(
            'Ana Julia',
            'Encanador',
            'hoje, 14:58',
            135,
            SituacaoGanho.pago,
            gorjeta: 10,
            mes: 'Dezembro',
            pix: '06 dez',
          ),
          // RN-324: a cliente cancelou com ele a caminho (deslocamento).
          ServicoFeito(
            'Ana',
            'Encanador',
            'hoje, 13:20',
            12,
            SituacaoGanho.deslocamento,
            mes: 'Dezembro',
            combinado: 445,
            km: 7,
            etapas: [
              EtapaFeita('Chamado aceito', DateTime(2026, 12, 6, 12, 44)),
              EtapaFeita(
                'Valor combinado · R\$ 445',
                DateTime(2026, 12, 6, 12, 59),
              ),
              EtapaFeita('Saiu para o endereço', DateTime(2026, 12, 6, 13, 5)),
              EtapaFeita('A Ana cancelou', DateTime(2026, 12, 6, 13, 20)),
            ],
          ),
          // RN-324: cancelou antes de ele sair (R$ 0).
          const ServicoFeito(
            'Carla',
            'Encanador',
            'hoje, 10:05',
            0,
            SituacaoGanho.cancelado,
            mes: 'Dezembro',
          ),
          ServicoFeito(
            'Marcos Lima',
            'Eletricista',
            'ontem',
            198,
            SituacaoGanho.pago,
            gorjeta: 20,
            mes: 'Dezembro',
            combinado: 220,
            pix: '05 dez',
            avaliado: false,
            feminino: false,
            etapas: [
              EtapaFeita('Chamado aceito', DateTime(2026, 12, 5, 14, 2)),
              EtapaFeita(
                'Valor combinado · R\$ 220',
                DateTime(2026, 12, 5, 14, 10),
              ),
              EtapaFeita(
                'Serviço feito · 1h 10min',
                DateTime(2026, 12, 5, 16, 5),
              ),
              EtapaFeita(
                'Cliente confirmou e pagou',
                DateTime(2026, 12, 5, 16, 7),
              ),
            ],
          ),
          const ServicoFeito(
            'Paula Dias',
            'Encanador',
            'seg',
            99,
            SituacaoGanho.pago,
            mes: 'Dezembro',
            pix: '02 dez',
          ),
          const ServicoFeito(
            'Joana Reis',
            'Encanador',
            '2 nov',
            81,
            SituacaoGanho.pago,
            mes: 'Novembro',
            pix: '03 nov',
          ),
        ];

  List<ServicoFeito> get aguardando => [
    for (final s in servicos)
      if (s.situacao == SituacaoGanho.aguardando) s,
  ];

  /// Ganhos: o que entrou (pago ou deslocamento; sem os cancelados a R$ 0).
  List<ServicoFeito> get recebimentos => [
    for (final s in servicos)
      if (s.situacao == SituacaoGanho.pago ||
          s.situacao == SituacaoGanho.deslocamento)
        s,
  ];

  List<ServicoFeito> get concluidos => [
    for (final s in servicos)
      if (s.situacao != SituacaoGanho.aguardando) s,
  ];

  /// RN-35: o próximo Pix (o pagamento mais recente ainda nas 24 horas).
  ProximoPix? get proximoPix => !Exemplos.ligados
      ? _proximoPix
      : const ProximoPix(valor: 145, quando: 'amanhã às 14:58');

  ProximoPix? get _proximoPix {
    final agora = clock.now();
    final esperando = [
      for (final s in recebimentos)
        if (s.pix == null &&
            s.em != null &&
            s.em!.add(Prazos.repasse).isAfter(agora))
          s,
    ]..sort((a, b) => a.em!.compareTo(b.em!));
    if (esperando.isEmpty) return null;
    final cai = esperando.first.em!.add(Prazos.repasse);
    final dia = _dia(cai, 0) == _dia(agora, 0) ? 'hoje' : 'amanhã';
    String dois(int n) => n.toString().padLeft(2, '0');
    return ProximoPix(
      valor: esperando.first.recebido,
      quando: '$dia às ${dois(cai.hour)}:${dois(cai.minute)}',
    );
  }

  ResumoGanhos get hoje => !Exemplos.ligados
      ? _resumo(
          'de hoje',
          'que ontem',
          _dia(clock.now(), 0),
          _dia(clock.now(), 1),
          _dia(clock.now(), -1),
        )
      : const ResumoGanhos(
          nome: 'de hoje',
          bruto: 150,
          gorjetas: 10,
          aReceber: 150,
          esperandoCliente: 1,
          quantidade: 1,
          anterior: 218,
          comparacao: 'que ontem',
        );

  ResumoGanhos get semana => !Exemplos.ligados
      ? _semana(clock.now())
      : const ResumoGanhos(
          nome: 'da semana',
          bruto: 480,
          gorjetas: 30,
          aReceber: 150,
          esperandoCliente: 1,
          quantidade: 3,
          anterior: 410,
          comparacao: 'que na semana passada',
          barras: [99, 218, 145, 0, 0, 0, 0],
          rotulos: ['S', 'T', 'Q', 'Q', 'S', 'S', 'D'],
          dias: [
            'Segunda',
            'Terça',
            'Quarta',
            'Quinta',
            'Sexta',
            'Sábado',
            'Domingo',
          ],
          atual: 2,
        );

  ResumoGanhos get mes => !Exemplos.ligados
      ? _mes(clock.now())
      : const ResumoGanhos(
          nome: 'do mês',
          bruto: 1820,
          gorjetas: 60,
          aReceber: 150,
          esperandoCliente: 1,
          quantidade: 12,
          anterior: 1540,
          comparacao: 'que no mês passado',
        );

  /// De segunda a domingo.
  ResumoGanhos _semana(DateTime a) => _resumo(
    'da semana',
    'que na semana passada',
    _dia(a, 1 - a.weekday),
    _dia(a, 8 - a.weekday),
    _dia(a, -6 - a.weekday),
    porDia: true,
  );

  ResumoGanhos _mes(DateTime a) => _resumo(
    'do mês',
    'que no mês passado',
    DateTime(a.year, a.month),
    DateTime(a.year, a.month + 1),
    DateTime(a.year, a.month - 1),
  );
}

/// Instância única usada pelo app.
final ganhos = GanhosRepo();
