import 'dart:async';

import 'conta.dart';
import 'login.dart';
import 'pedido_servidor.dart' show pedidoEmConversa;
import 'pedidos.dart';
import 'retorno.dart';

/// Issue #94 (parte 3 da #84): o retorno pelo servidor
/// (`20261208000004_retorno.sql`), entre dois celulares de verdade: o
/// cliente pede (RN-184), o profissional responde (RN-263), o cliente marca
/// até 3 horários e o profissional escolhe um (RN-264, RN-213), e cada lado
/// remarca uma vez (RN-214). A volta em si (a caminho, código na porta,
/// feito, "Resolveu?") e a decisão do Tatu (#85) ainda ficam no aparelho.
///
/// Sem Realtime por enquanto (como o pedido): consulta a cada
/// [intervaloRetornos].

bool get _noServidor => login.ativo && conta.pessoaId != null;

Duration intervaloRetornos = const Duration(seconds: 6);

Timer? _consulta;

/// Ações a caminho do servidor: enquanto houver, a consulta não apaga o
/// que este aparelho acabou de fazer.
int _enviando = 0;

/// As ações saem uma de cada vez, na ordem (ex.: "Volto e arrumo" e o
/// horário logo em seguida).
Future<void> _fila = Future.value();

/// Liga o envio de cada ação e a consulta periódica (app de verdade).
void ligarRetornosNoServidor() {
  RetornosRepo.aoMudar = (acao, r, [dado]) {
    _enviando++;
    _fila = _fila.then((_) => _enviar(acao, r, dado));
  };
  _consulta?.cancel();
  _consulta = Timer.periodic(intervaloRetornos, (_) => carregarRetornos());
}

