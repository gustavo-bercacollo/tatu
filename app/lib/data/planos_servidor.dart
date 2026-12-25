import 'dart:async';
import 'dart:typed_data';

import '../core/localizacao.dart';
import '../core/localizacao_fundo.dart';
import 'arquivos_servidor.dart';
import 'avaliacoes_servidor.dart' show carregarHistorico;
import 'conta.dart';
import 'conversas.dart';
import 'login.dart';
import 'pedidos.dart';
import 'plano_fixo.dart';

/// Issues #92 e #93 (partes 1 e 2 da #84): o plano fixo pelo servidor
/// (`20261208000002_plano_fixo_negociacao.sql` e
/// `20261208000003_plano_fixo_agenda.sql`), entre dois celulares de
/// verdade: pedir o plano, valor por visita, pedir outro, aceitar,
/// recusar, confirmar (RN-144, RN-210, RN-238); visitas marcadas pelo
/// servidor, "Não vou nesta semana", pausar e cancelar, e o período que
/// fecha sozinho (RN-146 a RN-148, RN-242).
///
/// Sem Realtime por enquanto (como o pedido): o app consulta os planos a
/// cada [intervaloPlanos].

/// A pessoa entrou pelo servidor (fora dos testes e do modo duas telas).
bool get _noServidor => login.ativo && conta.pessoaId != null;

/// Consulta dos planos (o profissional fica sabendo de um pedido novo e
/// cada lado vê a resposta do outro).
Duration intervaloPlanos = const Duration(seconds: 6);

Timer? _consulta;

/// Ações a caminho do servidor: enquanto houver, a consulta não apaga o
/// que este aparelho acabou de fazer.
int _enviando = 0;

/// Pedidos de plano feitos agora, esperando o id do servidor.
final _criando = <PlanoFixo, Future<String?>>{};

/// O servidor não aceitou o pedido do plano (o plano some do aparelho):
/// a tela avisa o cliente com [mensagem]. Ligado pelo app de verdade.
void Function(PlanoFixo plano, String mensagem)? aoRecusarPedidoPlano;

/// Sem serviço concluído com a pessoa, o servidor não aceita o plano.
const semServicoParaPlano =
    'O plano fixo começa de um serviço concluído com esta pessoa.';

/// Liga o envio de cada ação e a consulta periódica (app de verdade).
void ligarPlanosNoServidor() {
  PlanosFixosRepo.aoMudar = (acao, p, [v]) => _enviar(acao, p, v).ignore();
  planosFixos
    ..removeListener(posicaoDaVisita.conferir)
    ..addListener(posicaoDaVisita.conferir);
  _consulta?.cancel();
  _consulta = Timer.periodic(intervaloPlanos, (_) => carregarPlanos());
}

Future<void> _enviar(String acao, PlanoFixo p, VisitaPlano? v) async {
  if (!_noServidor) return;
  _enviando++;
  try {
    if (acao == 'pedir') {
      final f = _pedir(p);
      _criando[p] = f;
      String? motivo;
      try {
        p.idServidor = await f;
      } on ErroLogin catch (e) {
        motivo = e.mensagem;
      } finally {
        _criando.remove(p);
      }
      // Recusado (ex.: RN-238, proposta recente) ou sem internet: o pedido
      // não vale e o cliente fica sabendo (antes ficava "aguardando o
      // valor" só neste aparelho, e o profissional nunca recebia).
      if (p.idServidor == null) {
        planosFixos.descartar(p);
        aoRecusarPedidoPlano?.call(p, motivo ?? semServicoParaPlano);
      }
      return;
    }
    final id = p.idServidor ?? await _criando[p];
    if (id == null) return;
    final centavos = ((p.negociacao.valor ?? 0) * 100).round();
    final (funcao, dados) = switch (acao) {
      'enviar_valor' => ('enviar_valor_plano', {'p_centavos': centavos}),
      'pedir_outro' => ('pedir_outro_valor_plano', {'p_centavos': centavos}),
      'aceitar_do_cliente' => (
        'aceitar_valor_do_cliente_plano',
        <String, Object?>{},
      ),
      'recusar' => ('recusar_valor_plano', <String, Object?>{}),
      'confirmar' => ('confirmar_plano', {'p_cartao': p.cartao ?? ''}),
      'cancelar' => ('cancelar_plano', <String, Object?>{}),
      'pausar' => ('pausar_plano', <String, Object?>{}),
      _ => ('', <String, Object?>{}),
    };
    if (acao == 'nao_vou') {
      final visita = v?.idServidor;
      if (visita != null) {
        await login.chamarFuncao('nao_vou_visita', {'p_visita': visita});
      }
    } else if (funcao.isNotEmpty) {
      await login.chamarFuncao(funcao, {'p_plano': id, ...dados});
    }
  } on ErroLogin {
    // Sem internet ou recusado pelo servidor: a próxima consulta traz o
    // que vale.
  } finally {
    _enviando--;
  }
  await carregarPlanos();
}

