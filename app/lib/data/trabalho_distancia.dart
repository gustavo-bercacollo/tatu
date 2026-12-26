import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import '../shared/formatadores.dart';
import 'anexo_chat.dart' show nomeSimples;
import 'arquivos_seguros.dart';
import 'arquivos_servidor.dart';
import 'atendimento_profissional.dart';
import 'aviso_mensagem.dart';
import 'conversas.dart';
import 'conversas_profissional.dart';
import 'login.dart';
import 'pedidos.dart' show PedidoAndamento;
import 'regras_distancia.dart';

/// O trabalho à distância como está no servidor (RN-99 a RN-106): sinal,
/// prévias, entregas, ajuste, reembolso e decisão do suporte. Os dois chats
/// desenham a partir daqui; o app nunca decide nada sozinho.

/// Uma prévia ou uma entrega.
@immutable
class ArquivoDistancia {
  const ArquivoDistancia({
    required this.id,
    required this.previa,
    required this.caminho,
    required this.nome,
    required this.bytes,
    required this.enviadoEm,
    this.numero = 0,
    this.expiraEm,
  });

  final String id;
  final bool previa;

  /// 1 ou 2 (zero na prévia).
  final int numero;
  final String caminho;
  final String nome;
  final int bytes;
  final DateTime enviadoEm;

  /// RN-99: só a prévia expira.
  final DateTime? expiraEm;

  bool get expirou => expiraEm != null && !expiraEm!.isAfter(clock.now());

  /// Horas que faltam para a prévia expirar (a que começou conta inteira).
  int get horasQueFaltam => expiraEm == null
      ? 0
      : (expiraEm!.difference(clock.now()).inMinutes / 60).ceil().clamp(0, 24);

  /// "PDF · 2 MB".
  String get detalhe => ArquivoEnviado(nome, mb: bytes / (1024 * 1024)).detalhe;

  static ArquivoDistancia? de(Object? m) {
    if (m is! Map || m['id'] is! String || m['caminho'] is! String) return null;
    final em = _hora(m['enviada_em']);
    if (em == null) return null;
    return ArquivoDistancia(
      id: m['id'] as String,
      previa: m['tipo'] == 'previa',
      numero: (m['numero'] as num?)?.toInt() ?? 0,
      caminho: m['caminho'] as String,
      nome: m['nome'] as String? ?? 'arquivo',
      bytes: (m['bytes'] as num?)?.toInt() ?? 0,
      enviadoEm: em,
      expiraEm: _hora(m['expira_em']),
    );
  }
}

DateTime? _hora(Object? v) =>
    v is String ? DateTime.tryParse(v)?.toLocal() : null;

@immutable
class TrabalhoDistancia {
  const TrabalhoDistancia({
    required this.pedido,
    required this.situacao,
    this.souCliente = true,
    this.total = 0,
    this.sinal = 0,
    this.sinalSituacao = 'sem_sinal',
    this.prazoEm,
    this.ajuste,
    this.reembolsoMotivo,
    this.emAnaliseDesde,
    this.decisao,
    this.devolvido = 0,
    this.aprovadaSozinha = false,
    this.arquivos = const [],
    this.lembrete,
  });

  final String pedido;
  final bool souCliente;

  /// Situação do pedido ('em_servico', 'aguardando_confirmacao',
  /// 'concluido' ou 'cancelado').
  final String situacao;
  final double total;
  final double sinal;
  final String sinalSituacao;

  /// RN-105: até quando a 1ª entrega precisa chegar.
  final DateTime? prazoEm;
  final String? ajuste;
  final String? reembolsoMotivo;
  final DateTime? emAnaliseDesde;

  /// O que o suporte decidiu: 'tudo', 'parte', 'nada' ou 'sinal_volta'.
  final String? decisao;
  final double devolvido;
  final bool aprovadaSozinha;
  final List<ArquivoDistancia> arquivos;

  /// RN-103: "Dê notícias para a Ana" (só o profissional recebe).
  final ({DateTime em, String titulo, String texto})? lembrete;

  double get restante => total - sinal;
  List<ArquivoDistancia> get entregas => [
    for (final a in arquivos)
      if (!a.previa) a,
  ];
  int get previas => arquivos.length - entregas.length;

  bool get acabou => situacao == 'concluido' || situacao == 'cancelado';
  bool get aprovado => situacao == 'concluido' && decisao == null;
  bool get emAnalise => emAnaliseDesde != null && decisao == null && !acabou;

