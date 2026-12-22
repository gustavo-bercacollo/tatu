/// Um retorno por tela aprovada (#296), como o servidor manda. Usado pelos
/// testes de textos, card e página.
const pastaCliente = 'user/21 - Algo errado e retorno';
const pastaProfissional = 'worker/17 - Retorno';

class ExemploRetorno {
  const ExemploRetorno(this.cliente, this.agora, this.json);

  final bool cliente;
  final DateTime agora;
  final Map<String, Object?> json;

  String get pasta => cliente ? pastaCliente : pastaProfissional;
}

/// As telas se passam na semana de 10/11/2026 (terça).
final terca = DateTime(2026, 11, 10, 15, 30);
final _quarta = DateTime(2026, 11, 11, 10);
String _em(int dia, int h, [int m = 0]) =>
    DateTime(2026, 11, dia, h, m).toUtc().toIso8601String();

typedef _Ev = (String, String, bool); // tipo, quando, foi o cliente

final _avisou = ('pediu', _em(10, 14, 30), true);
final _marcou = ('marcou', _em(10, 15, 10), false);
final List<_Ev> _dia = [
  _avisou,
  _marcou,
  ('saiu', _em(11, 8, 41), false),
  ('chegou', _em(11, 8, 58), false),
];
final List<_Ev> _feito = [..._dia, ('terminou', _em(11, 9, 40), false)];
final List<_Ev> _naoFicou = [..._feito, ('ainda_nao', _em(11, 9, 52), true)];

ExemploRetorno _ex(
  bool cliente,
  String situacao,
  Map<String, Object?> j, {
  DateTime? agora,
  List<_Ev>? eventos,
}) => ExemploRetorno(cliente, agora ?? terca, {
  'id': 'r1',
  'pedido_id': 'p1',
  'versao': 3,
  'sou_cliente': cliente,
  'situacao': situacao,
  'cobre': true,
  'profissao': 'Eletricista',
  'outro_nome': cliente ? 'Luiza Souza' : 'Ana Prado',
  'outro_genero': 'mulher',
  'valor_centavos': 15000,
  'motivo': 'Ficou mal feito',
  'descricao': 'A tomada ficou torta e solta.',
  'fotos': [
    {'caminho': 'p1/a.jpg', 'em': _em(10, 14, 29)},
  ],
  'pedido_em': _em(10, 14, 30),
  'eventos': [
    for (final (tipo, em, doCliente) in eventos ?? [_avisou])
      {'tipo': tipo, 'em': em, 'meu': doCliente == cliente},
  ],
  ...j,
});

ExemploRetorno _c(
  String s,
  Map<String, Object?> j, {
  DateTime? agora,
  List<_Ev>? eventos,
}) => _ex(true, s, j, agora: agora, eventos: eventos);

ExemploRetorno _p(
  String s,
  Map<String, Object?> j, {
  DateTime? agora,
  List<_Ev>? eventos,
}) => _ex(false, s, j, agora: agora, eventos: eventos);

final _ate = {'prazo': _em(12, 14, 30)};
final _marcado = {'marcado_para': _em(11, 9), 'sair_desde': _em(11, 7)};
final _comRua = {
  ..._marcado,
  'endereco': {'rua': 'Rua Bruno Lobo, 29'},
};
Map<String, Object?> _mudanca(bool doCliente) => {
  'mudanca': {
    'do_cliente': doCliente,
    'horarios': [
      {'dia': '2026-11-13', 'periodo': 'manha'},
      {'dia': '2026-11-14', 'periodo': 'manha'},
    ],
  },
};
final _pronto = {
  'terminou_em': _em(11, 9, 40),
  'foto_pronto': {'caminho': 'p1/b.jpg', 'em': _em(11, 9, 40)},
};
Map<String, Object?> _fim(String fim, String em, [bool revisao = false]) => {
  'fim': fim,
  'terminado_em': em,
  'pode_pedir_revisao': revisao,
};
final _sexta = DateTime(2026, 11, 13, 12);
final List<_Ev> _decidiu = [..._naoFicou, ('decidiu', _em(13, 11, 20), false)];
Map<String, Object?> _decisao(String d, [bool falta = false]) => {
  ..._fim(d, _em(13, 11, 20)),
  'decisao': d,
  'contou_falta': falta,
};
final _quintaTarde = DateTime(2026, 11, 12, 15, 30);
final _manha = DateTime(2026, 11, 11, 7, 30);
final _porta = DateTime(2026, 11, 11, 8, 58);