/// O plano nasce de um serviço concluído com o profissional: o mais
/// recente do histórico (cancelados não valem). Sem nenhum ainda (o
/// histórico não chegou), lê o histórico de novo e, por fim, usa o pedido
/// da conversa com a pessoa.
Future<String?> _pedir(PlanoFixo p) async {
  String? doHistorico() => pedidos.concluidos
      .where(
        (c) =>
            c.profissional == p.profissional &&
            c.idServidor != null &&
            !c.cancelado,
      )
      .firstOrNull
      ?.idServidor;
  var pedido = doHistorico();
  if (pedido == null) {
    try {
      await carregarHistorico();
    } on ErroLogin {
      // Sem internet: tenta pela conversa.
    }
    pedido = doHistorico();
  }
  pedido ??= conversas.conversas
      .where((c) => c.nome == p.profissional && c.idPedido != null)
      .firstOrNull
      ?.idPedido;
  if (pedido == null) return null;
  final Object? j;
  try {
    j = await login.chamarFuncao('pedir_plano', {
      'p_pedido': pedido,
      'p_frequencia': p.frequencia.name,
      'p_visitas_por_semana': p.visitasPorSemana,
      'p_dias': p.dias,
      'p_horario': p.horario,
    });
  } on ErroLogin catch (e) {
    // "Este pedido não está mais disponível" não diz nada aqui.
    if (e.mensagem == mensagensDoServidor['pedido_nao_encontrado']) {
      throw const ErroLogin(semServicoParaPlano);
    }
    rethrow;
  }
  return j is String ? j : null;
}

/// #147: um passo do dia da visita. Só anda depois que o servidor aceita
/// (o cliente recebe o aviso por ele); recusado ou sem internet, lança o
/// [ErroLogin] com o texto para a tela. Falso = código errado. Ao concluir,
/// [foto] é a do serviço pronto (RN-40).
Future<bool> agirNaVisita(
  VisitaPlano v,
  PassoVisita passo, {
  String? codigo,
  Uint8List? foto,
}) async {
  final id = v.idServidor;
  if (id == null) throw const ErroSemConexao();
  _enviando++;
  final Object? r;
  try {
    if (passo == PassoVisita.ninguemAtende) await _conferirPorta(id);
    r = await login.chamarFuncao('agir_na_visita', {
      'p_visita': id,
      'p_acao': passo.noServidor,
      'p_codigo': ?codigo,
      if (foto != null) 'p_foto': await _enviarFoto(id, foto),
    });
  } finally {
    _enviando--;
  }
  if (r == 'errado' || r == 'bloqueado') {
    planosFixos.codigoErrado(v, bloqueou: r == 'bloqueado');
    return false;
  }
  planosFixos.passoDaVisita(v, passo);
  carregarPlanos().ignore();
  return true;
}

/// O que já subiu não sobe de novo quando a pessoa tenta outra vez.
final _fotosEnviadas = Expando<String>();

Future<String> _enviarFoto(String visita, Uint8List foto) async {
  if (_fotosEnviadas[foto] case final pronta?) return pronta;
  final caminho = '$visita/${nomeNovo(foto)}';
  await arquivos?.enviar('visitas', caminho, foto, tipo: tipoDaImagem(foto));
  return _fotosEnviadas[foto] = caminho;
}