/// "2026-12-10".
String _data(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

Future<void> _enviar(String acao, PedidoRetorno r, Object? dado) async {
  try {
    if (!_noServidor) return;
    if (acao == 'pedir') {
      final pedido = r.servico.startsWith('andamento-')
          ? pedidoEmConversa
          : pedidos.concluidos
                .where((c) => c.numero == r.servico)
                .firstOrNull
                ?.idServidor;
      if (pedido == null) return;
      final j = await login.chamarFuncao('pedir_retorno', {
        'p_pedido': pedido,
        'p_descricao': r.descricao,
        'p_motivo': r.motivo,
        'p_fotos': [
          for (final f in r.fotos) f.tiradaEm.toUtc().toIso8601String(),
        ],
      });
      if (j is String) r.idServidor = j;
      return;
    }
    final id = r.idServidor;
    if (id == null) return;
    final rem = r.remarcacao;
    final (funcao, dados) = switch (acao) {
      'volto' => (
        'responder_retorno',
        <String, Object?>{'p_resposta': 'volto', 'p_explicacao': null},
      ),
      'devolvo' => (
        'responder_retorno',
        <String, Object?>{'p_resposta': 'devolvo', 'p_explicacao': null},
      ),
      'nao_concordo' => (
        'responder_retorno',
        <String, Object?>{
          'p_resposta': 'nao_concordo',
          'p_explicacao': r.explicacao,
        },
      ),
      'horarios' => (
        'marcar_horarios_retorno',
        <String, Object?>{
          'p_horarios': [
            for (final o in r.horarios)
              {'dia': _data(o.dia), 'periodo': o.periodo.name},
          ],
          'p_urgente': r.urgente,
        },
      ),
      'dinheiro' => ('preferir_dinheiro_retorno', <String, Object?>{}),
      'aceitar' when dado is DateTime => (
        'aceitar_horario_retorno',
        <String, Object?>{'p_quando': dado.toUtc().toIso8601String()},
      ),
      'nenhum' => ('nenhum_horario_retorno', <String, Object?>{}),
      'remarcar' when rem != null => (
        'pedir_remarcar_retorno',
        <String, Object?>{
          'p_dia': _data(rem.dia),
          'p_periodo': rem.periodo.name,
        },
      ),
      'confirmar_remarcar' when dado is int => (
        'confirmar_remarcar_retorno',
        <String, Object?>{'p_hora': dado},
      ),
      _ => ('', <String, Object?>{}),
    };
    if (funcao.isEmpty) return;
    await login.chamarFuncao(funcao, {'p_retorno': id, ...dados});
  } on ErroLogin {
    // Sem internet ou recusado pelo servidor: a próxima consulta traz o
    // que vale.
  } finally {
    _enviando--;
    if (_enviando == 0) unawaited(carregarRetornos());
  }
}

String? _ultimo;

/// Ao entrar, ao abrir o app e a cada [intervaloRetornos]: os retornos da
/// conta (como cliente e como profissional).
Future<void> carregarRetornos() async {
  if (!_noServidor || _enviando > 0) return;
  try {
    final j = await login.chamarFuncao('meus_retornos');
    if (j is! List || _enviando > 0) return;
    final assinatura = '${conta.pessoaId}$j';
    if (assinatura == _ultimo) return;
    _ultimo = assinatura;
    retornos.doServidor([
      for (final m in j)
        if (m is Map) ?retornoDoServidor(m, meuNome: conta.nomeCompleto),
    ]);
  } on ErroLogin {
    // Sem internet: fica o que já está na tela.
  }
}

DateTime? _quando(Object? v) =>
    v is String ? DateTime.tryParse(v)?.toLocal() : null;

PeriodoDia? _periodo(Object? v) =>
    PeriodoDia.values.where((p) => p.name == v).firstOrNull;

DateTime? _dia(Object? v) {
  if (v is! String) return null;
  final d = DateTime.tryParse(v);
  return d == null ? null : DateTime(d.year, d.month, d.day);
}

SituacaoRetorno _situacao(Object? v) => switch (v) {
  'aceito' => SituacaoRetorno.aceito,
  'dinheiro_pedido' => SituacaoRetorno.dinheiroPedido,
  'devolvido' => SituacaoRetorno.devolvido,
  'em_mediacao' => SituacaoRetorno.emMediacao,
  'resolvido_automatico' => SituacaoRetorno.resolvidoAutomatico,
  'encerrado' => SituacaoRetorno.encerrado,
  _ => SituacaoRetorno.aguardando,
};

FalhaProfissional? _falha(Object? v) => switch (v) {
  'nao_respondeu' => FalhaProfissional.naoRespondeu,
  'nao_marcou' => FalhaProfissional.naoMarcou,
  'sem_horario_que_sirva' => FalhaProfissional.semHorarioQueSirva,
  _ => null,
};

/// Um item de `meus_retornos`. O cliente se vê pelo nome da conta (as
/// telas do cliente procuram por ele); o profissional vê só o primeiro
/// nome do cliente.
RetornoServidor? retornoDoServidor(Map m, {required String meuNome}) {
  final id = m['id'];
  final pedido = m['pedido_id'];
  final pedidoEm = _quando(m['pedido_em']);
  if (id is! String || pedido is! String || pedidoEm == null) return null;
  final souCliente = m['sou_cliente'] == true;
  final concluido = _quando(m['concluido_em']);
  final rem = m['remarcacao'];
  final remDia = rem is Map ? _dia(rem['dia']) : null;
  final remPeriodo = rem is Map ? _periodo(rem['periodo']) : null;
  final horarios = m['horarios'];
  final fotos = m['fotos'];
  final historico = m['historico'];
  return RetornoServidor(
    id: id,
    servico: '#TT-${pedido.split('-').first.toUpperCase()}',
    servicoNome: m['profissao'] as String? ?? '',
    descricaoServico: m['descricao_servico'] as String? ?? '',
    diaServico: dataCurta(concluido ?? pedidoEm),
    profissional: m['profissional'] as String? ?? '',
    profissionalFeminino: m['profissional_genero'] == 'mulher',
    cliente: souCliente ? meuNome : m['cliente'] as String? ?? '',
    clienteFeminina: m['cliente_genero'] == 'mulher',
    valorServico: ((m['valor_centavos'] as num?) ?? 0) / 100,
    descricao: m['descricao'] as String? ?? '',
    fotos: [
      if (fotos is List)
        for (final f in fotos)
          if (_quando(f) case final t?) FotoProva(tiradaEm: t),
    ],
    pedidoEm: pedidoEm,
    retido: m['retido'] == true,
    situacao: _situacao(m['situacao']),
    motivo: m['motivo'] as String?,
    falha: _falha(m['falha']),
    contouFalta: m['contou_falta'] != false,
    aceitoEm: _quando(m['aceito_em']),
    dinheiroPedidoEm: _quando(m['dinheiro_pedido_em']),
    explicacao: m['explicacao'] as String?,
    mediacaoDesde: _quando(m['mediacao_desde']),
    decididoEm: _quando(m['decidido_em']),
    horarios: [
      if (horarios is List)
        for (final h in horarios)
          if (h is Map)
            if ((_dia(h['dia']), _periodo(h['periodo'])) case (
              final d?,
              final p?,
            ))
              OpcaoHorario(d, p),
    ],
    urgente: m['urgente'] == true,
    marcadoPara: _quando(m['marcado_para']),
    remarcouCliente: m['remarcou_cliente'] == true,
    remarcouProfissional: m['remarcou_profissional'] == true,
    remarcacao: remDia != null && remPeriodo != null
        ? Remarcacao(
            doCliente: rem is Map && rem['do_cliente'] == true,
            dia: remDia,
            periodo: remPeriodo,
          )
        : null,
    historico: [
      if (historico is List)
        for (final t in historico)
          if (t is String) t,
    ],
  );
}
