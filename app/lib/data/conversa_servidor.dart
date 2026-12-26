import 'package:clock/clock.dart';

import 'anexo_chat.dart';
import 'foto_perfil.dart';
import 'plano_fixo.dart' show diaMes;

/// RN-87/RN-181: o valor novo que o profissional mandou na conversa de um
/// serviço concluído e o cliente ainda não confirmou.
class NovoValorServidor {
  const NovoValorServidor({
    required this.id,
    required this.descricao,
    required this.visita,
    required this.servico,
    required this.em,
    required this.valeAte,
  });

  final String id;
  final String descricao;
  final double visita;
  final double servico;
  final DateTime em;
  final DateTime valeAte;

  double get total => visita + servico;
}

/// Uma conversa como veio do servidor (`minhas_conversas`, issue #95): um
/// cliente com um profissional, o último pedido e as mensagens.
class ConversaServidor {
  const ConversaServidor({
    required this.id,
    required this.souCliente,
    required this.nome,
    required this.feminino,
    required this.pedido,
    required this.profissao,
    required this.descricao,
    required this.situacao,
    required this.mensagens,
    this.bairro = '',
    this.distancia = false,
    this.concluidoEm,
    this.valor,
    this.visita = 0,
    this.naoLidas = 0,
    this.foto,
    this.pulou = 0,
    this.saiuEm,
    this.chegouEm,
    this.iniciadoEm,
    this.profissionalConcluiuEm,
    this.novoValor,
    this.peloChat = false,
    this.canceladoEm,
    this.canceladoPor,
    this.deslocamento = 0,
    this.deslocamentoKm,
    this.visitaCobrada = 0,
    this.sinal = 0,
    this.sinalSituacao,
    this.pix = false,
    this.valorEm,
  });

  /// #451: o cliente pagou o valor no Pix (só o cliente recebe isto).
  final bool pix;

  /// #452: quando o valor confirmado foi enviado.
  final DateTime? valorEm;

  /// RN-103: o sinal do pedido à distância e onde ele está ('guardado',
  /// 'liberado', 'em_analise' ou 'devolvido').
  final double sinal;
  final String? sinalSituacao;

  /// Cancelado à distância e o sinal ficou com o profissional.
  double get sinalPago => sinalSituacao == 'liberado' ? sinal : 0;

  final NovoValorServidor? novoValor;

  /// RN-181: o pedido nasceu de um novo valor confirmado no chat.
  final bool peloChat;

  /// RN-321: quem cancelou ('cliente', 'profissional' ou 'tatu'), quando e
  /// o deslocamento cobrado.
  final DateTime? canceladoEm;
  final String? canceladoPor;
  final double deslocamento;
  final double? deslocamentoKm;

  /// RN-33: encerrado cobrando só a visita (#335).
  final double visitaCobrada;

  /// #243: as horas das etapas do último pedido.
  final DateTime? saiuEm;
  final DateTime? chegouEm;
  final DateTime? iniciadoEm;

  /// RN-31: quando o profissional concluiu (conta as 2 horas).
  final DateTime? profissionalConcluiuEm;

  /// RN-355: guardada só com as últimas mensagens; quantas ficaram de fora
  /// (o servidor conta todas).
  final int pulou;

  /// Quantas mensagens o servidor tem nesta conversa.
  int get totalMensagens => mensagens.length + pulou;

  /// RN-05: foto ou avatar da outra pessoa; nulo = as iniciais.
  final FotoPerfil? foto;

  final String id;
  final bool souCliente;

  /// A outra pessoa: o profissional (nome todo) ou o cliente (1º nome).
  final String nome;
  final bool feminino;

  /// O último pedido da conversa (é por ele que as mensagens saem).
  final String pedido;
  final String profissao;
  final String descricao;
  final String bairro;
  final bool distancia;

  /// Situação do último pedido no servidor ('concluido', 'cancelado'…).
  final String situacao;
  final DateTime? concluidoEm;

  /// Visita + serviço do valor confirmado do último pedido.
  final double? valor;

  /// A visita dentro de [valor].
  final double visita;

  /// (texto, minha, quando), da mais antiga para a mais nova.
  final List<(String, bool, DateTime)> mensagens;
  final int naoLidas;

  /// O atendimento acabou (a conversa vai para "Anteriores", RN-42).
  bool get encerrado =>
      situacao == 'concluido' ||
      situacao == 'cancelado' ||
      situacao == 'sem_acordo';

  bool get concluido => situacao == 'concluido';

  /// Última mensagem (para a lista).
  String get ultima =>
      mensagens.isEmpty ? '' : resumoDaMensagem(mensagens.last.$1);
}

/// "14:32".
/// Quantos dias do calendário [d] está depois de hoje (ontem = -1).
int _diasDeHoje(DateTime d) {
  final h = clock.now();
  return DateTime.utc(
    d.year,
    d.month,
    d.day,
  ).difference(DateTime.utc(h.year, h.month, h.day)).inDays;
}

/// #446: até quando vale. Hoje, só a hora; em outro dia, diz o dia
/// ("amanhã, 01:16" ou "2 jan, 10:00").
String validoAte(DateTime d) => switch (_diasDeHoje(d)) {
  0 => horaDe(d),
  1 => 'amanhã, ${horaDe(d)}',
  _ => '${diaMes(d)}, ${horaDe(d)}',
};

/// #447: na lista de Mensagens: hoje a hora, "ontem" ou o dia.
String quandoNaLista(DateTime d) => switch (_diasDeHoje(d)) {
  0 => horaDe(d),
  -1 => 'ontem',
  _ => diaMes(d),
};

String horaDe(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:'
    '${d.minute.toString().padLeft(2, '0')}';
