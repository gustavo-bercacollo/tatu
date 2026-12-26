import 'meus_retornos.dart';
import 'novo_valor.dart';
import 'conexao.dart';
import '../core/som/som_mensagem.dart';

import 'package:clock/clock.dart';

import '../shared/formatadores.dart';

import 'package:flutter/foundation.dart';

import 'ao_vivo.dart';
import 'conta.dart';
import 'guardado/fila_mensagens.dart';
import 'conversa_servidor.dart';
import 'foto_perfil.dart';
import 'profissional.dart' show profissaoNoGenero;
import 'base_tecnica.dart';
import 'plano_fixo.dart' show diaMes;
import 'regras_distancia.dart';
import 'trabalho_distancia.dart';
import 'duas_telas/ponte.dart';
import 'limites.dart';
import 'regras_valor.dart';
import 'suspensao.dart';
import 'ligacao.dart';
import 'pagamento.dart';
import 'pagamentos.dart';
import 'pedidos.dart' show PedidoAndamento, pedidos;
import 'anexo_chat.dart';
import 'aviso_mensagem.dart';
import 'pedido_servidor.dart'
    show pedidoAcompanhado, pedidoEmConversa, reabrirConversaCliente;
import 'exemplos.dart';
import 'duas_telas/lado_cliente.dart';

/// Situação de uma mensagem enviada pela pessoa.
/// [falhou]: sem internet. [recusada]: o servidor não aceitou (ex.: limite
/// de mensagens, RN-347); não é falta de internet. [enviando]: escrita sem
/// internet, na fila; sai sozinha quando a internet volta (RN-355 (5)).
enum EnvioMensagem { enviada, falhou, recusada, enviando }

/// Mensagem do chat com o profissional: texto ou foto.
class MensagemChat {
  MensagemChat({
    this.texto,
    this.minha = false,
    this.foto = false,
    this.imagem,
    this.hora,
    this.envio = EnvioMensagem.enviada,
    this.concluido,
    this.dia,
    this.arquivo,
    this.arquivoDetalhe,
    this.previaEm,
    this.entrega,
    this.entregueEm,
    this.marcador,
    this.bloqueada = false,
    this.link,
    this.divisor,
    this.divisorNota,
    DateTime? em,
  }) : em = em ?? clock.now();

  /// Quando foi mandada (a hora do servidor, ou a de agora).
  final DateTime em;

  /// RN-179/RN-181: começa um atendimento novo na mesma conversa (pílula
  /// preta: "Novo pedido · 24 nov · Vazamento no banheiro").
  MensagemChat.divisor(String divisor, {String? nota})
    : this(divisor: divisor, divisorNota: nota);

  /// Texto da pílula preta (nulo = não é divisor).
  final String? divisor;

  /// Nota embaixo do divisor ("Ele aparece na sua Atividade.").
  final String? divisorNota;

  /// RN-120: arquivo barrado; só quem enviou vê o aviso.
  final bool bloqueada;

  /// RN-125: entrega por link do site (no lugar do arquivo).
  final String? link;

  /// RN-42: marco "Serviço concluído · R$ 190,00 · 04 nov" no meio da
  /// conversa, que continua aberta depois dele.
  MensagemChat.concluido(String concluido, {DateTime? em})
    : this(concluido: concluido, em: em);

  /// Separador de dia ("12 nov").
  MensagemChat.dia(String dia) : this(dia: dia);

  /// RN-99: prévia protegida enviada em [em] (só abre no app, expira).
  MensagemChat.previa(DateTime em, {bool minha = false})
    : this(previaEm: em, minha: minha);

  /// RN-100: entrega número [n] (1 ou 2) com o arquivo.
  MensagemChat.entrega(
    int n, {
    required String arquivo,
    required String detalhe,
    required DateTime em,
    bool minha = false,
  }) : this(
         entrega: n,
         arquivo: arquivo,
         arquivoDetalhe: detalhe,
         entregueEm: em,
         minha: minha,
       );

  /// Pílula cinza no meio da conversa ("Valor confirmado · sinal pago").
  MensagemChat.marcador(String marcador) : this(marcador: marcador);

  /// #288: foto ou documento mandado no chat (nulo = não é).
  AnexoChat? get anexo => AnexoChat.de(texto);

  /// RN-96: arquivo enviado (entrega à distância), ex.: "logo.pdf".
  final String? arquivo;

  /// "PDF · 2,4 MB".
  final String? arquivoDetalhe;

  /// Texto do marco de serviço concluído (RN-42).
  final String? concluido;

  /// Texto do separador de dia.
  final String? dia;

  /// RN-99: quando a prévia protegida foi enviada (nulo = não é prévia).
  final DateTime? previaEm;

  /// RN-100/RN-101: número da entrega (nulo = não é entrega).
  final int? entrega;

  /// Quando a entrega foi enviada (RN-100: aprova sozinha em 48 h).
  final DateTime? entregueEm;

  /// Pílula cinza centralizada.
  final String? marcador;

  /// Não é um balão comum (marco, dia, arquivo, prévia, entrega…).
  bool get especial =>
      concluido != null ||
      dia != null ||
      arquivo != null ||
      previaEm != null ||
      entrega != null ||
      marcador != null ||
      divisor != null ||
      anexo != null ||
      bloqueada;

  final String? texto;
  final bool minha;

  /// Mensagem de foto ([imagem] pode ser nula enquanto carrega ou na demo).
  final bool foto;
  final Uint8List? imagem;
  final String? hora;
  EnvioMensagem envio;

  /// RN-372: a hora em que o servidor gravou a minha mensagem (nulo = ainda
  /// não aceitou, ou não é minha): é ela que diz se chegou e se foi lida.
  DateTime? gravadaEm;

  /// RN-134: denunciada por quem está vendo; some só da conversa dele
  /// e vira "Mensagem denunciada · em análise".
  bool denunciada = false;
}

/// RN-100 a RN-105: em que ponto está a entrega à distância de um valor.
enum SituacaoEntrega {
  /// Nenhuma entrega ainda.
  semEntrega,

  /// Entrega enviada, esperando o cliente.
  aguardando,

  /// RN-101: o cliente pediu ajuste depois da 1ª entrega.
  ajustePedido,

  /// RN-100: aprovada (pelo cliente ou sozinha em 48 h).
  aprovada,

  /// RN-104: reembolso pedido depois da 2ª entrega.
  reembolsoEmAnalise,

  /// RN-105: o prazo acabou sem entrega e o cliente pediu o sinal de volta.
  sinalDeVoltaPedido,
}

/// Motivos do pedido de reembolso (RN-104).
const motivosReembolso = [
  'Diferente do combinado',
  'Qualidade ruim',
  'Outro motivo',
];

/// Estado da entrega à distância de um valor confirmado.
class EntregaDistancia {
  EntregaDistancia({required this.confirmadoEm});

  /// Quando o valor foi confirmado (o prazo da RN-89 conta daqui).
  final DateTime confirmadoEm;
  int enviadas = 0;
  SituacaoEntrega situacao = SituacaoEntrega.semEntrega;

  /// RN-101: o que o cliente pediu para mudar.
  String? ajuste;

  /// RN-104: motivo do reembolso.
  String? motivo;

  /// RN-105: tocou em "Esperar mais".
  bool esperandoMais = false;

  bool get ultima => enviadas >= RegrasDistancia.maxEntregas;
}

/// Conversa com um profissional sobre um pedido.
/// Em que ponto está o valor que o profissional enviou.
enum SituacaoValor {
  aguardandoVoce,
  pediuOutro,
  confirmado,

  /// RN-229: passou da validade (ou o pedido foi cancelado): o card vira
  /// uma linha cinza e não dá mais para confirmar.
  expirado,
}

/// RN-229: valor que expirou porque a mesma pessoa mandou outro: fica no
/// lugar em que foi enviado, como linha cinza.
@immutable
class ValorExpirado {
  const ValorExpirado({
    required this.total,
    required this.em,
    required this.ancora,
    this.recusado = false,
  });

  /// RN-32: o cliente recusou o novo valor.
  final bool recusado;
  final double total;
  final DateTime em;

  /// RN-230: depois de quantas mensagens ele foi enviado.
  final int? ancora;
}

/// Valor enviado pelo profissional: visita + serviço. [rodada] é qual
/// dos 3 valores possíveis este é.
class ValorProposta {
  ValorProposta({
    required this.visita,
    required this.servico,
    this.rodada = 1,
    this.situacao = SituacaoValor.aguardandoVoce,
    this.pedido,
    this.descricao,
    this.novo = false,
    this.noServico = false,
    this.distancia = false,
    this.parcelas = 1,
    this.sinal = 0,
    DateTime? enviadoEm,
    Duration? validade,
    this.ancora,
  }) : enviadoEm = enviadoEm ?? clock.now(),
       validade = validade ?? RegrasValor.validadeDo(distancia: distancia);

  /// RN-229: quando chegou e por quanto tempo vale.
  final DateTime enviadoEm;

