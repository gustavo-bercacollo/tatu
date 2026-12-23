import 'package:tatu_comum/servidor/login.dart';

import 'alertas.dart';
import 'dashboard.dart';
import 'registros.dart';
import 'retornos.dart';
import 'sugestoes.dart';
import 'suporte.dart';

export 'alertas.dart';
export 'dashboard.dart';
export 'registros.dart';
export 'retornos.dart';
export 'sugestoes.dart';
export 'suporte.dart';

/// Um caso na fila (P2).
class CasoFila {
  const CasoFila({
    required this.pessoaId,
    required this.nome,
    required this.cpf,
    required this.motivo,
    required this.entrou,
    required this.prazo,
  });

  final String pessoaId;
  final String nome;
  final String cpf;
  final String motivo;
  final DateTime entrou;
  final DateTime prazo;

  factory CasoFila.deJson(Map<String, dynamic> j) => CasoFila(
    pessoaId: j['pessoa_id'] as String,
    nome: (j['nome'] as String?) ?? 'Sem nome',
    cpf: (j['cpf'] as String?) ?? '—',
    motivo: motivoDoCaso(j['motivo']),
    entrou: DateTime.parse(j['entrou'] as String).toLocal(),
    prazo: DateTime.parse(j['prazo'] as String).toLocal(),
  );
}

/// Um caso já decidido (aba "Decididos").
class Decidido {
  const Decidido({
    required this.pessoaId,
    required this.nome,
    required this.decisao,
    required this.motivo,
    required this.por,
    required this.em,
  });

  final String pessoaId;
  final String nome;
  final String decisao;
  final String? motivo;
  final String por;
  final DateTime em;

  factory Decidido.deJson(Map<String, dynamic> j) => Decidido(
    pessoaId: j['pessoa_id'] as String,
    nome: (j['nome'] as String?) ?? 'Sem nome',
    decisao: j['decisao'] as String,
    motivo: j['motivo'] as String?,
    por: (j['decidido_por'] as String?) ?? '',
    em: DateTime.parse(j['decidido_em'] as String).toLocal(),
  );
}

/// Uma conferência do fornecedor, como o time lê (P3).
class Conferencia {
  const Conferencia(this.rotulo, this.valor, this.bom);
  final String rotulo;
  final String valor;
  final bool? bom; // verde, laranja (dúvida) ou cinza
}

/// O caso aberto (P3).
class CasoDetalhe {
  const CasoDetalhe({
    required this.pessoaId,
    required this.nome,
    required this.cpf,
    required this.motivo,
    required this.profissoes,
    required this.entrou,
    required this.prazo,
    required this.decidido,
    required this.fotos,
    required this.conferencias,
    required this.historico,
    this.sessao,
  });

  final String pessoaId;
  final String nome;
  final String cpf;
  final String motivo;
  final List<String> profissoes;
  final DateTime entrou;
  final DateTime prazo;
  final bool decidido;
  final Map<String, String> fotos; // selfie, frente, verso (caminhos)
  final List<Conferencia> conferencias;
  final List<(DateTime, String)> historico;
  final String? sessao;