  /// O cliente pode aprovar, pedir ajuste ou reembolso.
  bool get esperaCliente => situacao == 'aguardando_confirmacao' && !emAnalise;

  /// O profissional está trabalhando: pode mandar prévia.
  bool get trabalhando => situacao == 'em_servico' && !emAnalise;

  /// RN-101: no máximo 2 entregas; a 2ª, só depois do ajuste.
  bool get podeEntregar =>
      trabalhando && entregas.length < RegrasDistancia.maxEntregas;

  /// RN-103: depois da 1ª entrega não cancela mais.
  bool get podeCancelar => trabalhando && entregas.isEmpty;

  /// RN-105 (#448): até quando a 1ª entrega precisa chegar; nulo depois
  /// dela.
  DateTime? get entregaAte => podeCancelar ? prazoEm : null;

  /// RN-105: o prazo passou sem nenhuma entrega.
  bool get semEntregaNoPrazo =>
      trabalhando &&
      entregas.isEmpty &&
      prazoEm != null &&
      !prazoEm!.isAfter(clock.now());

  /// O resultado do suporte, para os dois.
  String? textoDecisao({required bool feminino}) {
    final ele = feminino ? 'a profissional' : 'o profissional';
    return switch (decisao) {
      'tudo' || 'parte' when souCliente =>
        'O suporte decidiu: ${reais(devolvido)} voltam para você',
      'tudo' || 'parte' =>
        'O suporte decidiu: ${reais(devolvido)} voltam para '
            '${feminino ? 'a' : 'o'} cliente',
      'nada' when souCliente => 'O suporte decidiu: o valor fica com $ele',
      'nada' => 'O suporte decidiu: o valor é seu',
      'sinal_volta' when souCliente =>
        'O suporte decidiu: o sinal de ${reaisInteiros(sinal)} volta para você',
      'sinal_volta' =>
        'O suporte decidiu: o sinal volta para ${feminino ? 'a' : 'o'} cliente',
      _ => null,
    };
  }

  /// Lê o `distancia` do servidor. Nulo = o pedido não é à distância ou o
  /// valor ainda não foi confirmado.
  static TrabalhoDistancia? de(
    String pedido,
    Object? j, {
    required bool souCliente,
  }) {
    if (j is! Map || j['situacao'] is! String) return null;
    double valor(String chave) => ((j[chave] as num?) ?? 0) / 100;
    final l = j['lembrete'];
    final lembrado = l is Map ? _hora(l['em']) : null;
    return TrabalhoDistancia(
      pedido: pedido,
      souCliente: souCliente,
      situacao: j['situacao'] as String,
      total: valor('servico_centavos'),
      sinal: valor('sinal_centavos'),
      sinalSituacao: j['sinal_situacao'] as String? ?? 'sem_sinal',
      prazoEm: _hora(j['prazo_em']),
      ajuste: j['ajuste'] as String?,
      reembolsoMotivo: j['reembolso_motivo'] as String?,
      emAnaliseDesde: _hora(j['em_analise_desde']),
      decisao: j['decisao'] as String?,
      devolvido: valor('devolvido_centavos'),
      aprovadaSozinha: j['aprovada_sozinha'] == true,
      arquivos: [
        for (final a in j['arquivos'] as List? ?? const [])
          ?ArquivoDistancia.de(a),
      ],
      lembrete: l is Map && lembrado != null
          ? (
              em: lembrado,
              titulo: l['titulo'] as String? ?? '',
              texto: l['texto'] as String? ?? '',
            )
          : null,
    );
  }

  /// A lista de conversas pode ter saído do servidor um instante antes do
  /// que a pessoa acabou de fazer: nunca volta para trás.
  bool maisVelhoQue(TrabalhoDistancia o) =>
      arquivos.length < o.arquivos.length ||
      (ajuste == null && o.ajuste != null) ||
      (decisao == null && o.decisao != null) ||
      (!acabou && o.acabou);
}