  /// RN-181: o novo valor no servidor (nulo = valor do pedido de agora).
  String? idServidor;
  final Duration validade;
  DateTime get valeAte => enviadoEm.add(validade);

  /// RN-229: quando expirou (nulo = não expirou).
  DateTime? expiradoEm;

  /// RN-237: vezes que "Pedir de novo" foi tocado neste card.
  int pedidosDeNovo = 0;

  /// RN-237: já usou o "Pedir de novo" deste card.
  bool get pedidoDeNovo => pedidosDeNovo >= Limites.pedirDeNovoPorCard;

  /// RN-230: depois de quantas mensagens ele foi enviado (nulo = ainda
  /// não fixado; o chat fixa na primeira vez que mostra).
  int? ancora;

  /// RN-102/RN-103: sinal cobrado ao confirmar (0 = sem sinal).
  final double sinal;

  /// RN-103: o que falta cobrar depois do sinal.
  double get restante => total - sinal;

  /// O que este valor cobre ("troca da tubulação"), quando não é o
  /// primeiro serviço da conversa.
  final String? descricao;

  /// RN-87: valor novo numa conversa que já teve serviço concluído.
  final bool novo;

  /// RN-32: novo valor no meio do serviço (o total novo). Recusado ou
  /// vencido, vale o [anterior].
  final bool noServico;
  ValorProposta? anterior;

  /// O número deste novo valor no servidor.
  String? idProposta;

  /// RN-95: serviço à distância (só Serviço, sem visita).
  final bool distancia;

  /// RN-91: em quantas vezes o cliente vai pagar (1 = à vista).
  int parcelas;

  /// RN-312: forma escolhida na folha "Pagamento": um cartão salvo (nulo
  /// = o padrão) ou Pix.
  String? cartaoId;
  bool pix = false;

  double visita;
  double servico;
  int rodada;
  SituacaoValor situacao;

  /// Valor que o cliente pediu (quando pediu outro).
  double? pedido;

  /// RN-222 a RN-224: o pagamento deste valor (nulo = ainda não tentou).
  PagamentoValor? pagamento;

  double get total => visita + servico;
}

/// RN-321: o pedido desta conversa foi cancelado (o chat fica só para
/// leitura, com o resumo do que foi cobrado e do que foi liberado).
@immutable
class CancelamentoPedido {
  const CancelamentoPedido({
    required this.em,
    this.porVoce = true,
    this.cobrado = 0,
    this.reserva,
    this.km,
    this.semResposta = false,
    this.sinal = 0,
    this.sinalVolta = false,
    this.pix = false,
  });

  /// #451: tinha pago tudo no Pix: o restante volta para o cliente.
  final bool pix;

  /// RN-103: à distância, o sinal deste pedido e se ele voltou.
  final double sinal;
  final bool sinalVolta;

  final DateTime em;

  /// RN-325: o Tatu encerrou a negociação parada há 30 min (sem custo e
  /// sem contar para ninguém).
  final bool semResposta;

  /// O cliente cancelou (falso = o profissional, RN-44).
  final bool porVoce;

  /// RN-43/RN-250/RN-252: deslocamento cobrado (zero = grátis).
  final double cobrado;

  /// Valor confirmado que estava reservado (nulo = ainda sem valor).
  final double? reserva;

  /// Km do deslocamento cobrado.
  final double? km;
}

class Conversa {
  Conversa({
    required this.nome,
    required this.profissao,
    required this.feminino,
    required this.servico,
    required this.descricao,
    required this.rua,
    required String quando,
    required this.mensagens,
    bool emAndamento = false,
    this.online = false,
    this.naoLidas = 0,
    this.concluidoEm,
    this.valor,
    this.distancia = false,
    // Parâmetro com nome não pode ser privado.
    // ignore: prefer_initializing_formals
  }) : _emAndamento = emAndamento,
       // ignore: prefer_initializing_formals
       _quando = quando;

  /// RN-129 a RN-132: o Tatu encerrou este atendimento porque uma das
  /// contas foi suspensa. O chat fica só para leitura e o histórico
  /// fica guardado como prova.
  Encerramento? encerramento;

  bool get encerrada => encerramento != null;

  /// RN-300/RN-301: o cliente recusou o último valor. A conversa fica só
  /// para leitura, com "Sem acordo de valor", e sai de "Em andamento".
  bool semAcordo = false;

  /// RN-321: o pedido foi cancelado; a conversa fica só para leitura.
  CancelamentoPedido? cancelamento;

  /// RN-140: o serviço do valor atual terminou (some o ligar).
  bool servicoConcluido = false;

  /// RN-140: o balão "Agora dá para ligar pelo Tatu" já foi visto.
  bool dicaLigarVista = false;

  /// RN-140: ligar só do valor confirmado até o serviço ser concluído.
  bool get podeLigar => RegrasLigacao.disponivel(
    valorConfirmado: valor?.situacao == SituacaoValor.confirmado,
    concluido: servicoConcluido,
    // RN-321: cancelado, a conversa fica só para leitura (sem ligar).
    encerrado: encerrada || cancelamento != null,
  );

  /// RN-132: o nome some e vira "Conta indisponível".
  String get nomeVisivel => encerrada ? 'Conta indisponível' : nome;

  /// RN-92: pedido à distância.
  final bool distancia;

  /// RN-100 a RN-105: entrega à distância do valor confirmado.
  EntregaDistancia? entrega;

  /// Valor enviado pelo profissional (null = ainda não enviou).
  ValorProposta? valor;

  /// RN-229: valores que expiraram porque veio outro (linhas cinza).
  final valoresExpirados = <ValorExpirado>[];

  /// RN-32: novos valores do serviço que já foram respondidos ou venceram
  /// (uma leitura atrasada do servidor não os traz de volta).
  final novosValoresFechados = <String>{};

  /// RN-230: onde cada card (plano, retorno…) fica na conversa: depois de
  /// quantas mensagens.
  final ancoras = <String, int>{};

  /// RN-05: foto ou avatar da outra pessoa (do servidor); nulo = as
  /// iniciais.
  FotoPerfil? foto;

  final String nome;
  final String profissao;

  /// Para os textos "a Luiza" / "Ela não vê que foi você".
  final bool feminino;
  final String servico;

  /// Do último pedido desta conversa.
  String descricao;
  final String rua;
  String _quando;

  /// #447: a hora do último acontecimento; a lista escreve do jeito certo
  /// para hoje, ontem ou outro dia.
  DateTime? quandoEm;
  String get quando => switch (quandoEm) {
    final em? => quandoNaLista(em),
    null => _quando,
  };
  set quando(String texto) {
    _quando = texto;
    quandoEm = null;
  }

  final List<MensagemChat> mensagens;

  /// RN-179/RN-181: volta a "Em andamento" quando começa um atendimento
  /// novo na mesma conversa.
  bool _emAndamento;

  /// RN-129: encerrada pelo Tatu, sai de "Em andamento".
  bool get emAndamento =>
      _emAndamento && !encerrada && !semAcordo && cancelamento == null;
  final bool online;
  int naoLidas;

  /// Data em que o último serviço terminou. RN-42: a conversa não fecha;
  /// só vai para "Anteriores".
  String? concluidoEm;

  String get primeiroNome => nome.split(' ').first;
  bool get concluida => concluidoEm != null;

  /// Issue #95: a conversa no servidor, o pedido por onde as mensagens
  /// saem e quantas mensagens do servidor já estão aqui.
  String? idServidor;
  String? idPedido;
  int vistosServidor = 0;

  /// RN-181: o pedido já concluído, quando um novo valor confirmado aqui
  /// virou outro pedido (a lista do servidor pode ainda falar do antigo).
  String? pedidoAnterior;

  /// Situação do pedido no servidor e hora da última mensagem (para
  /// voltar a acompanhar o pedido ao reabrir o app sem repetir mensagens).
  String? situacaoServidor;
  DateTime? ultimaEmServidor;

  /// RN-372: o número da conversa no servidor, por onde vai o ao vivo.
  String? get canal =>
      idServidor ??
      aoVivo.conversaDo(idPedido ?? (emAndamento ? pedidoEmConversa : null));

  /// O risquinho da minha mensagem [m] (nulo = sem risquinho).
  EstadoEnvio? estadoDe(MensagemChat m) =>
      !m.minha || m.bloqueada || m.envio != EnvioMensagem.enviada
      ? null
      : aoVivo.estado(canal, m.gravadaEm);

  /// O risquinho da lista, quando a última mensagem é minha.
  EstadoEnvio? get estadoDaUltima =>
      mensagens.isEmpty ? null : estadoDe(_ultimaMensagem);

  MensagemChat get _ultimaMensagem => mensagens.lastWhere(
    (m) => m.concluido == null && m.dia == null && m.divisor == null,
    orElse: () => mensagens.last,
  );

  String get artigo => feminino ? 'a' : 'o';

  String get ultima {
    // Pedido cancelado antes de qualquer mensagem: mostra o que foi pedido.
    if (mensagens.isEmpty) return descricao;
    final m = _ultimaMensagem;
    return m.foto ? 'Foto' : resumoDaMensagem(m.texto ?? m.concluido ?? '');
  }
}