  factory CasoDetalhe.deJson(Map<String, dynamic> j) {
    final confs = (j['conferencias'] as List? ?? [])
        .cast<Map<String, dynamic>>();
    final decs = (j['decisoes'] as List? ?? []).cast<Map<String, dynamic>>();
    final fotos = <String, String>{};
    (j['fotos'] as Map? ?? {}).forEach((k, v) {
      if (v is String && v.isNotEmpty) fotos[k as String] = v;
    });
    final historico = <(DateTime, String)>[
      for (final c in confs)
        (
          DateTime.parse(c['em'] as String).toLocal(),
          '${_nomeTipo(c['tipo'] as String)} · ${_nomeSituacao(c['situacao'] as String)}',
        ),
      for (final d in decs)
        (
          DateTime.parse(d['em'] as String).toLocal(),
          '${_nomeDecisao(d['decisao'] as String)} por ${d['por']}'
              '${d['motivo'] == null ? '' : ' · ${d['motivo']}'}',
        ),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return CasoDetalhe(
      pessoaId: j['pessoa_id'] as String,
      nome: (j['nome'] as String?) ?? 'Sem nome',
      cpf: (j['cpf'] as String?) ?? '—',
      motivo: motivoDoCaso(j['motivo']),
      profissoes: (j['profissoes'] as List? ?? []).cast<String>(),
      entrou: DateTime.parse(j['entrou'] as String).toLocal(),
      prazo: DateTime.parse(j['prazo'] as String).toLocal(),
      decidido: j['verificacao'] != 'em_analise',
      fotos: fotos,
      conferencias: _conferencias(confs),
      historico: historico,
      sessao: confs.isEmpty ? null : confs.last['sessao'] as String?,
    );
  }
}

String _nomeTipo(String t) => switch (t) {
  'cpf_receita' => 'CPF na Receita',
  'cpf_selfie' => 'Selfie enviada',
  'documento_selfie' => 'Documento e selfie',
  'antecedentes' => 'Antecedentes',
  _ => t,
};

String _nomeSituacao(String s) => switch (s) {
  'aprovado' => 'confere',
  'recusado_corrigivel' => 'tentar de novo',
  'duvida' => 'dúvida',
  'recusado' => 'recusado',
  _ => 'falha do fornecedor',
};

String _nomeDecisao(String d) => switch (d) {
  'aprovar' => 'Aprovado',
  'pedir_selfie' => 'Pedida nova selfie',
  _ => 'Recusado',
};

String nomeDecisao(String d) => _nomeDecisao(d);

/// Motivo curto do caso (a etiqueta laranja da fila).
String motivoDoCaso(Object? m) {
  if (m is! Map || m.isEmpty) return 'Conferência não terminou';
  final tipo = m['tipo'];
  final situacao = m['situacao'];
  final motivo = m['motivo'];
  if (tipo == 'antecedentes') {
    return switch (motivo) {
      'antecedentes_consta' => 'Antecedentes: consta',
      'antecedentes_falha' => 'Antecedentes: falha',
      _ => 'Antecedentes: inconclusivo',
    };
  }
  if (situacao == 'erro') return 'Falha do fornecedor';
  if (motivo == 'plano_b') return 'Sem foto na base oficial';
  if (tipo == 'documento_selfie') return 'Documento: conferir';
  if (situacao == 'duvida') return 'Rosto inconclusivo';
  return 'Conferir';
}

List<Conferencia> _conferencias(List<Map<String, dynamic>> confs) {
  Map<String, dynamic>? ultimo(String tipo) {
    for (final c in confs.reversed) {
      if (c['tipo'] == tipo) return c;
    }
    return null;
  }

  final cpf = ultimo('cpf_receita');
  final selfie = ultimo('cpf_selfie');
  final doc = ultimo('documento_selfie');
  final r = <Conferencia>[
    Conferencia(
      'CPF na Receita',
      cpf == null
          ? 'Não consultado'
          : (cpf['situacao'] == 'aprovado' ? 'Confere' : 'Não confere'),
      cpf == null ? null : cpf['situacao'] == 'aprovado',
    ),
  ];
  final ultimaFoto = doc ?? selfie;
  if (ultimaFoto != null) {
    final res = (ultimaFoto['resultado'] as Map?) ?? {};
    final vida = res['vida'];
    r.add(
      Conferencia(
        'Prova de vida',
        vida == null
            ? 'Não conferida'
            : (vida == 'Approved' ? 'Pessoa real' : 'Não passou'),
        vida == null ? null : vida == 'Approved',
      ),
    );
    final bom = ultimaFoto['situacao'] == 'aprovado';
    r.add(
      Conferencia(
        doc != null ? 'Rosto × foto do documento' : 'Rosto × foto do governo',
        bom
            ? 'Confere'
            : (ultimaFoto['situacao'] == 'erro'
                  ? 'Falha do fornecedor'
                  : 'Inconclusivo'),
        bom ? true : null,
      ),
    );
  }
  final ant = ultimo('antecedentes');
  if (ant != null) {
    final res = (ant['resultado'] as Map?) ?? {};
    final bom = ant['situacao'] == 'aprovado';
    r.add(
      Conferencia(
        'Antecedentes (Polícia Federal)',
        bom
            ? 'Nada consta'
            : res['motivo'] == 'antecedentes_consta'
            ? 'Consta'
            : 'Inconclusivo',
        bom ? true : null,
      ),
    );
  }
  return r;
}

/// O que o painel pede ao servidor. Nos testes, troca por um falso.
abstract class ServidorPainel {
  Future<void> enviarCodigo(String email);
  Future<void> confirmar(String email, String codigo);
  Future<bool> retomar();