/// RN-253: "Ninguém atende" só vale perto do endereço. Quem confere é o
/// servidor, pela posição de agora; sem GPS, vale a última.
Future<void> _conferirPorta(String visita) async {
  final g = await pegarPosicao();
  if (g == null) return;
  await login.chamarFuncao('enviar_posicao_visita', {
    'p_visita': visita,
    'p_lat': g.lat,
    'p_lng': g.lng,
  });
}

/// #147 · RN-165: a caminho da visita, a posição do profissional vai para o
/// servidor, que devolve ao cliente só os minutos que faltam.
class PosicaoDaVisita {
  static Duration intervalo = const Duration(seconds: 15);

  VisitaPlano? _visita;
  Timer? _relogio;
  double? _metros;

  /// Metros até o endereço (nulo = ainda não se sabe).
  double? metrosDe(VisitaPlano v) => identical(v, _visita) ? _metros : null;

  /// Liga ou desliga conforme a visita (a cada mudança dos planos).
  void conferir() {
    final v = !_noServidor
        ? null
        : [
            for (final p in planosFixos.planos)
              if (!p.souCliente)
                for (final v in p.visitas)
                  if (v.situacao == SituacaoVisita.aCaminho && !v.naPorta) v,
          ].firstOrNull;
    if (identical(v, _visita)) return;
    final antes = _visita;
    _relogio?.cancel();
    _relogio = null;
    _metros = null;
    _visita = v;
    if (antes != null) localizacaoFundo.desligarCaminho();
    if (v == null) return;
    Future<void> ler() async {
      final g = await pegarPosicao();
      if (g != null) await _mandar(v, g);
    }

    final relogio = _relogio = Timer.periodic(intervalo, (_) => ler().ignore());
    // A escuta com a tela apagada começa depois da 1ª leitura: é ela que
    // resolve a permissão.
    ler().whenComplete(() {
      if (_relogio != relogio) return;
      localizacaoFundo.ligarCaminho((g) => _mandar(v, g).ignore());
    }).ignore();
  }

  Future<void> _mandar(VisitaPlano v, Posicao g) async {
    if (!identical(v, _visita)) return;
    try {
      final m = await login.chamarFuncao('enviar_posicao_visita', {
        'p_visita': v.idServidor,
        'p_lat': g.lat,
        'p_lng': g.lng,
      });
      if (identical(v, _visita) && m is num) _metros = m.toDouble();
    } on ErroLogin {
      // Sem internet agora: vai na próxima.
    }
  }
}

final posicaoDaVisita = PosicaoDaVisita();

String? _ultimo;

/// Ao entrar, ao abrir o app e a cada [intervalo]: os planos da conta.
Future<void> carregarPlanos() async {
  if (!_noServidor || _enviando > 0) return;
  try {
    final j = await login.chamarFuncao('meus_planos');
    if (j is! List || _enviando > 0) return;
    // Nada mudou desde a última consulta: não redesenha as telas.
    final assinatura = '${conta.pessoaId}$j';
    // Saiu e entrou na mesma conta: os planos foram esquecidos, lê de novo.
    if (assinatura == _ultimo && (j.isEmpty || planosFixos.planos.isNotEmpty)) {
      return;
    }
    _ultimo = assinatura;
    planosFixos.doServidor([
      for (final m in j)
        if (m is Map) ?planoDoServidor(m, meuNome: conta.nomeCompleto),
    ]);
  } on ErroLogin {
    // Sem internet: tenta na próxima.
  }
}

