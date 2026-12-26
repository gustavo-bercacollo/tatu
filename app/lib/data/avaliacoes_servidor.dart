import 'dart:async';

import '../shared/formatadores.dart';
import '../features/cliente/mensagens/cartao_valor.dart' show horaMinuto;
import 'avaliacoes.dart';
import 'avaliacoes_de_clientes.dart';
import 'avaliacoes_profissional.dart';
import 'conta.dart';
import 'login.dart';
import 'pedidos.dart';
import 'fim_atendimento.dart';
import 'foto_perfil.dart';
import 'ganhos.dart';
import 'trabalho_distancia.dart' show ArquivoDistancia;
import 'profissional.dart';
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
    await Future.wait([
      carregarAvaliacoes(),
      carregarHistorico(),
      carregarServicos(),
    ]);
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
          foto: FotoPerfil.de(a['foto']),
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

/// O histórico do profissional (Atividade → Concluídos e Ganhos).
Future<void> carregarServicos() async {
  if (!_noServidor) return;
  final j = await login.chamarFuncao('meus_servicos');
  if (j is! List) return;
  aplicarServicos(j);
  guardados.chegou('servicos', j);
}

/// `meus_servicos` (do servidor ou guardado) nas telas.
void aplicarServicos(List j, {DateTime? agora}) => ganhos.doServidor([
  for (final p in j)
    if (p is Map) servicoFeitoDoServidor(p, agora ?? DateTime.now()),
]);

/// Um item de `meus_servicos` (RN-324).
ServicoFeito servicoFeitoDoServidor(Map p, DateTime agora) {
  final mulher = p['genero'] == 'mulher';
  final cliente = p['cliente'] as String? ?? '';
  final cancelado = p['situacao'] == 'cancelado';
  final meu = p['cancelado_por'] == 'profissional';
  DateTime? hora(String chave) => p[chave] == null ? null : _data(p[chave]);
  double reaisDe(String chave) => ((p[chave] as num?) ?? 0) / 100;
  // RN-104: o que o suporte devolveu ao cliente sai do valor.
  final devolvido = cancelado ? 0.0 : reaisDe('devolvido_centavos');
  final combinado =
      reaisDe('visita_centavos') + reaisDe('servico_centavos') - devolvido;
  // RN-103: à distância, o sinal ficou com ele.
  final sinal = cancelado ? reaisDe('sinal_pago_centavos') : 0.0;
  final soSinal = sinal > 0;
  final deslocamento = reaisDe('deslocamento_centavos');
  // #335: encerrou sem concluir. Só a visita vale como recebimento (com a
  // taxa do Tatu, RN-35).
  final fim = FimAtendimento.de(p['encerramento']);
  final visita = reaisDe('visita_cobrada_centavos');
  final soVisita = fim == FimAtendimento.soVisita;
  final iniciado = hora('iniciado_em');
  final feito = hora('profissional_concluiu_em');
  final em =
      hora('concluido_em') ??
      hora('cancelado_em') ??
      feito ??
      _data(p['criado_em']);
  final repassado = hora('repassado_em');
  return ServicoFeito(
    cliente,
    profissaoNoGenero(
      p['profissao'] as String? ?? '',
      feminino: profissional.feminino,
    ),
    _diaEHora(em, agora),
    soVisita
        ? visita * (1 - taxaTatu)
        : soSinal
        ? sinal * (1 - taxaTatu)
        : cancelado
        ? deslocamento
        : combinado * (1 - taxaTatu),
    soVisita || soSinal
        ? SituacaoGanho.pago
        : cancelado
        ? (deslocamento > 0
              ? SituacaoGanho.deslocamento
              : SituacaoGanho.cancelado)
        : p['situacao'] == 'concluido'
        ? SituacaoGanho.pago
        : SituacaoGanho.aguardando,
    id: p['id'] as String?,
    em: em,
    foto: FotoPerfil.de(p['foto']),
    mes: em.year == agora.year
        ? nomesDosMeses[em.month - 1]
        : '${nomesDosMeses[em.month - 1]} de ${em.year}',
    combinado: soVisita
        ? visita
        : soSinal
        ? sinal
        : combinado,
    soVisita: soVisita,
    soSinal: soSinal,
    km: (p['deslocamento_km'] as num?)?.toDouble(),
    pix: repassado == null ? null : dataCurta(repassado),
    // Sem serviço não há avaliação.
    avaliado: soVisita || soSinal || p['avaliei'] == true,
    feminino: mulher,
    canceladoPorMim: cancelado && meu && fim != FimAtendimento.naoApareceu,
    etapas: [
      EtapaFeita('Chamado aceito', _data(p['criado_em'])),
      if (hora('valor_confirmado_em') case final v?)
        EtapaFeita(
          'Valor combinado · ${reaisInteiros(combinado + devolvido)}',
          v,
        ),
      if (cancelado && hora('saiu_em') != null)
        EtapaFeita('Saiu para o endereço', hora('saiu_em')!),
      if (!cancelado && feito != null)
        EtapaFeita(
          iniciado == null
              ? 'Serviço feito'
              : 'Serviço feito · '
                    '${duracaoTrabalho(feito.difference(iniciado).inMinutes)}',
          feito,
        ),
      if (cancelado)
        EtapaFeita(switch (fim) {
          FimAtendimento.soVisita => 'Você encerrou · só a visita',
          FimAtendimento.naoApareceu =>
            '${mulher ? 'A' : 'O'} $cliente não apareceu',
          FimAtendimento.longe => 'Você ficou longe do endereço',
          null when meu => 'Você cancelou',
          null when p['cancelado_por'] == 'tatu' => 'O Tatu encerrou o pedido',
          null => '${mulher ? 'A' : 'O'} $cliente cancelou',
        }, em)
      else if (hora('concluido_em') case final c?)
        EtapaFeita(
          devolvido > 0
              ? 'O suporte devolveu ${reaisInteiros(devolvido)} ao cliente'
              : 'Cliente confirmou e pagou',
          c,
        ),
    ],
  );
}

