import 'dashboard.dart' show reaisDeCentavos;

/// #296 (RN-191, RN-198, RN-266): retornos que esperam a decisão do Tatu ou
/// uma revisão. Vêm do servidor, que só responde para contas do time.
class LinhaRetorno {
  const LinhaRetorno({
    required this.id,
    required this.revisao,
    required this.cliente,
    required this.profissional,
    required this.profissao,
    required this.motivo,
    required this.valor,
    required this.prazo,
  });

  factory LinhaRetorno.deJson(Map<String, dynamic> j) => LinhaRetorno(
    id: j['id'] as String,
    revisao: j['tipo'] == 'revisao',
    cliente: j['cliente'] as String? ?? 'Sem nome',
    profissional: j['profissional'] as String? ?? 'Sem nome',
    profissao: j['profissao'] as String? ?? '',
    motivo: j['tipo'] == 'revisao'
        ? nomeFim(j['fim'] as String?)
        : j['motivo'] as String? ?? '',
    valor: reaisDeCentavos(j['valor_centavos'] as num?),
    prazo: _hora(j['prazo']),
  );

  final String id, cliente, profissional, profissao, motivo, valor;

  /// Falso: decisão do Tatu (RN-190). Verdadeiro: revisão (RN-198).
  final bool revisao;
  final DateTime? prazo;
}

/// Arquivo guardado no servidor (link temporário na hora de ver).
class ArquivoRetorno {
  const ArquivoRetorno(
    this.bucket,
    this.caminho, {
    this.nome,
    this.em,
    this.autor,
  });
  final String bucket, caminho;
  final String? nome;

  /// Quem tirou (só nas fotos de agora, que os dois mandam).
  final String? autor;

  /// Quando a foto chegou ao servidor.
  final DateTime? em;

  bool get foto => const {
    'jpg',
    'jpeg',
    'png',
    'webp',
    'heic',
  }.contains(caminho.split('.').last.toLowerCase());
}

/// Uma mensagem da conversa dos dois.
class FalaRetorno {
  const FalaRetorno(this.autor, this.texto, this.em, this.anexo);
  final String autor; // cliente, profissional ou tatu
  final String texto;
  final DateTime? em;
  final ArquivoRetorno? anexo;
}

/// O caso aberto, com as provas da RN-191.
class CasoRetorno {
  const CasoRetorno({
    required this.id,
    required this.versao,
    required this.revisao,
    required this.fim,
    required this.cliente,
    required this.profissional,
    required this.profissao,
    required this.descricaoServico,
    required this.valor,
    required this.motivo,
    required this.descricao,
    required this.explicacao,
    required this.textoRevisao,
    required this.cobre,
    required this.podeDividir,
    required this.faltas,
    required this.marcas,
    required this.prazo,
    required this.concluidoEm,
    required this.fotos,
    required this.eventos,
    required this.conversa,
  });

  factory CasoRetorno.deJson(Map<String, dynamic> j) {
    final cliente = j['cliente'] as String? ?? 'Sem nome';
    final profissional = j['profissional'] as String? ?? 'Sem nome';
    String quem(Object? autor) => switch (autor) {
      'cliente' => cliente,
      'profissional' => profissional,
      _ => 'Tatu',
    };
    return CasoRetorno(
      id: j['id'] as String,
      versao: (j['versao'] as num).toInt(),
      revisao: j['situacao'] != 'tatu_decide',
      fim: j['fim'] as String?,
      cliente: cliente,
      profissional: profissional,
      profissao: j['profissao'] as String? ?? '',
      descricaoServico: j['descricao_servico'] as String? ?? '',
      valor: reaisDeCentavos(j['valor_centavos'] as num?),
      motivo: j['motivo'] as String? ?? '',
      descricao: j['descricao'] as String? ?? '',
      explicacao: j['explicacao'] as String? ?? '',
      textoRevisao: j['revisao_texto'] as String? ?? '',
      cobre: j['cobre'] == true,
      podeDividir: j['pode_dividir'] == true,
      faltas: (j['faltas_90_dias'] as num? ?? 0).toInt(),
      marcas: (j['sem_defeito_6_meses'] as num? ?? 0).toInt(),
      prazo: _hora(j['prazo']),
      concluidoEm: _hora(j['concluido_em']),
      fotos: [
        ('Problema (${_primeiro(cliente)})', _arquivos('retornos', j['fotos'])),
        (
          'Explicação (${_primeiro(profissional)})',
          _arquivos('retornos', j['fotos_explicacao']),
        ),
        ('Depois do retorno', _arquivos('retornos', [j['foto_pronto']])),
        (
          'Fotos de agora',
          _arquivos(
            'retornos',
            j['fotos_agora'],
            autor: (m) =>
                _primeiro(m['do_cliente'] == true ? cliente : profissional),
          ),
        ),
        ('Do pedido', _arquivos('pedidos', j['anexos_servico'])),
      ],
      eventos: [
        for (final e in _mapas(j['eventos']))
          if (_hora(e['em']) case final em?)
            (
              em,
              '${nomeEvento('${e['tipo']}')} · ${quem(e['autor'])}'
                  '${e['desfeito'] == true ? ' · desfeito' : ''}',
            ),
      ],
      conversa: [
        for (final m in _mapas(j['conversa']))
          FalaRetorno(
            quem(m['autor']),
            m['texto'] as String? ?? '',
            _hora(m['em']),
            switch (m['anexo']) {
              final String c when c.isNotEmpty => ArquivoRetorno('chat', c),
              _ => null,
            },
          ),
      ],
    );
  }