/// Uma linha de `meus_planos` (nula se vier estranha). O cliente se vê
/// pelo próprio nome completo ([meuNome]); o profissional vê o primeiro
/// nome do cliente, como no chat dele.
PlanoServidor? planoDoServidor(Map m, {required String meuNome}) {
  try {
    DateTime? data(String k) =>
        m[k] is String ? DateTime.parse(m[k] as String).toLocal() : null;
    final souCliente = m['sou_cliente'] == true;
    final proximo = m['no_proximo_periodo'];
    final centavos = m['valor_centavos'];
    return PlanoServidor(
      id: m['id'] as String,
      cliente: souCliente ? meuNome : m['cliente'] as String? ?? '',
      profissional: m['profissional'] as String? ?? '',
      feminino: m['profissional_genero'] == 'mulher',
      clienteFeminina: m['cliente_genero'] == 'mulher',
      endereco: m['endereco'] as String? ?? '',
      souCliente: souCliente,
      complemento: _local(m, 'complemento'),
      cidade: _local(m, 'cidade'),
      profissao: m['profissao'] as String? ?? '',
      frequencia: FrequenciaPlano.values.byName(m['frequencia'] as String),
      visitasPorSemana: (m['visitas_por_semana'] as num).toInt(),
      dias: [for (final d in m['dias'] as List) (d as num).toInt()],
      horario: m['horario'] as String,
      status: StatusPlano.values.byName(m['status'] as String),
      valorPorVisita: centavos is num ? centavos / 100 : null,
      recusada: m['recusada'] == true,
      semAcordoEm: data('sem_acordo_em'),
      cartao: m['cartao'] as String?,
      aceitouTermosEm: data('aceitou_termos_em'),
      ativadoEm: data('ativado_em'),
      encerradoEm: data('encerrado_em'),
      inicioPeriodo: data('inicio_periodo'),
      noProximoPeriodo: proximo is String
          ? StatusPlano.values.byName(proximo)
          : null,
      pausadoEm: data('pausado_em'),
      avisoFimPausa: m['aviso_fim_pausa'] == true,
      semanasSemVisita: (m['semanas_sem_visita'] as num?)?.toInt() ?? 0,
      ultimoNaoVou: data('ultimo_nao_vou'),
      visitas: m['visitas'] is List
          ? [
              for (final v in m['visitas'] as List)
                if (v is Map) _visita(v),
            ]
          : null,
      cobrancas: m['cobrancas'] is List
          ? [
              for (final k in m['cobrancas'] as List)
                if (k is Map) _cobranca(k),
            ]
          : null,
      propostas: [
        for (final x in m['propostas'] as List? ?? const [])
          if (x is Map)
            PropostaPlano(
              (x['centavos'] as num) / 100,
              doCliente: x['do_cliente'] == true,
              aceite: x['aceite'] == true,
            ),
      ],
    );
  } on Object {
    return null;
  }
}

String _local(Map m, String campo) =>
    m['local'] is Map ? (m['local'] as Map)[campo] as String? ?? '' : '';

VisitaPlano _visita(Map v) {
  DateTime? data(String k) =>
      v[k] is String ? DateTime.parse(v[k] as String).toLocal() : null;
  return VisitaPlano(data('dia')!, idServidor: v['id'] as String)
    ..situacao = _situacao(v['situacao'] as String)
    ..chegaEm = data('chega_em')
    ..chegouEm = data('chegou_em')
    ..iniciadoEm = data('iniciado_em')
    ..codigo = v['codigo'] as String?
    ..codigoErros = (v['codigo_erros'] as num?)?.toInt() ?? 0
    ..cobrado = _reais(v['cobrado_centavos'])
    ..ausente = v['ausente'] == true;
}

double? _reais(Object? centavos) => centavos is num ? centavos / 100 : null;

/// 'a_caminho' → [SituacaoVisita.aCaminho].
SituacaoVisita _situacao(String s) => switch (s) {
  'a_caminho' => SituacaoVisita.aCaminho,
  'em_servico' => SituacaoVisita.emServico,
  'nao_vai' => SituacaoVisita.naoVai,
  'sem_pagamento' => SituacaoVisita.semPagamento,
  _ => SituacaoVisita.values.byName(s),
};

/// RN-146/RN-233: um período fechado (valores ainda simulados, #89).
CobrancaPlano _cobranca(Map k) {
  final total = ((k['total_centavos'] as num?) ?? 0) / 100;
  return CobrancaPlano(
    visitasFeitas: (k['visitas_feitas'] as num?)?.toInt() ?? 0,
    total: total,
    comissao: ((k['comissao_centavos'] as num?) ?? 0) / 100,
    visitas: [
      for (final v in k['visitas'] as List? ?? const [])
        if (v is Map)
          VisitaCobrada(
            DateTime.parse(v['dia'] as String).toLocal(),
            valor: _reais(v['centavos']),
            deslocamento: v['deslocamento'] == true,
          ),
    ],
  );
}
