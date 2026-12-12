import 'dart:async';

import '../shared/formatadores.dart';
import 'avaliacoes.dart';
import 'avaliacoes_de_clientes.dart';
import 'avaliacoes_profissional.dart';
import 'conta.dart';
import 'login.dart';
import 'pedidos.dart';
import 'foto_perfil.dart';
import 'guardado/guardados.dart';

/// Fase 6: avaliações e histórico do cliente pelo servidor (Supabase).
///
/// RN-41/RN-236: os dois se avaliam ao concluir; o cliente edita a dele
/// por 7 dias. RN-48/RN-241: o profissional contesta uma vez. RN-249: só
/// contam (e aparecem) as avaliações de atendimento com código na porta.
/// As regras ficam no banco (`20261205000009_avaliacoes.sql`).

/// A pessoa entrou pelo servidor (fora dos testes e do modo duas telas).
bool get _noServidor => login.ativo && conta.pessoaId != null;

/// Espera antes da 2ª tentativa (a confirmação da conclusão pode ainda
/// estar a caminho do servidor). Zero nos testes.
Duration esperaNovaTentativa = const Duration(milliseconds: 1500);

/// RN-41: manda (ou troca) a avaliação do pedido. Nulo = foi; senão, o
/// texto do erro para a tela.
Future<String?> avaliarNoServidor(
  String pedido, {
  required int nota,
  List<String> elogios = const [],
  String comentario = '',
}) async {
  final dados = {
    'p_pedido': pedido,
    'p_nota': nota,
    'p_elogios': elogios,
    'p_comentario': comentario,
  };
  try {
    await login.chamarFuncao('avaliar', dados);
  } on ErroLogin {
    // Tenta mais uma vez: "Sim, confirmar" pode não ter chegado ainda.
    await Future<void>.delayed(esperaNovaTentativa);
    try {
      await login.chamarFuncao('avaliar', dados);
    } on ErroLogin catch (e) {
      return e.mensagem;
    }
  }
  carregarAvaliacoes().ignore();
  return null;
}

/// RN-48: o profissional contesta uma avaliação recebida. Nulo = foi.
Future<String?> contestarNoServidor(
  String avaliacao, {
  required String motivo,
  String relato = '',
}) async {
  try {
    await login.chamarFuncao('contestar_avaliacao', {
      'p_avaliacao': avaliacao,
      'p_motivo': motivo,
      'p_relato': relato,
    });
    return null;
  } on ErroLogin catch (e) {
    return e.mensagem;
  }
}

/// Ao entrar ou abrir o app: avaliações e histórico do servidor. Sem
/// internet, fica como está (tenta de novo na próxima vez).
Future<void> carregarFase6() async {
  if (!_noServidor) return;
  try {
    await Future.wait([carregarAvaliacoes(), carregarHistorico()]);
  } on ErroLogin {
    // segue
  }
}

/// As avaliações que a pessoa recebeu e fez, nos dois modos.
Future<void> carregarAvaliacoes() async {
  if (!_noServidor) return;
  final j = await login.chamarFuncao('minhas_avaliacoes');
  if (j is! Map) return;
  lerAvaliacoes(j, agora: DateTime.now());
  guardados.chegou('avaliacoes');
}