/// Conversas do cliente. Versão simulada (sem backend nem internet real).
class ConversasRepo extends ChangeNotifier {
  ConversasRepo() {
    restaurar();
    // A faixa "Sem internet" dos dois chats (#166).
    conexao.addListener(notifyListeners);
  }

  late List<Conversa> conversas;

  /// Cobrança do pedido em andamento esperando o pagamento.
  bool cobrancaPendente = false;

  /// Sem internet, as mensagens novas não são enviadas ([conexao]).
  bool get semInternet => conexao.semInternet;

  Iterable<Conversa> get emAndamento => conversas.where((c) => c.emAndamento);
  Iterable<Conversa> get anteriores => conversas.where((c) => !c.emAndamento);

  void restaurar() {
    _semAcordoEm.clear();
    conversas = [
      Conversa(
        nome: 'Luiza Souza',
        profissao: 'Encanadora',
        feminino: true,
        servico: 'Encanador',
        descricao: 'Vazamento na pia da cozinha',
        rua: 'Rua das Flores',
        quando: 'agora',
        emAndamento: true,
        online: true,
        naoLidas: 2,
        mensagens: [
          MensagemChat(texto: 'Oi! Vi o vazamento, posso hoje.'),
          MensagemChat(texto: 'Ótimo, pode vir agora?', minha: true),
          MensagemChat(texto: 'Chego em 12 min.'),
        ],
        valor: ValorProposta(visita: 40, servico: 150),
      ),
      Conversa(
        nome: 'Rafael Lima',
        profissao: 'Eletricista',
        feminino: false,
        servico: 'Eletricista',
        descricao: 'Tomada sem energia',
        rua: 'Rua das Flores',
        quando: 'ontem',
        concluidoEm: '02 nov',
        // RN-42 e RN-87: a conversa continua depois do serviço e o
        // Rafael manda um novo valor (RN-91: dá para parcelar).
        mensagens: [
          MensagemChat(texto: 'Tomada trocada. Qualquer coisa, me chama.'),
          MensagemChat.concluido('Serviço concluído · R\$ 220,00 · 02 nov'),
          MensagemChat.dia('12 nov'),
          MensagemChat(
            texto: 'O quadro de luz está desarmando toda hora.',
            minha: true,
          ),
          MensagemChat(texto: 'Consigo passar aí hoje. Já te mando o valor.'),
        ],
        valor: ValorProposta(
          visita: 0,
          servico: 1200,
          descricao: 'troca do quadro de luz',
          novo: true,
        ),
      ),
      Conversa(
        nome: 'Marcos Dias',
        profissao: 'Pintor',
        feminino: false,
        servico: 'Pintor',
        descricao: 'Parede da sala',
        rua: 'Rua das Flores',
        quando: '28 out',
        concluidoEm: '28 out',
        mensagens: [MensagemChat(texto: 'Posso passar amanhã.')],
      ),
    ];
    cobrancaPendente = false;
    notifyListeners();
  }

  /// Conversa nova com quem a pessoa acabou de aceitar (fica no topo).
  Conversa comecar({
    required String nome,
    required String profissao,
    required bool feminino,
    required String servico,
    required String rua,
    bool distancia = false,
    String? descricao,
    FotoPerfil? foto,
  }) {
    // RN-179: "Pedir de novo" aceito pela mesma pessoa de um serviço já
    // concluído: a conversa é a mesma, mas o atendimento é novo.
    final anterior = conversas
        .where((c) => c.nome == nome && !c.emAndamento && !c.encerrada)
        .firstOrNull;
    if (anterior != null) {
      anterior
        .._emAndamento = true
        ..descricao = descricao ?? servico
        ..foto = foto ?? anterior.foto
        // Issue #95: as mensagens passam a sair pelo pedido novo.
        ..idPedido = null
        ..servicoConcluido = false
        // #240: o cancelamento (ou a falta de acordo) era do pedido de
        // antes; senão o chat continuava "Conversa encerrada".
        ..cancelamento = null
        ..semAcordo = false
        ..situacaoServidor = null
        ..dicaLigarVista = false
        ..entrega = null
        ..mensagens.addAll([
          MensagemChat.divisor(
            'Novo pedido · ${diaMes(clock.now())} · '
            '${(descricao ?? '').trim().isEmpty ? servico : descricao}',
          ),
          MensagemChat(
            texto: Exemplos.ligados
                ? 'Oi ${conta.nome}! Aceitei, já te mando o valor.'
                : distancia
                ? 'Oi! Aceitei seu pedido. Me conta o que você imagina?'
                : 'Oi! Aceitei seu pedido. Posso ir agora.',
            hora: horaAgora(),
          ),
        ])
        // RN-179: segue o fluxo normal (valor, confirmação, código…).
        // Protótipo: o valor já chega enviado.
        ..valor = Exemplos.ligados
            ? ValorProposta(visita: 40, servico: 110)
            : null;
      conversas = [
        anterior,
        for (final c in conversas)
          if (c != anterior) c,
      ];
      notifyListeners();
      return anterior;
    }
    // RN-87/RN-90: a mesma pessoa de novo continua a conversa (nada some).
    final atual = conversas
        .where((c) => c.nome == nome && c.emAndamento)
        .firstOrNull;
    if (atual != null) {
      atual.foto = foto ?? atual.foto;
      atual.mensagens.add(
        MensagemChat(
          texto: 'Oi! Aceitei também o seu pedido de ${servico.toLowerCase()}.',
          hora: horaAgora(),
        ),
      );
      conversas = [
        atual,
        for (final c in conversas)
          if (c != atual) c,
      ];
      notifyListeners();
      return atual;
    }
    final c = Conversa(
      nome: nome,
      profissao: profissao,
      feminino: feminino,
      servico: servico,
      descricao: descricao ?? servico,
      rua: rua,
      quando: 'agora',
      emAndamento: true,
      online: true,
      distancia: distancia,
      mensagens: [
        MensagemChat(
          texto: distancia
              ? 'Oi! Aceitei seu pedido. Me conta o que você imagina?'
              : 'Oi! Aceitei seu pedido. Posso ir agora.',
          hora: horaAgora(),
        ),
      ],
      // RN-26: o profissional manda o valor (visita + serviço) pelo chat;
      // o cliente confirma o total uma vez. Protótipo: já chega enviado.
      // RN-95: à distância, só o serviço.
      valor: !Exemplos.ligados
          ? null
          : distancia
          ? ValorProposta(visita: 0, servico: 250, distancia: true, sinal: 75)
          : ValorProposta(visita: 40, servico: 150),
    )..foto = foto;
    conversas = [c, ...conversas];
    notifyListeners();
    return c;
  }

  /// RN-300: o cliente recusou o 3º valor: nada é cobrado e a conversa
  /// fica só para leitura.
  void recusarValor(Conversa c, {DateTime? agora}) {
    c.semAcordo = true;
    registroAtendimentos.registrar(c.nome, 'sem acordo', quem: 'cliente');
    _semAcordoEm[c.nome] = agora ?? clock.now();
    notifyListeners();
  }

  /// RN-320/RN-321: o cliente cancelou o pedido desta conversa.
  void cancelarPedido(Conversa c, CancelamentoPedido cancelamento) {
    c.cancelamento = cancelamento;
    registroAtendimentos.registrar(c.nome, 'cancelado', quem: 'cliente');
    notifyListeners();
  }

  /// RN-44: o profissional cancelou: nada é cobrado e a reserva (se
  /// havia valor confirmado) é liberada.
  /// #335: encerrou sem concluir: [cobrado] é a visita ou o deslocamento.
  void profissionalCancelou(
    Conversa c, {
    DateTime? agora,
    double cobrado = 0,
    double? km,
  }) {
    if (c.cancelamento != null) return;
    final v = c.valor;
    c.cancelamento = CancelamentoPedido(
      em: agora ?? clock.now(),
      porVoce: false,
      cobrado: cobrado,
      km: km,
      reserva: v != null && v.situacao == SituacaoValor.confirmado
          ? v.total
          : null,
    );
    registroAtendimentos.registrar(c.nome, 'cancelado', quem: 'profissional');
    notifyListeners();
  }

  /// RN-325: negociação sem valor confirmado e parada há 30 min: o Tatu
  /// encerra, nada é cobrado e não entra em Concluídos.
  void encerrarSemResposta(Conversa c, {DateTime? agora}) {
    if (c.cancelamento != null) return;
    c.cancelamento = CancelamentoPedido(
      em: agora ?? clock.now(),
      porVoce: false,
      semResposta: true,
    );
    notifyListeners();
  }

  /// RN-238: quando houve "Sem acordo" com cada profissional.
  final _semAcordoEm = <String, DateTime>{};

  /// RN-238: depois de "Sem acordo", "Chamar a [nome]" só volta nesta
  /// data (nulo = já pode chamar).
  DateTime? chamarDeNovoEm(String profissional, {DateTime? agora}) {
    final em = _semAcordoEm[profissional];
    if (em == null) return null;
    final libera = em.add(Limites.esperaSemAcordo);
    return libera.isAfter(agora ?? clock.now()) ? libera : null;
  }

