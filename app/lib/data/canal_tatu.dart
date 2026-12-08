import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

/// RN-117: as mensagens do Tatu são dados (título, texto, cartão com botão
/// e link), para o servidor mandar novidades sem atualizar o app. Por
/// enquanto chegam de mocks; depois, de [MensagemTatu.fromJson].

/// Destinos que um botão ou link do Tatu pode abrir no app.
abstract final class DestinoTatu {
  static const dicas = 'tatu://dicas';
  static const distancia = 'tatu://distancia';

  /// RN-242: abrir, pausar ou encerrar o plano fixo com [profissional].
  static String plano(String profissional) => 'tatu://plano/$profissional';
  static String pausarPlano(String profissional) =>
      'tatu://plano-pausar/$profissional';
  static String encerrarPlano(String profissional) =>
      'tatu://plano-encerrar/$profissional';
}

/// Cartão dentro da mensagem ("Dicas Tatu · Ver dicas").
@immutable
class CartaoTatu {
  const CartaoTatu({
    required this.titulo,
    required this.botao,
    required this.link,
    this.detalhe,
    this.introducao,
  });

  factory CartaoTatu.fromJson(Map<String, dynamic> j) => CartaoTatu(
    titulo: j['titulo'] as String,
    botao: j['botao'] as String,
    link: j['link'] as String,
    detalhe: j['detalhe'] as String?,
    introducao: j['introducao'] as String?,
  );

  final String titulo;
  final String? detalhe;

  /// Balão antes do cartão ("Separamos dicas para…").
  final String? introducao;
  final String botao;

  /// Destino no app (ver [DestinoTatu]).
  final String link;

  Map<String, Object?> toJson() => {
    'titulo': titulo,
    'botao': botao,
    'link': link,
    'detalhe': detalhe,
    'introducao': introducao,
  };
}

/// RN-191: cartão "Decisão do Tatu" (devolução, refazer, não procede).
@immutable
class DecisaoTatu {
  const DecisaoTatu({
    required this.titulo,
    required this.texto,
    required this.rodape,
    this.rodapeAviso = false,
    this.automatica = false,
    this.revisaoServico,
    this.revisaoEm,
    this.revisaoQuem,
  });

  /// RN-198: decisão só do sistema ("Resolvido automaticamente"), com
  /// "Pedir revisão". A da mediação é de uma pessoa e não tem.
  final bool automatica;
  final String? revisaoServico;
  final DateTime? revisaoEm;
  final String? revisaoQuem;

  /// "Devolvemos R$ 150,00".
  final String titulo;
  final String texto;

  /// "O pedido foi encerrado" ou "A recusa sem motivo contou 1 falta".
  final String rodape;
  final bool rodapeAviso;
}

/// Link azul no fim da mensagem ("Ver como funciona").
@immutable
class LinkTatu {
  const LinkTatu(this.texto, this.destino);

  factory LinkTatu.fromJson(Map<String, dynamic> j) =>
      LinkTatu(j['texto'] as String, j['destino'] as String);

  final String texto;
  final String destino;

  Map<String, Object?> toJson() => {'texto': texto, 'destino': destino};
}

/// Uma mensagem do Tatu no canal oficial (RN-115 a RN-117).
@immutable
class MensagemTatu {
  const MensagemTatu({
    required this.id,
    required this.em,
    required this.resumo,
    required this.texto,
    this.titulo,
    this.destaque,
    this.cartao,
    this.textoDepois,
    this.link,
    this.decisao,
  });

  factory MensagemTatu.fromJson(Map<String, dynamic> j) => MensagemTatu(
    id: j['id'] as String,
    em: DateTime.parse(j['em'] as String).toLocal(),
    resumo: j['resumo'] as String,
    texto: j['texto'] as String,
    titulo: j['titulo'] as String?,
    destaque: j['destaque'] as String?,
    cartao: j['cartao'] == null
        ? null
        : CartaoTatu.fromJson(j['cartao'] as Map<String, dynamic>),
    textoDepois: j['textoDepois'] as String?,
    link: j['link'] == null
        ? null
        : LinkTatu.fromJson(j['link'] as Map<String, dynamic>),
  );

