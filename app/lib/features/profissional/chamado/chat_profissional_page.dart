import '../../../data/anexo_chat.dart';
import '../../../data/login.dart';
import '../../../data/perfil.dart';
import '../../../data/aviso_mensagem.dart';
import '../../../shared/widgets/anexo_chat.dart';
import '../../../data/regras_valor.dart';
import '../../../features/cliente/foto/camera_desativada_page.dart';
import '../../../data/aviso_limite_chat.dart';
import '../../../data/limite_chat.dart';
import '../../../data/duas_telas/ponte.dart';
import '../../../data/guardado/fila_mensagens.dart';
import '../../../data/guardado/guardados.dart';
import '../../../data/pedido_servidor.dart';
import '../../../shared/widgets/nota_icone.dart';
import '../../../shared/widgets/selo_plano_fixo.dart';
import '../../../data/dicas.dart' show RegrasDicas;
import '../../../shared/widgets/dica.dart';
import '../../entrada/dicas/dicas_page.dart' show abrirArtigoDica;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../cliente/mensagens/entrega_distancia.dart'
    show CaixaEmAnalise, LinhaArquivo;
import '../../../data/trabalho_distancia.dart';
import '../../../data/anexos.dart' show seletorEntrega;
import '../../../data/arquivos_servidor.dart';
import '../../../data/limites_servidor.dart' show novaChave;
import '../../entrada/chat_encerrado.dart';
import '../../../shared/widgets/menu_contexto.dart';
import '../../cliente/mensagens/cartao_valor.dart' show horaMinuto;
import '../../entrada/conta_suspensa_page.dart';
import 'escolher_entrega.dart';
import '../../entrada/denunciar_arquivo.dart';
import '../../../data/arquivos_seguros.dart';
import '../../../core/theme/tatu_theme.dart';
import '../../../data/regras_distancia.dart';
import '../../../data/atendimento_profissional.dart';
import 'ainda_vai.dart';
import '../../../data/profissional.dart';
import '../../../data/prazos.dart';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../shared/widgets/linha_do_tempo.dart' show SeloVerde;

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/servico_profissional.dart';
import '../../../data/ajuda.dart';
import '../../../data/conversas.dart' show conversas;
import '../../../data/conversas_profissional.dart';
import '../../../data/exemplos.dart';
import '../../../shared/formatadores.dart';
import '../../../shared/widgets/folha.dart';
import '../../cliente/ajuda/ajuda_page.dart';
import '../../cliente/mensagens/denunciar_page.dart';
import '../../../shared/widgets/avatar_iniciais.dart';
import '../../../shared/widgets/back_circle_button.dart';
import '../../../shared/widgets/chat.dart';
import '../../../shared/widgets/opcao_selecionavel.dart';
import '../../../shared/widgets/tatu_chip.dart';
import '../../../shared/widgets/tela_permissao.dart';
import '../servico/andamento_page.dart';
import 'enviar_valor_sheet.dart';
import '../../../data/denuncias.dart';
import '../../entrada/denunciar_mensagem.dart';
import '../../entrada/ligacao_page.dart';
import '../../../data/ligacao.dart';

import 'package:clock/clock.dart';

import '../../../data/ao_vivo.dart';
import '../../../data/conversa_servidor.dart' show horaDe, validoAte;
import '../../../shared/widgets/ao_vivo_chat.dart';

import '../../../data/meus_retornos.dart';
import '../../../data/retorno.dart' show diaDoPedido;
import '../../../data/retorno_v98.dart';
import '../../entrada/retorno_ligado.dart' show abrirRetorno;
import '../servico/conclusao_page.dart';

import '../../../data/novo_valor.dart';
import '../../../data/plano_fixo.dart';
import '../../../data/pagamento.dart';
import '../plano_fixo/plano_fixo_profissional.dart';
import '../../../shared/widgets/negociacao_plano.dart';
import '../../cliente/plano_fixo/plano_fixo.dart' show respostaValorPlano;

/// Cada lado pode propor até 3 valores.
const maxRodadas = 3;

/// Os chats abertos agora (na frente ou atrás de outra tela).
final _abertos = <_ChatProfissionalPageState>{};

/// Modo duas telas, janela do profissional: com o chat fechado, a
/// conversa guarda o que o cliente mandou; mensagem fora do chat toca o
/// som (RN-155).
StreamSubscription<Recado> ligarLadoProfissional(Ponte p) =>
    p.recados.listen((r) {
      _avisarNoTopo(r);
      // RN-321: o cliente cancelou (com o chat aberto ou não).
      if (r['tipo'] == 'cancelou_atendimento') {
        return receberCancelamentoDoCliente(r);
      }
      // RN-325: negociação parada há 30 min, encerrada pelo Tatu.
      if (r['tipo'] == 'encerrada_sem_resposta') {
        return atendimentoProfissional.encerradaSemResposta();
      }
      // RN-32: novo valor no meio do serviço, ou a resposta do cliente.
      if (r['tipo'] == 'novo_valor') {
        final n = NovoValor.doRecado(r);
        if (n != null && r['cliente'] != true) {
          atendimentoProfissional.receberNovoValor(n);
        }
        return;
      }
      final chats = _abertos.where((c) => c._ehDaqui(r));
      if (chats.isEmpty) conversasProfissional.receberComChatFechado(r);
      if (r['tipo'] != 'msg' || chats.any((c) => c._naTela())) return;
      final pedido = r['pedido'] as String?;
      conversasProfissional.avisarMensagem(
        conversasProfissional.conversas
                .where((c) => pedido != null && c.idPedido == pedido)
                .firstOrNull ??
            conversasProfissional.aoVivo,
        r['texto'] as String,
        pedido: pedido,
      );
    });

/// #285: o que o cliente fez aparece no topo do app para quem está em outra
/// tela.
void _avisarNoTopo(Recado r) {
  if (r['antigo'] == true || _abertos.any((c) => c._naTela())) return;
  if (atendimentoNaTela) return;
  final valor = reais((r['total'] as num? ?? 0).toDouble());
  final novo = r['tipo'] == 'novo_valor' && r['cliente'] != true
      ? NovoValor.doRecado(r)
      : null;
  final texto = switch (r['tipo']) {
    'contraproposta' => 'Pediu outro valor: $valor',
    'confirmado' => 'Confirmou o valor de $valor',
    'recusado' => 'Recusou o valor. Nada foi cobrado',
    'novo_valor' => switch (novo?.situacao) {
      SituacaoNovoValor.confirmada =>
        'Confirmou o novo valor de ${reais(novo!.total)}',
      SituacaoNovoValor.recusada => 'Recusou o novo valor. Vale o combinado',
      _ => null,
    },
    'cancelou_atendimento' =>
      profissional.online
          ? 'Cancelou o pedido. Você continua online'
          : 'Cancelou o pedido',
    'conclusao_confirmada' => 'Confirmou o serviço',
    _ => null,
  };
  if (texto == null) return;
  final p = r['pedido'] as String? ?? pedidoEmConversa;
  conversasProfissional.avisarMensagem(
    conversasProfissional.conversas
            .where((c) => p != null && c.idPedido == p)
            .firstOrNull ??
        conversasProfissional.aoVivo,
    texto,
    pedido: p,
    doAtendimento: true,
  );
}

/// RN-321: recado "cancelou_atendimento" (do servidor ou da outra
/// janela): o profissional recebe o deslocamento, se houve. O motivo do
/// cliente nunca vem junto.
void receberCancelamentoDoCliente(Recado r) =>
    atendimentoProfissional.clienteCancelou(
      // RN-103: do sinal sai a taxa do Tatu; do deslocamento, não (RN-250).
      recebe:
          (r['cobrado'] as num? ?? 0).toDouble() *
          (r['distancia'] == true ? 1 - taxaTatu : 1),
      km: (r['km'] as num?)?.toDouble(),
      aCaminho: r['a_caminho'] == true,
      distancia: r['distancia'] == true,
    );

/// Em que ponto está a combinação do valor.
enum EstadoValor { inicio, aguardando, contraproposta, combinado }

/// P23 · Chat do profissional com o cliente: combinar o valor.
/// O profissional envia um valor; o cliente aceita ou propõe outro
/// (até 3 rodadas). O endereço exato só aparece com o valor combinado.
///
/// Protótipo: o cliente responde sozinho em [resposta]. Ele propõe 20%
/// a menos no 1º valor e depois aceita qualquer valor até 15% acima da
/// proposta dele.
/// Protótipo: o pagamento do cliente fica garantido depois disso (RN-222;
/// nulo nos testes: garantido na hora).
Duration? simularPagamentoGarantido = const Duration(seconds: 3);

class ChatProfissionalPage extends StatefulWidget {
  const ChatProfissionalPage({
    super.key,
    this.chamado = chamadoExemplo,
    this.resposta = const Duration(seconds: 2),
    this.concluidoPor,
    this.concluidoEm,
    this.depois = const [],
    this.diaDepois,
    this.mensagens,
    this.escolheuVoce = false,
    this.conversa,
    this.servidor,
    this.abrirAtendimento = false,
    this.doAtendimento = false,
  });

  /// #380: aberto por cima da tela do atendimento: "Ver atendimento" só
  /// volta para ela, sem prazo de saída nem envio de valor.
  final bool doAtendimento;

  /// #245: "Ver atendimento" depois de reabrir o app: assim que o valor e
  /// o endereço chegam do servidor, vai direto para a etapa.
  final bool abrirAtendimento;

  /// Issue #95: conversa guardada no servidor (reabriu o app). O chat usa
  /// as mensagens dela, recebe as novas e envia pelo pedido dela.
  final ConversaProfissional? servidor;

  /// Modo duas telas: a conversa guardada (mensagens e recados que
  /// chegaram com o chat fechado).
  final ConversaProfissional? conversa;

  /// RN-304: abriu porque o cliente escolheu: selo verde
  /// "A [cliente] escolheu você".
  final bool escolheuVoce;

  /// Mensagens do começo da conversa (texto, minha); nulo = as de exemplo.
  final List<(String, bool)>? mensagens;

  final ChamadoNovo chamado;
  final Duration resposta;

  /// Serviço já concluído por esse valor. RN-42: a conversa continua e
  /// dá para enviar um novo valor (RN-87).
  final double? concluidoPor;
  final String? concluidoEm;

  /// Mensagens depois do serviço concluído (texto, minha) e o dia delas.
  final List<(String, bool)> depois;
  final String? diaDepois;

  @override
  State<ChatProfissionalPage> createState() => _ChatProfissionalPageState();
}

class _ChatProfissionalPageState extends State<ChatProfissionalPage> {
  final _campo = TextEditingController();

  /// RN-181: troca quando um novo valor confirmado vira outro serviço.
  late ChamadoNovo _chamado = widget.chamado;

  /// RN-355: chave do rascunho desta conversa.
  String get _ondeRascunho =>
      'conversa:${(widget.servidor ?? widget.conversa)?.idServidor ?? _chamado.cliente}';
  Timer? _timer;

  /// RN-76: prazo para tocar "Estou a caminho" depois de combinar.
  Timer? _prazoSaida;

  // Modo duas telas: recados da janela do cliente.
  StreamSubscription<Recado>? _recados;

  /// A conversa do servidor com este cliente, mesmo quando o chat abre
  /// pela Atividade ou pelo Início (sem a conversa junto).
  late final ConversaProfissional? _daLista =
      widget.servidor ??
      widget.conversa ??
      conversasProfissional.conversas
          .where(
            (c) => c.idPedido != null && c.chamado.cliente == _chamado.cliente,
          )
          .firstOrNull;

  /// (texto, minha). No app de verdade, só as mensagens do servidor;
  /// as de exemplo ficam para os testes (nunca dado inventado).
  late final List<(String, bool)> _mensagens =
      widget.conversa?.aoVivo ??
      _daLista?.historico ??
      <(String, bool)>[
        if (widget.mensagens != null)
          ...widget.mensagens!
        else if (!Exemplos.ligados)
          ...const <(String, bool)>[]
        // RN-179: "Pedir de novo" aceito: a conversa é a mesma, o pedido é novo.
        else if (_chamado.pediuDeNovo) ...[
          ('Oi, ${_chamado.primeiroNome}! Aceitei, já te mando o valor.', true),
        ] else if (_chamado.distancia) ...[
          ('Oi, ${_chamado.primeiroNome}! Que estilo você imagina?', true),
          ('Algo simples e colorido.', false),
        ] else ...[
          ('Oi! A pia não para de vazar.', false),
          ('Posso ir agora. Já te mando o valor.', true),
        ],
      ];