  /// RN-223: reserva o valor do card. Falso = recusado, vencido ou já não
  /// vale (nada muda no que estava combinado).
  bool reservarValor(Conversa c, {Cartao? cartao, bool pix = false}) {
    final v = c.valor;
    if (v == null) return false;
    if (v.pagamento?.expirado ?? false) return false;
    if (v.situacao == SituacaoValor.expirado) return false;
    final usado = cartao ?? pagamentos.padrao;
    // Reserva com chave única: confirmar de novo não reserva duas vezes.
    final chave =
        'reserva:${c.nome}:${v.rodada}:'
        '${v.enviadoEm.microsecondsSinceEpoch}:${usado?.id}';
    if (!pix &&
        !idempotencia.executar(chave, () => pagamentos.reservar(usado))) {
      v.pagamento = PagamentoValor(
        situacao: SituacaoPagamento.recusado,
        desde: v.pagamento?.desde,
        cartaoRecusado: usado?.titulo,
      );
      notifyListeners();
      return false;
    }
    return true;
  }

  /// O cliente confirma o valor: fica reservado e só é cobrado no fim.
  /// À distância, começa a entrega e o sinal é cobrado agora (RN-103).
  /// RN-222/RN-223: confirma o valor reservando no [cartao] (o padrão,
  /// se nulo) ou com o Pix pago ([pix]). Reserva recusada: nada muda no
  /// atendimento (o profissional não sai) e o card mostra "Cartão
  /// recusado". Devolve se o pagamento ficou garantido.
  bool confirmarValor(Conversa c, {Cartao? cartao, bool pix = false}) {
    if (!reservarValor(c, cartao: cartao, pix: pix)) return false;
    final v = c.valor!;
    v.pagamento = PagamentoValor(situacao: SituacaoPagamento.garantido);
    v.situacao = SituacaoValor.confirmado;
    // RN-140: valor novo confirmado, a ligação volta a existir.
    c.servicoConcluido = false;
    // RN-181: novo valor confirmado no chat de um serviço concluído vira
    // um atendimento novo (aparece na Atividade). Sem confirmação, nada.
    if (v.novo) c._emAndamento = true;
    // Com o servidor, o trabalho vem de lá (`trabalho_distancia.dart`).
    if (c.distancia && ponte == null) {
      c.entrega = EntregaDistancia(confirmadoEm: clock.now());
      c.mensagens.add(
        MensagemChat.marcador(
          v.sinal > 0
              ? 'Valor confirmado · sinal de ${reaisInteiros(v.sinal)} pago'
              : 'Valor confirmado · ${reais(v.total)}',
        ),
      );
    }
    notifyListeners();
    return true;
  }

  /// RN-224: "Pagar com Pix": gera o código (vale 30 minutos). O prazo
  /// para pagar continua contando do primeiro "Cartão recusado".
  void gerarPix(Conversa c) {
    final v = c.valor;
    if (v == null || (v.pagamento?.garantido ?? false)) return;
    final agora = clock.now();
    v.pagamento = PagamentoValor(
      situacao: SituacaoPagamento.pixAguardando,
      desde: v.pagamento?.desde ?? agora,
      cartaoRecusado: v.pagamento?.cartaoRecusado,
      pixAte: agora.add(RegrasPagamento.validadePix),
    );
    notifyListeners();
  }

  /// RN-223/RN-224: sem pagamento no prazo, o valor expira: nada é
  /// cobrado, o profissional fica livre e ninguém leva falta.
  void conferirPagamento(Conversa c, {DateTime? agora}) {
    final p = c.valor?.pagamento;
    if (p == null || !p.pendente) return;
    if ((agora ?? clock.now()).isBefore(p.prazo)) return;
    p.situacao = SituacaoPagamento.expirado;
    // RN-223: só a parte nova para; o combinado continua.
    if (c.valor!.noServico) {
      _fecharNovoValor(c);
      return notifyListeners();
    }
    c.mensagens.add(
      MensagemChat.marcador('Valor expirado sem pagamento · nada foi cobrado'),
    );
    notifyListeners();
  }

  // ---------- Entrega à distância (RN-99 a RN-105) ----------

  /// RN-99: o profissional manda uma prévia protegida (protótipo).
  void receberPrevia(Conversa c, {DateTime? em}) {
    c.mensagens.add(MensagemChat.previa(em ?? clock.now()));
    notifyListeners();
  }

  /// RN-100/RN-101: o profissional manda uma entrega (no máximo 2): um
  /// arquivo ou, RN-125, o link do site.
  void receberEntrega(
    Conversa c, {
    DateTime? em,
    String? arquivo,
    String? detalhe,
    String? link,
  }) {
    final e = c.entrega;
    if (e == null || e.ultima) return;
    e
      ..enviadas += 1
      ..situacao = SituacaoEntrega.aguardando;
    c.mensagens.add(
      MensagemChat(
        entrega: e.enviadas,
        arquivo:
            link ??
            arquivo ??
            (e.enviadas == 1 ? 'entrega-final.zip' : 'entrega-final-v2.zip'),
        arquivoDetalhe: link != null
            ? 'Link do site · verificado'
            : detalhe ?? 'ZIP · 8 MB',
        entregueEm: em ?? clock.now(),
        link: link,
      ),
    );
    notifyListeners();
  }

  // ---------- Conta suspensa (RN-128 a RN-132) ----------

  /// Em que ponto está o atendimento desta conversa ([ponto] vem do
  /// pedido em andamento quando o profissional já saiu).
  AtendimentoAberto atendimentoDe(Conversa c, {PontoAtendimento? ponto}) {
    final v = c.valor;
    final confirmado = v?.situacao == SituacaoValor.confirmado;
    return AtendimentoAberto(
      ponto:
          ponto ??
          (confirmado
              ? PontoAtendimento.confirmado
              : PontoAtendimento.combinando),
      visita: v?.visita ?? 0,
      servico: v?.servico ?? 0,
      sinal: confirmado ? (v?.sinal ?? 0) : 0,
      entregas: c.entrega?.enviadas ?? 0,
      parcelas: v?.parcelas ?? 1,
      feminino: c.feminino,
    );
  }

  /// RN-129/RN-130: o profissional desta conversa foi suspenso. A reserva
  /// é liberada, o sinal sem entrega volta e o Tatu avisa no chat.
  Encerramento profissionalSuspenso(
    Conversa c, {
    PontoAtendimento? ponto,
    DateTime? agora,
  }) {
    final e = RegrasSuspensao.profissionalSuspenso(
      atendimentoDe(c, ponto: ponto),
      agora ?? clock.now(),
    );
    c.encerramento = e;
    notifyListeners();
    return e;
  }

  /// RN-129/RN-131: a conta do cliente (esta) foi suspensa. Todos os
  /// atendimentos em andamento são encerrados; o profissional recebe pelo
  /// que já fez. Devolve o encerramento de cada um.
  /// [pontos]: ponto de cada atendimento pelo nome do profissional (vem
  /// do pedido em andamento).
  List<Encerramento> clienteSuspenso({
    Map<String, PontoAtendimento> pontos = const {},
  }) {
    final r = <Encerramento>[];
    for (final c in conversas.where((c) => c.emAndamento).toList()) {
      final e = RegrasSuspensao.clienteSuspenso(
        atendimentoDe(c, ponto: pontos[c.nome]),
      );
      c.encerramento = e;
      r.add(e);
    }
    notifyListeners();
    return r;
  }

  /// RN-140: o serviço foi concluído; a ligação deixa de existir.
  void concluirServico(Conversa c) {
    c.servicoConcluido = true;
    notifyListeners();
  }

  /// RN-140: o balão do ligar aparece uma vez.
  void verDicaLigar(Conversa c) {
    c.dicaLigarVista = true;
    notifyListeners();
  }

  /// RN-134: a mensagem denunciada some só da conversa de quem denunciou.
  void denunciarMensagem(MensagemChat m) {
    m.denunciada = true;
    notifyListeners();
  }

  /// RN-123: o arquivo denunciado some do chat de quem denunciou.
  void ocultar(Conversa c, MensagemChat m) {
    c.mensagens.remove(m);
    notifyListeners();
  }

  /// RN-100: aprovar cobra o restante e conclui.
  void aprovarEntrega(Conversa c) {
    final e = c.entrega;
    if (e == null || e.situacao != SituacaoEntrega.aguardando) return;
    e.situacao = SituacaoEntrega.aprovada;
    notifyListeners();
  }

  /// RN-101: depois da 1ª entrega, o cliente pode pedir um ajuste.
  void pedirAjuste(Conversa c, String texto) {
    final e = c.entrega;
    if (e == null || e.ultima || e.situacao != SituacaoEntrega.aguardando) {
      return;
    }
    e
      ..situacao = SituacaoEntrega.ajustePedido
      ..ajuste = texto.trim();
    c.mensagens.add(MensagemChat(texto: texto.trim(), minha: true));
    notifyListeners();
  }