/// O que o outro lado (ou o suporte) fez entre duas leituras. Nulo = nada
/// de novo para avisar.
String? novidadeDoTrabalho(TrabalhoDistancia antes, TrabalhoDistancia agora) {
  if (antes.decisao == null && agora.decisao != null) {
    return 'O suporte decidiu. Toque para ver';
  }
  if (antes.emAnalise && !agora.emAnalise && !agora.acabou) {
    return 'O trabalho continua, com um prazo novo';
  }
  final aprovou = !antes.acabou && agora.aprovado;
  if (agora.souCliente) {
    if (aprovou && agora.aprovadaSozinha) {
      return 'A entrega foi aprovada sozinha, sem resposta em '
          '${RegrasDistancia.aprovacaoAutomatica.inHours} horas';
    }
    if (agora.arquivos.length <= antes.arquivos.length) return null;
    final a = agora.arquivos.last;
    return a.previa
        ? 'Mandou uma prévia'
        : 'Mandou a entrega ${a.numero} de ${RegrasDistancia.maxEntregas}';
  }
  if (aprovou) {
    return agora.aprovadaSozinha
        ? 'A entrega foi aprovada sozinha'
        : 'Aprovou a entrega';
  }
  if (antes.ajuste == null && agora.ajuste != null) {
    return 'Pediu um ajuste: ${agora.ajuste}';
  }
  if (!antes.emAnalise && agora.emAnalise) {
    return agora.reembolsoMotivo != null
        ? 'Pediu reembolso. O suporte vai decidir'
        : 'Pediu o sinal de volta. O suporte vai decidir';
  }
  return null;
}

/// #445: o que o servidor sabe do trabalho deste pedido do cliente.
extension PedidoADistancia on PedidoAndamento {
  TrabalhoDistancia? get trabalho => distancia
      ? trabalhosDistancia.doPedido(conversas.numeroDoPedido(this))
      : null;

  /// RN-100: tem entrega esperando a resposta do cliente.
  bool get entregaParaAprovar => trabalho?.esperaCliente ?? false;

  int get etapasAgora => entregaParaAprovar ? 4 : etapasFeitas;

  List<String> get etapasDeAgora => [
    for (final e in etapas)
      entregaParaAprovar && e == 'Entrega aprovada' ? 'Entrega enviada' : e,
  ];
}

/// Os trabalhos à distância desta conta, pelo pedido.
class TrabalhosDistancia extends ChangeNotifier {
  final _deles = <String, TrabalhoDistancia>{};
  final _lidos = <String, String>{};

  /// RN-105: tocou em "Esperar mais" (vale enquanto o app está aberto).
  final _esperando = <String>{};

  TrabalhoDistancia? doPedido(String? pedido) => _deles[pedido];

  bool esperandoMais(String pedido) => _esperando.contains(pedido);
  void esperarMais(String pedido) {
    _esperando.add(pedido);
    notifyListeners();
  }

  /// Chegou do servidor. [avisar]: falso no que estava guardado no aparelho
  /// e na primeira leitura (o que aconteceu com o app fechado já chegou
  /// pela notificação).
  void receber(
    String pedido,
    Object? j, {
    required bool souCliente,
    bool avisar = true,
  }) {
    if (j is! Map) return;
    final lido = '$souCliente${{...j}..remove('agora')}';
    if (_lidos[pedido] == lido) return;
    final t = TrabalhoDistancia.de(pedido, j, souCliente: souCliente);
    if (t == null) return;
    final antes = _deles[pedido];
    if (antes != null && t.maisVelhoQue(antes)) return;
    _lidos[pedido] = lido;
    _deles[pedido] = t;
    atendimentoProfissional.mudouTrabalho();
    // Aprovado ou decidido pelo suporte: sai do Início e da Atividade (o
    // cancelamento do cliente tem a tela dele).
    if (!souCliente &&
        (t.aprovado || (t.acabou && t.decisao != null)) &&
        (atendimentoProfissional.chamado?.distancia ?? false) &&
        _doProfissional(pedido)?.chamado.cliente ==
            atendimentoProfissional.chamado?.cliente) {
      atendimentoProfissional.encerrar();
    }
    notifyListeners();
    if (!avisar || antes == null) return;
    if (t.lembrete case final l? when l.em != antes.lembrete?.em) {
      _lembrar(t, l.titulo, l.texto);
    }
    if (novidadeDoTrabalho(antes, t) case final texto?) _avisar(t, texto);
  }

  void _avisar(TrabalhoDistancia t, String texto) {
    if (t.souCliente) {
      final c = conversas.conversas
          .where((c) => c.idPedido == t.pedido)
          .firstOrNull;
      if (c != null && conversas.vendo != c) {
        conversas.avisarNoTopo(c, texto);
      }
      return;
    }
    final c = _doProfissional(t.pedido);
    if (c == null || conversasProfissional.conversaNaTela?.call() == c) return;
    conversasProfissional.avisarMensagem(c, texto, pedido: t.pedido);
  }

  /// RN-103: aparece em qualquer tela, também na própria conversa.
  void _lembrar(TrabalhoDistancia t, String titulo, String texto) {
    final c = _doProfissional(t.pedido);
    if (c == null) return;
    avisoMensagem.chegou(
      MensagemChegou(
        nome: c.nome,
        titulo: titulo,
        texto: texto,
        foto: c.foto,
        pedido: t.pedido,
        doProfissional: true,
      ),
    );
  }

