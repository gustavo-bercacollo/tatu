/// #181 (RN-157 a RN-159): registros de profissão regulada que o time
/// confere na consulta pública do conselho. Vêm do servidor, que só
/// responde para contas do time.
class LinhaRegistro {
  const LinhaRegistro({
    required this.id,
    required this.nome,
    required this.cpf,
    required this.profissao,
    required this.conselho,
    required this.uf,
    required this.numero,
    required this.situacao,
    required this.desde,
    required this.prazo,
    this.decididoEm,
    this.decididoPor,
    this.motivo,
  });

  factory LinhaRegistro.deJson(Map<String, dynamic> j) => LinhaRegistro(
    id: j['id'] as String,
    nome: j['nome'] as String? ?? 'Sem nome',
    cpf: j['cpf'] as String? ?? '',
    profissao: j['profissao'] as String? ?? '',
    conselho: j['conselho'] as String? ?? '',
    uf: j['uf'] as String? ?? '',
    numero: j['numero'] as String? ?? '',
    situacao: j['situacao'] as String? ?? 'em_analise',
    desde: DateTime.parse(j['desde'] as String),
    prazo: DateTime.parse(j['prazo'] as String),
    decididoEm: j['decidido_em'] == null
        ? null
        : DateTime.parse(j['decidido_em'] as String),
    decididoPor: j['decidido_por'] as String?,
    motivo: j['motivo'] as String?,
  );

  final String id, nome, cpf, profissao, conselho, uf, numero, situacao;
  final DateTime desde, prazo;
  final DateTime? decididoEm;
  final String? decididoPor, motivo;

  /// "OAB 123456/SP".
  String get rotulo => '$conselho $numero${uf.isEmpty ? '' : '/$uf'}';
}

/// Onde conferir. Só a busca (sem o número nem o nome da pessoa): o time
/// abre o site do conselho e procura lá.
Uri linkConsulta(String conselho, String uf) => Uri.https(
  'www.google.com',
  '/search',
  {'q': 'consulta pública inscrito $conselho $uf'.trim()},
);

const motivosRegistro = [
  'Número não existe no conselho',
  'Nome diferente do da Receita',
  'Registro cancelado ou suspenso',
  'Outro',
];