  /// RN-104: depois da 2ª entrega, o cliente pode pedir reembolso; o
  /// restante fica guardado até o suporte decidir.
  void pedirReembolso(Conversa c, String motivo) {
    final e = c.entrega;
    if (e == null || !e.ultima || e.situacao != SituacaoEntrega.aguardando) {
      return;
    }
    e
      ..situacao = SituacaoEntrega.reembolsoEmAnalise
      ..motivo = motivo;
    notifyListeners();
  }

  /// RN-100: entregas sem resposta há 48 h são aprovadas sozinhas.
  /// Devolve se alguma mudou.
  bool aprovarSozinhas([DateTime? agora]) {
    final hoje = agora ?? clock.now();
    var mudou = false;
    for (final c in conversas) {
      final e = c.entrega;
      if (e == null || e.situacao != SituacaoEntrega.aguardando) continue;
      final ultima = c.mensagens.lastWhere(
        (m) => m.entrega != null,
        orElse: () => MensagemChat(),
      );
      final em = ultima.entregueEm;
      if (em != null && RegrasDistancia.aprovadaSozinha(em, hoje)) {
        e.situacao = SituacaoEntrega.aprovada;
        mudou = true;
      }
    }
    if (mudou) notifyListeners();
    return mudou;
  }

  /// RN-105: o prazo do valor (RN-89) acabou sem nenhuma entrega?
  bool semEntregaNoPrazo(Conversa c, [DateTime? agora]) {
    final e = c.entrega;
    return e != null &&
        e.enviadas == 0 &&
        e.situacao == SituacaoEntrega.semEntrega &&
        !e.esperandoMais &&
        RegrasValor.vencido(e.confirmadoEm, agora ?? clock.now());
  }

  /// RN-105: "Esperar mais".
  void esperarMais(Conversa c) {
    c.entrega?.esperandoMais = true;
    notifyListeners();
  }

  /// RN-105: "Pedir sinal de volta": vai para o suporte.
  void pedirSinalDeVolta(Conversa c) {
    final e = c.entrega;
    if (e == null || e.enviadas > 0) return;
    e.situacao = SituacaoEntrega.sinalDeVoltaPedido;
    notifyListeners();
  }

  /// RN-91: o cliente escolhe em quantas vezes paga.
  /// RN-312: folha "Pagamento" (cartão ou Pix e parcelas, RN-91). Pix
  /// é à vista.
  void escolherPagamento(
    Conversa c, {
    String? cartaoId,
    bool pix = false,
    int parcelas = 1,
  }) {
    final v = c.valor;
    if (v == null) return;
    v
      ..pix = pix
      ..cartaoId = pix ? null : cartaoId
      ..parcelas = pix ? 1 : parcelas.clamp(1, RegrasValor.maxParcelas);
    notifyListeners();
  }

  void escolherParcelas(Conversa c, int parcelas) {
    final v = c.valor;
    if (v == null) return;
    v.parcelas = parcelas.clamp(1, RegrasValor.maxParcelas);
    notifyListeners();
  }

  /// O cliente pede outro valor (total que ele quer pagar).
  void pedirOutroValor(Conversa c, double total) {
    final v = c.valor;
    if (v == null) return;
    v
      ..pedido = total
      ..situacao = SituacaoValor.pediuOutro;
    notifyListeners();
  }

  /// Resposta simulada do profissional: um novo valor no meio do caminho
  /// (a visita continua a mesma).
  /// Modo duas telas: mensagem escrita na outra janela.
  void receberMensagem(Conversa c, String texto, {DateTime? em}) {
    // #447: a hora em que foi escrita, não a em que chegou aqui.
    c.mensagens.add(
      MensagemChat(
        texto: texto,
        hora: em == null ? horaAgora() : horaDe(em),
        em: em,
      ),
    );
    if (em != null) c.ultimaEmServidor = em;
    aoVivo.chegouMensagem(c.canal);
    // Fora desta conversa: conta como não lida (RN-155) e toca o som.
    if (vendo != c) {
      c.naoLidas++;
      avisarNoTopo(c, texto);
    } else {
      _lerNaTela(c);
    }
    notifyListeners();
  }

  /// #288: o arquivo não chegou ao servidor: sai da conversa.
  void tirar(Conversa c, MensagemChat m) {
    c.mensagens.remove(m);
    notifyListeners();
  }

  /// #278/#285: som e aviso no topo, fora da conversa.
  void avisarNoTopo(
    Conversa c,
    String texto, {
    bool abreAtendimento = false,
    bool doAtendimento = false,
    bool encerrado = false,
    bool sempre = false,
  }) {
    SomMensagem.tocar();
    avisoMensagem.chegou(
      MensagemChegou(
        nome: c.nome,
        texto: resumoDaMensagem(texto),
        foto: c.foto,
        pedido: c.idPedido ?? pedidoEmConversa,
        doProfissional: false,
        abreAtendimento: abreAtendimento,
        abreEncerrado: encerrado,
        jaNaTela: () =>
            !sempre &&
            ((!abreAtendimento && vendo == c) ||
                (doAtendimento && atendimentoNaTela)),
      ),
    );
  }

  /// #452: a hora do servidor, sem passar do relógio deste aparelho.
  static DateTime? _semFuturo(DateTime? em) =>
      em != null && em.isAfter(clock.now()) ? null : em;

  /// RN-230: antes da primeira mensagem que veio depois do valor (nulo =
  /// nenhuma veio).
  static int? _lugarDoValor(Conversa c, DateTime? em) {
    if (em == null) return null;
    final i = c.mensagens.indexWhere((m) => m.em.isAfter(em));
    return i < 0 ? null : i;
  }

  /// Modo duas telas: valor enviado pelo profissional na outra janela.
  /// [em]: quando foi enviado, pelo servidor (nulo = agora).
  void receberValor(
    Conversa c, {
    required double visita,
    required double servico,
    double sinal = 0,
    DateTime? em,
    bool antigo = false,
  }) {
    final antes = c.valor;
    if (antes != null) {
      c.valoresExpirados.add(
        ValorExpirado(
          total: antes.total,
          em: clock.now(),
          ancora: antes.ancora,
        ),
      );
    }
    c.valor = ValorProposta(
      visita: visita,
      servico: servico,
      sinal: sinal,
      distancia: c.distancia,
      rodada: (antes?.rodada ?? 0) + 1,
      enviadoEm: _semFuturo(em),
      ancora: _lugarDoValor(c, em) ?? c.mensagens.length,
    );
    if (!antigo && vendo != c) {
      c.naoLidas++;
      avisarNoTopo(c, 'Enviou um valor: ${reais(visita + servico)}');
    }
    notifyListeners();
  }

  /// RN-32/RN-240: novo valor no meio do serviço, ou o que aconteceu com
  /// ele no servidor. O combinado continua valendo até a confirmação.
  void receberNovoValorNoServico(
    Conversa c,
    NovoValor n, {
    bool antigo = false,
  }) {
    final v = c.valor;
    final este = v?.idProposta == n.id;
    final enviado = n.valeAte.subtract(
      RegrasValor.validadeDo(distancia: false),
    );
    // RN-230: no lugar da conversa em que foi enviado.
    final depois = c.mensagens.indexWhere((m) => m.em.isAfter(enviado));
    ValorProposta novo() => ValorProposta(
      visita: n.visita,
      servico: n.servico,
      noServico: true,
      enviadoEm: enviado,
      ancora: antigo && depois >= 0 ? depois : c.mensagens.length,
    )..idProposta = n.id;
    switch (n.situacao) {
      case SituacaoNovoValor.pendente:
        if (este || !n.esperando || c.novosValoresFechados.contains(n.id)) {
          return;
        }
        // O anterior venceu: encolhe.
        if (v != null &&
            v.noServico &&
            v.situacao != SituacaoValor.confirmado) {
          _fecharNovoValor(c);
        }
        c.valor = novo()..anterior = c.valor;
        if (!antigo && vendo != c) {
          c.naoLidas++;
          avisarNoTopo(c, 'Enviou um novo valor: ${reais(n.total)}');
        }
      case SituacaoNovoValor.confirmada:
        // Já confirmado aqui, ou a lista já trouxe o total novo.
        if (v != null &&
            v.situacao == SituacaoValor.confirmado &&
            v.total == n.total) {
          return;
        }
        // Confirmado em outro aparelho desta conta.
        final certo = este ? v! : (novo()..anterior = v);
        c.valor = certo
          ..situacao = SituacaoValor.confirmado
          ..pagamento = PagamentoValor(situacao: SituacaoPagamento.garantido);
        pedidos.novoValor(c.nome, reais(n.total));
      case SituacaoNovoValor.recusada || SituacaoNovoValor.expirada:
        c.novosValoresFechados.add(n.id);
        if (!este) return;
        _fecharNovoValor(c, recusado: n.situacao == SituacaoNovoValor.recusada);
    }
    notifyListeners();
  }