  /// Para o servidor (sem a decisão da mediação, que não vai por aqui).
  Map<String, Object?> toJson() => {
    'id': id,
    'em': em.toUtc().toIso8601String(),
    'resumo': resumo,
    'texto': texto,
    'titulo': titulo,
    'destaque': destaque,
    'cartao': cartao?.toJson(),
    'textoDepois': textoDepois,
    'link': link?.toJson(),
  };

  final String id;
  final DateTime em;

  /// Linha na lista de Mensagens ("Novidade: profissionais à distância").
  final String resumo;

  /// Faixa escura no topo ("Novidade"); nulo = balão comum.
  final String? titulo;

  /// Frase em negrito antes do texto.
  final String? destaque;
  final String texto;
  final CartaoTatu? cartao;

  /// Balão depois do cartão.
  final String? textoDepois;
  final LinkTatu? link;

  /// RN-191: decisão da mediação (cartão entre os balões).
  final DecisaoTatu? decisao;

  /// Quantos balões a mensagem ocupa (para "+ 2 mensagens").
  int get baloes =>
      1 +
      (cartao == null ? 0 : 1) +
      (decisao == null ? 0 : 1) +
      (textoDepois == null ? 0 : 1);
}

/// RN-116: boas-vindas do cliente (primeira mensagem do app).
/// Fase 1: sem nome ainda (vem do CPF, RN-111), só "Oi!".
String _oi(String nome) => nome.isEmpty ? 'Oi!' : 'Oi, $nome!';

MensagemTatu boasVindasCliente(String nome, {DateTime? em}) => MensagemTatu(
  id: 'boas-vindas',
  em: em ?? clock.now(),
  resumo: '${_oi(nome)} Boas-vindas ao Tatu.',
  texto:
      '${_oi(nome)} Boas-vindas ao Tatu.\n'
      'Aqui você acha profissionais perto de você, rápido e sem '
      'complicação.',
  cartao: _dicas,
  textoDepois: _novidades,
);

/// RN-116: boas-vindas do profissional.
MensagemTatu boasVindasProfissional(String nome, {DateTime? em}) =>
    MensagemTatu(
      id: 'boas-vindas',
      em: em ?? clock.now(),
      resumo: 'Oi, $nome! Boas-vindas ao Tatu.',
      texto:
          'Oi, $nome! Boas-vindas ao Tatu.\n'
          'Fique online e receba chamados de clientes perto de você.',
      cartao: _dicas,
      textoDepois: _novidades,
    );

/// RN-118: atalho para as Dicas Tatu.
const _dicas = CartaoTatu(
  introducao: 'Separamos dicas para uma boa convivência e boas negociações:',
  titulo: 'Dicas Tatu',
  detalhe: 'Convivência e negociação',
  botao: 'Ver dicas',
  link: DestinoTatu.dicas,
);

const _novidades =
    'Por aqui também avisamos as novidades do Tatu. Fique de olho!';

/// Novidade de exemplo para o cliente (mock do servidor).
MensagemTatu novidadeDistanciaCliente(DateTime em) => MensagemTatu(
  id: 'novidade-distancia',
  em: em,
  titulo: 'Novidade',
  resumo: 'Novidade: profissionais à distância',
  destaque: 'Agora você pode chamar profissionais',
  texto: 'à distância: designer, professor e mais.',
  link: const LinkTatu('Ver como funciona', DestinoTatu.distancia),
);

/// Novidade de exemplo para o profissional (mock do servidor).
MensagemTatu novidadeDistanciaProfissional(DateTime em) => MensagemTatu(
  id: 'novidade-distancia',
  em: em,
  titulo: 'Novidade',
  resumo: 'Novidade: atenda à distância',
  destaque: 'Agora você pode atender à distância',
  texto: 'clientes de qualquer cidade, sem visita.',
  link: const LinkTatu('Ver como funciona', DestinoTatu.distancia),
);

/// Canal oficial do Tatu de um perfil (RN-115): fixado, com selo, não
/// pode ser apagado e só o Tatu envia (RN-117).
class CanalTatu extends ChangeNotifier {
  CanalTatu(this.perfil);