  static ConversaProfissional? _doProfissional(String pedido) =>
      conversasProfissional.conversas
          .where((c) => c.idPedido == pedido)
          .firstOrNull;

  /// "Sair da conta".
  void limpar() {
    _deles.clear();
    _lidos.clear();
    _esperando.clear();
    envios.clear();
    notifyListeners();
  }

  // ---------- Envio do profissional ----------

  /// O que está subindo (ou não subiu), pelo pedido. Fica aqui, e não na
  /// tela, para não se perder ao sair do chat.
  final envios = <String, EnvioDistancia>{};

  Future<void> mandar(EnvioDistancia e) async {
    envios[e.pedido] = e
      ..erro = null
      ..enviando = true;
    notifyListeners();
    try {
      final j = await distanciaNoServidor.enviar(e);
      envios.remove(e.pedido);
      receber(e.pedido, j, souCliente: false, avisar: false);
    } on ErroLogin catch (x) {
      e
        ..erro = x.mensagem
        ..enviando = false;
    }
    notifyListeners();
  }

  void desistir(EnvioDistancia e) {
    envios.remove(e.pedido);
    notifyListeners();
  }

  // ---------- Resposta do cliente ----------

  /// Lança [ErroLogin]: nada muda na tela sem o servidor confirmar.
  Future<void> responder(
    TrabalhoDistancia t,
    AcaoEntrega acao, [
    String? texto,
  ]) async => receber(
    t.pedido,
    await distanciaNoServidor.responder(
      t.pedido,
      t.entregas.last.id,
      acao,
      texto,
    ),
    souCliente: true,
    avisar: false,
  );

  Future<void> pedirSinalDeVolta(TrabalhoDistancia t) async => receber(
    t.pedido,
    await distanciaNoServidor.pedirSinalDeVolta(t.pedido),
    souCliente: true,
    avisar: false,
  );
}

final trabalhosDistancia = TrabalhosDistancia();

enum AcaoEntrega { aprovar, ajuste, reembolso }

/// Uma prévia ou entrega saindo do celular do profissional.
class EnvioDistancia {
  EnvioDistancia({
    required this.pedido,
    required this.previa,
    required this.arquivo,
    required this.chave,
  });

  final String pedido;
  final bool previa;
  final ArquivoEnviado arquivo;

  /// A mesma nas tentativas: o servidor não conta duas vezes.
  final String chave;

  /// Onde o arquivo já está (nulo = ainda não subiu). Só falta registrar.
  String? caminho;
  bool enviando = false;
  String? erro;
}

/// Fala com o servidor (trocado nos testes).
DistanciaNoServidor distanciaNoServidor = const DistanciaNoServidor();

class DistanciaNoServidor {
  const DistanciaNoServidor();

  Future<Object?> enviar(EnvioDistancia e) async {
    final guarda = arquivos, bytes = e.arquivo.bytes;
    if (guarda == null || bytes == null) {
      throw const ErroLogin('Não deu para enviar o arquivo. Tente de novo.');
    }
    if (e.caminho == null) {
      final caminho =
          '${e.pedido}/${nomeNovo(bytes).split('.').first}'
          '-${nomeSimples(e.arquivo.nome)}';
      try {
        await guarda.enviar(
          'entregas',
          caminho,
          bytes,
          tipo: tipoDaEntrega(e.arquivo.nome, bytes),
        );
      } on ErroSemConexao {
        rethrow;
      } on ErroLogin {
        throw const ErroLogin('Não deu para enviar o arquivo. Tente de novo.');
      }
      e.caminho = caminho;
    }
    return login.chamarFuncao('enviar_entrega', {
      'p_pedido': e.pedido,
      'p_tipo': e.previa ? 'previa' : 'entrega',
      'p_caminho': e.caminho,
      'p_nome': e.arquivo.nome,
      'p_chave': e.chave,
    });
  }

  Future<Object?> responder(
    String pedido,
    String entrega,
    AcaoEntrega acao,
    String? texto,
  ) => login.chamarFuncao('responder_entrega', {
    'p_pedido': pedido,
    'p_entrega': entrega,
    'p_acao': acao.name,
    'p_texto': texto,
  });

  Future<Object?> pedirSinalDeVolta(String pedido) =>
      login.chamarFuncao('pedir_sinal_de_volta', {'p_pedido': pedido});
}