  /// RN-32: o novo valor do serviço [p] que espera a resposta (nulo = não
  /// tem).
  ValorProposta? novoValorDe(PedidoAndamento p) => conversas
      .where((c) => c.nome == p.profissional)
      .map((c) => c.valor)
      .where(
        (v) =>
            v != null &&
            v.noServico &&
            v.situacao == SituacaoValor.aguardandoVoce &&
            v.valeAte.isAfter(clock.now()),
      )
      .firstOrNull;

  /// O cliente recusou aqui (o servidor já guardou).
  void recusarNovoValor(Conversa c) {
    if (!(c.valor?.noServico ?? false)) return;
    _fecharNovoValor(c, recusado: true);
    notifyListeners();
  }

  /// Encolhe o novo valor numa linha e volta o combinado.
  void _fecharNovoValor(Conversa c, {bool recusado = false}) {
    final v = c.valor!;
    c.valoresExpirados.add(
      ValorExpirado(
        total: v.total,
        em: recusado ? clock.now() : v.expiradoEm ?? clock.now(),
        ancora: v.ancora,
        recusado: recusado,
      ),
    );
    if (v.idProposta case final id?) c.novosValoresFechados.add(id);
    c.valor = v.anterior;
  }

  void profissionalResponde(Conversa c) {
    final v = c.valor;
    if (v == null || v.situacao != SituacaoValor.pediuOutro) return;
    final meio = ((v.total + (v.pedido ?? v.total)) / 2 / 10).round() * 10.0;
    _novoValor(
      c,
      servico: (meio - v.visita).clamp(0, double.infinity).toDouble(),
      rodada: v.rodada + 1,
    );
    notifyListeners();
  }

  /// RN-229/RN-230: chega um valor novo da mesma pessoa: o anterior expira
  /// (linha cinza no lugar dele) e o novo entra depois das mensagens.
  void _novoValor(Conversa c, {required double servico, required int rodada}) {
    final v = c.valor!;
    c.valoresExpirados.add(
      ValorExpirado(total: v.total, em: clock.now(), ancora: v.ancora),
    );
    c.valor = ValorProposta(
      visita: v.visita,
      servico: servico,
      rodada: rodada,
      descricao: v.descricao,
      novo: v.novo,
      distancia: v.distancia,
      parcelas: v.parcelas,
      sinal: v.sinal,
      validade: v.validade,
      ancora: c.mensagens.length,
    );
  }

  /// RN-229: passou da validade sem confirmar: expira (nada é cobrado).
  /// Com o pagamento em andamento, vale a RN-223.
  void conferirValidade(Conversa c, {DateTime? agora}) {
    final v = c.valor;
    if (v == null || v.pagamento != null) return;
    if (v.situacao != SituacaoValor.aguardandoVoce &&
        v.situacao != SituacaoValor.pediuOutro) {
      return;
    }
    if ((agora ?? clock.now()).isBefore(v.valeAte)) return;
    if (v.noServico) {
      // RN-32: venceu: continua valendo o combinado.
      v.expiradoEm = v.valeAte;
      _fecharNovoValor(c);
      return notifyListeners();
    }
    v
      ..situacao = SituacaoValor.expirado
      ..expiradoEm = v.valeAte;
    notifyListeners();
  }

  /// RN-229: o pedido foi cancelado: o valor em aberto expira.
  void expirarPorCancelamento(Conversa c) {
    final v = c.valor;
    if (v == null ||
        v.situacao == SituacaoValor.confirmado ||
        v.situacao == SituacaoValor.expirado) {
      return;
    }
    v
      ..situacao = SituacaoValor.expirado
      ..expiradoEm = clock.now();
    notifyListeners();
  }

  /// RN-229: "Pedir de novo": avisa o profissional que o cliente quer um
  /// novo valor.
  /// RN-237: uma vez por card; de novo não faz nada (devolve falso).
  bool pedirValorDeNovo(Conversa c) {
    final v = c.valor;
    if (v == null || v.pedidoDeNovo) return false;
    v.pedidosDeNovo++;
    c.mensagens.add(
      MensagemChat.marcador(
        'Você pediu um novo valor ${c.feminino ? 'à' : 'ao'} ${c.primeiroNome}',
      ),
    );
    notifyListeners();
    return true;
  }

  /// Protótipo: o profissional manda o valor de novo.
  void profissionalReenviaValor(Conversa c) {
    final v = c.valor;
    if (v == null || v.situacao != SituacaoValor.expirado) return;
    _novoValor(c, servico: v.servico, rodada: v.rodada);
    notifyListeners();
  }

  /// A conversa que está na tela agora (nula = nenhuma).
  Conversa? Function()? conversaNaTela;
  Conversa? get vendo => conversaNaTela?.call();

  /// App de verdade (issue #95): abriu a conversa, avisa o servidor que
  /// leu. Nulo nos testes e no modo com exemplos.
  static void Function(String conversa, DateTime? ate)? aoLer;

  /// RN-372: só é "lida" com a conversa na tela e o app aberto na frente.
  void _lerNaTela(Conversa c) {
    if (aoVivo.segundoPlano) return;
    if (c.canal case final id?) aoLer?.call(id, c.ultimaEmServidor);
  }

  /// Hora em que o profissional chegou, por pedido do cliente (#420).
  Map<String, DateTime> chegadas = const {};

  /// Issue #95: as conversas guardadas no servidor (ao abrir o app, ao
  /// entrar e a cada consulta). A conversa do pedido acontecendo agora
  /// ([pedidoAoVivo]) segue pelo chat do pedido; as outras recebem aqui as
  /// mensagens novas.
  void doServidor(List<ConversaServidor> lista, {String? pedidoAoVivo}) {
    chegadas = {
      for (final s in lista)
        if ((s.souCliente, s.pedido, s.chegouEm) case (
          true,
          final String p,
          final DateTime em,
        ))
          p: em,
    };
    var mudou = false;
    for (final s in lista) {
      final c =
          conversas.where((c) => c.idServidor == s.id).firstOrNull ??
          conversas
              .where((c) => c.idServidor == null && c.nome == s.nome)
              .firstOrNull;
      if (c == null) {
        final nova = _daConversa(s);
        _encerrou(nova, s);
        conversas = [...conversas, nova];
        _receberNovoValor(nova, s);
        _restaurarPedido(nova, s);
        mudou = true;
        continue;
      }
      final nova = c.idServidor == null;
      // RN-181: lista de um instante antes do pedido novo: espera a próxima.
      if (c.pedidoAnterior != null &&
          s.pedido == c.pedidoAnterior &&
          c.idPedido != s.pedido) {
        continue;
      }
      // RN-181: o novo valor foi confirmado em outro aparelho.
      if (s.peloChat &&
          !s.encerrado &&
          c.servicoConcluido &&
          c.idPedido != s.pedido) {
        c
          .._emAndamento = true
          ..servicoConcluido = false
          ..valor = null;
        mudou = true;
      }
      // RN-05: a outra pessoa trocou a foto.
      if (c.foto != s.foto) {
        c.foto = s.foto;
        mudou = true;
      }
      if (_terminou(c, s, pedidoAoVivo)) mudou = true;
      if (c.idPedido == s.pedido &&
          (pedidoAoVivo == null || pedidoAoVivo == s.pedido) &&
          _encerrou(c, s)) {
        mudou = true;
      }
      if (_quandoDe(s) case final q? when q != c.quandoEm) {
        c.quandoEm = q;
        mudou = true;
      }
      c
        ..idServidor = s.id
        ..idPedido = s.pedido
        ..descricao = s.descricao
        ..situacaoServidor = s.situacao;
      // #276: até onde já chegou (pelo chat do pedido ou pela lista).
      final ate = c.ultimaEmServidor;
      if (nova || s.pedido != pedidoAoVivo) {
        c.ultimaEmServidor = s.mensagens.isEmpty ? null : s.mensagens.last.$3;
      }
      if (_restaurarPedido(c, s)) mudou = true;
      if (_completarHoras(c, s)) mudou = true;
      // Já estava aqui (chat deste aparelho) ou o pedido está acontecendo
      // agora: as mensagens chegam pelo chat do pedido.
      if (nova || s.pedido == pedidoAoVivo) {
        c.vistosServidor = s.totalMensagens;
        if (_receberNovoValor(c, s)) mudou = true;
        continue;
      }
      for (final m in s.mensagens.skip(
        (c.vistosServidor - s.pulou).clamp(0, s.mensagens.length),
      )) {
        if (m.$2 || (ate != null && !m.$3.isAfter(ate))) continue;
        c.mensagens.add(
          MensagemChat(texto: m.$1, hora: horaDe(m.$3), em: m.$3),
        );
        aoVivo.chegouMensagem(s.id);
        if (vendo != c) {
          c.naoLidas++;
          if (clock.now().difference(m.$3) < avisoMensagemRecente) {
            avisarNoTopo(c, m.$1);
          }
        } else {
          _lerNaTela(c);
        }
        mudou = true;
      }
      c.vistosServidor = s.totalMensagens;
      if (_receberNovoValor(c, s)) mudou = true;
    }
    _tirarConcluidos(lista, pedidoAoVivo);
    _acompanharAndamento(lista);
    for (final p in [...pedidos.andamentos]) {
      if (chegadas[numeroDoPedido(p)] case final em?) {
        pedidos.acertarChegada(p, em);
      }
    }
    if (mudou) notifyListeners();
    mostrarFila();
  }

