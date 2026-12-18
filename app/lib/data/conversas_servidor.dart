import 'dart:async';

import 'conexao.dart';
import 'conta.dart';
import 'anexo_chat.dart';
import 'conversa_servidor.dart';
import 'foto_perfil.dart';
import 'conversas.dart';
import 'conversas_profissional.dart';
import 'guardado/guardados.dart';
import 'login.dart';
import 'pedido_servidor.dart' show pedidoAcompanhado;
import 'avaliacoes_servidor.dart' show carregarServicos;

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
  void ler(String id) {
    if (!_noServidor) return;
    login
        .chamarFuncao('ler_conversa', {'p_conversa': id})
        .then((_) {}, onError: (_) {});
  }

  ConversasRepo.aoLer = ler;
  ConversasProfissionalRepo.aoLer = ler;
  ConversasProfissionalRepo.aoMudarSituacao = () =>
      carregarServicos().catchError((Object _) {}).ignore();
  _consulta?.cancel();
  _consulta = Timer.periodic(intervaloConversas, (_) => carregarConversas());
}

String? _ultimo;

/// Ao entrar, ao abrir o app e a cada [intervaloConversas].
Future<void> carregarConversas() async {
  if (!_noServidor) return;
  try {
    final j = await login.chamarFuncao('minhas_conversas');
    conexao.chegou();
    // #168: o servidor disse quais pedidos a pessoa tem.
    if (j is List) guardados.chegou('andamento');
    if (j is! List) return;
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
void aplicarConversas(List j) {
  final lista = [
    for (final m in j)
      if (m is Map) ?conversaDoServidor(m),
  ];
  conversas.doServidor([
    for (final c in lista)
      if (c.souCliente) c,
  ], pedidoAoVivo: pedidoAcompanhado);
  conversasProfissional.doServidor([
    for (final c in lista)
      if (!c.souCliente) c,
  ], pedidoAoVivo: pedidoAcompanhado);
}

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
    mensagens: [
      if (mensagens is List)
        for (final x in mensagens)
          if (x is Map && x['texto'] is String)
            if (_quando(x['criada_em']) case final em?)
              (AnexoChat.textoDe(x), x['minha'] == true, em),
    ],
  );
}