final exemplos = <String, ExemploRetorno>{
  // ------------------------------------------------------------- cliente
  '10-atividade-avisamos': _c('aguardando', _ate),
  '11-atividade-outros-horarios': _c('escolhendo', {'prazo': _em(12, 15, 10)}),
  '13-atividade-marcado': _c('marcado', _marcado),
  '14-atividade-voce-pediu-para-mudar': _c('marcado', {
    ..._marcado,
    ..._mudanca(true),
  }),
  '15-atividade-ela-pediu-para-mudar': _c('marcado', {
    ..._marcado,
    ..._mudanca(false),
  }),
  '17-atividade-e-hoje': _c('marcado', _marcado, agora: _manha),
  '18-atividade-a-caminho': _c('a_caminho', {
    ..._marcado,
    'codigo': '4821',
  }, agora: _porta),
  '19-atividade-atrasada': _c('marcado', {
    ..._marcado,
    'atrasado': true,
  }, agora: _quarta),
  '20-atividade-chegou': _c('no_local', {
    ..._marcado,
    'codigo': '4821',
    'espera_ate': _em(11, 9, 8),
  }, agora: _porta),
  '21-atividade-arrumando': _c('arrumando', _marcado, agora: _quarta),
  '22-atividade-ficou-bom': _c('conferindo', {
    ..._pronto,
    'prazo': _em(13, 9, 40),
  }, agora: _quarta),
  '23-atividade-precisa-voltar': _c('escolhendo', {
    'volta_extra': true,
    'prazo': _em(13, 9, 40),
  }, agora: _quarta),
  '24-atividade-dinheiro-pedido': _c('dinheiro_pedido', _ate),
  '30-pagina-avisamos': _c('aguardando', _ate),
  '31-pagina-marcado': _c(
    'marcado',
    {..._marcado, 'posso_mudar': true},
    eventos: [_avisou, _marcou],
  ),
  '33-pagina-ficou-bom': _c(
    'conferindo',
    {..._pronto, 'prazo': _em(13, 9, 40)},
    agora: _quarta,
    eventos: _feito,
  ),
  '34-pagina-resolvido': _c(
    'resolvido',
    {
      ..._pronto,
      ..._fim('ficou', _em(11, 9, 52)),
      'nota_ate': _em(18, 9, 52),
      'nota': 3,
    },
    agora: _quarta,
    eventos: [..._feito, ('ficou', _em(11, 9, 52), true)],
  ),
  '35-pagina-tatu-decide': _c(
    'tatu_decide',
    {'prazo': _em(16, 9, 52)},
    agora: _quarta,
    eventos: _naoFicou,
  ),
  '36-pagina-ela-nao-concordou': _c(
    'tatu_decide',
    {'prazo': _em(13, 15, 10)},
    eventos: [_avisou, ('explicou', _em(10, 15, 10), false)],
  ),
  '37-pagina-decisao-tem-defeito': _c(
    'decidido',
    _decisao('tem_defeito', true),
    agora: _sexta,
    eventos: _decidiu,
  ),
  '39-pagina-decisao-meio-a-meio': _c(
    'decidido',
    _decisao('nao_da_para_saber'),
    agora: _sexta,
    eventos: _decidiu,
  ),
  '40-pagina-decisao-sem-defeito': _c(
    'decidido',
    _decisao('sem_defeito'),
    agora: _sexta,
    eventos: _decidiu,
  ),
  '41-pagina-nao-respondeu': _c(
    'devolvido',
    _fim('nao_respondeu', _em(12, 14, 30)),
    agora: _quintaTarde,
    eventos: [_avisou, ('nao_respondeu', _em(12, 14, 30), false)],
  ),
  '42-pagina-nao-veio': _c(
    'devolvido',
    _fim('nao_veio', _em(11, 9, 30)),
    agora: _quarta,
    eventos: [_avisou, _marcou, ('nao_veio', _em(11, 9, 30), true)],
  ),
  '43-pagina-tatu-paga-outro': _c(
    'tatu_paga',
    {..._fim('nao_respondeu', _em(12, 14, 30)), 'cobre': false},
    agora: _quintaTarde,
    eventos: [_avisou, ('nao_respondeu', _em(12, 14, 30), false)],
  ),
  '44-pagina-sem-horario': _c(
    'devolvido',
    _fim('sem_horario', _em(10, 16, 2)),
    eventos: [_avisou, ('sem_horario', _em(10, 16, 2), true)],
  ),
  '45-pagina-ela-devolveu': _c(
    'devolvido',
    _fim('devolveu', _em(10, 15, 10)),
    eventos: [_avisou, ('devolveu', _em(10, 15, 10), false)],
  ),
  '46-pagina-voce-nao-estava': _c(
    'ausente',
    _fim('ausente', _em(11, 9, 8), true),
    agora: _quarta,
    eventos: [..._dia, ('ausente', _em(11, 9, 8), false)],
  ),
  '47-pagina-voce-cancelou': _c(
    'cancelado',
    _fim('cancelou', _em(10, 16, 20)),
    eventos: [_avisou, ('cancelou', _em(10, 16, 20), true)],
  ),
  '48-pagina-encerrou-sem-resposta': _c(
    'encerrado',
    _fim('nao_escolheu', _em(12, 15, 10), true),
    agora: _quintaTarde,
    eventos: [
      _avisou,
      ('mandou_horarios', _em(10, 15, 10), false),
      ('nao_escolheu', _em(12, 15, 10), false),
    ],
  ),
  '49-pagina-resolvido-sem-resposta': _c(
    'resolvido',
    {..._pronto, ..._fim('sem_resposta', _em(13, 9, 40), true)},
    agora: _quarta,
    eventos: _feito,
  ),

  // -------------------------------------------------------- profissional
  '01-atividade-pediram-retorno': _p('aguardando', _ate),
  '06-atividade-perguntamos': _p('escolhendo', _ate),
  '07-atividade-marcado': _p('marcado', _comRua),
  '09-atividade-voce-pediu-para-mudar': _p('marcado', {
    ..._comRua,
    ..._mudanca(false),
  }),
  '10-atividade-ela-pediu-para-mudar': _p('marcado', {
    ..._comRua,
    ..._mudanca(true),
  }),
  '12-atividade-e-hoje': _p('marcado', _comRua, agora: _manha),
  '13-atividade-atrasado': _p('marcado', {
    ..._comRua,
    'atrasado': true,
  }, agora: _quarta),
  '14-atividade-a-caminho': _p('a_caminho', _comRua, agora: _porta),
  '15-atividade-codigo': _p('no_local', {
    ..._comRua,
    'espera_ate': _em(11, 9, 8),
  }, agora: _porta),
  '16-atividade-maos-a-obra': _p('arrumando', _comRua, agora: _quarta),
  '17-atividade-falta-conferir': _p('conferindo', {
    ..._pronto,
    'prazo': _em(13, 9, 40),
  }, agora: _quarta),
  '18-atividade-quer-o-dinheiro': _p('dinheiro_pedido', _ate),
  '30-pagina-pediram-retorno': _p('aguardando', _ate),
  '31-pagina-marcado (pro)': _p(
    'marcado',
    {..._comRua, 'posso_mudar': true},
    eventos: [_avisou, _marcou],
  ),
  '32-pagina-resolvido': _p(
    'resolvido',
    {..._pronto, ..._fim('ficou', _em(11, 9, 52)), 'selo_voltou': true},
    agora: _quarta,
    eventos: [..._feito, ('ficou', _em(11, 9, 52), true)],
  ),
  '33-pagina-tatu-decide': _p(
    'tatu_decide',
    {'prazo': _em(16, 9, 52)},
    agora: _quarta,
    eventos: _naoFicou,
  ),
  '34-pagina-voce-nao-concordou': _p(
    'tatu_decide',
    {'prazo': _em(13, 15, 10)},
    eventos: [_avisou, ('explicou', _em(10, 15, 10), false)],
  ),
  '35-pagina-decisao-tem-defeito': _p(
    'decidido',
    _decisao('tem_defeito', true),
    agora: _sexta,
    eventos: _decidiu,
  ),
  '36-pagina-decisao-meio-a-meio': _p(
    'decidido',
    _decisao('nao_da_para_saber'),
    agora: _sexta,
    eventos: _decidiu,
  ),
  '37-pagina-decisao-sem-defeito': _p(
    'decidido',
    _decisao('sem_defeito'),
    agora: _sexta,
    eventos: _decidiu,
  ),
  '38-pagina-prazo-passou': _p(
    'devolvido',
    {..._fim('nao_respondeu', _em(12, 14, 30), true), 'contou_falta': true},
    agora: _quintaTarde,
    eventos: [_avisou, ('nao_respondeu', _em(12, 14, 30), true)],
  ),
  '39-pagina-nao-foi': _p(
    'devolvido',
    {..._fim('nao_veio', _em(11, 9, 30), true), 'contou_falta': true},
    agora: _quarta,
    eventos: [_avisou, _marcou, ('nao_veio', _em(11, 9, 30), true)],
  ),
  '40-pagina-prazo-passou-sem-saldo': _p(
    'tatu_paga',
    {
      ..._fim('nao_respondeu', _em(12, 14, 30), true),
      'contou_falta': true,
      'cobre': false,
    },
    agora: _quintaTarde,
    eventos: [_avisou, ('nao_respondeu', _em(12, 14, 30), true)],
  ),
  '41-pagina-sem-horario': _p(
    'devolvido',
    _fim('sem_horario', _em(10, 16, 2), true),
    eventos: [_avisou, ('sem_horario', _em(10, 16, 2), true)],
  ),
  '42-pagina-voce-devolveu': _p(
    'devolvido',
    _fim('devolveu', _em(10, 15, 10)),
    eventos: [_avisou, ('devolveu', _em(10, 15, 10), false)],
  ),
  '43-pagina-cliente-nao-estava': _p(
    'ausente',
    _fim('ausente', _em(11, 9, 8)),
    agora: _quarta,
    eventos: [..._dia, ('ausente', _em(11, 9, 8), false)],
  ),
  '44-pagina-cliente-cancelou': _p(
    'cancelado',
    _fim('cancelou', _em(10, 16, 20)),
    eventos: [_avisou, ('cancelou', _em(10, 16, 20), true)],
  ),
  '45-pagina-cliente-nao-escolheu': _p(
    'encerrado',
    _fim('nao_escolheu', _em(12, 15, 10)),
    agora: _quintaTarde,
    eventos: [
      _avisou,
      ('mandou_horarios', _em(10, 15, 10), false),
      ('nao_escolheu', _em(12, 15, 10), true),
    ],
  ),
  '46-pagina-resolvido-sem-resposta': _p(
    'resolvido',
    {..._pronto, ..._fim('sem_resposta', _em(13, 9, 40))},
    agora: _quarta,
    eventos: _feito,
  ),
};