/// Distribui o JSON de `minhas_avaliacoes` pelos repositórios: como
/// cliente (Perfil → Avaliações) e como profissional (Minhas avaliações).
void lerAvaliacoes(Map j, {required DateTime agora}) {
  final recebidas = [for (final a in j['recebidas'] as List? ?? []) a as Map];
  final enviadas = [for (final a in j['enviadas'] as List? ?? []) a as Map];
  bool doCliente(Map a) => a['papel'] == 'cliente';

  avaliacoes.doServidor(
    recebidas: [
      for (final a in recebidas.where(doCliente)) _avaliacao(a, agora),
    ],
    enviadas: [for (final a in enviadas.where(doCliente)) _avaliacao(a, agora)],
  );
  final comoProfissional = recebidas.where((a) => !doCliente(a)).toList();
  final contagem = <String, int>{};
  for (final a in comoProfissional) {
    for (final t in _textos(a['elogios'])) {
      contagem[t] = (contagem[t] ?? 0) + 1;
    }
  }
  avaliacoesProfissional.doServidor(
    [
      for (final a in comoProfissional)
        AvaliacaoDeCliente(
          id: a['id'] as String?,
          cliente: a['nome'] as String? ?? '',
          servico: _servico(a),
          nota: (a['nota'] as num).toInt(),
          data: dataCurta(_data(a['criada_em'])),
          comentario: a['comentario'] as String? ?? '',
          contestada: a['contestada'] == true,
          criadaEm: _data(a['criada_em']),
        ),
    ],
    agora: agora,
    // Os 2 elogios mais citados, com a contagem.
    elogios:
        (contagem.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
            .take(2)
            .map((e) => (e.key, e.value))
            .toList(),
  );
  avaliacoesDeClientes.doServidor([
    for (final a in enviadas.where((a) => !doCliente(a)))
      AvaliacaoDoCliente(
        cliente: a['nome'] as String? ?? '',
        nota: (a['nota'] as num).toInt(),
        elogios: _textos(a['elogios']),
        comentario: a['comentario'] as String? ?? '',
      ),
  ]);
}

/// O histórico do cliente (Atividade → Concluídos).
Future<void> carregarHistorico() async {
  if (!_noServidor) return;
  final j = await login.chamarFuncao('meus_pedidos_concluidos');
  if (j is! List) return;
  aplicarHistorico(j);
  // RN-355: os cards de Concluídos ficam guardados.
  guardados.chegou('concluidos', j);
}

/// `meus_pedidos_concluidos` (do servidor ou guardado) na Atividade.
void aplicarHistorico(List j) {
  pedidos.concluidosDoServidor([
    for (final p in j)
      if (p is Map) pedidoConcluidoDoServidor(p),
  ]);
}

/// Um item de `meus_pedidos_concluidos` como o card de Concluídos.
PedidoConcluido pedidoConcluidoDoServidor(Map p) {
  final feminino = p['genero'] == 'mulher';
  final servico = p['profissao'] as String? ?? '';
  final cancelado = p['cancelado'] == true;
  final concluido = _data(
    p['concluido_em'] ?? p['cancelado_em'] ?? p['criado_em'],
  );
  final visita = ((p['visita_centavos'] as num?) ?? 0) / 100;
  final total = visita + ((p['servico_centavos'] as num?) ?? 0) / 100;
  final a = p['avaliacao'];
  final avaliadaEm = a is Map ? _data(a['criada_em']) : null;
  String dois(int n) => n.toString().padLeft(2, '0');
  DateTime? quando(String chave) => p[chave] == null ? null : _data(p[chave]);
  final deslocamento = ((p['deslocamento_centavos'] as num?) ?? 0) / 100;
  // RN-322/RN-323: "O que aconteceu" com as horas que o servidor tem.
  final iniciado = quando('iniciado_em');
  final feito = quando('profissional_concluiu_em');
  final etapas = <EtapaFeita>[
    EtapaFeita('Pedido feito', _data(p['criado_em'])),
    if (quando('valor_confirmado_em') case final em?)
      EtapaFeita('Valor combinado · ${reaisInteiros(total)}', em),
    if (cancelado && quando('saiu_em') != null)
      EtapaFeita('Saiu para o endereço', quando('saiu_em')!),
    if (!cancelado && feito != null)
      EtapaFeita(
        iniciado == null
            ? 'Serviço feito'
            : 'Serviço feito · '
                  '${duracaoTrabalho(feito.difference(iniciado).inMinutes)}',
        feito,
      ),
    if (cancelado && quando('cancelado_em') != null)
      EtapaFeita('Você cancelou', quando('cancelado_em')!),
    if (!cancelado && quando('concluido_em') != null)
      EtapaFeita('Você confirmou e pagou', quando('concluido_em')!),
  ];
  return PedidoConcluido(
    idServidor: p['id'] as String?,
    servico: servico,
    profissao: profissaoNoGenero(servico, feminino: feminino),
    profissional: p['profissional'] as String? ?? '',
    // RN-05: foto ou avatar do profissional (nulo = iniciais).
    foto: FotoPerfil.de(p['foto']),
    descricao: p['descricao'] as String? ?? '',
    endereco: p['modo'] == 'distancia'
        ? 'À distância'
        : (p['rua'] as String?) ?? (p['bairro'] as String? ?? ''),
    // Pagamento pelo app ainda sem servidor (fase de pagamentos).
    pagamento: '',
    valor: total > 0 ? reais(total) : '',
    dia: dataCurta(concluido),
    hora: '${dois(concluido.hour)}:${dois(concluido.minute)}',
    mes: nomesDosMeses[concluido.month - 1],
    ano: '${concluido.year}',
    numero: '#TT-${(p['id'] as String? ?? '').split('-').first.toUpperCase()}',
    minhaAvaliacao: a is Map
        ? AvaliacaoEnviada(
            nota: (a['nota'] as num).toInt(),
            tags: _textos(a['elogios']),
            comentario: a['comentario'] as String? ?? '',
          )
        : null,
    // RN-41: o cliente edita por 7 dias.
    editavelAte: avaliadaEm == null
        ? null
        : dataCurta(avaliadaEm.add(const Duration(days: 7))),
    concluidoEm: cancelado ? null : concluido,
    valorServico: total - visita,
    cancelado: cancelado,
    deslocamento: deslocamento,
    kmDeslocamento: (p['deslocamento_km'] as num?)?.toDouble(),
    etapas: etapas,
  );
}

Avaliacao _avaliacao(Map a, DateTime agora) {
  final criada = _data(a['criada_em']);
  final comentario = a['comentario'] as String? ?? '';
  String dois(int n) => n.toString().padLeft(2, '0');
  return Avaliacao(
    id: a['id'] as String? ?? '',
    nome: a['nome'] as String? ?? '',
    profissao: profissaoNoGenero(
      a['profissao'] as String? ?? '',
      feminino: a['genero'] == 'mulher',
    ),
    data: dataCurta(criada),
    hora: '${dois(criada.hour)}:${dois(criada.minute)}',
    quando: haQuanto(criada, agora),
    nota: (a['nota'] as num).toInt(),
    comentario: comentario,
    tags: _textos(a['elogios']),
    servico: (a['descricao'] as String?)?.toLowerCase(),
  );
}

/// "Encanadora · Vazamento na pia".
String _servico(Map a) {
  final p = a['profissao'] as String? ?? '';
  final d = a['descricao'] as String? ?? '';
  return [p, d].where((s) => s.isNotEmpty).join(' · ');
}

List<String> _textos(Object? l) => [for (final t in l as List? ?? []) '$t'];

DateTime _data(Object? s) =>
    DateTime.tryParse(s as String? ?? '')?.toLocal() ?? DateTime.now();

const nomesDosMeses = [
  'Janeiro',
  'Fevereiro',
  'Março',
  'Abril',
  'Maio',
  'Junho',
  'Julho',
  'Agosto',
  'Setembro',
  'Outubro',
  'Novembro',
  'Dezembro',
];

/// "04 nov".
String dataCurta(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')} '
    '${nomesDosMeses[d.month - 1].substring(0, 3).toLowerCase()}';

/// "hoje", "há 1 dia", "há 3 dias", "há 2 semanas", "há 3 meses".
String haQuanto(DateTime d, DateTime agora) {
  final dias = agora.difference(d).inDays;
  if (dias < 1) return 'hoje';
  if (dias < 7) return dias == 1 ? 'há 1 dia' : 'há $dias dias';
  if (dias < 30) {
    final s = dias ~/ 7;
    return s == 1 ? 'há 1 semana' : 'há $s semanas';
  }
  final m = dias ~/ 30;
  return m == 1 ? 'há 1 mês' : 'há $m meses';
}

/// "Encanador" → "Encanadora" para profissional mulher.
String profissaoNoGenero(String servico, {required bool feminino}) =>
    feminino && servico.endsWith('or') ? '${servico}a' : servico;