  /// Quem entrou, ou nulo se a conta não é do time.
  Future<QuemSou?> quemSou();
  Future<void> sair();
  Future<List<CasoFila>> esperando();
  Future<List<Decidido>> decididos();
  Future<CasoDetalhe> caso(String pessoaId);
  Future<void> decidir(String pessoaId, String decisao, {String? motivo});

  /// Link temporário (5 min) de uma foto da verificação.
  Future<String> linkFoto(String caminho);

  /// #225: suporte. [aba]: esperando, respondidos ou encerrados.
  Future<List<LinhaSuporte>> filaSuporte(String aba);
  Future<CasoSuporte> casoSuporte(String id);
  Future<CasoSuporte> responderSuporte(String id, String texto);
  Future<void> encerrarSuporte(String id);

  /// #333 (RN-52): alertas silenciosos que o time ainda não tratou.
  Future<List<AlertaPainel>> alertas();
  Future<void> tratarAlerta(String id);

  /// #181: registros de profissão regulada. [aba]: esperando ou decididos.
  Future<List<LinhaRegistro>> filaRegistros(String aba);

  /// [decisao]: liberar ou nao_encontrado (com motivo).
  Future<void> decidirRegistro(String id, String decisao, {String? motivo});

  /// #231: sugestões. [aba]: novas, guardadas ou arquivadas.
  Future<List<SugestaoPainel>> filaSugestoes(String aba);

  /// [situacao]: lida, guardada ou arquivada (arquivar apaga o print).
  Future<void> mudarSugestao(String id, String situacao);

  /// Apaga de vez (spam), com o print.
  Future<void> apagarSugestao(String id);

  /// Link temporário (5 min) do print.
  Future<String> linkPrint(String caminho);

  /// #233: profissões sugeridas. [aba]: esperando ou decididas.
  Future<List<SugestaoProfissaoPainel>> filaProfissoes(String aba);

  /// [decisao]: aprovada ou recusada (com motivo).
  Future<void> decidirProfissao(String id, String decisao, {String? motivo});

  /// #296: retornos que esperam a decisão do Tatu ou uma revisão.
  Future<List<LinhaRetorno>> filaRetornos();
  Future<CasoRetorno> casoRetorno(String id);

  /// [decisao]: tem_defeito, nao_da_para_saber, sem_defeito ou, na revisão,
  /// manter. [versao] é a do caso aberto na tela (RN-368).
  Future<void> decidirRetorno(String id, int versao, String decisao);

  /// Link temporário (5 min) de uma foto ou documento do caso.
  Future<String> linkRetorno(ArquivoRetorno a);

  /// #268: os números, só para gestor. [periodo]: hoje, 7d ou 30d.
  Future<Dashboard> dashboard(String periodo, {bool contasTeste = false});
}

/// O servidor de verdade: a mesma chave pública do app; cada função só
/// responde para contas do time (RLS e `security definer`).
class ServidorSupabase implements ServidorPainel {
  ServidorSupabase()
    : _login = LoginEmailSupabase(guarda: GuardaPreferencias(), ativo: true);