  EstadoValor _estadoValor = EstadoValor.inicio;
  EstadoValor get _estado => _estadoValor;

  /// Mudou a negociação: o card passa a ficar depois das mensagens que já
  /// existem; as próximas aparecem embaixo dele (como no chat do cliente).
  set _estado(EstadoValor e) {
    _estadoValor = e;
    _ancora = _mensagens.length;
  }

  /// Posição do card do valor entre as mensagens; nulo = no fim.
  int? _ancora;

  /// Mensagem nova (enviada ou recebida): a conversa desce até o fim,
  /// como no chat do cliente (com o card no meio, ela ficaria escondida).
  final _rolagem = ScrollController();
  int? _qtdMensagens;

  void _descerSeChegouMensagem() {
    final n = _mensagens.length;
    final antes = _qtdMensagens;
    _qtdMensagens = n;
    // Ao abrir, a conversa começa na última mensagem.
    if (antes != null && n <= antes) return;
    descerAteOFim(_rolagem);
  }

  int _rodada = 0; // quantos valores o profissional já enviou
  double _meuValor = 0;
  String _meuDetalhe = ''; // "Visita R$ 40 · Serviço R$ 150"
  double _minhaVisita = 0;
  double _proposta = 0; // proposta do cliente
  double _combinado = 0;

  /// Issue #118: o servidor diz que ele já saiu até o cliente.
  bool _jaSaiu = false;
  bool _abriu = false;

  /// Já saiu: pelo recado do pedido ou pela lista de conversas.
  bool get _saiu =>
      _jaSaiu ||
      const {
        'a_caminho',
        'chegou',
        'em_servico',
        'aguardando_confirmacao',
      }.contains(_daLista?.situacao);

  /// #276: o recado é desta conversa (sem o pedido, vale para a aberta).
  bool _ehDaqui(Recado r) {
    final p = r['pedido'];
    final meu = _daLista?.idPedido;
    return p == null || meu == null || p == meu;
  }

  /// Já concluiu: falta só o cliente confirmar.
  bool get _esperaConfirmar =>
      // À distância, depois da entrega o trabalho ainda pode voltar (RN-101).
      !_chamado.distancia &&
      _daLista?.situacao == 'aguardando_confirmacao' &&
      !atendimentoProfissional.ativo;

  /// RN-222: o pagamento do cliente está garantido (reserva aprovada ou
  /// Pix pago). Antes disso, "Não saia ainda".
  bool _garantido = false;

  /// RN-223: passou o prazo sem pagamento: o profissional fica livre.
  bool _expirou = false;
  Timer? _timerPagamento;
  Timer? _timerExpira;

  /// RN-102: sinal pedido no valor enviado (à distância).
  double _meuSinal = 0;

  String get _nome => _chamado.primeiroNome;

  /// RN-222/RN-223: depois do "valor combinado", espera o pagamento
  /// garantido para liberar a saída; sem pagamento no prazo, expira e
  /// ninguém leva falta. O profissional nunca sabe de cartão recusado.
  void _aguardarPagamento() {
    _timerPagamento?.cancel();
    _timerExpira?.cancel();
    _expirou = false;
    final espera = simularPagamentoGarantido;
    if (espera == null) {
      _garantido = true;
      _contarPrazoSaida();
      return;
    }
    _garantido = false;
    _timerPagamento = Timer(espera, () {
      if (!mounted) return;
      _timerExpira?.cancel();
      setState(() => _garantido = true);
      _contarPrazoSaida();
    });
    _timerExpira = Timer(RegrasPagamento.prazoPagar, () {
      if (!mounted || _garantido) return;
      _timerPagamento?.cancel();
      setState(() {
        _expirou = true;
        _estado = EstadoValor.inicio;
      });
    });
  }

  /// Issue #95: chegou mensagem nova pela consulta ao servidor.
  void _doServidor() {
    if (!mounted) return;
    setState(() {
      // #277: o cliente confirmou com o chat aberto: a negociação acabou.
      if (!_eraConcluida && _concluida) {
        _eraConcluida = true;
        _antes = _daLista?.antesDaConclusao ?? _mensagens.length;
        _terminar();
      } else if (_eraConcluida && !_concluida) {
        _comecouOutro();
      }
      _marcoDeAntes = _textoMarco;
      _verNovoValor();
    });
  }

  late bool _eraConcluida;

  /// RN-181: o novo valor foi confirmado: a conversa passa a ser do serviço
  /// novo; a marca do anterior fica onde estava.
  bool _pelaConversa = false;
  String? _marcoDeAntes;
  String? get _textoMarco => !_concluida
      ? null
      : 'Serviço concluído · ${reais(_valorConcluido!)}'
            '${_concluidoEm == null ? '' : ' · $_concluidoEm'}';

  void _comecouOutro() {
    _eraConcluida = false;
    _pelaConversa = true;
    _chamado = _daLista?.chamado ?? _chamado;
    _timerValidade?.cancel();
    if (_marcoDeAntes case final m?) {
      _mensagens.insert(_antes.clamp(0, _mensagens.length), (
        '${_esp}marca:$m',
        false,
      ));
    }
  }

  /// RN-87/RN-181: o novo valor que ainda espera o cliente (também ao
  /// reabrir o app) e quando ele vence.
  String? _novoValorVisto;
  void _verNovoValor() {
    if (!_acabou) return;
    final n = _daLista?.servidor?.novoValor;
    if (n == null) {
      // Venceu sem resposta: dá para mandar outro.
      if (_novoValorVisto != null && _estado == EstadoValor.aguardando) {
        _estado = EstadoValor.inicio;
      }
      _novoValorVisto = null;
      return;
    }
    if (_novoValorVisto == n.id) return;
    _novoValorVisto = n.id;
    _meuValor = n.total;
    _minhaVisita = n.visita;
    _meuDetalhe = '';
    if (_estado != EstadoValor.aguardando) _estado = EstadoValor.aguardando;
    _contarValidade(n.valeAte.difference(clock.now()));
  }

  /// RN-229: venceu sem resposta: o profissional pode mandar de novo.
  Timer? _timerValidade;
  bool _venceu = false;
  void _contarValidade([Duration? falta]) {
    _timerValidade?.cancel();
    if (ponte == null) return;
    final d = falta ?? RegrasValor.validadeDo(distancia: _chamado.distancia);
    _timerValidade = Timer(d.isNegative ? Duration.zero : d, () {
      if (!mounted || _estado != EstadoValor.aguardando) return;
      setState(() {
        _estado = EstadoValor.inicio;
        _venceu = true;
      });
    });
  }

  /// #277: serviço concluído: nada de "Estou a caminho" nem de prazos.
  void _terminar() {
    _prazoSaida?.cancel();
    _timerPagamento?.cancel();
    _timerExpira?.cancel();
    _estado = EstadoValor.inicio;
    _garantido = false;
    _jaSaiu = false;
    _rodada = 0;
  }

  @override
  void dispose() {
    avisoLimiteChat.removeListener(_devolverTexto);
    filaMensagens.removeListener(_mudouFila);
    conversasProfissional.removeListener(_doServidor);
    // Modo duas telas: a negociação continua de onde parou ao reabrir.
    if (!_acabou) {
      widget.conversa?.estadoChat = {
        'estado': _estado.index,
        'rodada': _rodada,
        'meuValor': _meuValor,
        'meuDetalhe': _meuDetalhe,
        'minhaVisita': _minhaVisita,
        'proposta': _proposta,
        'combinado': _combinado,
        'garantido': _garantido,
        'meuSinal': _meuSinal,
        'ancora': ?_ancora,
      };
    }
    _abertos.remove(this);
    if (conversasProfissional.conversaNaTela == _vendo) {
      conversasProfissional.conversaNaTela = null;
    }
    _recados?.cancel();
    _timerPagamento?.cancel();
    _timerExpira?.cancel();
    _timer?.cancel();
    _timerPlano?.cancel();
    _prazoSaida?.cancel();
    _timerValidade?.cancel();
    _campo.dispose();
    _rolagem.dispose();
    super.dispose();
  }

  /// Já teve um serviço concluído nesta conversa (RN-42).
  bool get _concluida => _valorConcluido != null;
  double? get _valorConcluido => _daLista?.idServidor != null
      ? _daLista!.concluidaPor
      : widget.concluidoPor ?? _daLista?.concluidaPor;

  /// Concluído no servidor: o chat é só conversa (RN-42).
  bool get _acabou => _daLista?.idServidor != null && _concluida;

  /// Quantas mensagens vieram antes do serviço concluído.
  late int _antes;

