/// #231 (RN-173): sugestões que clientes e profissionais mandam pelo app.
/// Vêm do servidor, que só responde para contas do time.
class SugestaoPainel {
  const SugestaoPainel({
    required this.id,
    required this.nome,
    required this.modo,
    required this.tipo,
    required this.texto,
    required this.situacao,
    required this.em,
    this.print,
    this.versao,
    this.aparelho,
  });

  factory SugestaoPainel.deJson(Map<String, dynamic> j) => SugestaoPainel(
    id: j['id'] as String,
    nome: j['nome'] as String? ?? '',
    modo: j['modo'] as String? ?? 'cliente',
    tipo: j['tipo'] as String? ?? 'outro',
    texto: j['texto'] as String? ?? '',
    situacao: j['situacao'] as String? ?? 'nova',
    em: DateTime.parse(j['criada_em'] as String),
    print: j['print'] as String?,
    versao: j['versao'] as String?,
    aparelho: j['aparelho'] as String?,
  );

  final String id, nome, modo, tipo, texto, situacao;
  final DateTime em;
  final String? print, versao, aparelho;

  bool get nova => situacao == 'nova';
}

String nomeTipoSugestao(String tipo) => switch (tipo) {
  'ideia' => 'Ideia',
  'algo_nao_funciona' => 'Algo não funciona',
  _ => 'Outro',
};

/// "Criar issue": abre o GitHub com a issue já preenchida, sem nome nem
/// dado pessoal (o repositório é público).
Uri linkIssueSugestao(
  SugestaoPainel s,
) => Uri.https('github.com', '/gustavo-bercacollo/tatu/issues/new', {
  'title':
      '${nomeTipoSugestao(s.tipo)}: ${s.texto.length > 60 ? '${s.texto.substring(0, 60)}…' : s.texto}',
  'body':
      'Sugestão enviada pelo app (${s.modo}).\n\n> ${s.texto.replaceAll('\n', '\n> ')}\n\n'
      'Versão ${s.versao ?? '?'} · ${s.aparelho ?? '?'}',
  'labels': s.tipo == 'algo_nao_funciona' ? 'bug' : 'ideia',
});

/// #233 (RN-162): profissão sugerida por profissionais. [pedidos] conta
/// quantos pediram a mesma.
class SugestaoProfissaoPainel {
  const SugestaoProfissaoPainel({
    required this.id,
    required this.nome,
    required this.quem,
    required this.situacao,
    required this.pedidos,
    required this.prazo,
    this.motivo,
  });

  factory SugestaoProfissaoPainel.deJson(Map<String, dynamic> j) =>
      SugestaoProfissaoPainel(
        id: j['id'] as String,
        nome: j['nome'] as String? ?? '',
        quem: j['quem'] as String? ?? '',
        situacao: j['situacao'] as String? ?? 'em_analise',
        pedidos: (j['pedidos'] as num?)?.toInt() ?? 1,
        prazo: DateTime.parse(j['prazo'] as String),
        motivo: j['motivo'] as String?,
      );

  final String id, nome, quem, situacao;
  final int pedidos;
  final DateTime prazo;
  final String? motivo;
}

const motivosProfissao = [
  'Já existe no catálogo com outro nome',
  'Não é um serviço que o Tatu atende',
  'Precisa de registro que ainda não conferimos',
];

/// Aprovar: issue para pôr no catálogo (sem nome de quem pediu).
Uri linkIssueProfissao(String nome) =>
    Uri.https('github.com', '/gustavo-bercacollo/tatu/issues/new', {
      'title': 'Catálogo: adicionar a profissão "$nome"',
      'body':
          'Aprovada no Painel do time (RN-162). Acrescentar em '
          'docs/catalogo-de-servicos.md, rodar tool/copiar_docs.py e publicar.',
      'labels': 'profissional',
    });