  final LoginEmailSupabase _login;

  @override
  Future<void> enviarCodigo(String email) => _login.enviarCodigo(email);

  @override
  Future<void> confirmar(String email, String codigo) =>
      _login.confirmar(email, codigo);

  @override
  Future<bool> retomar() => _login.retomar();

  @override
  Future<QuemSou?> quemSou() async {
    final r = await _login.chamarFuncao('painel_quem_sou') as Map?;
    return r?['time'] == true
        ? QuemSou(r!['nome'] as String, gestor: r['gestor'] == true)
        : null;
  }

  @override
  Future<Dashboard> dashboard(
    String periodo, {
    bool contasTeste = false,
  }) async {
    final r = await _login.chamarFuncao('painel_dashboard', {
      'p_periodo': periodo,
      'p_teste': contasTeste,
    });
    return Dashboard.deJson(Map<String, dynamic>.from(r as Map));
  }

  @override
  Future<void> sair() => _login.sair();

  @override
  Future<List<CasoFila>> esperando() async {
    final r = await _login.chamarFuncao('casos_revisao', {
      'p_aba': 'esperando',
    });
    return [
      for (final j in (r as List? ?? []))
        CasoFila.deJson(Map<String, dynamic>.from(j as Map)),
    ];
  }

  @override
  Future<List<Decidido>> decididos() async {
    final r = await _login.chamarFuncao('casos_revisao', {
      'p_aba': 'decididos',
    });
    return [
      for (final j in (r as List? ?? []))
        Decidido.deJson(Map<String, dynamic>.from(j as Map)),
    ];
  }

  @override
  Future<CasoDetalhe> caso(String pessoaId) async {
    final r = await _login.chamarFuncao('caso_revisao', {'p_pessoa': pessoaId});
    return CasoDetalhe.deJson(Map<String, dynamic>.from(r as Map));
  }

  @override
  Future<void> decidir(String pessoaId, String decisao, {String? motivo}) =>
      _login.chamarFuncao('decidir_caso', {
        'p_pessoa': pessoaId,
        'p_decisao': decisao,
        'p_motivo': motivo,
      });

  @override
  Future<String> linkFoto(String caminho) =>
      _login.linkTemporario('verificacao', caminho);

  @override
  Future<List<LinhaSuporte>> filaSuporte(String aba) async {
    final r = await _login.chamarFuncao('painel_fila_suporte', {'p_aba': aba});
    return [
      for (final j in (r as List? ?? []))
        LinhaSuporte.deJson(Map<String, dynamic>.from(j as Map)),
    ];
  }

  @override
  Future<List<SugestaoPainel>> filaSugestoes(String aba) async {
    final r = await _login.chamarFuncao('painel_fila_sugestoes', {
      'p_aba': aba,
    });
    return [
      for (final j in (r as List? ?? []))
        SugestaoPainel.deJson(Map<String, dynamic>.from(j as Map)),
    ];
  }

  /// O servidor devolve o print que saiu da linha; o painel apaga no
  /// Storage (RLS: só o time). Falhou o Storage: a linha já não aponta
  /// para ele.
  Future<void> _apagarPrint(Object? caminho) async {
    if (caminho is! String || caminho.isEmpty) return;
    try {
      await _login.apagarArquivo('sugestoes', caminho);
    } catch (_) {}
  }

  @override
  Future<void> mudarSugestao(String id, String situacao) async => _apagarPrint(
    await _login.chamarFuncao('painel_mudar_sugestao', {
      'p_id': id,
      'p_situacao': situacao,
    }),
  );

  @override
  Future<void> apagarSugestao(String id) async => _apagarPrint(
    await _login.chamarFuncao('painel_apagar_sugestao', {'p_id': id}),
  );