  @override
  void initState() {
    super.initState();
    _antes = _daLista?.antesDaConclusao ?? _mensagens.length;
    _eraConcluida = _concluida;
    avisoLimiteChat.addListener(_devolverTexto);
    filaMensagens.addListener(_mudouFila);
    // RN-355: a mensagem não enviada desta conversa volta como estava.
    _campo.text = guardados.rascunho(_ondeRascunho);
    _campo.addListener(
      () => guardados.definirRascunho(_ondeRascunho, _campo.text),
    );
    if (_daLista != null) conversasProfissional.addListener(_doServidor);
    _recados = ponte?.recados.listen(_doCliente);
    _abertos.add(this);
    conversasProfissional.conversaNaTela = _vendo;
    // O que chegou com o chat fechado (contraproposta, confirmação…).
    if (widget.conversa case final c?) {
      // O serviço terminou com o chat fechado: a confirmação do valor dele
      // não pode virar um serviço novo (#291).
      if (_acabou) {
        c.estadoChat = null;
        c.pendentes.removeWhere((r) => r['tipo'] != 'valor_nao_foi');
      }
      if (c.estadoChat case final e?) {
        _estado = EstadoValor.values[e['estado']! as int];
        _rodada = e['rodada']! as int;
        _meuValor = e['meuValor']! as double;
        _meuDetalhe = e['meuDetalhe']! as String;
        _minhaVisita = e['minhaVisita']! as double;
        _proposta = e['proposta']! as double;
        _combinado = e['combinado']! as double;
        _garantido = e['garantido']! as bool;
        _meuSinal = e['meuSinal']! as double;
        _ancora = e['ancora'] as int?;
      }
      final pendentes = [...c.pendentes];
      c.pendentes.clear();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        pendentes.forEach(_doCliente);
      });
    }
    _mensagens.addAll(widget.depois);
    _marcoDeAntes = _textoMarco;
    _verNovoValor();
    _reabrirNoServidor();
    // RN-155: abriu, leu; o contador da aba diminui na hora.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final c in conversasProfissional.conversas) {
        if (c.chamado.cliente == _chamado.cliente) {
          conversasProfissional.marcarLida(c);
        }
      }
    });
  }

  /// Situações em que o atendimento ainda está acontecendo.
  static const _emAndamento = {
    'aguardando_cliente',
    'negociando',
    'valor_confirmado',
    'a_caminho',
    'chegou',
    'em_servico',
    'aguardando_confirmacao',
  };

  /// Issue #118: reabriu o app no meio do atendimento: volta a acompanhar
  /// o pedido no servidor; o valor e as etapas chegam pelos recados.
  void _reabrirNoServidor() {
    // Aberto pela Atividade ou pelo Início (sem a conversa junto): a
    // conversa do servidor com este cliente.
    final s = _daLista;
    final p = s?.idPedido;
    if (s == null || p == null) return;
    // Sem a situação ainda (a lista do servidor não chegou): pergunta ao
    // servidor do mesmo jeito; se o pedido já acabou, nada muda.
    if (s.situacao != null && !_emAndamento.contains(s.situacao)) return;
    final ultima = s.ultimaEm;
    reabrirConversaProfissional?.call(
      p,
      desde: ultima
          ?.add(const Duration(milliseconds: 1))
          .toUtc()
          .toIso8601String(),
    );
  }

  /// RN-319: o ⋯ do topo (o menu abre logo abaixo dele).
  final _chaveMais = GlobalKey();

  /// 23b · RN-319: menu suspenso do ⋯: ligar, ver chamado, plano, ajuda,
  /// cancelar e denunciar, com o ícone à direita.
  Future<void> _menu() async {
    final c = _chamado;
    ItemMenuContexto<String> item(
      IconData i,
      String t, {
      bool perigo = false,
    }) =>
        ItemMenuContexto(t, i, t, cor: perigo ? TatuColors.dangerTexto : null);
    final escolha = await mostrarMenuSuspenso<String>(
      context,
      alvo: _chaveMais,
      grupos: [
        [
          // RN-140: ligar só existe durante o atendimento.
          if (_podeLigar) item(TablerIcons.phone, 'Ligar para $_nome'),
          item(TablerIcons.file_text, 'Ver chamado'),
          // RN-144: plano fixo com este cliente.
          if (_plano != null && _plano!.status != StatusPlano.pendente)
            item(TablerIcons.calendar_repeat, 'Ver plano fixo'),
          item(TablerIcons.help_circle, 'Ajuda'),
        ],
        [
          if ((!_concluida || (_estado != EstadoValor.inicio && !_acabou)) &&
              _cancelado == null &&
              !_encerrado)
            item(TablerIcons.x, 'Cancelar atendimento', perigo: true),
          item(TablerIcons.flag, 'Denunciar cliente', perigo: true),
        ],
      ],
    );
    if (escolha == null || !mounted) return;
    switch (escolha) {
      case 'Cancelar atendimento':
        return _cancelar();
      case 'Denunciar cliente':
        // RN-133: mesmos motivos do cliente.
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => DenunciarPage.pessoa(
              nome: _nome,
              feminino: c.feminino,
              denunciado: c.cliente,
              // RN-56: assédio ou discriminação encerra na hora.
              aoBloquear: () =>
                  atendimentoProfissional.clienteSuspensoNo(c.cliente),
            ),
          ),
        );
      case 'Ver plano fixo':
        return _verPlano();
      case 'Ajuda':
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const AjudaPage(conteudo: conteudoProfissional),
          ),
        );
      default:
        if (escolha.startsWith('Ligar')) return _ligar();
        _emBreve(escolha);
    }
  }

  /// RN-321: o cliente cancelou este atendimento (só leitura).
  ClienteCancelou? get _cancelado {
    final c = atendimentoProfissional.cancelados[_chamado.cliente];
    final s = _daLista?.servidor;
    if (c != null || !_acabouSemServico || s == null) return c;
    final em = s.canceladoEm;
    if (em == null ||
        s.situacao != 'cancelado' ||
        s.canceladoPor == 'profissional') {
      return null;
    }
    // #284: reabriu o app: o resumo vem do servidor.
    return ClienteCancelou(
      cliente: _chamado.cliente,
      feminino: _chamado.feminino,
      em: em,
      recebe: s.deslocamento + s.sinalPago * (1 - taxaTatu),
      km: s.deslocamentoKm,
      semResposta: s.canceladoPor == 'tatu',
    );
  }

  /// O último pedido da conversa acabou sem serviço e não há outro.
  bool get _acabouSemServico =>
      (_daLista?.semServico ?? false) &&
      atendimentoProfissional.chamado?.cliente != _chamado.cliente;

  /// #284: acabou sem serviço (ele mesmo cancelou ou não houve acordo): só
  /// leitura. Antes "Enviar valor" aparecia e o valor se perdia.
  bool get _encerrado => _acabouSemServico && _cancelado == null;

  /// RN-144: plano fixo pedido por este cliente.
  PlanoFixo? get _plano => planosFixos.planoDoCliente(_chamado.cliente);

  void _verPlano() {
    final p = _plano;
    if (p == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PlanoFixoProfissionalPage(plano: p)),
    );
  }

  /// RN-144/RN-210: o profissional envia o valor por visita (1ª
  /// proposta) ou o último (3ª).
  Future<void> _valorDoPlano(PlanoFixo p) async {
    final n = p.negociacaoAberta;
    final ultimo = n != null && n.propostas.isNotEmpty;
    final v = await pedirValorPlano(context, p, ultimo: ultimo);
    if (v == null || !mounted) return;
    if (!planosFixos.enviarValor(p, v) || ultimo) return;
    // Protótipo: o cliente pede outro valor (P147).
    final espera = respostaValorPlano;
    if (espera == null) return;
    _timerPlano?.cancel();
    _timerPlano = Timer(espera, () => planosFixos.simularPedidoDoCliente(p));
  }

  Timer? _timerPlano;

  /// P147 · RN-210: aceita o valor que o cliente pediu.
  void _aceitarValorPlano(PlanoFixo p) => planosFixos.aceitarValorDoCliente(p);

  /// RN-202/RN-205: o plano com este cliente, mesmo encerrado.
  PlanoFixo? get _planoVisivel =>
      planosFixos.ultimoCom(cliente: _chamado.cliente);

  /// RN-202/RN-205: barra do plano para o profissional.
  BarraPlano? get _barraPlano => _planoVisivel?.barra(cliente: false);

  /// Topo do chat com a barra fixa do plano logo abaixo (RN-202).
  Widget _comBarraDoPlano(Widget topo) {
    final b = _barraPlano;
    if (b == null) return topo;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        topo,
        const SizedBox(height: TatuMedidas.entreItens),
        BarraPlanoFixo(
          barra: b,
          onTap: () {
            final p = _planoVisivel;
            if (p == null || p.status == StatusPlano.pendente) return;
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => PlanoFixoProfissionalPage(plano: p),
              ),
            );
          },
        ),
      ],
    );
  }

  /// RN-210 a RN-212: a negociação do plano fica no chat (histórico,
  /// card da vez e, depois, o card confirmado ou o "sem acordo").
  List<Widget> _planoNoChat() {
    final p = _planoVisivel;
    if (p == null) return const [];
    // RN-148/RN-210: plano ativo com um novo valor em negociação.
    final novo = p.status == StatusPlano.ativo ? p.novoValor : null;
    final n = novo ?? p.negociacao;
    final encerrado = p.estado() == EstadoPlano.encerrado;
    if (n.propostas.isEmpty &&
        p.status != StatusPlano.pendente &&
        !encerrado &&
        p.visitaSuspensa == null) {
      return const [];
    }
    final suaVez =
        n.vezDoProfissional && n.propostas.isNotEmpty && !n.ultimaProposta;
    return [
      const SizedBox(height: 18),
      if (n.propostas.isNotEmpty) ...[
        NegociacaoPlanoChat(
          plano: p,
          souCliente: false,
          novoValor: novo != null,
          onAceitar: () => _aceitarValorPlano(p),
          onEnviarOutro: () => _valorDoPlano(p),
          onVerPlano: _verPlano,
        ),
        // P147 · RN-210: o próximo valor é o último.
        if (suaVez) ...[
          const SizedBox(height: TatuMedidas.entreItens),
          Text(
            'Seu próximo valor será o último '
            '(${RegrasPlanoFixo.maxPropostas} de '
            '${RegrasPlanoFixo.maxPropostas}).',
            textAlign: TextAlign.center,
            style: TatuTexto.legenda,
          ),
        ],
      ] else if (!encerrado)
        CartaoPedidoPlano(plano: p, onEnviarValor: () => _valorDoPlano(p)),
      // RN-205: plano encerrado depois de ativo: o divisor embaixo.
      if (encerrado && !p.semAcordo) ...[
        if (n.propostas.isNotEmpty) const SizedBox(height: 18),
        MarcadorChat(
          'Plano fixo encerrado · ${diaMes(p.encerradoEm ?? clock.now())}',
        ),
      ],
      // P152 · RN-225: visita suspensa: não precisa ir.
      if (p.visitaSuspensa case final v?) ...[
        const SizedBox(height: 18),
        CartaoVisitaSuspensaProfissional(plano: p, visita: v),
      ],
    ];
  }

  /// RN-140: do valor combinado (confirmado pelo cliente) até concluir.
  bool get _podeLigar => RegrasLigacao.disponivel(
    valorConfirmado: _estado == EstadoValor.combinado,
    concluido: false,
    // RN-321: o cliente cancelou: só leitura, sem ligar.
    encerrado:
        atendimentoProfissional.encerrados.containsKey(_chamado.cliente) ||
        _cancelado != null,
  );

  /// RN-140: o balão aparece uma vez, quando o ligar é liberado.
  bool _dicaLigarVista = false;

  void _ligar() {
    if (!_podeLigar) return;
    setState(() => _dicaLigarVista = true);
    ligarPeloTatu(context, _chamado.cliente, profissional: true);
  }

  Future<void> _cancelar() async {
    final c = _chamado;
    final sim = await confirmar(
      context,
      titulo: 'Cancelar atendimento?',
      texto:
          '${c.feminino ? 'A' : 'O'} $_nome será '
          '${c.feminino ? 'avisada' : 'avisado'} e vamos buscar\n'
          'outro profissional para ${c.feminino ? 'ela' : 'ele'}.',
      aviso: 'Cancelar muito baixa sua posição.',
      confirmar: 'Cancelar atendimento',
      cancelar: 'Continuar atendimento',
      perigo: true,
    );
    if (!sim || !mounted) return;
    _timer?.cancel();
    // RN-44: o cliente é avisado (pelo servidor) e nada é cobrado dele.
    ponte?.enviar({'tipo': 'profissional_cancelou'});
    conversasProfissional.cancelar(c);
    atendimentoProfissional.encerrar();
    // #380: a tela do atendimento, atrás do chat, também acabou.
    if (widget.doAtendimento) {
      return Navigator.of(context).popUntil((r) => r.isFirst);
    }
    Navigator.of(context).pop();
  }

  void _emBreve(String o) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('$o: em breve')));

  /// Issue #119: pedido desta conversa (para achar o que está na fila).
  String? get _pedido =>
      widget.servidor?.idPedido ??
      widget.conversa?.idPedido ??
      pedidoEmConversa;

  /// Índices das minhas mensagens que ainda estão na fila.
  Set<int> get _enviando =>
      enviandoNoFim(_mensagens, filaMensagens.pendentes(_pedido));

  /// A fila mudou (saiu uma mensagem): o "Enviando…" atualiza.
  void _mudouFila() {
    if (mounted) setState(() {});
  }

  /// Issue #154: recusada por limite, a mensagem sai da conversa e o texto
  /// volta para o campo.
  void _devolverTexto() {
    final t = avisoLimiteChat.pegarDevolvido();
    if (t == null || !mounted) return;
    final i = _mensagens.lastIndexWhere((m) => m.$2 && m.$1 == t);
    setState(() {
      if (i >= 0) _mensagens.removeAt(i);
      if (_campo.text.isEmpty) _campo.text = t;
    });
  }

  void _enviar([String? pronto]) {
    final texto = (pronto ?? _campo.text).trim();
    // RN-352: nunca manda antes da hora que o servidor deu.
    if (texto.isEmpty || avisoLimiteChat.travado) return;
    // Issue #154: passou do limite, nada entra na conversa e o texto fica.
    if (!limiteChat.podeEnviarMensagem(widget.servidor?.idPedido ?? _nome)) {
      return;
    }
    setState(() => _mensagens.add((texto, true)));
    _daLista?.mandei(texto);
    aoVivo.enviei(_daLista?.canal);
    ponte?.enviar({
      'tipo': 'msg',
      'texto': texto,
      'pedido': ?_daLista?.idPedido,
    });
    conversasProfissional.avisar();
    if (pronto == null) _campo.clear();
  }

  /// RN-119 (#288): foto ou documento para o cliente; só fica na conversa
  /// se chegou ao servidor.
  Future<void> _mandarArquivo() async {
    final ArquivoEnviado? a;
    try {
      a = await escolherAnexoDoChat(context);
    } on CameraNegada {
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const CameraDesativadaPage(semAvatar: true),
        ),
      );
      return;
    }
    if (a == null || !mounted) return;
    final pedido = _pedido;
    // RN-347: antes de subir, confere o limite de arquivos.
    if (!limiteChat.podeEnviarArquivo(pedido ?? _nome)) return;
    final r = await segurancaConteudo.enviarNoChat(a);
    if (!mounted) return;
    if (r == ResultadoEnvio.contaSuspensa || r == ResultadoEnvio.contaBanida) {
      return mostrarContaSuspensa(context);
    }
    if (r == ResultadoEnvio.barrado) {
      return setState(() => _mensagens.add(('${_esp}bloqueada', true)));
    }
    if (avisoDoEnvio(r) case final aviso?) return _avisar(aviso);
    final bytes = a.bytes;
    if (bytes == null) return;
    final anexo = AnexoChat.novo(pedido ?? 'local', a.nome, bytes);
    final envio = enviarAnexoNoChat(anexo, bytes, pedido: pedido ?? '');
    final lista = _mensagens;
    setState(() => lista.add((anexo.texto, true)));
    _daLista?.mandei(anexo.texto);
    conversasProfissional.avisar();
    try {
      await envio;
    } on ErroLogin catch (e) {
      lista.remove((anexo.texto, true));
      conversasProfissional.avisar();
      if (!mounted) return;
      setState(() {});
      _avisar(e.mensagem);
    }
  }

  void _avisar(String texto) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto)));

  Future<void> _enviarValor() async {
    final v = await pedirValor(
      context,
      cliente: _nome,
      rodada: _rodada + 1,
      distancia: _chamado.distancia,
      // RN-181: no chat de um serviço concluído, é um novo serviço.
      novo: _concluida,
      feminino: _chamado.feminino,
    );
    if (v == null || !mounted) return;
    setState(() {
      _rodada++;
      _meuValor = v.total;
      _meuDetalhe = v.detalhe;
      _minhaVisita = v.visita;
      _meuSinal = v.sinal;
      _estado = EstadoValor.aguardando;
      _venceu = false;
    });
    _timer?.cancel();
    if (ponte case final p?) {
      _contarValidade();
      return p.enviar({
        'tipo': 'valor',
        'visita': v.visita,
        'servico': v.total - v.visita,
        if (v.sinal > 0) 'sinal': v.sinal,
        if (_acabou) ...{
          'novo': v.descricao ?? '',
          'pedido': ?_daLista?.idPedido,
        },
      });
    }
    _timer = Timer(widget.resposta, _clienteResponde);
  }

  /// A conversa desta tela, se ela está na frente.
  ConversaProfissional? _vendo() => _naTela() ? _daLista : null;

  bool _naTela() => mounted && ModalRoute.of(context)?.isCurrent == true;

  static double _sinalDe(Recado r) => (r['sinal'] as num? ?? 0).toDouble();

  /// RN-102: só à distância.
  String get _detalheDoSinal =>
      _meuSinal > 0 ? 'Sinal de ${reaisInteiros(_meuSinal)}' : '';

  void _doCliente(Recado r) {
    if (!mounted || !_ehDaqui(r)) return;
    switch (r['tipo']) {
      case 'msg':
        setState(() => _mensagens.add((r['texto'] as String, false)));
        _daLista?.chegou(r['texto'] as String, r['em']);
        // RN-372: com a conversa na tela, já é lida.
        _lerNaTela();
        conversasProfissional.avisar();
      case 'contraproposta':
        setState(() {
          _proposta = (r['total'] as num).toDouble();
          _meuSinal = _sinalDe(r);
          _estado = EstadoValor.contraproposta;
        });
      case 'valor_nao_foi':
        setState(() {
          if (_rodada > 0) _rodada--;
          _estado = _proposta > 0 && !_concluida
              ? EstadoValor.contraproposta
              : EstadoValor.inicio;
        });
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('O valor não foi enviado. ${r['mensagem']}'),
            ),
          );
      case 'meu_valor':
        // Issue #118: o valor que já tinha mandado, ao reabrir o app.
        final visita = (r['visita'] as num).toDouble();
        final total = visita + (r['servico'] as num).toDouble();
        setState(() {
          _rodada = r['rodada'] as int;
          _meuValor = total;
          _minhaVisita = visita;
          _meuSinal = _sinalDe(r);
          _meuDetalhe = visita > 0
              ? 'Visita ${reais(visita)} · Serviço ${reais(total - visita)}'
              : _detalheDoSinal;
          _estado = EstadoValor.aguardando;
        });
      case 'ja_saiu':
        // Issue #118: já tinha saído; "Estou a caminho" só volta à tela.
        setState(() => _jaSaiu = true);
        if (widget.abrirAtendimento &&
            !_abriu &&
            _estado == EstadoValor.combinado) {
          _abriu = true;
          _irAteOCliente();
        }
      case 'confirmado':
        setState(() {
          _combinado = (r['total'] as num).toDouble();
          if (r['visita'] case final num v) _minhaVisita = v.toDouble();
          if (r['sinal'] is num) {
            _meuSinal = _sinalDe(r);
            if (_chamado.distancia) _meuDetalhe = _detalheDoSinal;
          }
          // Ao reabrir, o card fica onde já estava na conversa.
          if (_estado != EstadoValor.combinado) _estado = EstadoValor.combinado;
        });
        // Reabriu já a caminho (ou depois): a etapa continua (#243).
        if (atendimentoProfissional.etapa == EtapaAtendimento.combinando &&
            !_esperaConfirmar) {
          atendimentoProfissional
            ..aceitar(_chamado)
            ..combinou();
        }
        _aguardarPagamento();
      case 'recusado':
        _semAcordo();
      case 'cancelou_atendimento':
        _timer?.cancel();
        receberCancelamentoDoCliente(r);
      case 'encerrada_sem_resposta':
        _timer?.cancel();
        atendimentoProfissional.encerradaSemResposta(); // RN-325
    }
  }

  void _semAcordo() {
    atendimentoProfissional.encerrar();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) =>
            SemAcordoPage(cliente: '${_chamado.feminino ? 'A' : 'O'} $_nome'),
      ),
    );
  }

  /// Resposta simulada do cliente.
  void _clienteResponde() {
    if (!mounted) return;
    // RN-181: protótipo: o novo valor pelo chat é confirmado pelo cliente.
    final aceita = _concluida || (_rodada > 1 && _meuValor <= _proposta * 1.15);
    if (aceita) {
      setState(() {
        _combinado = _meuValor;
        _estado = EstadoValor.combinado;
      });
      // RN-181: confirmado, vira um atendimento novo (aparece na Atividade).
      if (_concluida) atendimentoProfissional.aceitar(_chamado);
      _aguardarPagamento();
    } else if (_rodada >= maxRodadas) {
      _semAcordo();
    } else {
      setState(() {
        _proposta = _rodada == 1
            ? (_meuValor * 0.8 / 10).round() * 10.0
            : _proposta + 10;
        _estado = EstadoValor.contraproposta;
      });
    }
  }

  void _aceitarProposta() {
    ponte?.enviar({'tipo': 'aceitou_proposta', 'total': _proposta});
    setState(() {
      _combinado = _proposta;
      _estado = EstadoValor.combinado;
    });
    _aguardarPagamento();
  }

  /// RN-76: valor combinado; se não tocar em "Estou a caminho" dentro do
  /// prazo, o app pergunta "Ainda vai?".
  void _contarPrazoSaida() {
    _prazoSaida?.cancel();
    if (widget.doAtendimento) return; // #380: já saiu
    // RN-95: à distância não há "Estou a caminho" (abandono à distância
    // ainda é decisão em aberto). O valor vira marcador (RN-103: sinal).
    if (_chamado.distancia) {
      // Com o servidor, o card e o trabalho já contam isso.
      if (ponte != null) return;
      setState(
        () => _mensagens.add((
          '${_esp}marca:Valor combinado · ${reais(_combinado)}'
              '${_meuSinal > 0 ? ' · sinal de ${reaisInteiros(_meuSinal)} pago' : ''}',
          false,
        )),
      );
      return;
    }
    _prazoSaida = Timer(
      Prazos.naDemo(Prazos.estouACaminho),
      _perguntarAindaVai,
    );
  }

  Future<void> _perguntarAindaVai() async {
    if (!mounted || _saiu || _acabou) return;
    final c = _chamado;
    final vai = await perguntarAindaVai(
      context,
      cliente: c.primeiroNome,
      feminino: c.feminino,
    );
    if (!mounted) return;
    if (vai == true) {
      _irAteOCliente();
    } else {
      _devolver(naoConsegue: vai == false);
    }
  }

  /// RN-77: "Não consigo ir" ou sem resposta: o chamado volta à busca,
  /// nada é cobrado do cliente e conta como abandono.
  void _devolver({required bool naoConsegue}) {
    _prazoSaida?.cancel();
    profissional.registrarAbandono();
    atendimentoProfissional.encerrar();
    final c = _chamado;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ChamadoDevolvidoPage(
          cliente: c.primeiroNome,
          feminino: c.feminino,
          naoConsegue: naoConsegue,
        ),
      ),
    );
  }

  void _irAteOCliente() {
    _prazoSaida?.cancel();
    final c = comEnderecoLiberado(_chamado);
    final s = ServicoAceito(
      cliente: c.cliente,
      notaCliente: c.notaCliente,
      rua: c.rua,
      referencia: c.complemento,
      descricao: c.resumo,
      valor: _combinado,
      visita: _minhaVisita < _combinado ? _minhaVisita : 0,
      distanciaKm: c.distanciaKm,
      // Ao reabrir, a distância do chamado não vem: sem minutos inventados.
      minutos: _saiu && !Exemplos.ligados ? 0 : c.minutos,
      feminino: c.feminino,
      bairro: [c.bairro, c.cidade].where((t) => t.isNotEmpty).join(', '),
      celularCliente: Exemplos.ligados ? '(11) 9••••-7777' : '',
      pedido: Exemplos.ligados ? 'TT-48213' : '',
    );
    if (_esperaConfirmar) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => ConclusaoServicoPage(
            servico: atendimentoProfissional.comNovoValor(s),
            concluidoEm: _daLista?.servidor?.profissionalConcluiuEm,
          ),
        ),
      );
      return;
    }
    final a = atendimentoProfissional..irAteCliente(s, continuando: _saiu);
    // RN-76: o cliente vê que ele saiu (só da primeira vez, issue #118).
    if (!_saiu) ponte?.enviar({'tipo': 'a_caminho'});
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => switch (a.etapa) {
          EtapaAtendimento.noLocal => ACaminhoPage(
            servico: s,
            chegou: true,
            esperou: a.jaEsperou,
          ),
          EtapaAtendimento.emServico => EmAndamentoPage(
            servico: s,
            inicio: a.inicio ?? DateTime.now(),
          ),
          _ => ACaminhoPage(servico: s),
        },
      ),
    );
  }

  /// RN-95: à distância, combinado o valor, vai direto para Em andamento
  /// (sem rota, "Cheguei" nem código na porta).
  Future<void> _comecarDistancia() async {
    final c = _chamado;
    final s = ServicoAceito(
      cliente: c.cliente,
      notaCliente: c.notaCliente,
      rua: '',
      referencia: '',
      descricao: c.resumo,
      valor: _combinado,
      visita: 0,
      distanciaKm: 0,
      minutos: 0,
      feminino: c.feminino,
      bairro: '',
      celularCliente: Exemplos.ligados ? '(11) 9••••-7777' : '',
      pedido: Exemplos.ligados ? 'TT-48213' : '',
      distancia: true,
      sinal: _meuSinal,
    );
    final agora = DateTime.now();
    if (atendimentoProfissional.etapa != EtapaAtendimento.emServico) {
      atendimentoProfissional
        ..irAteCliente(s)
        ..iniciar(agora);
    }
    _inicioDistancia ??= _daLista?.iniciadoEm ?? agora;
    // Volta ao chat: de lá saem a prévia e a entrega (RN-99, RN-100).
    final acao = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => EmAndamentoPage(servico: s, inicio: _inicioDistancia!),
      ),
    );
    if (!mounted) return;
    if (acao == 'previa') _enviarPrevia();
    if (acao == 'entrega') _enviarEntrega();
  }

  DateTime? _inicioDistancia;

  // ---------- Entrega à distância (RN-99 a RN-103) ----------

  /// O trabalho deste chat no servidor (nulo na demonstração).
  TrabalhoDistancia? get _trabalho => _chamado.distancia
      ? trabalhosDistancia.doPedido(_daLista?.idPedido)
      : null;

  /// Prévia ou entrega de verdade: escolhe, confere e manda.
  Future<void> _mandarNoServidor({required bool previa}) async {
    final t = _trabalho;
    if (t == null) {
      return _avisar('Ainda carregando o trabalho. Tente de novo.');
    }
    if (trabalhosDistancia.envios[t.pedido] case final e?) {
      return _avisar(
        e.enviando
            ? 'Espere o arquivo anterior terminar de enviar.'
            : 'O arquivo anterior não foi. Tente de novo ou desista dele.',
      );
    }
    if (previa ? !t.trabalhando : !t.podeEntregar) {
      return _avisar(
        t.emAnalise
            ? 'O suporte está analisando este pedido.'
            : 'Espere a resposta ${_chamado.feminino ? 'da' : 'do'} $_nome.',
      );
    }
    final ArquivoEnviado? a;
    if (previa) {
      // RN-127: por enquanto, a prévia é só imagem.
      final imagem = await perfil.pedirImagem(OrigemFoto.galeria);
      a = imagem == null
          ? null
          : ArquivoEnviado(
              'previa.${extensaoDoTipo(tipoDaImagem(imagem))}',
              mb: imagem.length / (1024 * 1024),
              bytes: imagem,
            );
    } else {
      a = await seletorEntrega.escolher();
    }
    if (a == null || !mounted) return;
    // RN-125: o que o servidor já aceita.
    if (tipoAceitoNaEntrega(a.nome) == null) {
      return _avisar('Por enquanto vão foto, vídeo, PDF e Office.');
    }
    if (!RegrasArquivo.cabeNaEntregaAgora(a.mb)) {
      return _avisar(
        'Arquivo grande demais (até ${RegrasArquivo.limiteEntregaAgoraMb} MB).',
      );
    }
    if (!previa) {
      final n = t.entregas.length + 1;
      final vai = await confirmar(
        context,
        titulo: 'Enviar a entrega $n de ${RegrasDistancia.maxEntregas}?',
        texto:
            '${a.nome} · ${a.detalhe}\n\n'
            '${n == 1 ? 'Depois dela, ${_chamado.feminino ? 'a' : 'o'} $_nome aprova ou pede um ajuste.' : 'É a última. Não dá para mandar outra.'}',
        confirmar: 'Enviar entrega',
        iconeAviso: false,
      );
      if (!vai || !mounted) return;
    }
    // O resultado aparece na conversa (enviando, erro ou o cartão).
    await trabalhosDistancia.mandar(
      EnvioDistancia(
        pedido: t.pedido,
        previa: previa,
        arquivo: a,
        chave: novaChave(),
      ),
    );
  }

  /// Posição na conversa do que aconteceu em [em].
  int _lugarDe(DateTime em, List<MensagemComHora?> horas) {
    final i = horas.indexWhere((h) => h?.em.isAfter(em) ?? false);
    return i < 0 ? _mensagens.length : i;
  }

  /// RN-99 a RN-105: prévias, entregas e respostas antes da mensagem [i].
  List<Widget> _doTrabalho(List<MensagemComHora?> horas, int i) {
    final t = _trabalho;
    if (t == null) return const [];
    final ela = _chamado.feminino ? 'a' : 'o';
    const espaco = SizedBox(height: TatuMedidas.entreItens);
    final fim = i == _mensagens.length;
    return [
      for (final a in t.arquivos)
        if (_lugarDe(a.enviadoEm, horas) == i) ...[
          const SizedBox(height: 18),
          if (a.previa)
            BalaoPrevia(
              minha: true,
              valida: !a.expirou,
              horas: a.horasQueFaltam,
            )
          else ...[
            GestureDetector(
              onTap: () =>
                  abrirDocumento(context, 'entregas', a.caminho).ignore(),
              child: _CartaoEntregaEnviada(
                numero: a.numero,
                arquivo: a.nome,
                detalhe: a.detalhe,
              ),
            ),
            if (a.id == t.entregas.last.id && t.esperaCliente) ...[
              espaco,
              MarcadorChat(
                a.numero == 1 && t.sinal > 0
                    ? 'Sinal de ${reaisInteiros(t.sinal)} liberado · '
                          'aguardando $ela $_nome aprovar'
                    : 'Aguardando $ela $_nome aprovar',
              ),
            ],
            if (a.numero == 1 && t.ajuste != null) ...[
              espaco,
              _AjustePedido(
                cliente: _nome,
                feminino: _chamado.feminino,
                texto: t.ajuste!,
                botoes: t.podeEntregar,
                onPrevia: _enviarPrevia,
                onEntrega: _enviarEntrega,
              ),
            ],
          ],
        ],
      if (fim) ...[
        if (trabalhosDistancia.envios[t.pedido] case final e?)
          ..._enviandoArquivo(e),
        if (t.emAnalise) ...[
          const SizedBox(height: TatuMedidas.entreSecoes),
          CaixaEmAnalise(
            titulo: t.reembolsoMotivo != null
                ? 'Reembolso em análise'
                : 'Sinal em análise',
            texto:
                '${_chamado.feminino ? 'A' : 'O'} $_nome pediu '
                '${t.reembolsoMotivo != null ? 'reembolso: ${t.reembolsoMotivo}.' : 'o sinal de volta, porque o prazo acabou sem entrega.'}\n'
                'O suporte decide em até ${RegrasDistancia.diasUteisSuporte} '
                'dias úteis.',
          ),
        ],
        if (t.textoDecisao(feminino: _chamado.feminino) case final texto?) ...[
          const SizedBox(height: TatuMedidas.entreSecoes),
          MarcadorChat(texto),
        ],
        if (t.aprovado && !_concluida) ...[
          const SizedBox(height: TatuMedidas.entreSecoes),
          MarcoConcluido(
            t.aprovadaSozinha
                ? 'Entrega aprovada sozinha · ${reais(t.total)}'
                : '${_chamado.feminino ? 'A' : 'O'} $_nome aprovou · '
                      '${reais(t.total)}',
            nota: false,
          ),
        ],
      ],
    ];
  }

  /// O arquivo que está subindo, ou que não foi.
  List<Widget> _enviandoArquivo(EnvioDistancia e) => [
    const SizedBox(height: 18),
    BalaoArquivo(
      nome: e.arquivo.nome,
      detalhe: e.erro == null
          ? 'Enviando ${e.previa ? 'a prévia' : 'a entrega'}…'
          : 'Não foi enviado',
      minha: true,
    ),
    if (e.erro case final erro?) ...[
      const SizedBox(height: TatuMedidas.entreItens),
      CaixaAviso(erro),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          LinkAzul(
            'Desistir',
            perigo: true,
            onTap: () => trabalhosDistancia.desistir(e),
          ),
          LinkAzul('Tentar de novo', onTap: () => trabalhosDistancia.mandar(e)),
        ],
      ),
    ],
  ];

  /// P112 · "O que você vai mandar?": prévia protegida ou entrega.
  Future<void> _anexo() async {
    // RN-347: antes de subir, confere o limite de arquivos.
    if (!limiteChat.podeEnviarArquivo(widget.servidor?.idPedido ?? _nome)) {
      return;
    }
    final t = _trabalho;
    final restantes = t == null
        ? RegrasDistancia.maxEntregas - atendimentoProfissional.entregas
        : t.podeEntregar
        ? RegrasDistancia.maxEntregas - t.entregas.length
        : 0;
    final escolha = await mostrarFolha<String>(
      context,
      builder: (ctx) => _FolhaAnexo(
        cliente: _nome,
        restantes: restantes,
        noServidor: ponte != null,
        podePrevia: t?.trabalhando ?? true,
        onEscolher: (e) => Navigator.of(ctx).pop(e),
      ),
    );
    if (!mounted) return;
    if (escolha == 'previa') _enviarPrevia();
    if (escolha == 'entrega') _enviarEntrega();
  }

  /// RN-99: prévia protegida, à vontade.
  void _enviarPrevia() {
    if (ponte != null) {
      _mandarNoServidor(previa: true).ignore();
      return;
    }
    // RN-127: prévia só com imagem, vídeo, PDF ou link de teste. Protótipo:
    // a prévia é uma imagem.
    if (!RegrasArquivo.permitidoNaPrevia('previa.jpg')) return;
    atendimentoProfissional.enviarPrevia();
    setState(() => _mensagens.add(('${_esp}previa', true)));
  }

  /// RN-100/RN-101/RN-103: entrega (no máximo 2). Na 1ª, o sinal é
  /// liberado. Protótipo: na 1ª a cliente pede ajuste; na 2ª, aprova.
  Future<void> _enviarEntrega() async {
    if (ponte != null) return _mandarNoServidor(previa: false);
    final a = atendimentoProfissional;
    if (!a.podeEntregar) return;
    final c = _chamado;
    // RN-125: link do site ou arquivo (programa só em tecnologia).
    final escolha = await escolherEntrega(
      context,
      numero: a.entregas + 1,
      cliente: _nome,
      tecnologia: ehTecnologia(c.profissao),
    );
    if (escolha == null || !mounted) return;
    // RN-126: antivírus em todo arquivo e verificação em todo link.
    final arquivo = escolha.arquivo;
    final r = arquivo == null
        ? await segurancaConteudo.enviarLink(escolha.link!)
        : await segurancaConteudo.enviarEntrega(
            arquivo,
            tecnologia: ehTecnologia(c.profissao),
          );
    if (!mounted) return;
    if (r == ResultadoEnvio.contaBanida || r == ResultadoEnvio.contaSuspensa) {
      return mostrarContaSuspensa(context, profissional: true);
    }
    if (r != ResultadoEnvio.entregue) {
      setState(
        () => _mensagens.add((
          '${_esp}nota:Entrega barrada · não chegou ${c.feminino ? 'à' : 'ao'} $_nome',
          false,
        )),
      );
      return;
    }
    a.enviarEntrega();
    final n = a.entregas;
    final ela = c.feminino ? 'a' : 'o';
    final nome = escolha.link ?? arquivo!.nome;
    final detalhe = escolha.link != null
        ? 'Link do site · verificado'
        : '${arquivo!.detalhe} · sem vírus';
    setState(() {
      // As prévias anteriores já foram vistas e expiraram.
      for (var i = 0; i < _mensagens.length; i++) {
        if (_mensagens[i].$1 == '${_esp}previa') {
          _mensagens[i] = ('${_esp}previa:vista', true);
        }
      }
      _mensagens
        ..add((
          '${_esp}entrega:$n|$nome|$detalhe|${escolha.link != null ? 'link' : ''}',
          true,
        ))
        ..add((
          '${_esp}nota:${n == 1 && _meuSinal > 0 ? 'Sinal de ${reaisInteiros(_meuSinal)} liberado · a' : 'A'}'
              'guardando $ela $_nome aprovar',
          false,
        ));
    });
    _timer?.cancel();
    _timer = Timer(widget.resposta, () {
      if (!mounted) return;
      setState(() {
        _mensagens.removeWhere((m) => m.$1.startsWith('${_esp}nota:'));
        _mensagens.add(
          n < RegrasDistancia.maxEntregas
              ? (
                  '${_esp}ajuste:Quero as letras maiores e o rosa um pouco '
                      'mais claro.',
                  false,
                )
              : ('${_esp}aprovada', false),
        );
      });
    });
  }

  /// RN-123: denúncia de um arquivo recebido; ele some deste chat e vai
  /// para o suporte com prioridade máxima.
  Future<void> _denunciarArquivo(String mensagem, String arquivo) async {
    final motivo = await denunciarArquivo(context);
    if (motivo == null || !mounted) return;
    segurancaConteudo.denunciar(arquivo, motivo);
    setState(() => _mensagens.removeWhere((m) => m.$1 == mensagem));
  }

  static String? _hora(MensagemComHora? m) => m == null ? null : horaDe(m.em);

  /// Balão especial (prévia, entrega, nota, ajuste, aprovada).
  /// Chave de cada balão, para o menu abrir no lugar dele (RN-134).
  final _chaves = <int, GlobalKey>{};

  /// RN-134: segurar uma mensagem de texto do cliente.
  Future<void> _segurar(int i) async {
    final c = _chamado;
    final texto = _mensagens[i].$1;
    final motivo = await segurarMensagem(
      context,
      alvo: _chaves.putIfAbsent(i, GlobalKey.new),
      balao: BalaoChat(texto: texto, outro: '${c.feminino ? 'a' : 'o'} $_nome'),
      texto: texto,
      nome: _nome,
      feminino: c.feminino,
    );
    if (motivo == null || !mounted) return;
    // Contexto: as mensagens de texto em volta (sem as especiais).
    final textos = <String>[];
    var pos = 0;
    for (final (j, m) in _mensagens.indexed) {
      if (m.$1.startsWith(_esp)) continue;
      if (j == i) pos = textos.length;
      textos.add('${m.$2 ? 'Eu' : _nome}: ${m.$1}');
    }
    denuncias.denunciarMensagem(
      denunciante: profissional.nome,
      denunciado: c.cliente,
      motivo: motivo,
      mensagem: texto,
      contexto: RegrasDenuncia.contexto(textos, pos),
    );
    // Some só desta conversa; o cliente não vê nada (RN-133).
    setState(() => _mensagens[i] = ('${_esp}denunciada', false));
  }

  Widget _especial(
    String t, {
    bool minha = false,
    String? hora,
    EstadoEnvio? estado,
  }) {
    if (AnexoChat.de(t) case final a?) {
      return GestureDetector(
        // RN-123: o que o cliente mandou pode ser denunciado.
        onLongPress: minha ? null : () => _denunciarArquivo(t, a.caminho),
        child: BalaoAnexo(anexo: a, minha: minha, hora: hora, estado: estado),
      );
    }
    final c = _chamado;
    final corpo = t.substring(1);
    // RN-134: só quem denunciou vê isso no lugar da mensagem.
    if (corpo == 'denunciada') return const MensagemDenunciada();
    final max = RegrasDistancia.maxEntregas;
    if (corpo.startsWith('previa')) {
      return BalaoPrevia(
        minha: true,
        valida: !corpo.endsWith(':vista'),
        vistaPor: _nome,
      );
    }
    if (corpo.startsWith('entrega:')) {
      final partes = corpo.substring(8).split('|');
      final n = int.parse(partes.first);
      final depois = _mensagens.any((m) => m.$1.startsWith('${_esp}ajuste:'));
      if (depois && n == 1) {
        return MarcadorChat('Entrega $n de $max enviada');
      }
      return _CartaoEntregaEnviada(
        numero: n,
        arquivo: partes.length > 1 ? partes[1] : 'entrega-final.zip',
        detalhe: partes.length > 2 ? partes[2] : 'ZIP · 8 MB',
        link: partes.length > 3 && partes[3] == 'link',
      );
    }
    // RN-120: arquivo barrado; só quem enviou vê.
    if (corpo == 'bloqueada') return const BalaoBloqueado();
    // RN-123: arquivo recebido do cliente; segurar o dedo denuncia.
    if (corpo.startsWith('arquivo:')) {
      final p = corpo.substring(8).split('|');
      return GestureDetector(
        onLongPress: () => _denunciarArquivo(t, p.first),
        child: BalaoArquivo(nome: p.first, detalhe: p.length > 1 ? p[1] : ''),
      );
    }
    if (corpo.startsWith('nota:')) return MarcadorChat(corpo.substring(5));
    if (corpo.startsWith('marca:')) return MarcadorChat(corpo.substring(6));
    if (corpo.startsWith('ajuste:')) {
      final ultima = !_mensagens.any((m) => m.$1 == '${_esp}entrega:2');
      return _AjustePedido(
        cliente: _nome,
        feminino: c.feminino,
        texto: corpo.substring(7),
        botoes: ultima,
        onPrevia: _enviarPrevia,
        onEntrega: _enviarEntrega,
      );
    }
    // RN-100: a cliente aprovou: o restante é cobrado.
    return MarcoConcluido(
      '${c.feminino ? 'A' : 'O'} $_nome aprovou · ${reais(_combinado)}',
      nota: false,
    );
  }

  String? get _concluidoEm => widget.concluidoEm ?? _daLista?.concluidaEm;

  /// RN-42: faixa "Serviço concluído" e o dia das mensagens seguintes.
  List<Widget> _marco() => [
    const SizedBox(height: 18),
    MarcoConcluido(_textoMarco!, nota: false),
    if (widget.diaDepois != null) ...[
      const SizedBox(height: 18),
      SeparadorDia(widget.diaDepois!),
    ],
  ];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      atendimentoProfissional,
      planosFixos,
      meusRetornos,
      aoVivo,
      trabalhosDistancia,
    ]),
    builder: (context, _) => AcompanhaConversa(
      canal: () => _daLista?.canal,
      souCliente: false,
      campo: _campo,
      onLer: _lerNaTela,
      child: _tela(context),
    ),
  );

  void _lerNaTela() {
    if (_vendo() case final c?) conversasProfissional.marcarLida(c);
  }

  /// Onde cada aviso do retorno ficou: não anda depois que apareceu.
  /// RN-32: os novos valores do serviço, no lugar da conversa em que foram
  /// enviados (antes da mensagem [i]).
  List<Widget> _novosValores(List<MensagemComHora?> horas, int i) {
    if (_concluida) return const [];
    final ela = '${_chamado.feminino ? 'a' : 'o'} $_nome';
    return [
      for (final n in atendimentoProfissional.novosValores)
        if (_ancorasNovoValor.putIfAbsent(n.id, () {
              final em = n.valeAte.subtract(
                RegrasValor.validadeDo(distancia: false),
              );
              final depois = horas.indexWhere(
                (h) => h?.em.isAfter(em) ?? false,
              );
              return depois < 0 ? _mensagens.length : depois;
            }) ==
            i) ...[
          const SizedBox(height: TatuMedidas.entreItens + 4),
          _MeuValor(
            rodada: 1,
            titulo: 'Novo valor',
            valor: n.total,
            detalhe: n.visita > 0
                ? 'Visita ${reais(n.visita)} · Serviço ${reais(n.servico)}'
                : '',
            icone: switch (n.situacao) {
              SituacaoNovoValor.confirmada => TablerIcons.check,
              SituacaoNovoValor.recusada => TablerIcons.x,
              _ => TablerIcons.clock,
            },
            situacao: switch (n.situacao) {
              SituacaoNovoValor.confirmada => 'Confirmado',
              SituacaoNovoValor.recusada => 'Recusado. Vale o combinado',
              SituacaoNovoValor.pendente when n.esperando =>
                'Aguardando $ela confirmar · até ${validoAte(n.valeAte)}',
              _ => 'Venceu sem resposta. Vale o combinado',
            },
            aviso: n.esperando,
          ),
          const SizedBox(height: TatuMedidas.entreItens),
        ],
    ];
  }

  final _ancorasNovoValor = <String, int>{};

  final _ancorasRetorno = <DateTime, int>{};

  /// RN-231: do retorno, só uma linha de aviso com "Ver", antes da mensagem
  /// [i] (as que vieram depois dele contam do fim da conversa).
  List<Widget> _avisosDoRetorno(int i) {
    final daLista = _daLista;
    final r = meusRetornos.doPedido(daLista?.idPedido);
    if (r == null || r.souCliente) return const [];
    final agora = meusRetornos.agora;
    int lugar(DateTime em) => _ancorasRetorno.putIfAbsent(em, () {
      final depois =
          daLista?.servidor?.mensagens.where((m) => m.$3.isAfter(em)).length ??
          0;
      return (_mensagens.length - depois).clamp(0, _mensagens.length);
    });
    return [
      for (final (k, (texto, em)) in avisosDoRetornoNoChat(r, agora).indexed)
        if (lugar(em) == i)
          AvisoRetornoChat(
            texto,
            hora: k == 0 ? quandoFoi(em, agora) : null,
            onVer: () => abrirRetorno(context, r.pedidoId),
          ),
    ];
  }

  /// #276: mensagens de antes do pedido de agora.
  int get _antesDoPedido => widget.conversa?.antesDoPedido ?? 0;

  /// RN-179: o divisor do pedido novo, depois do serviço anterior.
  List<Widget> _novoPedido() {
    final c = _chamado;
    final dia = c.pediuDeNovoEm;
    if (dia == null && _antesDoPedido == 0) return const [];
    return [
      if (c.valorAnterior case final valor? when dia != null) ...[
        MarcoConcluido(
          'Serviço concluído · ${reais(valor)} · $dia',
          nota: false,
        ),
        const SizedBox(height: 18),
      ],
      DivisorChat('Novo pedido · ${diaMes(clock.now())} · ${c.resumo}'),
      const SizedBox(height: 18),
    ];
  }

  Widget _tela(BuildContext context) {
    final c = _chamado;
    final km = c.distanciaKm.toStringAsFixed(1).replaceAll('.', ',');
    // RN-131/RN-132: o cliente foi suspenso e o Tatu encerrou.
    final fim = atendimentoProfissional.encerrados[c.cliente];
    // 23c · RN-321: o cliente cancelou; o card do valor fica, sem ações.
    final cancelado = _cancelado;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _descerSeChegouMensagem();
    });
    // Card da negociação (valor, proposta, combinado).
    final List<Widget> cartao = fim != null
        ? const []
        : switch (_estado) {
            EstadoValor.inicio when _expirou => [
              // RN-223: sem pagamento no prazo, ninguém leva falta.
              NotaChat(
                'O valor expirou sem pagamento. Você está livre, sem falta.',
              ),
            ],
            EstadoValor.inicio when _venceu => const [
              NotaChat('O valor venceu sem resposta. Você pode enviar outro.'),
            ],
            EstadoValor.inicio => const <Widget>[],
            // P104 · RN-181: novo valor no chat de um serviço concluído.
            EstadoValor.aguardando when _concluida => [
              _MeuValor(
                rodada: _rodada,
                valor: _meuValor,
                detalhe: '',
                icone: TablerIcons.clock,
                titulo: 'Novo valor',
                situacao:
                    'Aguardando ${c.feminino ? 'a' : 'o'} $_nome confirmar',
                aviso: true,
              ),
              const SizedBox(height: TatuMedidas.entreSecoes),
              NotaChat(
                'Só vira serviço quando ${c.feminino ? 'a' : 'o'} $_nome '
                'confirmar.',
              ),
            ],
            EstadoValor.aguardando => [
              _MeuValor(
                rodada: _rodada,
                valor: _meuValor,
                detalhe: _meuDetalhe,
                icone: TablerIcons.clock,
                situacao: 'Aguardando ${c.feminino ? 'a' : 'o'} $_nome',
              ),
            ],
            EstadoValor.contraproposta => [
              _MeuValor(
                rodada: _rodada,
                valor: _meuValor,
                detalhe: _meuDetalhe,
                icone: TablerIcons.refresh,
                situacao: '$_nome propôs outro valor',
              ),
              const SizedBox(height: TatuMedidas.entreItens + 4),
              _Proposta(
                nome: _nome,
                feminino: c.feminino,
                rodada: _rodada,
                valor: _proposta,
                onAceitar: _aceitarProposta,
                onOutro: _enviarValor,
              ),
            ],
            // RN-212: à distância, o card combinado também fica (além do
            // marcador na conversa); sem endereço.
            EstadoValor.combinado when c.distancia => [
              _ValorPagamento(
                valor: _combinado,
                detalhe: _meuDetalhe,
                cliente: '${c.feminino ? 'a' : 'o'} $_nome',
                garantido: _garantido,
                distancia: true,
              ),
            ],
            EstadoValor.combinado => [
              // RN-181: o mesmo card preto que o cliente vê.
              if (_concluida ||
                  _pelaConversa ||
                  (_daLista?.servidor?.peloChat ?? false)) ...[
                DivisorChat(
                  'Novo serviço iniciado pelo chat · ${reais(_combinado)}',
                  nota: 'Ele aparece na sua Atividade.',
                ),
                const SizedBox(height: TatuMedidas.entreSecoes),
              ],
              // P38/P39 · RN-222: aguardando ou "Pagamento garantido".
              _ValorPagamento(
                valor: _combinado,
                detalhe: _meuDetalhe,
                cliente: '${c.feminino ? 'a' : 'o'} $_nome',
                garantido: _garantido,
              ),
              // RN-28: no local, o endereço aparece (com o pagamento
              // garantido, quando ele pode ir).
              if (_garantido) ...[
                const SizedBox(height: TatuMedidas.entreItens),
                _EnderecoLiberado(chamado: comEnderecoLiberado(c)),
              ],
            ],
          };
    // RN-372: a hora e o risquinho de cada mensagem.
    final horas = comHoras(_mensagens, _daLista?.registro ?? const []);
    // O card fica onde a negociação mudou; o que veio depois, embaixo (e
    // sempre antes do primeiro arquivo do trabalho à distância).
    final primeiro = switch (_trabalho?.arquivos.firstOrNull) {
      final a? => _lugarDe(a.enviadoEm, horas),
      null => null,
    };
    final ancora = primeiro == null || (_ancora ?? primeiro) <= primeiro
        ? _ancora
        : primeiro;
    final cartaoNoMeio =
        cartao.isNotEmpty && ancora != null && ancora < _mensagens.length;
    return TelaChat(
      controle: _rolagem,
      // RN-355: 1ª vez, ainda sem as mensagens: balões em cinza.
      carregando: _mensagens.isEmpty && !guardados.pronto('conversas'),
      rodapeColado: fim != null || cancelado != null || _encerrado,
      // P31 · RN-140: o ligar acabou de ser liberado.
      sobre: RegrasLigacao.existe && _podeLigar && !_dicaLigarVista
          ? BalaoLigarLiberado(
              onFechar: () => setState(() => _dicaLigarVista = true),
            )
          : null,
      topo: fim != null
          ? const TopoContaIndisponivel(detalhe: 'Cliente')
          : _comBarraDoPlano(
              Row(
                children: [
                  const BackCircleButton(),
                  Expanded(
                    child: Semantics(
                      container: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AvatarIniciais(
                              nome: c.cliente,
                              foto: _daLista?.foto ?? c.fotoCliente,
                            ),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    c.cliente,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  // RN-202: "Cliente · Plano fixo".
                                  aoVivo.digitando(_daLista?.canal)
                                      ? const Text(
                                          'digitando…',
                                          style: TatuTexto.digitando,
                                        )
                                      : Text(
                                          _barraPlano == null
                                              ? 'Cliente'
                                              : 'Cliente · Plano fixo',
                                          style: TatuTexto.nota,
                                        ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // RN-140: o telefone só aparece com o valor confirmado.
                  if (_podeLigar) ...[
                    BotaoLigar(onTap: _ligar),
                    const SizedBox(width: 8),
                  ],
                  // RN-319: as opções ficam no ⋯.
                  BotaoMais(key: _chaveMais, onTap: _menu),
                ],
              ),
            ),
      mensagens: [
        CartaoPedidoChat(
          rotulo: 'Chamado',
          servico: c.profissao,
          descricao: c.resumo,
          lado: c.distancia ? 'À distância' : '${c.bairro} · $km km',
        ),
        const SizedBox(height: TatuMedidas.entreSecoes),
        if (fim == null && widget.escolheuVoce) ...[
          Center(
            child: SeloVerde(
              '${c.feminino ? 'A' : 'O'} ${c.primeiroNome} escolheu você',
              icone: TablerIcons.check,
            ),
          ),
          const SizedBox(height: 10),
          const NotaChat('Combinem os detalhes e o valor por aqui.'),
        ] else if (fim == null)
          const NotaChat('Você aceitou o chamado. Combinem o valor por aqui.'),
        const SizedBox(height: TatuMedidas.entreItens + 4),
        // RN-203: visitas do plano já feitas.
        if (fim == null && _planoVisivel != null)
          for (final v in _planoVisivel!.visitas)
            if (v.situacao == SituacaoVisita.feita) ...[
              DivisorChat('Visita do plano · ${diaMes(v.dia)} · feita'),
              const SizedBox(height: 18),
            ],
        // RN-179: o mesmo divisor que o cliente vê, depois do serviço
        // anterior.
        if (_antesDoPedido == 0) ..._novoPedido(),
        for (final (i, m) in _mensagens.indexed) ...[
          if (i > 0 && i == _antesDoPedido) ...[
            const SizedBox(height: 18),
            ..._novoPedido(),
          ],
          if (_concluida && i == _antes) ..._marco(),
          if (fim == null) ..._avisosDoRetorno(i),
          if (fim == null) ..._novosValores(horas, i),
          if (cartaoNoMeio && i == ancora) ...[
            const SizedBox(height: TatuMedidas.entreSecoes),
            ...cartao,
            const SizedBox(height: TatuMedidas.entreItens),
          ],
          if (fim == null) ..._doTrabalho(horas, i),
          Padding(
            padding: EdgeInsets.only(
              top:
                  m.$1.startsWith(_esp) ||
                      (i > 0 && _mensagens[i - 1].$1.startsWith(_esp))
                  ? 18
                  : espacoAntesDoBalao(
                      anteriorMinha: i == 0 ? null : _mensagens[i - 1].$2,
                      minha: m.$2,
                    ),
            ),
            child: m.$1.startsWith(_esp)
                ? _especial(
                    m.$1,
                    minha: m.$2,
                    hora: _hora(horas[i]),
                    estado: _daLista?.estadoDe(horas[i]),
                  )
                : GestureDetector(
                    key: _chaves.putIfAbsent(i, GlobalKey.new),
                    // RN-134: segurar a mensagem do cliente.
                    onLongPress: m.$2 || fim != null ? null : () => _segurar(i),
                    child: OcupaOLugar(
                      agora:
                          i == _mensagens.length - 1 &&
                          !m.$2 &&
                          aoVivo.ocupouOLugar(_daLista?.canal),
                      child: BalaoChat(
                        texto: m.$1,
                        minha: m.$2,
                        outro: '${c.feminino ? 'a' : 'o'} $_nome',
                        hora: _hora(horas[i]),
                        estado: _daLista?.estadoDe(horas[i]),
                        // Issue #119 (RN-355): ainda na fila, sem internet.
                        enviando: _enviando.contains(i),
                      ),
                    ),
                  ),
          ),
        ],
        if (_concluida && fim == null) ..._doTrabalho(horas, _mensagens.length),
        if (_concluida && _mensagens.length == _antes) ..._marco(),
        if (fim == null) ..._planoNoChat(),
        if (fim == null) ..._avisosDoRetorno(_mensagens.length),
        const SizedBox(height: TatuMedidas.entreSecoes),
        if (fim != null) ...[
          // RN-131: o Tatu avisa o que o profissional recebe.
          CartaoTatuChat(texto: fim.mensagem),
          if (fim.nota != null) ...[
            const SizedBox(height: TatuMedidas.entreSecoes),
            NotaChat(fim.nota!),
          ],
        ] else if (!cartaoNoMeio)
          ...cartao,
        if (fim == null) ..._novosValores(horas, _mensagens.length),
        if (fim == null && !_concluida)
          ..._doTrabalho(horas, _mensagens.length),
        if (fim == null &&
            (cancelado?.semResposta ?? false) &&
            _trabalho != null) ...[
          // RN-105: encerrado pelo Tatu sem entrega (a decisão do suporte
          // já está na conversa).
          if (_trabalho?.decisao == null) ...[
            const SizedBox(height: TatuMedidas.entreSecoes),
            const MarcadorChat('Pedido encerrado: o prazo acabou sem entrega'),
          ],
        ] else if (fim == null && (cancelado?.semResposta ?? false)) ...[
          // RN-325: encerrada pelo Tatu, sem custo.
          const SizedBox(height: TatuMedidas.entreSecoes),
          const MarcadorChat('Conversa encerrada por falta de resposta'),
        ] else if (fim == null && cancelado != null) ...[
          const SizedBox(height: TatuMedidas.entreSecoes),
          ResumoCancelamento(
            detalhe:
                '${cancelado.feminino ? 'Pela' : 'Pelo'} '
                '${cancelado.primeiroNome} · ${diaDoPedido(cancelado.em)}, '
                '${horaMinuto(cancelado.em)}',
            linhas: [
              ('Você recebe', reais(cancelado.recebe), false),
              // RN-321: cancelamento do cliente não conta contra ele.
              ('Conta contra você', 'Não', true),
            ],
          ),
        ],
        if (fim == null && _encerrado) ...[
          const SizedBox(height: TatuMedidas.entreSecoes),
          MarcadorChat(
            _daLista?.situacao == 'sem_acordo'
                ? 'Sem acordo de valor'
                : 'Você cancelou o atendimento',
          ),
        ],
        if (fim == null && aoVivo.digitando(_daLista?.canal))
          Padding(
            // Entrar mensagem antes na lista não recomeça o movimento.
            key: const ValueKey('digitando'),
            padding: const EdgeInsets.only(top: 18),
            child: BalaoDigitando(nome: _nome),
          ),
        const SizedBox(height: TatuMedidas.entreItens),
      ],
      // RN-132: só leitura depois que o Tatu encerra.
      // RN-42: fora isso, a conversa nunca fecha.
      rodape: fim != null
          ? const RodapeConversaEncerrada()
          : cancelado != null
          // 23c · RN-321: continua online; volta para o Início.
          ? RodapeCancelado(
              nota: cancelado.semResposta && _trabalho == null
                  // RN-325: não conta contra ninguém.
                  ? 'Não conta contra você.${profissional.online ? ' Você continua online.' : ''}'
                  : 'Conversa encerrada.${profissional.online ? ' Você continua online.' : ''}',
              botao: 'Voltar ao início',
              secundario: true,
              onBotao: () => Navigator.of(context).popUntil((r) => r.isFirst),
            )
          : _encerrado
          ? RodapeCancelado(
              nota: 'Conversa encerrada. Nada foi cobrado.',
              botao: 'Voltar ao início',
              secundario: true,
              onBotao: () => Navigator.of(context).popUntil((r) => r.isFirst),
            )
          // Issue #155: com o aviso de limite, só ele e a barra aparecem.
          : ListenableBuilder(
              listenable: Listenable.merge([avisoLimiteChat, conversas]),
              builder: (context, _) {
                final semAviso = avisoLimiteChat.texto == null;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (conversas.semInternet) ...[
                      const FaixaSemInternet(),
                      const SizedBox(height: TatuMedidas.entreItens),
                    ],
                    if (semAviso &&
                        _estado == EstadoValor.inicio &&
                        _concluida) ...[
                      // RN-87: cada valor combinado é um pagamento novo.
                      FilledButton(
                        onPressed: _enviarValor,
                        child: const Text('Enviar novo valor'),
                      ),
                      const SizedBox(height: TatuMedidas.entreItens),
                    ] else if (semAviso &&
                        _estado == EstadoValor.inicio &&
                        !widget.doAtendimento) ...[
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          spacing: 8,
                          children: [
                            if (!c.distancia)
                              TatuChip(
                                label: 'Estou a caminho',
                                onTap: () => _enviar('Estou a caminho'),
                              ),
                            TatuChip(
                              label: c.distancia
                                  ? 'Mandar arquivo'
                                  : 'Mandar foto',
                              onTap: _mandarArquivo,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: TatuMedidas.entreItens),
                      FilledButton(
                        onPressed: _enviarValor,
                        child: const Text('Enviar valor'),
                      ),
                      const SizedBox(height: TatuMedidas.entreItens),
                    ],
                    // RN-168: o atendimento está logo atrás do chat.
                    if (semAviso && widget.doAtendimento && !_concluida) ...[
                      FilledButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Ver atendimento'),
                      ),
                      const SizedBox(height: TatuMedidas.entreItens),
                    ] else if (semAviso &&
                        _estado == EstadoValor.combinado &&
                        _garantido &&
                        !(_trabalho?.acabou ?? false)) ...[
                      FilledButton(
                        onPressed: c.distancia
                            ? _comecarDistancia
                            : _irAteOCliente,
                        child: Text(
                          c.distancia
                              ? 'Ver em andamento'
                              : _saiu
                              ? 'Ver atendimento'
                              : 'Estou a caminho',
                        ),
                      ),
                      const SizedBox(height: TatuMedidas.entreItens),
                    ],
                    // RN-347 (tela L4): passou do limite de mensagens.
                    ListenableBuilder(
                      listenable: avisoLimiteChat,
                      builder: (context, _) {
                        final aviso = avisoLimiteChat.texto;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (aviso != null) ...[
                              CaixaAviso(aviso, icone: TablerIcons.clock),
                              const SizedBox(height: TatuMedidas.entreItens),
                            ],
                            // RN-85: contato não passa pelo chat.
                            BarraMensagem(
                              travado: avisoLimiteChat.travado,
                              controller: _campo,
                              onEnviar: _enviar,
                              // RN-99/RN-100: à distância, anexo é prévia ou entrega.
                              onCamera:
                                  c.distancia &&
                                      _estado == EstadoValor.combinado
                                  ? _anexo
                                  : _mandarArquivo,
                              porQue:
                                  'Pelo Tatu você recebe garantido, e o serviço conta '
                                  'para sua nota.',
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                );
              },
            ),
    );
  }
}

/// Cartão com contorno, à direita: o valor que o profissional enviou.
class _MeuValor extends StatelessWidget {
  const _MeuValor({
    required this.rodada,
    required this.valor,
    required this.detalhe,
    required this.icone,
    required this.situacao,
    this.titulo,
    this.aviso = false,
  });

  final int rodada;
  final double valor;
  final String detalhe;
  final IconData icone;
  final String situacao;

  /// Título no lugar de "Seu valor · 1 de 3" (ex.: "Novo valor").
  final String? titulo;

  /// Situação em laranja (esperando o cliente confirmar).
  final bool aviso;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: FractionallySizedBox(
        widthFactor: 0.74,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
            border: Border.all(color: TatuColors.textPrimary, width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo ?? 'Seu valor · $rodada de $maxRodadas',
                style: TatuTexto.nota,
              ),
              const SizedBox(height: 2),
              _Valor(valor),
              if (detalhe.isNotEmpty) Text(detalhe, style: TatuTexto.nota),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    icone,
                    size: 15,
                    color: aviso
                        ? TatuColors.warningTexto
                        : TatuColors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      situacao,
                      style: TatuTexto.nota.copyWith(
                        fontWeight: FontWeight.w600,
                        color: aviso ? TatuColors.warningTexto : null,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cartão cinza, à esquerda: o valor que o cliente propôs.
class _Proposta extends StatelessWidget {
  const _Proposta({
    required this.nome,
    required this.feminino,
    required this.rodada,
    required this.valor,
    required this.onAceitar,
    required this.onOutro,
  });

  final String nome;
  final bool feminino;
  final int rodada;
  final double valor;
  final VoidCallback onAceitar;
  final VoidCallback onOutro;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: 0.85,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
          decoration: BoxDecoration(
            color: TatuColors.fill,
            borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Proposta ${feminino ? 'da' : 'do'} $nome · $rodada de $maxRodadas',
                style: TatuTexto.nota,
              ),
              const SizedBox(height: 2),
              _Valor(valor),
              const SizedBox(height: TatuMedidas.entreItens),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(TatuMedidas.alturaBusca),
                ),
                onPressed: onAceitar,
                child: Text('Aceitar ${reais(valor)}'),
              ),
              const SizedBox(height: 4),
              Center(child: LinkAzul('Enviar outro valor', onTap: onOutro)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Valor extends StatelessWidget {
  const _Valor(this.valor);

  final double valor;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Text(
      reais(valor),
      style: const TextStyle(
        fontSize: 30,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
      ),
    ),
  );
}

/// Cartão verde: os dois lados fecharam o valor.
/// P38/P39 · RN-222: o valor combinado, do lado do profissional: antes
/// do pagamento garantido, "Aguardando o pagamento da [cliente]" (laranja)
/// e "Não saia ainda…"; depois, "✓ Pagamento garantido · pode ir".
class _ValorPagamento extends StatelessWidget {
  const _ValorPagamento({
    required this.valor,
    required this.detalhe,
    required this.cliente,
    required this.garantido,
    this.distancia = false,
  });

  final double valor;
  final String detalhe;

  /// "a Ana".
  final String cliente;
  final bool garantido;
  final bool distancia;

  @override
  Widget build(BuildContext context) {
    final verde = garantido;
    final cor = verde ? TatuColors.onlineTexto : TatuColors.warningTexto;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          garantido
              ? '${cliente[0].toUpperCase()}${cliente.substring(1)} '
                    'confirmou o valor'
              : 'Você enviou um valor',
          textAlign: TextAlign.center,
          style: TatuTexto.legenda,
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: FractionallySizedBox(
            widthFactor: 0.85,
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
                border: Border.all(color: TatuColors.textPrimary, width: 1.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (detalhe.isNotEmpty)
                    Text(
                      detalhe,
                      style: TatuTexto.nota.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  _Valor(valor),
                  const SizedBox(height: TatuMedidas.entreItens),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: verde
                          ? TatuColors.onlineSoft
                          : TatuColors.warningSoft,
                      borderRadius: BorderRadius.circular(
                        TatuMedidas.raioHorario,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          verde ? TablerIcons.circle_check : TablerIcons.clock,
                          size: 18,
                          color: cor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            verde
                                ? 'Pagamento garantido · '
                                      '${distancia ? 'pode começar' : 'pode ir'}'
                                : 'Aguardando o pagamento ${cliente.startsWith('o ') ? 'do' : 'da'} '
                                      '${cliente.substring(2)}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: cor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!verde) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Não saia ainda. Sem pagamento em '
                      '${RegrasPagamento.prazoPagar.inMinutes} min, o valor '
                      'expira e você fica livre, sem falta.',
                      style: TatuTexto.legenda,
                    ),
                    // RN-326: antes de sair, a dica na hora certa.
                    const SizedBox(height: 4),
                    LinkDica(
                      'Só saia com Pagamento garantido',
                      onTap: () => abrirArtigoDica(
                        context,
                        RegrasDicas.garantido,
                        doCliente: false,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Cartão cinza: endereço exato, liberado só com o valor combinado.
class _EnderecoLiberado extends StatelessWidget {
  const _EnderecoLiberado({required this.chamado});

  final ChamadoNovo chamado;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: TatuColors.surfaceGrouped,
        borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(TablerIcons.map_pin, size: 20),
          ),
          const SizedBox(width: TatuMedidas.entreItens),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Endereço liberado', style: TatuTexto.nota),
                const SizedBox(height: 2),
                Text(
                  [
                    chamado.rua,
                    chamado.complemento,
                  ].where((s) => s.isNotEmpty).join(' · '),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if ('${chamado.bairro}${chamado.cidade}'.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    [
                      chamado.bairro,
                      chamado.cidade,
                    ].where((s) => s.isNotEmpty).join(', '),
                    style: TatuTexto.nota,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// P28 · RN-301: o cliente recusou o último valor: o chamado é encerrado
/// sem custo e não conta contra o profissional (nem como cancelamento,
/// RN-64, nem como abandono, RN-79).
class SemAcordoPage extends StatelessWidget {
  const SemAcordoPage({super.key, this.cliente = 'A Ana'});

  /// "A Ana", "O Carlos".
  final String cliente;

  @override
  Widget build(BuildContext context) {
    return TelaPermissao(
      voltar: false,
      icone: const IconePermissao(TablerIcons.x, cor: TatuColors.textPrimary),
      titulo: 'Sem acordo de valor',
      texto:
          '$cliente recusou o último valor.\n'
          'O chamado foi encerrado sem custo e\n'
          'não conta contra você. Você continua\n'
          'online para novos chamados.',
      principal: 'Voltar para o início',
      onPrincipal: () => Navigator.of(context).popUntil((r) => r.isFirst),
    );
  }
}

/// Prefixo das mensagens especiais da entrega à distância.
const _esp = '\u0001';

/// P112 · Folha "O que você vai mandar?" (RN-99, RN-101).
class _FolhaAnexo extends StatelessWidget {
  const _FolhaAnexo({
    required this.cliente,
    required this.restantes,
    required this.onEscolher,
    this.noServidor = false,
    this.podePrevia = true,
  });

  /// Os tipos que o servidor já aceita (sem link nem programa).
  final bool noServidor;

  /// Falso enquanto o cliente ou o suporte responde.
  final bool podePrevia;

  final String cliente;
  final int restantes;
  final ValueChanged<String> onEscolher;

  @override
  Widget build(BuildContext context) {
    Widget opcao({
      required IconData icone,
      required String titulo,
      required String detalhe,
      required String lado,
      required VoidCallback? onTap,
    }) => Opacity(
      opacity: onTap == null ? 0.4 : 1,
      child: Material(
        color: TatuColors.fill,
        borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
        child: InkWell(
          borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(
              children: [
                Icon(icone, size: 22),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titulo,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(detalhe, style: TatuTexto.nota),
                    ],
                  ),
                ),
                Text(lado, style: TatuTexto.nota),
              ],
            ),
          ),
        ),
      ),
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          TatuMedidas.margemCadastro,
          10,
          TatuMedidas.margemCadastro,
          TatuMedidas.base + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AlcaFolha(),
            const SizedBox(height: 22),
            const Text('O que você vai mandar?', style: TatuTexto.tituloFolha),
            const SizedBox(height: TatuMedidas.entreItens + 4),
            opcao(
              icone: TablerIcons.lock,
              titulo: 'Prévia protegida',
              // RN-127: só imagem, vídeo, PDF ou link de teste.
              detalhe: noServidor
                  ? 'Uma imagem. Some em 24 horas.'
                  : 'Imagem, vídeo, PDF ou link de teste.',
              lado: 'à vontade',
              onTap: podePrevia ? () => onEscolher('previa') : null,
            ),
            const SizedBox(height: TatuMedidas.entreItens),
            opcao(
              icone: TablerIcons.upload,
              titulo: 'Entrega',
              // RN-125: arquivo, programa ou link do site.
              detalhe: noServidor
                  ? 'Foto, vídeo, PDF ou Office, até '
                        '${RegrasArquivo.limiteEntregaAgoraMb} MB.'
                  : 'Arquivo, programa ou link do site.',
              lado: restantes == 1 ? '1 restante' : '$restantes restantes',
              onTap: restantes > 0 ? () => onEscolher('entrega') : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// P113 · Cartão preto da entrega enviada (RN-100).
class _CartaoEntregaEnviada extends StatelessWidget {
  const _CartaoEntregaEnviada({
    required this.numero,
    required this.arquivo,
    this.detalhe = 'ZIP · 8 MB',
    this.link = false,
  });

  final int numero;
  final String arquivo;
  final String detalhe;
  final bool link;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: FractionallySizedBox(
        widthFactor: 0.82,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          decoration: BoxDecoration(
            color: TatuColors.action,
            borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Entrega $numero de ${RegrasDistancia.maxEntregas}',
                style: TatuTexto.nota.copyWith(
                  color: TatuColors.avisoEscuroTexto,
                ),
              ),
              const SizedBox(height: 10),
              LinhaArquivo(
                nome: arquivo,
                detalhe: detalhe,
                escuro: true,
                icone: link ? TablerIcons.location : TablerIcons.file_text,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// P114 · A cliente pediu ajuste depois da 1ª entrega (RN-101).
class _AjustePedido extends StatelessWidget {
  const _AjustePedido({
    required this.cliente,
    required this.feminino,
    required this.texto,
    required this.botoes,
    required this.onPrevia,
    required this.onEntrega,
  });

  final String cliente;
  final bool feminino;
  final String texto;

  /// Ainda falta mandar a 2ª entrega.
  final bool botoes;
  final VoidCallback onPrevia;
  final VoidCallback onEntrega;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: 0.82,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: TatuColors.warningSoft,
                borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        TablerIcons.pencil,
                        size: 18,
                        color: TatuColors.warningTexto,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '$cliente pediu um ajuste',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: TatuColors.warningTexto,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text('“$texto”', style: const TextStyle(fontSize: 15)),
                  const SizedBox(height: 10),
                  Text(
                    'Você tem mais 1 entrega. É a última.',
                    style: TatuTexto.nota.copyWith(
                      color: TatuColors.warningTexto,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (botoes) ...[
          const SizedBox(height: TatuMedidas.entreItens + 4),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  style: tatuBotaoSecundario().copyWith(
                    minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
                  ),
                  onPressed: onPrevia,
                  child: const FittedBox(child: Text('Enviar prévia')),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: onEntrega,
                  child: const FittedBox(child: Text('Enviar entrega 2')),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