  /// 'cliente' ou 'profissional' (o mesmo nome no servidor).
  final String perfil;

  /// Avisos ao servidor (nulos nos testes): as boas-vindas nasceram e a
  /// pessoa abriu o canal.
  static void Function(CanalTatu canal, MensagemTatu boasVindas)? aoComecar;
  static void Function(CanalTatu canal)? aoLer;

  List<MensagemTatu> mensagens = [];
  int naoLidas = 0;

  MensagemTatu? get ultima => mensagens.isEmpty ? null : mensagens.last;

  /// RN-116: conta nova: só as boas-vindas, não lida.
  void comecar(MensagemTatu boasVindas) {
    mensagens = [boasVindas];
    naoLidas = 1;
    aoComecar?.call(this, boasVindas);
    notifyListeners();
  }

  /// Ao entrar ou abrir o app: as mensagens do servidor (as que só
  /// existem no aparelho continuam). Não lidas = as que chegaram depois
  /// da última leitura.
  void doServidor(List<MensagemTatu> doServidor, DateTime? lidoEm) {
    final ids = {for (final m in doServidor) m.id};
    mensagens = [...doServidor, ...mensagens.where((m) => !ids.contains(m.id))]
      ..sort((a, b) => a.em.compareTo(b.em));
    naoLidas = doServidor
        .where((m) => lidoEm == null || m.em.isAfter(lidoEm))
        .length;
    notifyListeners();
  }

  /// RN-116: põe as boas-vindas na frente se ainda não estão (sem apagar
  /// o que já chegou).
  void garantirBoasVindas(MensagemTatu boasVindas) {
    if (mensagens.any((m) => m.id == boasVindas.id)) return;
    mensagens = [boasVindas, ...mensagens];
    naoLidas++;
    aoComecar?.call(this, boasVindas);
    notifyListeners();
  }

  /// RN-117: chega uma mensagem nova do Tatu.
  void receber(MensagemTatu m) {
    if (mensagens.any((x) => x.id == m.id)) return;
    mensagens = [...mensagens, m];
    naoLidas++;
    notifyListeners();
  }

  /// Fase real: sem mensagens de exemplo.
  void limpar() {
    mensagens = [];
    naoLidas = 0;
    notifyListeners();
  }

  void marcarLido() {
    if (naoLidas == 0) return;
    naoLidas = 0;
    aoLer?.call(this);
    notifyListeners();
  }
}

/// Canais do cliente e do profissional. No app de verdade, vêm do
/// servidor (`canal_tatu_servidor.dart`).
class CanaisTatu {
  final cliente = CanalTatu('cliente');
  final profissional = CanalTatu('profissional');

  /// Demonstração: boas-vindas em 02 nov e uma novidade hoje às 10:02.
  void restaurar() {
    final hoje = clock.now();
    final novidade = DateTime(hoje.year, hoje.month, hoje.day, 10, 2);
    cliente
      ..comecar(boasVindasCliente('Ana', em: DateTime(hoje.year, 11, 2)))
      ..receber(novidadeDistanciaCliente(novidade))
      ..naoLidas = 1;
    profissional
      ..comecar(boasVindasProfissional('Luiza', em: DateTime(hoje.year, 11, 2)))
      ..receber(novidadeDistanciaProfissional(novidade))
      ..naoLidas = 1;
  }

  /// RN-115/RN-116: quem já tem cadastro (cliente: nome; profissional:
  /// verificação enviada) e ainda não tem as boas-vindas (conta de antes
  /// do canal no servidor) passa a ter.
  void garantirBoasVindas({String? cliente, String? profissional}) {
    if (cliente != null && cliente.isNotEmpty) {
      this.cliente.garantirBoasVindas(boasVindasCliente(cliente));
    }
    if (profissional != null && profissional.isNotEmpty) {
      this.profissional.garantirBoasVindas(
        boasVindasProfissional(profissional),
      );
    }
  }
}

/// Instância única usada pelo app.
final canalTatu = CanaisTatu()..restaurar();
