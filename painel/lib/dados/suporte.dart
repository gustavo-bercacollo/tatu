/// #225 (RN-331 a RN-334): suporte no Painel do time. A fila e a conversa
/// vêm do servidor, que só responde para contas do time.
class LinhaSuporte {
  const LinhaSuporte({
    required this.id,
    required this.nome,
    required this.modo,
    required this.assunto,
    required this.prioridade,
    required this.desde,
    required this.prazo,
    this.ultima,
  });

  factory LinhaSuporte.deJson(Map<String, dynamic> j) => LinhaSuporte(
    id: j['id'] as String,
    nome: j['nome'] as String? ?? 'Sem nome',
    modo: j['modo'] as String? ?? 'cliente',
    assunto: j['assunto'] as String? ?? 'Outro',
    prioridade: (j['prioridade'] as num?)?.toInt() ?? 2,
    desde: DateTime.parse(j['desde'] as String),
    prazo: DateTime.parse(j['prazo'] as String),
    ultima: j['ultima'] as String?,
  );

  final String id, nome, modo, assunto;
  final int prioridade;
  final DateTime desde, prazo;
  final String? ultima;
}

class MensagemPainel {
  const MensagemPainel({required this.de, required this.texto, this.autor});

  factory MensagemPainel.deJson(Map<String, dynamic> j) => MensagemPainel(
    de: j['de'] as String? ?? 'nota',
    texto: j['texto'] as String? ?? '',
    autor: j['autor'] as String?,
  );

  final String de, texto;
  final String? autor;
}

class CasoSuporte {
  const CasoSuporte({
    required this.id,
    required this.nome,
    required this.cpf,
    required this.modo,
    required this.assunto,
    required this.prioridade,
    required this.situacao,
    required this.entrou,
    required this.prazo,
    required this.mensagens,
    this.pedido,
  });

  factory CasoSuporte.deJson(Map<String, dynamic> j) => CasoSuporte(
    id: j['id'] as String,
    nome: j['nome'] as String? ?? 'Sem nome',
    cpf: j['cpf'] as String? ?? '—',
    modo: j['modo'] as String? ?? 'cliente',
    assunto: j['assunto'] as String? ?? 'Outro',
    pedido: j['pedido'] as String?,
    prioridade: (j['prioridade'] as num?)?.toInt() ?? 2,
    situacao: j['situacao'] as String? ?? 'esperando',
    entrou: DateTime.parse(j['entrou'] as String),
    prazo: DateTime.parse(j['prazo'] as String),
    mensagens: [
      for (final m in (j['mensagens'] as List? ?? []))
        MensagemPainel.deJson(Map<String, dynamic>.from(m as Map)),
    ],
  );

  final String id, nome, cpf, modo, assunto, situacao;
  final String? pedido;
  final int prioridade;
  final DateTime entrou, prazo;
  final List<MensagemPainel> mensagens;

  bool get encerrado => situacao == 'encerrado';
}

/// RN-334: nome da prioridade.
String nomePrioridade(int p) => switch (p) {
  0 => 'Emergência',
  1 => 'Urgente',
  2 => 'Normal',
  _ => 'Dúvida',
};

String nomeModo(String modo) =>
    modo == 'profissional' ? 'Profissional' : 'Cliente';
