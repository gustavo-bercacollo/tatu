/// #268 (RN-361): quem entrou no painel. Só mostra ou esconde a aba; quem
/// barra os números é o servidor.
class QuemSou {
  const QuemSou(this.nome, {this.gestor = false});
  final String nome;
  final bool gestor;
}

/// Os números de um período. Nulo = não há dados para a conta.
class NumerosPeriodo {
  NumerosPeriodo.deJson(this._j);
  final Map<String, dynamic> _j;

  num? _n(String c) => _j[c] as num?;
  int _i(String c) => _n(c)?.toInt() ?? 0;
  Map<String, int> _m(String c) => {
    for (final e in (_j[c] as Map? ?? {}).entries)
      e.key as String: (e.value as num).toInt(),
  };

  int get cadastros => _i('cadastros');
  int get novosProfissionais => _i('novos_profissionais');
  int get clientesAtivos => _i('clientes_ativos');
  int get pedidos => _i('pedidos');
  int get aceitos => _i('aceitos');
  int get confirmados => _i('confirmados');
  int get concluidos => _i('concluidos');
  int get semNinguem => _i('sem_ninguem');
  num? get aceiteMinutos => _n('aceite_minutos');
  int get cancelados => _i('cancelados');
  Map<String, int> get canceladosPor => _m('cancelados_por');
  Map<String, int> get canceladosEtapa => _m('cancelados_etapa');
  int get servicos => _i('servicos');
  int get valorCentavos => _i('valor_centavos');
  int get comissaoCentavos => _i('comissao_centavos');
  num? get medioCentavos => _n('medio_centavos');
  num? get nota => _n('nota');
  int get avaliacoes => _i('avaliacoes');
  int get servicosAvaliados => _i('servicos_avaliados');
  num? get suporteMinutos => _n('suporte_minutos');
}

/// Uma linha de "Profissões" ou "Bairros".
class LinhaProcura {
  const LinhaProcura(this.nome, this.pedidos, this.semNinguem, this.online);
  final String nome;
  final int pedidos, semNinguem;

  /// Profissionais online agora (só nas profissões).
  final int? online;

  factory LinhaProcura.deJson(Map j) => LinhaProcura(
    j['nome'] as String,
    (j['pedidos'] as num).toInt(),
    (j['sem_ninguem'] as num).toInt(),
    (j['online'] as num?)?.toInt(),
  );
}

/// Tudo o que a aba Dashboard mostra (`painel_dashboard`).
class Dashboard {
  Dashboard.deJson(this._j)
    : atual = NumerosPeriodo.deJson(_mapa(_j['atual'])),
      anterior = NumerosPeriodo.deJson(_mapa(_j['anterior'])),
      em = DateTime.parse(_j['em'] as String).toLocal(),
      porDia = [
        for (final d in (_j['por_dia'] as List? ?? []))
          (
            DateTime.parse((d as Map)['dia'] as String),
            (d['pedidos'] as num).toInt(),
          ),
      ],
      profissoes = _linhas(_j['profissoes']),
      bairros = _linhas(_j['bairros']);

  final Map<String, dynamic> _j;
  final NumerosPeriodo atual, anterior;
  final DateTime em;
  final List<(DateTime, int)> porDia;
  final List<LinhaProcura> profissoes, bairros;

  static Map<String, dynamic> _mapa(Object? o) =>
      Map<String, dynamic>.from(o as Map? ?? {});
  static List<LinhaProcura> _linhas(Object? o) => [
    for (final l in (o as List? ?? [])) LinhaProcura.deJson(l as Map),
  ];

  int _de(String grupo, String c) =>
      ((_j[grupo] as Map?)?[c] as num?)?.toInt() ?? 0;
  int agora(String c) => _de('agora', c);
  int uso(String c) => _de('uso', c);
  int verificacao(String c) =>
      (_mapa(_mapa(_j['agora'])['verificacao'])[c] as num?)?.toInt() ?? 0;

  bool get iaLigada => (_j['uso'] as Map?)?['ia_ligada'] == true;
  int get profissionaisAtivos =>
      (_j['profissionais_ativos'] as num?)?.toInt() ?? 0;
  int get voltaBase => _de('volta', 'base');
  int get voltaram => _de('volta', 'voltaram');

  /// Pagamento ainda simulado (RN-361).
  bool get dinheiroTeste => _j['dinheiro_teste'] != false;
}

/// "42%"; "—" quando não há do que tirar a conta.
String porcento(int parte, int todo) =>
    todo == 0 ? '—' : '${(parte * 100 / todo).round()}%';

/// "R$ 1.234,50".
String reaisDeCentavos(num? centavos) {
  if (centavos == null) return '—';
  final c = centavos.round();
  final inteiro = (c ~/ 100).toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]}.',
  );
  return 'R\$ $inteiro,${(c % 100).toString().padLeft(2, '0')}';
}

/// "3 min", "2 h 5 min"; "—" sem dados.
String duracao(num? minutos) {
  if (minutos == null) return '—';
  if (minutos < 1) return '< 1 min';
  final m = minutos.round();
  if (m < 60) return '$m min';
  return m % 60 == 0 ? '${m ~/ 60} h' : '${m ~/ 60} h ${m % 60} min';
}