  final String id, cliente, profissional, profissao, descricaoServico;
  final String valor, motivo, descricao, explicacao, textoRevisao;
  final int versao;
  final bool revisao;

  /// Como terminou (só na revisão).
  final String? fim;

  /// RN-188: há dinheiro para devolver?
  final bool cobre;

  /// RN-266: sem foto do problema, "Não dá para saber" não existe.
  final bool podeDividir;

  /// Faltas do profissional em 90 dias (RN-193) e marcas do cliente em 6
  /// meses (RN-268).
  final int faltas, marcas;
  final DateTime? prazo, concluidoEm;
  final List<(String, List<ArquivoRetorno>)> fotos;
  final List<(DateTime, String)> eventos;
  final List<FalaRetorno> conversa;

  /// RN-188 e RN-266: o que cada resposta faz, antes de escolher.
  String efeito(String decisao) => switch (decisao) {
    'tem_defeito' when cobre =>
      'Os $valor voltam para ${_primeiro(cliente)}. '
          '${_primeiro(profissional)} leva 1 falta.',
    'tem_defeito' =>
      'Não há saldo: o Tatu paga outro profissional, até $valor. '
          '${_primeiro(profissional)} fica devendo esse valor e leva 1 falta.',
    'nao_da_para_saber' when podeDividir =>
      'Metade para cada um, sem punir ninguém.',
    'nao_da_para_saber' => 'Só existe com foto do problema (RN-266).',
    'sem_defeito' =>
      'O valor vai para ${_primeiro(profissional)}. '
          '${_primeiro(cliente)} leva 1 marca.',
    _ => 'Fica como o sistema decidiu.',
  };
}

String _primeiro(String nome) => nome.split(' ').first;

List<Map> _mapas(Object? l) => [
  if (l is List)
    for (final m in l)
      if (m is Map) m,
];

/// Foto antiga sem arquivo (só a data) fica de fora.
List<ArquivoRetorno> _arquivos(
  String bucket,
  Object? l, {
  String Function(Map m)? autor,
}) => [
  for (final m in _mapas(l))
    if (m['caminho'] case final String c when c.isNotEmpty)
      ArquivoRetorno(
        bucket,
        c,
        nome: m['nome'] as String?,
        em: _hora(m['em']),
        autor: autor?.call(m),
      ),
];

DateTime? _hora(Object? v) =>
    v is String ? DateTime.tryParse(v)?.toLocal() : null;

/// As respostas da RN-266 e, na revisão, manter como está.
String nomeDecisaoRetorno(String d) => switch (d) {
  'tem_defeito' => 'Tem defeito',
  'nao_da_para_saber' => 'Não dá para saber',
  'sem_defeito' => 'Não tem defeito',
  _ => 'Manter como está',
};

/// RN-198: o que o sistema decidiu sozinho.
String nomeFim(String? f) => switch (f) {
  'nao_respondeu' => 'Profissional não respondeu',
  'nao_veio' => 'Profissional não veio',
  'suspenso' => 'Profissional suspenso',
  'sem_horario' => 'Nenhum horário serviu',
  'nao_escolheu' => 'Cliente não escolheu horário',
  'sem_resposta' => 'Cliente não disse se ficou bom',
  'ausente' => 'Cliente ausente',
  _ => 'Decisão automática',
};

String nomeEvento(String t) => switch (t) {
  'pediu' => 'Pediu o retorno',
  'marcou' => 'Marcou o horário',
  'mandou_horarios' => 'Mandou outros horários',
  'voltar_outro_dia' => 'Precisa voltar outro dia',
  'pediu_mudar' => 'Pediu para mudar o horário',
  'mudou' => 'Horário mudado',
  'manteve' => 'Horário mantido',
  'pediu_dinheiro' => 'Pediu o dinheiro',
  'vai_esperar' => 'Vai esperar',
  'saiu' => 'Saiu',
  'chegou' => 'Chegou',
  'comecou' => 'Código conferido',
  'terminou' => 'Terminou',
  'ficou' => 'Disse que ficou bom',
  'ainda_nao' => 'Disse que ainda não ficou bom',
  'explicou' => 'Disse que o serviço está certo',
  'devolveu' => 'Devolveu',
  'cancelou' => 'Cancelou o retorno',
  'decidiu' => 'Decisão',
  'pediu_revisao' => 'Pediu revisão',
  'revisao_mantida' => 'Revisão: mantido',
  'atrasou' => 'Atrasou',
  _ => nomeFim(t),
};