  /// RN-372: a resposta do envio se perdeu (ou o app fechou antes dela): a
  /// hora em que o servidor gravou vem pela lista.
  bool _completarHoras(Conversa c, ConversaServidor s) {
    final faltam = [
      for (final m in c.mensagens)
        if (m.minha &&
            m.texto != null &&
            m.gravadaEm == null &&
            m.envio == EnvioMensagem.enviada)
          m,
    ];
    if (faltam.isEmpty) return false;
    final usadas = {for (final m in c.mensagens) ?m.gravadaEm};
    var mudou = false;
    for (final (texto, minha, em) in s.mensagens.reversed) {
      if (!minha || usadas.contains(em)) continue;
      final i = faltam.lastIndexWhere((m) => m.texto == texto);
      if (i < 0) continue;
      faltam.removeAt(i).gravadaEm = em;
      mudou = true;
    }
    return mudou;
  }

  /// RN-87/RN-181: novo valor na conversa de um serviço concluído.
  bool _receberNovoValor(Conversa c, ConversaServidor s) {
    final n = s.novoValor;
    final v = c.valor;
    if (n == null || v?.idServidor == n.id) return false;
    if (!n.valeAte.isAfter(clock.now())) return false;
    if (v != null && v.situacao == SituacaoValor.aguardandoVoce) {
      c.valoresExpirados.add(
        ValorExpirado(total: v.total, em: clock.now(), ancora: v.ancora),
      );
    }
    c.valor = ValorProposta(
      visita: n.visita,
      servico: n.servico,
      descricao: n.descricao,
      novo: true,
      distancia: s.distancia,
      enviadoEm: n.em,
      validade: n.valeAte.difference(n.em),
      ancora: c.mensagens.length,
    )..idServidor = n.id;
    if (vendo != c) {
      c.naoLidas++;
      if (clock.now().difference(n.em) < avisoMensagemRecente) {
        avisarNoTopo(c, 'Enviou um novo valor: ${reais(n.total)}');
      }
    }
    return true;
  }

  /// RN-181: o cliente confirmou o novo valor e o servidor criou o pedido
  /// [pedido]: daqui em diante a conversa é dele.
  void virouServico(Conversa c, String pedido) {
    c
      ..pedidoAnterior = c.idPedido
      ..idPedido = pedido
      ..situacaoServidor = 'valor_confirmado'
      ..servicoConcluido = false
      ..descricao = c.valor?.descricao ?? c.descricao;
    notifyListeners();
  }

  /// RN-321/RN-301: cancelado ou sem acordo no servidor: a conversa fica só
  /// para leitura, também ao reabrir o app (#284).
  static bool _encerrou(Conversa c, ConversaServidor s) {
    if (s.situacao == 'sem_acordo' && !c.semAcordo) {
      c.semAcordo = true;
      return true;
    }
    final em = s.canceladoEm;
    if (s.situacao != 'cancelado' || em == null || c.cancelamento != null) {
      return false;
    }
    c.cancelamento = CancelamentoPedido(
      em: em,
      porVoce: s.canceladoPor == 'cliente',
      semResposta: s.canceladoPor == 'tatu',
      cobrado: s.deslocamento + s.visitaCobrada,
      km: s.deslocamentoKm,
      sinal: s.sinal,
      sinalVolta: s.sinal > 0 && s.sinalPago == 0,
      pix: s.pix,
      reserva: s.valor,
    );
    return true;
  }

  /// #267: o serviço terminou com a conversa aberta aqui: vai para
  /// "Anteriores", com a marca, como ao reabrir o app (RN-42). Só vale
  /// para o pedido que já estava nela: a lista pode ter saído do servidor
  /// um instante antes de um pedido novo.
  bool _terminou(Conversa c, ConversaServidor s, String? aoVivo) {
    final em = s.concluidoEm;
    if (em == null || !s.concluido || c.servicoConcluido) return false;
    if (c.idPedido != s.pedido || (aoVivo != null && aoVivo != s.pedido)) {
      return false;
    }
    c
      .._emAndamento = false
      ..servicoConcluido = true
      ..concluidoEm = diaMes(em)
      ..valor = null
      ..mensagens.add(_marcaConcluido(s, em));
    return true;
  }

  /// Hora do último acontecimento da conversa (mensagem ou conclusão).
  static DateTime? _quandoDe(ConversaServidor s) {
    final m = s.mensagens.isEmpty ? null : s.mensagens.last.$3;
    final f = s.concluidoEm;
    if (m == null) return f;
    return f != null && f.isAfter(m) ? f : m;
  }

  /// Issue #119 (RN-355): mensagem que ainda está na fila aparece no fim da
  /// conversa com "Enviando…", também depois de reabrir o app.
  void mostrarFila() {
    var mudou = false;
    for (final c in conversas) {
      final pedido = c.idPedido;
      if (pedido == null) continue;
      for (final t in filaMensagens.tirarVoltaram(pedido)) {
        c.mensagens.add(
          MensagemChat(texto: t, minha: true, hora: horaAgora())
            ..envio = EnvioMensagem.enviando,
        );
        mudou = true;
      }
    }
    if (mudou) notifyListeners();
  }

  /// Foto de quem está do outro lado (para os cartões da Atividade, que
  /// mostravam só as iniciais).
  FotoPerfil? fotoDe(String nome) => conversas
      .where((c) => c.nome == nome && c.foto != null)
      .firstOrNull
      ?.foto;

  /// Selo do cartão (no lugar do "12 min" inventado) por situação.
  static const _seloDe = {
    'valor_confirmado': 'Combinado',
    'a_caminho': 'A caminho',
    'chegou': 'Chegou',
    'em_servico': 'Em serviço',
    'aguardando_confirmacao': 'Concluído',
  };

  /// Etapa do acompanhamento (RN-165) de cada situação do servidor.
  static const _etapaDe = {
    'valor_confirmado': 2,
    'a_caminho': 3,
    'chegou': 3,
    'em_servico': 4,
    'aguardando_confirmacao': 4,
  };

  /// O cliente reabriu o app (ou abriu em outro aparelho) com o valor já
  /// pago: o card do valor continua confirmado no chat e o pedido volta
  /// para "Em andamento" na etapa em que está no servidor. Antes o chat
  /// mostrava "Confirmar" de novo e o pedido sumia do andamento.
  bool _restaurarPedido(Conversa c, ConversaServidor s) {
    if (!s.souCliente) return false;
    // RN-207: virou retorno: quem aparece na Atividade é o card dele.
    if (meusRetornos.doPedido(s.pedido) != null) return false;
    final etapa = _etapaDe[s.situacao];
    final total = s.valor;
    if (etapa == null || total == null) return false;
    var mudou = false;
    final v = c.valor;
    // RN-32: o novo valor do serviço ainda espera a resposta aqui.
    if (v == null || (v.situacao != SituacaoValor.confirmado && !v.noServico)) {
      c.valor =
          ValorProposta(
              visita: s.visita,
              servico: total - s.visita,
              sinal: s.sinal,
              distancia: s.distancia,
              situacao: SituacaoValor.confirmado,
              novo: s.peloChat,
              descricao: s.peloChat ? s.descricao : null,
              enviadoEm: _semFuturo(s.valorEm),
              ancora: _lugarDoValor(c, s.valorEm),
            )
            ..pix = s.pix
            ..pagamento = PagamentoValor(situacao: SituacaoPagamento.garantido);
      mudou = true;
    } else if (s.pix && !v.pix && !v.noServico) {
      // #451: o que estava guardado no aparelho ainda não sabia do Pix.
      v.pix = true;
      mudou = true;
    }
    if (pedidos.doProfissional(c.nome) == null) {
      // #243: as horas de verdade (o tempo de espera não recomeça).
      final agora = clock.now();
      pedidos.aceitar(
        PedidoAndamento(
          servico: s.profissao,
          profissao: s.profissao,
          profissional: c.nome,
          idServidor: s.pedido,
          mulher: s.feminino,
          nota: '',
          endereco: s.bairro,
          descricao: s.descricao,
          valor: reais(total),
          pagamento: s.pix ? 'Pix' : '',
          visita: s.visita,
          distancia: s.distancia,
          sinal: s.sinal,
          pix: s.pix,
          // RN-95: sem rota nem código, o trabalho já começou.
          etapasFeitas: s.distancia ? 3 : etapa,
          chegaEm: s.distancia ? '' : _seloDe[s.situacao] ?? '',
          confirmadoEm: agora,
          saiuEm: s.distancia
              ? null
              : etapa >= 3
              ? s.saiuEm ?? agora
              : null,
          chegouEm: !s.distancia && (s.situacao == 'chegou' || etapa == 4)
              ? s.chegouEm ?? agora
              : null,
          iniciadoEm: etapa == 4 ? s.iniciadoEm ?? agora : null,
          concluidoEm: !s.distancia && s.situacao == 'aguardando_confirmacao'
              ? s.profissionalConcluiuEm ?? agora
              : null,
        ),
      );
      mudou = true;
    }
    return mudou;
  }