  @override
  Future<List<SugestaoProfissaoPainel>> filaProfissoes(String aba) async {
    final r = await _login.chamarFuncao('painel_fila_sugestoes_profissao', {
      'p_aba': aba,
    });
    return [
      for (final j in (r as List? ?? []))
        SugestaoProfissaoPainel.deJson(Map<String, dynamic>.from(j as Map)),
    ];
  }

  @override
  Future<void> decidirProfissao(String id, String decisao, {String? motivo}) =>
      _login.chamarFuncao('painel_decidir_sugestao_profissao', {
        'p_id': id,
        'p_decisao': decisao,
        'p_motivo': motivo,
      });

  @override
  Future<String> linkPrint(String caminho) =>
      _login.linkTemporario('sugestoes', caminho);

  @override
  Future<List<LinhaRegistro>> filaRegistros(String aba) async {
    final r = await _login.chamarFuncao('painel_fila_registros', {
      'p_aba': aba,
    });
    return [
      for (final j in (r as List? ?? []))
        LinhaRegistro.deJson(Map<String, dynamic>.from(j as Map)),
    ];
  }

  @override
  Future<void> decidirRegistro(String id, String decisao, {String? motivo}) =>
      _login.chamarFuncao('painel_decidir_registro', {
        'p_id': id,
        'p_decisao': decisao,
        'p_motivo': motivo,
      });

  @override
  Future<List<LinhaRetorno>> filaRetornos() async {
    final r = await _login.chamarFuncao('painel_retornos');
    return [
      for (final j in (r as List? ?? []))
        LinhaRetorno.deJson(Map<String, dynamic>.from(j as Map)),
    ];
  }

  @override
  Future<CasoRetorno> casoRetorno(String id) async {
    final r = await _login.chamarFuncao('painel_retorno', {'p_retorno': id});
    return CasoRetorno.deJson(Map<String, dynamic>.from(r as Map));
  }

  @override
  Future<void> decidirRetorno(String id, int versao, String decisao) =>
      _login.chamarFuncao('painel_decidir_retorno', {
        'p_retorno': id,
        'p_versao': versao,
        'p_decisao': decisao,
      });

  @override
  Future<String> linkRetorno(ArquivoRetorno a) =>
      _login.linkTemporario(a.bucket, a.caminho);

  @override
  Future<CasoSuporte> casoSuporte(String id) async {
    final r = await _login.chamarFuncao('painel_caso_suporte', {'p_caso': id});
    return CasoSuporte.deJson(Map<String, dynamic>.from(r as Map));
  }

  @override
  Future<CasoSuporte> responderSuporte(String id, String texto) async {
    final r = await _login.chamarFuncao('painel_responder_suporte', {
      'p_caso': id,
      'p_texto': texto,
    });
    return CasoSuporte.deJson(Map<String, dynamic>.from(r as Map));
  }

  @override
  Future<void> encerrarSuporte(String id) =>
      _login.chamarFuncao('painel_encerrar_suporte', {'p_caso': id});

  @override
  Future<List<AlertaPainel>> alertas() async {
    final r = await _login.chamarFuncao('painel_alertas');
    return [
      for (final j in (r as List? ?? []))
        AlertaPainel.deJson(Map<String, dynamic>.from(j as Map)),
    ];
  }

  @override
  Future<void> tratarAlerta(String id) =>
      _login.chamarFuncao('painel_tratar_alerta', {'p_id': id});
}

/// "há 2 h" / "vence em 22 h".
String haQuanto(DateTime t, DateTime agora) {
  final d = agora.difference(t);
  if (d.inMinutes < 60) return 'há ${d.inMinutes.clamp(1, 59)} min';
  if (d.inHours < 24) return 'há ${d.inHours} h';
  return 'há ${d.inDays} d';
}

String venceEm(DateTime prazo, DateTime agora) {
  final d = prazo.difference(agora);
  if (d.isNegative) return 'venceu';
  if (d.inMinutes < 60) return 'vence em ${d.inMinutes} min';
  if (d.inHours < 48) return 'vence em ${d.inHours} h';
  return 'vence em ${d.inDays} d';
}
