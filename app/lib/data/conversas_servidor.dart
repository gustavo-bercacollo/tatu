import 'dart:async';

import 'ao_vivo.dart';
import 'conexao.dart';
import 'conta.dart';
import 'anexo_chat.dart';
import 'conversa_servidor.dart';
import 'foto_perfil.dart';
import 'conversas.dart';
import 'conversas_profissional.dart';
import 'guardado/guardados.dart';
import 'login.dart';
import 'trabalho_distancia.dart';
import 'pedido_servidor.dart' show pedidoAcompanhado;
import 'avaliacoes_servidor.dart' show carregarHistorico, carregarServicos;

/// Issue #95: as conversas e o histórico do chat voltam ao reabrir o app
/// ou entrar em outro celular (`20261208000005_conversas_historico.sql`),
/// nos dois modos. As mensagens novas das conversas guardadas chegam pela
/// consulta a cada [intervaloConversas]; a do pedido acontecendo agora
/// segue pelo chat do pedido.

bool get _noServidor => login.ativo && conta.pessoaId != null;

Duration intervaloConversas = const Duration(seconds: 6);

Timer? _consulta;

/// Liga a consulta e o aviso de lida (app de verdade).
void ligarConversasNoServidor() {
  final lidas = <String, String>{};
  void ler(String id, DateTime? ate) {
    if (!_noServidor) return;
    final em = ate?.toUtc().toIso8601String();
    final chave = '${conta.pessoaId}$id';
    // A mesma leitura não vai duas vezes.
    if (em != null && lidas[chave] == em) return;
    if (em != null) lidas[chave] = em;
    login
        .chamarFuncao('ler_conversa', {'p_conversa': id, 'p_ate': em})
        .then(
          (_) {},
          onError: (_) {
            lidas.remove(chave);
          },
        );
  }

  ConversasRepo.aoLer = ler;
  ConversasProfissionalRepo.aoLer = ler;
  ConversasProfissionalRepo.aoMudarSituacao = () =>
      carregarServicos().catchError((Object _) {}).ignore();
  // #336: o servidor concluiu com o app fechado: o card de Concluídos.
  ConversasRepo.aoConcluir = () =>
      carregarHistorico().catchError((Object _) {}).ignore();
  _consulta?.cancel();
  _consulta = Timer.periodic(intervaloConversas, (_) => carregarConversas());
}

String? _ultimo;

/// RN-372: até onde este app já avisou que recebeu, por conversa.
final _avisadas = <String, DateTime>{};

/// "Chegou": o app recebeu as mensagens do outro lado até a hora de cada
/// conversa. Não marca nada como lido.
Future<void> avisarRecebidas(Map<String, DateTime> ate) async {
  String chave(String id) => '${conta.pessoaId}$id';
  final novas = {
    for (final MapEntry(key: id, value: em) in ate.entries)
      if (_avisadas[chave(id)] case final antes
          when antes == null || em.isAfter(antes))
        id: em,
  };
  if (!_noServidor || novas.isEmpty) return;
  novas.forEach((id, em) => _avisadas[chave(id)] = em);
  try {
    await login.chamarFuncao('recebi_mensagens', {
      'p_ate': {
        for (final MapEntry(key: id, value: em) in novas.entries)
          id: em.toUtc().toIso8601String(),
      },
    });
  } on ErroLogin {
    // Sem internet: vai de novo na próxima leitura.
    for (final id in novas.keys) {
      _avisadas.remove(chave(id));
    }
  }
}

/// O servidor gravou a minha mensagem [texto] do [pedido] na hora [em].
void mensagemGravada(String pedido, String texto, Object? em) {
  final d = _quando(em);
  conversas.marcarEnvio(texto, EnvioMensagem.enviada, pedido: pedido, em: d);
  if (d != null) conversasProfissional.gravou(pedido, texto, d);
}

/// Ao entrar, ao abrir o app e a cada [intervaloConversas].
Future<void> carregarConversas() async {
  if (!_noServidor) return;
  try {
    final j = await login.chamarFuncao('minhas_conversas');
    conexao.chegou();
    // #168: o servidor disse quais pedidos a pessoa tem.
    if (j is List) guardados.chegou('andamento');
    if (j is! List) return;
    avisarRecebidas({
      for (final m in j)
        if (m is Map && m['id'] is String)
          m['id'] as String: ?_ultimaDoOutro(m['mensagens']),
    }).ignore();
    final assinatura = '${conta.pessoaId}$j';
    if (assinatura == _ultimo) return guardados.chegou('conversas');
    _ultimo = assinatura;
    aplicarConversas(j);
    // RN-355: guarda a lista e as últimas mensagens de cada conversa.
    guardados.chegou('conversas', [
      for (final m in j)
        if (m is Map)
          {
            ...m,
            if (m['mensagens'] case final List l
                when l.length > Guardados.mensagensPorConversa) ...{
              'mensagens': l.sublist(l.length - Guardados.mensagensPorConversa),
              'pulou': l.length - Guardados.mensagensPorConversa,
            },
          },
    ]);
  } on ErroSemConexao {
    // Fica o que já está na tela, com a faixa de sem internet (RN-355).
    conexao.falhou();
  } on ErroLogin {
    // Recusado: fica o que já está na tela.
  }
}