/// "hoje, 11:20", "ontem, 11:20", "02 nov, 11:20".
String _diaEHora(DateTime d, DateTime agora) {
  final dias = DateTime.utc(
    agora.year,
    agora.month,
    agora.day,
  ).difference(DateTime.utc(d.year, d.month, d.day)).inDays;
  final dia = switch (dias) {
    0 => 'hoje',
    1 => 'ontem',
    _ => dataCurta(d),
  };
  return '$dia, ${horaMinuto(d)}';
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
  final combinado = visita + ((p['servico_centavos'] as num?) ?? 0) / 100;
  // RN-104: o que o suporte devolveu sai do total.
  final devolvido = cancelado
      ? 0.0
      : ((p['devolvido_centavos'] as num?) ?? 0) / 100;
  final total = combinado - devolvido;
  final a = p['avaliacao'];
  final avaliadaEm = a is Map ? _data(a['criada_em']) : null;
  String dois(int n) => n.toString().padLeft(2, '0');
  DateTime? quando(String chave) => p[chave] == null ? null : _data(p[chave]);
  final deslocamento = ((p['deslocamento_centavos'] as num?) ?? 0) / 100;
  // RN-322/RN-323: "O que aconteceu" com as horas que o servidor tem.
  final iniciado = quando('iniciado_em');
  final feito = quando('profissional_concluiu_em');
  final quem =
      '${feminino ? 'A' : 'O'} '
      '${(p['profissional'] as String? ?? '').split(' ').first}';
  final etapas = <EtapaFeita>[
    EtapaFeita('Pedido feito', _data(p['criado_em'])),
    if (quando('valor_confirmado_em') case final em?)
      EtapaFeita('Valor combinado · ${reaisInteiros(combinado)}', em),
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
      EtapaFeita(switch (FimAtendimento.de(p['encerramento'])) {
        FimAtendimento.soVisita => '$quem encerrou · só a visita',
        FimAtendimento.naoApareceu => 'Você não estava no local',
        FimAtendimento.longe => '$quem teve um imprevisto',
        null when p['cancelado_por'] == 'profissional' => '$quem cancelou',
        null when p['cancelado_por'] == 'tatu' => 'O Tatu encerrou o pedido',
        null => 'Você cancelou',
      }, quando('cancelado_em')!),
    if (!cancelado && quando('concluido_em') != null)
      EtapaFeita(
        devolvido > 0
            ? 'O suporte devolveu ${reaisInteiros(devolvido)}'
            : 'Você confirmou e pagou',
        quando('concluido_em')!,
      ),
  ];
  return PedidoConcluido(
    idServidor: p['id'] as String?,
    servico: servico,
    profissao: profissaoNoGenero(servico, feminino: feminino),
    profissional: p['profissional'] as String? ?? '',
    mulher: feminino,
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
    visitaCobrada: ((p['visita_cobrada_centavos'] as num?) ?? 0) / 100,
    sinalPago: ((p['sinal_pago_centavos'] as num?) ?? 0) / 100,
    devolvido: devolvido,
    entregas: [
      for (final e in p['entregas'] as List? ?? const [])
        ?ArquivoDistancia.de(e),
    ],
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
    foto: FotoPerfil.de(a['foto']),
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
String profissaoNoGenero(String servico, {required bool feminino}) => !feminino
    ? servico
    : servico.endsWith('or')
    ? '${servico}a'
    : switch (servico) {
        'Montador de móveis' => 'Montadora de móveis',
        'Designer gráfico' => 'Designer gráfica',
        'Professor particular' => 'Professora particular',
        _ => servico,
      };