  /// O número no servidor do serviço [p]. Sem ele guardado, vale a conversa
  /// com a pessoa; com duas de mesmo nome, só a que está aberta. Na dúvida,
  /// nulo: nunca o pedido de outra pessoa.
  String? numeroDoPedido(PedidoAndamento p) {
    if (p.idServidor case final id?) return id;
    final ids = {
      for (final c in conversas)
        if (c.nome == p.profissional) ?c.idPedido,
    };
    if (ids.length == 1) return ids.single;
    return ids.contains(pedidoEmConversa) ? pedidoEmConversa : null;
  }

  /// RN-207: o serviço que esperava confirmação e virou retorno sai de "Em
  /// andamento" (o retorno pode chegar depois da conversa).
  void tirarOsDeRetorno() {
    for (final p in [...pedidos.andamentos]) {
      if (p.aguardandoConfirmacao &&
          meusRetornos.doPedido(numeroDoPedido(p))?.souCliente == true) {
        pedidos.foiParaRetorno(p);
      }
    }
  }

  /// RN-31: o servidor já concluiu o pedido (as 2 horas acabaram com o app
  /// fechado): sai de "Em andamento". O card de Concluídos vem do servidor.
  void _tirarConcluidos(List<ConversaServidor> lista, String? aoVivo) {
    final feitos = {
      for (final s in lista)
        if (s.souCliente && s.concluido && s.pedido != aoVivo) s.pedido,
    };
    if (feitos.isEmpty) return;
    var saiu = false;
    for (final p in [...pedidos.andamentos]) {
      if ((p.aguardandoConfirmacao || p.distancia) &&
          feitos.contains(numeroDoPedido(p))) {
        pedidos.concluidoNoServidor(p);
        saiu = true;
      }
    }
    if (saiu) aoConcluir?.call();
  }

  /// Um serviço foi concluído pelo servidor: relê o histórico.
  static void Function()? aoConcluir;

  /// Volta a acompanhar o pedido em andamento, mesmo sem abrir o chat: "a
  /// caminho", a posição, "cheguei" e o código vêm do servidor. Confere a
  /// cada lista: a primeira vem do que está guardado no aparelho, antes
  /// de existir a ligação com o servidor (e aí não dá para acompanhar).
  void _acompanharAndamento(List<ConversaServidor> lista) {
    final reabrir = reabrirConversaCliente;
    if (reabrir == null || pedidoAcompanhado != null) return;
    final s = lista
        .where(
          (s) =>
              s.souCliente &&
              // À distância, depois de combinado, basta a lista.
              (!s.distancia || s.situacao == 'negociando') &&
              // O que acabou de terminar não volta por uma lista atrasada.
              s.pedido != pedidoEmConversa &&
              // Combinando também: o valor chega sem precisar abrir o chat.
              (s.situacao == 'negociando' || _etapaDe.containsKey(s.situacao)),
        )
        .firstOrNull;
    final c = s == null
        ? null
        : conversas.where((c) => c.idServidor == s.id).firstOrNull;
    if (s == null || c == null) return;
    final ultima = c.ultimaEmServidor;
    ladoCliente.comecou(c, manterValor: s.situacao != 'negociando');
    reabrir(
      s.pedido,
      desde: ultima
          ?.add(const Duration(milliseconds: 1))
          .toUtc()
          .toIso8601String(),
    );
  }

  Conversa _daConversa(ConversaServidor s) {
    final concluido = s.concluidoEm;
    final mensagens = <MensagemChat>[];
    var marcou = false;
    for (final m in s.mensagens) {
      // RN-42: a marca do serviço concluído fica onde ele terminou.
      if (!marcou && concluido != null && m.$3.isAfter(concluido)) {
        mensagens.add(_marcaConcluido(s, concluido));
        marcou = true;
      }
      mensagens.add(
        MensagemChat(texto: m.$1, minha: m.$2, hora: horaDe(m.$3), em: m.$3)
          ..gravadaEm = m.$2 ? m.$3 : null,
      );
    }
    if (!marcou && concluido != null) {
      mensagens.add(_marcaConcluido(s, concluido));
    }
    return Conversa(
        nome: s.nome,
        profissao: profissaoNoGenero(s.profissao, feminino: s.feminino),
        feminino: s.feminino,
        servico: s.profissao,
        descricao: s.descricao,
        rua: s.bairro,
        quando: diaMes(clock.now()),
        mensagens: mensagens,
        emAndamento: !s.encerrado,
        naoLidas: s.naoLidas,
        concluidoEm: concluido == null ? null : diaMes(concluido),
        distancia: s.distancia,
      )
      ..idServidor = s.id
      ..quandoEm = _quandoDe(s)
      ..idPedido = s.pedido
      ..situacaoServidor = s.situacao
      ..ultimaEmServidor = s.mensagens.isEmpty ? null : s.mensagens.last.$3
      ..vistosServidor = s.totalMensagens
      ..foto = s.foto
      ..servicoConcluido = s.concluido;
  }

  static MensagemChat _marcaConcluido(ConversaServidor s, DateTime em) =>
      MensagemChat.concluido(
        s.valor == null
            ? 'Serviço concluído · ${diaMes(em)}'
            : 'Serviço concluído · ${reais(s.valor!)} · ${diaMes(em)}',
        em: em,
      );

  void marcarLida(Conversa c) {
    _lerNaTela(c);
    if (c.naoLidas == 0) return;
    c.naoLidas = 0;
    notifyListeners();
  }

  /// RN-355 (5): com o servidor, a mensagem sem internet entra na fila
  /// ("Enviando…") em vez de "Não enviada".
  static bool filaLigada = false;

  void enviar(Conversa c, MensagemChat m) {
    if (semInternet) {
      m.envio = filaLigada ? EnvioMensagem.enviando : EnvioMensagem.falhou;
    }
    c.mensagens.add(m);
    notifyListeners();
  }

  /// RN-347/RN-352: o servidor não aceitou a mensagem [texto]: a última
  /// minha com esse texto fica "Não enviada · Tentar de novo".
  void marcarRecusada(String texto) =>
      marcarEnvio(texto, EnvioMensagem.recusada);

  /// Issue #154: recusada por limite, a mensagem sai da conversa.
  void removerRecusada(String texto) {
    for (final c in conversas) {
      for (var i = c.mensagens.length - 1; i >= 0; i--) {
        final m = c.mensagens[i];
        if (m.minha && m.texto == texto) {
          c.mensagens.removeAt(i);
          notifyListeners();
          return;
        }
      }
    }
  }

  /// A minha mensagem com o texto [texto] passa para [envio], na conversa
  /// do [pedido] (a que nasceu aqui pode ainda não saber o pedido). Com
  /// textos iguais, a resposta é da mais antiga que está "Enviando…".
  /// [em]: a hora em que o servidor gravou (RN-372).
  void marcarEnvio(
    String texto,
    EnvioMensagem envio, {
    String? pedido,
    DateTime? em,
  }) {
    for (final c in conversas) {
      if (pedido != null && c.idPedido != null && c.idPedido != pedido) {
        continue;
      }
      final minhas = c.mensagens.where((m) => m.minha && m.texto == texto);
      if (minhas.isEmpty) continue;
      final m = envio == EnvioMensagem.enviando
          ? minhas.last
          : minhas
                    .where((m) => m.envio == EnvioMensagem.enviando)
                    .firstOrNull ??
                minhas.where((m) => m.gravadaEm == null).firstOrNull ??
                minhas.last;
      final gravou = em != null && m.gravadaEm == null;
      if (m.envio == envio && !gravou) return;
      if (gravou) m.gravadaEm = em;
      m.envio = envio;
      notifyListeners();
      return;
    }
  }

  /// "Tentar de novo": envia se a internet voltou.
  void reenviar(MensagemChat m) {
    if (!semInternet) m.envio = EnvioMensagem.enviada;
    notifyListeners();
  }

  /// Testes: com e sem internet (RN-355 (5)).
  void definirSemInternet(bool valor) => conexao.definir(valor);

  void definirCobranca(bool valor) {
    cobrancaPendente = valor;
    notifyListeners();
  }

  /// Para a demo do estado vazio.
  void limpar() {
    conversas = [];
    cobrancaPendente = false;
    aoVivo.limpar();
    trabalhosDistancia.limpar();
    notifyListeners();
  }
}

/// Hora atual no formato 14:32.
String horaAgora() {
  final n = DateTime.now();
  return '${n.hour.toString().padLeft(2, '0')}:'
      '${n.minute.toString().padLeft(2, '0')}';
}

/// Instância única usada pelo app enquanto não há backend.
final conversas = ConversasRepo();