/// A lista de `minhas_conversas` (do servidor ou guardada) nas telas.
///
/// [doAparelho]: a que estava guardada; o que mudou desde então já chegou
/// pela notificação.
void aplicarConversas(List j, {bool doAparelho = false}) {
  final avisar = !doAparelho && _leuDe == conta.pessoaId;
  if (!doAparelho) _leuDe = conta.pessoaId;
  final lista = [
    for (final m in j)
      if (m is Map) ?conversaDoServidor(m),
  ];
  for (final m in j) {
    if (m is! Map || m['id'] is! String) continue;
    aoVivo.atualizar(
      m['id'] as String,
      pedido: switch (m['pedido']) {
        {'id': final String p} => p,
        _ => null,
      },
      recebida: _quando(m['outro_recebida_ate']),
      lida: _quando(m['outro_lida_ate']),
    );
  }
  conversas.doServidor([
    for (final c in lista)
      if (c.souCliente) c,
  ], pedidoAoVivo: pedidoAcompanhado);
  conversasProfissional.doServidor([
    for (final c in lista)
      if (!c.souCliente) c,
  ], pedidoAoVivo: pedidoAcompanhado);
  // Depois das conversas: o aviso no topo mostra de quem é.
  for (final m in j) {
    if (m case {
      'pedido': {'id': final String pedido, 'distancia': final Map d},
    }) {
      trabalhosDistancia.receber(
        pedido,
        d,
        souCliente: m['sou_cliente'] == true,
        avisar: avisar,
      );
    }
  }
}

/// A conta cuja lista já veio do servidor desde que o app abriu.
String? _leuDe;

DateTime? _ultimaDoOutro(Object? mensagens) => mensagens is! List
    ? null
    : _quando(
        mensagens
            .whereType<Map>()
            .where((m) => m['minha'] != true)
            .lastOrNull?['criada_em'],
      );

DateTime? _quando(Object? v) =>
    v is String ? DateTime.tryParse(v)?.toLocal() : null;

/// RN-181: o novo valor pendente da conversa (nulo = nenhum).
NovoValorServidor? _novoValor(Object? m) {
  if (m is! Map || m['id'] is! String) return null;
  final em = _quando(m['criada_em']);
  final ate = _quando(m['vale_ate']);
  if (em == null || ate == null) return null;
  return NovoValorServidor(
    id: m['id'] as String,
    descricao: m['descricao'] as String? ?? '',
    visita: ((m['visita_centavos'] as num?) ?? 0) / 100,
    servico: ((m['servico_centavos'] as num?) ?? 0) / 100,
    em: em,
    valeAte: ate,
  );
}

/// Um item de `minhas_conversas`.
ConversaServidor? conversaDoServidor(Map m) {
  final id = m['id'];
  final p = m['pedido'];
  if (id is! String || p is! Map || p['id'] is! String) return null;
  final souCliente = m['sou_cliente'] == true;
  final visita = (p['visita_centavos'] as num?) ?? 0;
  final servico = p['servico_centavos'] as num?;
  final mensagens = m['mensagens'];
  return ConversaServidor(
    id: id,
    souCliente: souCliente,
    nome: (souCliente ? m['profissional'] : m['cliente']) as String? ?? '',
    feminino:
        (souCliente ? m['profissional_genero'] : m['cliente_genero']) ==
        'mulher',
    pedido: p['id'] as String,
    profissao: p['profissao'] as String? ?? '',
    descricao: p['descricao'] as String? ?? '',
    bairro: p['bairro'] as String? ?? '',
    distancia: p['modo'] == 'distancia',
    situacao: p['situacao'] as String? ?? '',
    concluidoEm: _quando(p['concluido_em']),
    saiuEm: _quando(p['saiu_em']),
    chegouEm: _quando(p['chegou_em']),
    iniciadoEm: _quando(p['iniciado_em']),
    profissionalConcluiuEm: _quando(p['profissional_concluiu_em']),
    valor: servico == null ? null : (visita + servico) / 100,
    visita: visita / 100,
    naoLidas: (m['nao_lidas'] as num?)?.toInt() ?? 0,
    pulou: (m['pulou'] as num?)?.toInt() ?? 0,
    foto: FotoPerfil.de(m['foto']),
    novoValor: _novoValor(m['novo_valor']),
    peloChat: p['pelo_chat'] == true,
    canceladoEm: _quando(p['cancelado_em']),
    canceladoPor: p['cancelado_por'] as String?,
    deslocamento: ((p['deslocamento_centavos'] as num?) ?? 0) / 100,
    deslocamentoKm: (p['deslocamento_km'] as num?)?.toDouble(),
    visitaCobrada: ((p['visita_cobrada_centavos'] as num?) ?? 0) / 100,
    sinal: ((p['sinal_centavos'] as num?) ?? 0) / 100,
    sinalSituacao: p['sinal_situacao'] as String?,
    pix: p['pix'] == true,
    valorEm: _quando(p['valor_em']),
    mensagens: [
      if (mensagens is List)
        for (final x in mensagens)
          if (x is Map && x['texto'] is String)
            if (_quando(x['criada_em']) case final em?)
              (AnexoChat.textoDe(x), x['minha'] == true, em),
    ],
  );
}
