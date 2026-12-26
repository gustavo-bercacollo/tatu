import '../../../data/anexo_chat.dart';
import '../../../data/login.dart';
import '../../../shared/widgets/anexo_chat.dart';
import '../../../data/aviso_limite_chat.dart';
import '../../../data/limite_chat.dart';
import '../../../data/duas_telas/ponte.dart';
import '../../../data/duas_telas/lado_cliente.dart';
import '../../../data/novo_valor.dart';
import '../../../data/pedido_servidor.dart';
import '../../../shared/widgets/nota_icone.dart';
import '../../../shared/widgets/selo_plano_fixo.dart';

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/ajuda.dart';
import '../../../data/conversas.dart';
import '../../../data/guardado/guardados.dart';
import '../../../data/exemplos.dart';
import '../../../data/pagamentos.dart';
import '../../../data/pedidos.dart';
import '../../../data/perfil.dart';
import '../../../shared/formatadores.dart';
import '../../../shared/widgets/avatar_iniciais.dart';
import '../../../shared/widgets/back_circle_button.dart';
import '../../../shared/widgets/chat.dart';
import '../../../shared/widgets/folha.dart';
import '../ajuda/chat_suporte_page.dart';
import '../atividade/pedido_andamento_page.dart';
import '../foto/camera_desativada_page.dart';
import '../atividade/pedido_concluido_page.dart';
import '../pagamento/pagamento_page.dart';
import '../pagamento/pagar_pix_sheet.dart';

import 'package:clock/clock.dart';

import '../../../data/ao_vivo.dart';
import '../../../shared/widgets/ao_vivo_chat.dart';

import '../../../data/meus_retornos.dart';
import '../../../data/retorno.dart' show diaDoPedido;
import '../../../data/retorno_v98.dart';
import '../../entrada/retorno_ligado.dart' show abrirRetorno;

import '../../../data/arquivos_seguros.dart';
import '../../../data/cancelar_distancia.dart';
import '../../../data/regras_distancia.dart';
import '../../../data/trabalho_distancia.dart';
import '../../../data/arquivos_servidor.dart';
import '../../entrada/chat_encerrado.dart';
import '../../entrada/conta_suspensa_page.dart';
import '../chamar/procurando_page.dart';
import '../../entrada/denunciar_arquivo.dart';
import '../atividade/avaliar_page.dart';
import '../atividade/pedir_de_novo_sheet.dart';
import '../atividade/cancelar_pedido_sheet.dart';
import '../../../shared/widgets/menu_contexto.dart';
import '../../../shared/widgets/abas_cliente.dart';
import '../../../shared/widgets/aviso_topo.dart';
import '../abas.dart';
import 'cartao_valor.dart';
import 'denunciar_page.dart';
import 'entrega_distancia.dart';
import '../../../data/conta.dart';
import '../../../data/denuncias.dart';
import '../../../data/encontrados.dart';
import '../../entrada/denunciar_mensagem.dart';
import '../../entrada/perfil_publico_page.dart';
import '../../../data/ligacao.dart';
import '../../entrada/ligacao_page.dart';
import '../../../data/plano_fixo.dart';
import '../../../data/conversa_servidor.dart' show validoAte;
import '../plano_fixo/plano_fixo.dart';
import '../../../shared/widgets/negociacao_plano.dart';
import 'antes_de_confirmar_sheet.dart';
import '../../../shared/widgets/selo_verificado.dart';

void _emBreve(BuildContext context, String o) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text('$o: em breve')));

/// RN-176: "Pedir de novo" com o profissional desta conversa (o último
/// serviço feito, ou o pedido da conversa).
void pedirDeNovoDaConversa(BuildContext context, Conversa c) {
  // #270: cancelado: pede o que foi cancelado, não o serviço de antes.
  final feito = pedidos.concluidos
      .where(
        (p) =>
            p.profissional == c.nome && !p.cancelado && c.cancelamento == null,
      )
      .firstOrNull;
  abrirPedirDeNovo(
    context,
    feito ??
        PedidoConcluido(
          servico: c.servico,
          profissao: c.profissao,
          profissional: c.nome,
          mulher: c.feminino,
          descricao: c.descricao,
          endereco: c.rua,
          pagamento: '',
          valor: '',
          dia: c.concluidoEm ?? '',
          hora: '',
          mes: '',
          online: c.online || c.cancelamento != null,
        ),
  );
}

/// Perfil do profissional desta conversa (C14–C15).
void verPerfilDaConversa(
  BuildContext context,
  Conversa c, {
  String voltar = 'Voltar para a conversa',
}) {
  final p = filaEncontrados.firstWhere(
    (p) => p.nome == c.nome,
    orElse: () => ProfissionalEncontrado(
      nome: c.nome,
      profissao: c.profissao,
      feminino: c.feminino,
      // Fora da lista da busca: sem número inventado (issue #171).
      nota: 'Novo',
      servicos: 0,
      chegaEm: '',
    ),
  );
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (ctx) => PerfilPublicoPage(
        perfil: perfilDe(p),
        avatar: AvatarIniciais(nome: p.nome, tamanho: 96, foto: c.foto),
        rodape: FilledButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(voltar),
        ),
      ),
    ),
  );
}

/// Chat com o profissional do pedido.
class ChatPage extends StatefulWidget {
  const ChatPage({
    super.key,
    required this.conversa,
    this.resposta = const Duration(seconds: 2),
  });

  final Conversa conversa;

  /// Protótipo: quanto o profissional demora para responder a um pedido
  /// de outro valor.
  final Duration resposta;

  /// RN-180: dica "Precisa de um novo serviço? Pedir de novo" acima do
  /// campo. Desligada por enquanto (pedido do Gustavo, 25/11/2026); o
  /// "Pedir de novo" continua na Atividade e no detalhe do concluído.
  static bool dicaPedirDeNovo = false;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _campo = TextEditingController();

  /// RN-355: chave do rascunho desta conversa.
  String get _ondeRascunho => 'conversa:${_c.idServidor ?? _c.nome}';
  Timer? _timer;

  /// Na frente de tudo (sem outra tela por cima).
  Conversa? _naTela() =>
      mounted && ModalRoute.of(context)?.isCurrent == true ? _c : null;

  /// Situações de um pedido aceito que ainda não acabou.
  static const _emAndamento = {
    'negociando',
    'valor_confirmado',
    'a_caminho',
    'chegou',
    'em_servico',
    'aguardando_confirmacao',
  };

  /// Reabriu o app no meio do pedido: volta a acompanhar no servidor; o
  /// valor e as etapas chegam pelos recados.
  void _reabrirNoServidor() {
    final p = _c.idPedido;
    // Mesmo que o app já esteja ouvindo este pedido: a conversa da tela
    // precisa receber de novo o valor (senão ele fica numa fila sem dono).
    if (p == null) return;
    if (!_emAndamento.contains(_c.situacaoServidor)) return;
    ladoCliente.comecou(
      _c,
      manterValor: _c.valor?.situacao == SituacaoValor.confirmado,
    );
    final ultima = _c.ultimaEmServidor;
    reabrirConversaCliente?.call(
      p,
      desde: ultima
          ?.add(const Duration(milliseconds: 1))
          .toUtc()
          .toIso8601String(),
    );
  }

  @override
  void initState() {
    super.initState();
    conversas.conversaNaTela = _naTela;
    avisoLimiteChat.addListener(_devolverTexto);
    // RN-355: a mensagem não enviada desta conversa volta como estava.
    _campo.text = guardados.rascunho(_ondeRascunho);
    _campo.addListener(
      () => guardados.definirRascunho(_ondeRascunho, _campo.text),
    );
    _reabrirNoServidor();
    // RN-100: entregas sem resposta há 48 h já foram aprovadas.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      conversas.aprovarSozinhas();
      // RN-155: abriu, leu; o contador da aba diminui na hora.
      conversas.marcarLida(_c);
      // RN-225: visita suspensa sem resolver no prazo não acontece.
      planosFixos
        ..conferirSuspensas()
        ..conferirPausas();
      // RN-223: o prazo para pagar pode ter vencido com o chat fechado.
      conversas.conferirPagamento(_c);
      _contarPrazoPagamento();
    });
  }

  Conversa get _c => widget.conversa;

  /// Issue #154: o texto recusado por limite volta para o campo.
  void _devolverTexto() {
    final t = avisoLimiteChat.pegarDevolvido();
    if (t != null && _campo.text.isEmpty) _campo.text = t;
  }

  @override
  void dispose() {
    avisoLimiteChat.removeListener(_devolverTexto);
    if (conversas.conversaNaTela == _naTela) conversas.conversaNaTela = null;
    _timer?.cancel();
    _campo.dispose();
    _prazoPagamento?.cancel();
    _timerValidade?.cancel();
    _rolagem.dispose();
    super.dispose();
  }

  /// RN-91: escolhe em quantas vezes paga.
  /// C17c · RN-312: folha "Pagamento" (cartão ou Pix e parcelas).
  Future<void> _escolherPagamento(ValorProposta v) async {
    final e = await escolherPagamento(context, valor: v);
    if (e == null || !mounted) return;
    conversas.escolherPagamento(
      _c,
      cartaoId: e.cartaoId,
      pix: e.pix,
      parcelas: e.parcelas,
    );
  }

  /// RN-222/RN-223: confirma reservando no cartão. Recusado, o card
  /// mostra "Cartão recusado" e o prazo para pagar começa a contar.
  Future<void> _confirmarValor(ValorProposta v, {bool pix = false}) async {
    if (v.noServico) return _confirmarNoServico(v, pix: pix);
    // RN-181: no servidor, confirmar o novo valor cria o atendimento novo.
    if (v.idServidor case final id? when confirmarNovoValor != null) {
      return _confirmarNovoValor(v, id, pix: pix);
    }
    // RN-181: novo valor no chat de um serviço concluído.
    final peloChat = v.novo && !_c.emAndamento;
    if (!conversas.confirmarValor(
      _c,
      pix: pix,
      cartao: pix ? null : cartaoDoValor(v),
    )) {
      return _contarPrazoPagamento();
    }
    ponte?.enviar({'tipo': 'confirmado', 'total': v.total, 'pix': pix});
    _prazoPagamento?.cancel();
    if (peloChat) return _novoServicoPeloChat(v);
    // RN-76: começa o prazo do profissional para sair.
    if (pedidos.doProfissional(_c.nome) case final p?) {
      pedidos.abrir(p);
      // RN-103: à distância, o sinal é cobrado agora.
      pedidos.valorConfirmado(
        sinal: v.sinal,
        valor: reais(v.total),
        visita: v.visita,
        pix: pix,
      );
      // RN-165: no local, vai direto para o acompanhamento.
      if (!_c.distancia) {
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const PedidoAndamentoPage()));
      }
    }
    // RN-99/RN-100: à distância, protótipo: chega uma prévia e depois a
    // 1ª entrega. De verdade, elas vêm do servidor.
    if (_c.distancia && ponte == null) {
      _timer?.cancel();
      _timer = Timer(widget.resposta * 2, () {
        conversas.receberPrevia(_c);
        _timer = Timer(widget.resposta * 2, () => conversas.receberEntrega(_c));
      });
    }
  }

  bool _confirmando = false;

  /// RN-181: só depois que o servidor criou o atendimento é que o valor
  /// aparece confirmado.
  Future<void> _confirmarNovoValor(
    ValorProposta v,
    String id, {
    required bool pix,
  }) async {
    if (_confirmando) return;
    _confirmando = true;
    try {
      final pedido = await confirmarNovoValor!(id);
      if (pedido == null) return;
      conversas
        ..virouServico(_c, pedido)
        ..confirmarValor(_c, pix: pix, cartao: pix ? null : cartaoDoValor(v));
      _novoServicoPeloChat(v);
      ladoCliente.comecou(_c, manterValor: true);
      reabrirConversaCliente?.call(pedido);
    } on ErroLogin catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.mensagem)));
    } finally {
      _confirmando = false;
    }
  }

  Timer? _prazoPagamento;

  /// RN-223: sem pagamento no prazo, o valor expira (nada cobrado).
  void _contarPrazoPagamento() {
    final p = _c.valor?.pagamento;
    if (p == null || !p.pendente) return;
    _prazoPagamento?.cancel();
    final falta = p.prazo.difference(clock.now());
    _prazoPagamento = Timer(
      falta.isNegative ? Duration.zero : falta,
      () => conversas.conferirPagamento(_c),
    );
  }

  /// RN-223: "Usar outro cartão": escolhe o cartão e tenta de novo.
  Future<void> _outroCartao(ValorProposta v) async {
    final antes = pagamentos.padrao;
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const PagamentoPage()));
    if (!mounted) return;
    final agora = pagamentos.padrao;
    if (agora != null && agora.id != antes?.id) _confirmarValor(v);
  }

  /// C111 · RN-224: Pix pago confirma o valor; código vencido = mesma
  /// regra do cartão recusado.
  Future<void> _pagarComPix(ValorProposta v) async {
    conversas.gerarPix(_c);
    _contarPrazoPagamento();
    final p = v.pagamento;
    if (p == null) return;
    final pago = await pagarComPix(
      context,
      valor: v.total,
      nome: '${_c.artigo} ${_c.primeiroNome}',
      ate: p.pixAte ?? p.prazo,
      sinal: v.sinal > 0,
    );
    if (!mounted) return;
    if (pago ?? false) {
      _confirmarValor(v, pix: true);
    } else {
      conversas.conferirPagamento(_c);
    }
  }

  Future<void> _pedirOutro() async {
    final v = _c.valor;
    if (v == null) return;
    final total = await pedirOutroValor(
      context,
      nome: _c.primeiroNome,
      artigo: _c.artigo,
      rodada: v.rodada,
    );
    if (total == null || !mounted) return;
    conversas.pedirOutroValor(_c, total);
    _timer?.cancel();
    if (ponte case final p?) {
      return p.enviar({'tipo': 'contraproposta', 'total': total});
    }
    _timer = Timer(widget.resposta, () => conversas.profissionalResponde(_c));
  }

  // ---------- O trabalho à distância no servidor (RN-99 a RN-105) ----------

  TrabalhoDistancia? get _trabalho =>
      _c.distancia ? trabalhosDistancia.doPedido(_c.idPedido) : null;

  bool _respondendo = false;

  /// Só muda na tela depois que o servidor confirma.
  Future<bool> _noServidor(Future<void> Function() acao) async {
    if (_respondendo) return false;
    setState(() => _respondendo = true);
    try {
      await acao();
      return true;
    } on ErroLogin catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.mensagem)));
      }
      return false;
    } finally {
      _respondendo = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _aprovarNoServidor(TrabalhoDistancia t) async {
    final foi = await _noServidor(
      () => trabalhosDistancia.responder(t, AcaoEntrega.aprovar),
    );
    if (!foi) return;
    // O card de Concluídos vem do servidor.
    if (pedidos.doProfissional(_c.nome) case final p?) {
      pedidos.concluidoNoServidor(p);
    }
    ConversasRepo.aoConcluir?.call();
  }

  Future<void> _ajusteNoServidor(TrabalhoDistancia t) async {
    final texto = await pedirAjuste(
      context,
      nome: '${_c.artigo == 'a' ? 'A' : 'O'} ${_c.primeiroNome}',
    );
    if (texto == null || !mounted) return;
    await _noServidor(
      () => trabalhosDistancia.responder(t, AcaoEntrega.ajuste, texto),
    );
  }

  Future<void> _reembolsoNoServidor(TrabalhoDistancia t) async {
    final motivo = await pedirReembolso(
      context,
      restante: t.restante,
      sinal: t.sinal,
      nome: '${_c.artigo} ${_c.primeiroNome}',
    );
    if (motivo == null || !mounted) return;
    await _noServidor(
      () => trabalhosDistancia.responder(t, AcaoEntrega.reembolso, motivo),
    );
  }

  void _abrirEntrega(ArquivoDistancia a) =>
      abrirDocumento(context, 'entregas', a.caminho).ignore();

  /// RN-99: a prévia só abre aqui dentro.
  Widget _previaDoServidor(ArquivoDistancia a) => BalaoPrevia(
    valida: !a.expirou,
    horas: a.horasQueFaltam,
    onTap: () => Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PreviaProtegidaPage(
          de: _c.primeiroNome,
          feminino: _c.feminino,
          enviadaEm: a.enviadoEm,
          carregar: () async =>
              await arquivos?.baixar('entregas', a.caminho) ??
              (throw const ErroLogin('Não deu para abrir a prévia.')),
        ),
      ),
    ),
  );

  /// RN-123: o arquivo recebido pode ser denunciado (continua na conversa:
  /// a entrega ainda precisa de resposta).
  Future<void> _denunciarEntrega(ArquivoDistancia a) async {
    final motivo = await denunciarArquivo(context);
    if (motivo == null || !mounted) return;
    segurancaConteudo.denunciar(a.caminho, motivo);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Denúncia enviada ao suporte.')),
      );
  }

  Widget _entregaDoServidor(TrabalhoDistancia t, ArquivoDistancia a) {
    final nome = _c.primeiroNome;
    final max = RegrasDistancia.maxEntregas;
    final ultima = a.id == t.entregas.last.id;
    final arquivo = GestureDetector(
      onTap: () => _abrirEntrega(a),
      child: BalaoArquivo(
        nome: a.nome,
        detalhe: '${a.detalhe} · Toque para abrir',
      ),
    );
    const espaco = SizedBox(height: TatuMedidas.entreItens);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NotaChat('$nome enviou a entrega ${a.numero} de $max'),
        espaco,
        if (ultima && t.esperaCliente)
          IgnorePointer(
            ignoring: _respondendo,
            child: Opacity(
              opacity: _respondendo ? 0.5 : 1,
              child: CartaoEntregaRecebida(
                numero: a.numero,
                arquivo: a.nome,
                detalhe: a.detalhe,
                restante: t.restante,
                pix: _c.valor?.pix ?? false,
                onAbrir: () => _abrirEntrega(a),
                onAprovar: () => _aprovarNoServidor(t),
                onOutro: a.numero >= max
                    ? () => _reembolsoNoServidor(t)
                    : () => _ajusteNoServidor(t),
              ),
            ),
          )
        else
          arquivo,
        if (a.numero == 1 && t.ajuste != null) ...[
          espaco,
          const MarcadorChat('Você pediu um ajuste'),
          espaco,
          BalaoChat(texto: t.ajuste!, minha: true, outro: '${_c.artigo} $nome'),
        ],
        if (ultima && t.aprovado) ...[
          espaco,
          CartaoEntregaAprovada(
            total: t.total,
            nome: nome,
            sozinha: t.aprovadaSozinha,
            onAvaliar: _avaliar,
          ),
        ],
        if (ultima && t.emAnalise) ...[
          const SizedBox(height: TatuMedidas.entreSecoes),
          // RN-104: o restante fica guardado até o suporte decidir.
          CaixaEmAnalise(
            titulo: 'Reembolso em análise',
            texto:
                'Resposta em até ${RegrasDistancia.diasUteisSuporte} dias '
                'úteis.\n${t.sinal > 0 ? 'Nada foi cobrado além do sinal.' : 'Nada foi cobrado.'}',
          ),
        ],
      ],
    );
  }

  /// RN-105: passou o prazo sem entrega.
  List<Widget> _semEntregaNoServidor(TrabalhoDistancia t) {
    if (t.entregas.isNotEmpty) return const [];
    const espaco = SizedBox(height: TatuMedidas.entreSecoes);
    if (t.emAnalise) {
      return [
        espaco,
        CaixaEmAnalise(
          titulo: 'Sinal de volta em análise',
          texto:
              'Resposta em até ${RegrasDistancia.diasUteisSuporte} dias '
              'úteis.',
        ),
      ];
    }
    if (!t.semEntregaNoPrazo || trabalhosDistancia.esperandoMais(t.pedido)) {
      return const [];
    }
    return [
      espaco,
      IgnorePointer(
        ignoring: _respondendo,
        child: CartaoSemEntrega(
          nome: '${_c.artigo == 'a' ? 'A' : 'O'} ${_c.primeiroNome}',
          sinal: t.sinal,
          onEsperar: () => trabalhosDistancia.esperarMais(t.pedido),
          onPedirSinal: () =>
              _noServidor(() => trabalhosDistancia.pedirSinalDeVolta(t)),
        ),
      ),
    ];
  }

  /// Posição na conversa do que aconteceu em [em].
  int _lugarDe(DateTime em) {
    final i = _c.mensagens.indexWhere((x) => x.em.isAfter(em));
    return i < 0 ? _c.mensagens.length : i;
  }

  /// RN-100/RN-101: cartão de cada entrega conforme a situação.
  Widget _entrega(MensagemChat m) {
    final e = _c.entrega;
    final v = _c.valor;
    final nome = _c.primeiroNome;
    final max = RegrasDistancia.maxEntregas;
    final ultimaEnviada = e != null && m.entrega == e.enviadas;
    final enviou = NotaChat('$nome enviou a entrega');
    if (e == null || v == null) return MarcadorChat('Entrega ${m.entrega}');
    if (!ultimaEnviada) {
      // Entrega anterior: virou ajuste.
      return MarcadorChat('Entrega ${m.entrega} de $max · ajuste pedido');
    }
    return switch (e.situacao) {
      SituacaoEntrega.ajustePedido => MarcadorChat(
        'Entrega ${m.entrega} de $max · ajuste pedido',
      ),
      SituacaoEntrega.aprovada => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          enviou,
          const SizedBox(height: TatuMedidas.entreItens + 4),
          CartaoEntregaAprovada(
            total: v.total,
            nome: nome,
            onAvaliar: _avaliar,
          ),
        ],
      ),
      SituacaoEntrega.reembolsoEmAnalise => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          enviou,
          const SizedBox(height: TatuMedidas.entreItens),
          MarcadorChat('Entrega ${m.entrega} de $max · reembolso pedido'),
          const SizedBox(height: TatuMedidas.entreSecoes),
          // RN-104: o restante fica guardado até o suporte decidir.
          CaixaEmAnalise(
            titulo: 'Reembolso em análise',
            texto:
                'Resposta em até ${RegrasDistancia.diasUteisSuporte} dias '
                'úteis.\n${v.sinal > 0 ? 'Nada foi cobrado além do sinal.' : 'Nada foi cobrado.'}',
          ),
        ],
      ),
      _ => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          enviou,
          const SizedBox(height: TatuMedidas.entreItens),
          CartaoEntregaRecebida(
            numero: m.entrega!,
            arquivo: m.arquivo ?? '',
            detalhe: m.arquivoDetalhe ?? '',
            link: m.link != null,
            restante: v.restante,
            pix: v.pix,
            onAprovar: _aprovar,
            onOutro: e.ultima ? _reembolso : _ajuste,
          ),
        ],
      ),
    };
  }

  /// RN-100: aprovar cobra o restante.
  void _aprovar() {
    conversas.aprovarEntrega(_c);
    if (pedidos.doProfissional(_c.nome) case final p?) {
      final v = _c.valor;
      // Pago: o pedido vai para "Concluídos".
      pedidos
        ..abrir(p)
        ..entregaAprovada(
          valor: v == null ? '' : reais(v.total),
          pagamento: pagamentos.padrao?.curto ?? 'Pix',
        );
    }
  }

  /// RN-101: depois da 1ª entrega, pede ajuste. Protótipo: a
  /// profissional responde e manda a 2ª entrega.
  Future<void> _ajuste() async {
    final texto = await pedirAjuste(
      context,
      nome: '${_c.artigo == 'a' ? 'A' : 'O'} ${_c.primeiroNome}',
    );
    if (texto == null || !mounted) return;
    conversas.pedirAjuste(_c, texto);
    _timer?.cancel();
    _timer = Timer(widget.resposta, () {
      conversas.enviar(
        _c,
        MensagemChat(texto: 'Ajustado! Vai a versão final.'),
      );
      conversas.receberEntrega(_c);
    });
  }

  /// RN-104: depois da 2ª entrega, pede reembolso ao suporte.
  Future<void> _reembolso() async {
    final v = _c.valor;
    if (v == null) return;
    final motivo = await pedirReembolso(
      context,
      restante: v.restante,
      sinal: v.sinal,
      nome: '${_c.artigo} ${_c.primeiroNome}',
    );
    if (motivo == null || !mounted) return;
    conversas.pedirReembolso(_c, motivo);
  }

  void _avaliar() {
    final v = _c.valor;
    // O pedido já concluído (pago) desta pessoa, se houver.
    final feito = pedidos.concluidos
        .where((p) => p.profissional == _c.nome && !p.cancelado)
        .firstOrNull;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AvaliarPage(
          pedido:
              feito ??
              PedidoConcluido(
                servico: _c.servico,
                profissao: _c.profissao,
                profissional: _c.nome,
                descricao: _c.descricao,
                endereco: _c.rua,
                pagamento: pagamentos.padrao?.curto ?? 'Pix',
                valor: v == null ? '' : reais(v.total),
                dia: 'hoje',
                hora: '',
                mes: 'Novembro',
              ),
        ),
      ),
    );
  }

  /// RN-105: o prazo acabou sem entrega: pode pedir o sinal de volta.
  List<Widget> _semEntrega() {
    if (_trabalho case final t?) return _semEntregaNoServidor(t);
    final e = _c.entrega;
    final v = _c.valor;
    if (e == null || v == null || v.sinal <= 0) return const [];
    if (e.situacao == SituacaoEntrega.sinalDeVoltaPedido) {
      return [
        const SizedBox(height: TatuMedidas.entreSecoes),
        CaixaEmAnalise(
          titulo: 'Sinal de volta em análise',
          texto:
              'Resposta em até ${RegrasDistancia.diasUteisSuporte} dias '
              'úteis. Sem entrega, o sinal volta para você.',
        ),
      ];
    }
    if (!conversas.semEntregaNoPrazo(_c)) return const [];
    return [
      const SizedBox(height: TatuMedidas.entreSecoes),
      CartaoSemEntrega(
        nome: '${_c.artigo == 'a' ? 'A' : 'O'} ${_c.primeiroNome}',
        sinal: v.sinal,
        onEsperar: () => conversas.esperarMais(_c),
        onPedirSinal: () => conversas.pedirSinalDeVolta(_c),
      ),
    ];
  }

  /// RN-230: o card do valor (para a barra "Valor pendente" saber se ele
  /// saiu da tela e para rolar até ele).
  final _chaveValor = GlobalKey();
  final _rolagem = ScrollController();

  /// RN-230: o card do valor pendente está fora da tela?
  bool _valorFora = false;

  bool _conferindo = false;

  void _conferirNoFimDoQuadro() {
    if (_conferindo) return;
    _conferindo = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _conferindo = false;
      if (mounted) _verValorFora();
    });
  }

  /// Mensagem nova (enviada ou recebida): a conversa desce até o fim.
  int? _qtdMensagens;

  void _descerSeChegouMensagem() {
    final n = _c.mensagens.length;
    final antes = _qtdMensagens;
    _qtdMensagens = n;
    // Ao abrir, a conversa começa na última mensagem.
    if (antes != null && n <= antes) return;
    descerAteOFim(_rolagem);
  }

  List<Widget> _valor() {
    final v = _c.valor;
    // RN-212: nenhum card de valor some depois de combinado (à distância
    // também; o marcador no chat continua).
    if (v == null) return const [];
    // C114 · RN-229: expirado, vira linha cinza com "Pedir de novo".
    if (v.situacao == SituacaoValor.expirado) {
      return [
        const SizedBox(height: 18),
        CartaoValorExpirado(
          nome: _c.nome,
          total: v.total,
          em: v.expiradoEm ?? v.valeAte,
          // RN-237: uma vez por card; depois, "Pedido enviado à [nome]".
          pedidoEnviado: v.pedidoDeNovo
              ? 'Pedido enviado ${_c.feminino ? 'à' : 'ao'} ${_c.primeiroNome}'
              : null,
          onPedirDeNovo: () => _pedirValorDeNovo(),
        ),
      ];
    }
    return [
      const SizedBox(height: TatuMedidas.entreSecoes),
      // RN-87: numa conversa que já teve serviço, é um valor novo.
      // C112 · RN-229: com a hora em que chegou.
      NotaChat(
        '${_c.primeiroNome} enviou ${v.novo || v.noServico ? 'um novo valor' : 'um valor'}'
        ' · ${horaMinuto(v.enviadoEm)}',
      ),
      const SizedBox(height: TatuMedidas.entreItens),
      KeyedSubtree(
        key: _chaveValor,
        child: switch (v.situacao) {
          SituacaoValor.aguardandoVoce => CartaoValorRecebido(
            valor: v,
            nome: '${_c.artigo} ${_c.primeiroNome}',
            // D01 · RN-251: na 1ª confirmação da conta, "Antes de
            // confirmar" (no local; à distância não há deslocamento).
            onConfirmar: () async {
              // RN-32: no meio do serviço, ele já confirmou o primeiro.
              if (!_c.distancia &&
                  !v.noServico &&
                  !await antesDeConfirmar(context, v.total)) {
                return;
              }
              if (!mounted) return;
              // RN-312: Pix escolhido na folha "Pagamento" paga agora.
              if (v.pix) return _pagarComPix(v);
              _confirmarValor(v);
            },
            onOutroCartao: () => _outroCartao(v),
            onPix: () => _pagarComPix(v),
            onTrocar: () => _escolherPagamento(v),
            // RN-181: o novo valor é sim ou nada; o resto é conversa.
            onPedirOutro:
                !v.noServico &&
                    v.rodada < maxRodadasValor &&
                    v.idServidor == null
                ? _pedirOutro
                : null,
            onRecusar: v.noServico
                ? _recusarNoServico
                : v.idServidor == null
                ? _recusar
                : null,
          ),
          SituacaoValor.pediuOutro => CartaoValorPedido(
            valor: v,
            nome: '${_c.artigo} ${_c.primeiroNome}',
          ),
          // RN-203: com plano fixo, o valor do chat é um serviço avulso.
          SituacaoValor.confirmado => CartaoValorConfirmado(
            valor: v,
            avulso: _barraPlano != null,
          ),
          SituacaoValor.expirado => const SizedBox.shrink(),
        },
      ),
      // RN-181: o novo valor confirmado no chat virou um serviço.
      if (v.novo && v.situacao == SituacaoValor.confirmado) ...[
        const SizedBox(height: TatuMedidas.entreSecoes),
        DivisorChat(
          'Novo serviço iniciado pelo chat · ${reais(v.total)}',
          nota: 'Ele aparece na sua Atividade.',
        ),
      ],
    ];
  }

  /// RN-229: "Pedir de novo": avisa o profissional; protótipo: ele manda
  /// o valor de novo.
  void _pedirValorDeNovo() {
    if (!conversas.pedirValorDeNovo(_c)) return;
    _timer?.cancel();
    // De verdade, quem manda o valor é o profissional: ele recebe o pedido
    // como mensagem.
    if (ponte case final p?) {
      const texto = 'O valor venceu. Pode me enviar de novo?';
      conversas.enviar(
        _c,
        MensagemChat(texto: texto, minha: true, hora: horaAgora()),
      );
      return p.enviar({'tipo': 'msg', 'texto': texto, 'pedido': ?_c.idPedido});
    }
    _timer = Timer(widget.resposta, () {
      conversas.profissionalReenviaValor(_c);
      _contarValidade();
    });
  }

  Timer? _timerValidade;
  DateTime? _validadeContada;

  /// RN-229: quando passar da validade, o valor expira sozinho.
  void _contarValidade() {
    final v = _c.valor;
    if (v == null || v.situacao != SituacaoValor.aguardandoVoce) {
      _timerValidade?.cancel();
      _validadeContada = null;
      return;
    }
    if (_validadeContada == v.valeAte) return;
    _validadeContada = v.valeAte;
    _timerValidade?.cancel();
    final falta = v.valeAte.difference(clock.now());
    _timerValidade = Timer(
      falta.isNegative ? Duration.zero : falta,
      () => conversas.conferirValidade(_c),
    );
  }

  /// RN-230: o card fica depois de [n] mensagens; fixado na primeira vez
  /// que aparece.
  int _ancora(String chave) =>
      _c.ancoras.putIfAbsent(chave, () => _c.mensagens.length);

  /// RN-230: cards de valor e plano (e os avisos do retorno, RN-231) no
  /// lugar em que foram enviados (chave = antes de qual mensagem).
  Map<int, List<Widget>> _cartoesNoLugar() {
    final n = _c.mensagens.length;
    final m = <int, List<Widget>>{};
    void por(int ancora, List<Widget> ws) {
      if (ws.isEmpty) return;
      (m[ancora.clamp(0, n)] ??= []).addAll(ws);
    }

    // RN-231: do retorno, só uma linha de aviso com "Ver".
    if (meusRetornos.doPedido(_c.idPedido) case final r?) {
      final agora = meusRetornos.agora;
      for (final (i, (texto, em)) in avisosDoRetornoNoChat(r, agora).indexed) {
        final depois = _c.mensagens.indexWhere((x) => x.em.isAfter(em));
        por(depois < 0 ? n : depois, [
          AvisoRetornoChat(
            texto,
            hora: i == 0 ? quandoFoi(em, agora) : null,
            onVer: () => abrirRetorno(context, r.pedidoId),
          ),
        ]);
      }
    }
    por(_ancora('plano'), _planoNoChat());
    // RN-229: valores que expiraram porque veio outro.
    for (final e in _c.valoresExpirados) {
      por(e.ancora ?? n, [
        const SizedBox(height: 18),
        CartaoValorExpirado(
          nome: _c.nome,
          total: e.total,
          em: e.em,
          recusado: e.recusado,
        ),
      ]);
    }
    final v = _c.valor;
    // RN-321: cancelado, um valor que não chegou a ser confirmado sai
    // (não sobra "Confirmar" num pedido que acabou).
    final valorAberto =
        _c.cancelamento != null && v?.situacao != SituacaoValor.confirmado;
    // RN-32/RN-212: o combinado antes do novo valor continua na conversa.
    for (final a in [
      for (var a = v?.anterior; a != null; a = a.anterior) a,
    ].reversed) {
      por(a.ancora ?? v?.ancora ?? n, [
        const SizedBox(height: TatuMedidas.entreSecoes),
        CartaoValorConfirmado(valor: a),
      ]);
    }
    final t = _trabalho;
    // O valor vem sempre antes do primeiro arquivo do trabalho. #455: o
    // "Novo valor" é do próximo atendimento: vem depois dos arquivos deste.
    final primeiro = t == null || t.arquivos.isEmpty
        ? n
        : _lugarDe(t.arquivos.first.enviadoEm);
    final doProximo = v?.idServidor != null;
    if (v != null && !valorAberto && !doProximo) {
      por(math.min(v.ancora ??= n, primeiro), _valor());
    }
    if (t != null) {
      for (final a in t.arquivos) {
        por(_lugarDe(a.enviadoEm), [
          const SizedBox(height: 18),
          GestureDetector(
            key: ValueKey('arquivo ${a.id}'),
            onLongPress: () => _denunciarEntrega(a),
            child: a.previa ? _previaDoServidor(a) : _entregaDoServidor(t, a),
          ),
        ]);
      }
      if (t.textoDecisao(feminino: _c.feminino) case final texto?) {
        por(n, [
          const SizedBox(height: TatuMedidas.entreSecoes),
          MarcadorChat(texto),
        ]);
      }
    }
    if (v != null && !valorAberto && doProximo) {
      por(v.ancora ??= n, _valor());
    }
    return m;
  }

  /// RN-230: o valor pendente saiu da tela? (rolou para cima ou para
  /// baixo dele).
  void _verValorFora() {
    final v = _c.valor;
    final pendente = v != null && v.situacao == SituacaoValor.aguardandoVoce;
    var fora = false;
    if (pendente) {
      final ctx = _chaveValor.currentContext;
      final caixa = ctx?.findRenderObject() as RenderBox?;
      final vista = ctx == null ? null : Scrollable.maybeOf(ctx);
      final janela = vista?.context.findRenderObject() as RenderBox?;
      if (caixa == null || janela == null || !caixa.attached) {
        fora = _rolagem.hasClients;
      } else {
        final topo = janela.localToGlobal(Offset.zero).dy;
        final base = topo + janela.size.height;
        final y = caixa.localToGlobal(Offset.zero).dy;
        fora = y + caixa.size.height < topo + 8 || y > base - 8;
      }
    }
    if (fora != _valorFora && mounted) setState(() => _valorFora = fora);
  }

  /// RN-230: tocar na barra rola até o card.
  Future<void> _irAoValor() async {
    for (var i = 0; i < 20; i++) {
      final ctx = _chaveValor.currentContext;
      if (ctx != null) {
        // O contexto é lido de novo a cada volta (depois do quadro).
        await Scrollable.ensureVisible(
          // ignore: use_build_context_synchronously
          ctx,
          duration: const Duration(milliseconds: 300),
          alignment: 0.1,
        );
        return;
      }
      if (!_rolagem.hasClients) return;
      final p = _rolagem.position;
      // O card está acima (a conversa subiu): sobe uma tela por vez.
      _rolagem.jumpTo(
        (p.pixels - p.viewportDimension).clamp(0, p.maxScrollExtent),
      );
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }
  }

  /// RN-181: confirmado o novo valor enviado no chat, vira um atendimento
  /// novo, com card na Atividade. O cliente continua no chat (o chat mostra
  /// "Novo serviço iniciado pelo chat").
  void _novoServicoPeloChat(ValorProposta v) {
    pedidos.aceitar(
      PedidoAndamento(
        servico: _c.servico,
        profissao: _c.profissao,
        profissional: _c.nome,
        mulher: _c.feminino,
        nota: Exemplos.ligados ? '4,9' : '',
        endereco: _c.rua,
        valor: reais(v.total),
        pagamento: pagamentos.padrao?.curto ?? '',
        // #453: à distância não tem ida nem código: já começou.
        etapasFeitas: _c.distancia ? 3 : 2,
        distancia: _c.distancia,
        idServidor: _c.idPedido,
        descricao: v.descricao ?? _c.descricao,
        visita: v.visita,
        confirmadoEm: clock.now(),
      ),
    );
  }

  /// RN-300: "Recusar valor" no 3º valor: chamar outro ou cancelar.
  /// RN-32: recusa o novo valor do serviço; vale o combinado.
  Future<void> _recusarNoServico() async {
    final v = _c.valor;
    if (v == null || !v.noServico) return;
    final sim = await confirmar(
      context,
      titulo: 'Recusar o novo valor?',
      texto:
          'O serviço continua pelo combinado: '
          '${reais(v.anterior?.total ?? 0)}.',
      confirmar: 'Recusar',
      cancelar: 'Voltar',
      iconeAviso: false,
    );
    if (!sim || !mounted || _c.valor != v) return;
    if (await _responderNoServico(v, aceito: false)) {
      conversas.recusarNovoValor(_c);
    }
  }

  /// RN-32/RN-223: reserva o total novo e só mostra confirmado depois que o
  /// servidor guardou. Cartão recusado: só o novo valor para.
  Future<void> _confirmarNoServico(ValorProposta v, {required bool pix}) async {
    if (!conversas.reservarValor(
      _c,
      pix: pix,
      cartao: pix ? null : cartaoDoValor(v),
    )) {
      return _contarPrazoPagamento();
    }
    if (!await _responderNoServico(v, aceito: true)) return;
    _prazoPagamento?.cancel();
    conversas.receberNovoValorNoServico(
      _c,
      NovoValor(
        id: v.idProposta!,
        visita: v.visita,
        servico: v.servico,
        valeAte: v.valeAte,
        situacao: SituacaoNovoValor.confirmada,
      ),
    );
  }

  Future<bool> _responderNoServico(
    ValorProposta v, {
    required bool aceito,
  }) async {
    final servidor = responderNovoValorNoServidor;
    if (servidor == null) return true;
    if (_confirmando) return false;
    _confirmando = true;
    try {
      await servidor(v.idProposta!, aceito: aceito);
      return true;
    } on ErroLogin catch (e) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.mensagem)));
      return false;
    } finally {
      _confirmando = false;
    }
  }

  Future<void> _recusar() async {
    final ela = '${_c.artigo} ${_c.primeiroNome}';
    final chamarOutro = await perguntar(
      context,
      titulo: 'Recusar o valor?',
      texto:
          'A conversa com $ela termina e nada é cobrado. '
          'Você pode chamar outro profissional.',
      confirmar: 'Recusar e chamar outro',
      cancelar: 'Recusar e cancelar pedido',
      voltar: 'Voltar',
      iconeAviso: false,
    );
    if (chamarOutro == null || !mounted) return;
    // RN-301: sem custo; o pedido com ela sai e ela não volta.
    conversas.recusarValor(_c);
    ponte?.enviar({'tipo': 'recusado'});
    final p = pedidos.semAcordo(_c.nome);
    if (chamarOutro) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ProcurandoPage(
            servico: _c.servico,
            endereco: p?.endereco ?? _c.rua,
            descricao: p?.descricao ?? _c.descricao,
            distancia: _c.distancia,
          ),
        ),
      );
      return;
    }
    // O aviso fica no overlay de cima, então continua depois de sair.
    mostrarAvisoTopo(
      context,
      tipo: TipoAvisoTopo.cancelado,
      titulo: 'Pedido cancelado',
      texto: 'Nada foi cobrado.',
    );
    irParaAba(context, AbaCliente.inicio);
  }

  /// RN-176/RN-180: "Pedir de novo" a partir do chat de um serviço
  /// concluído (serviço, descrição e endereço do último pedido).
  void _pedirDeNovo() => pedirDeNovoDaConversa(context, _c);

  /// RN-180: a dica aparece no chat de um serviço concluído, quando não
  /// há atendimento nem valor em aberto (mensagem é só conversa).
  bool get _mostraDicaPedirDeNovo =>
      ChatPage.dicaPedirDeNovo &&
      _c.concluida &&
      !_c.emAndamento &&
      !_c.encerrada &&
      (_c.valor == null || _c.valor!.situacao == SituacaoValor.confirmado);

  /// RN-202/RN-205: barra do plano para o cliente (nula = sem plano ou
  /// encerrado).
  BarraPlano? get _barraPlano => _planoVisivel?.barra(cliente: true);

  /// Topo do chat com a barra fixa do plano logo abaixo (RN-202).
  Widget _comBarraDoPlano(Widget topo) {
    final v = _c.valor;
    // C113 · RN-230: valor pendente fora da tela: barra laranja (embaixo
    // da barra do plano, quando houver as duas).
    final pendente =
        v != null &&
            v.situacao == SituacaoValor.aguardandoVoce &&
            _valorFora &&
            // RN-321/RN-44: pedido cancelado não tem valor a confirmar.
            _c.cancelamento == null
        ? BarraPlano(
            'Valor pendente · ${reaisInteiros(v.total)}',
            direita: 'vale até ${validoAte(v.valeAte)}',
            laranja: true,
          )
        : null;
    final plano = _barraPlano;
    if (plano == null && pendente == null) return topo;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        topo,
        if (plano != null) ...[
          const SizedBox(height: TatuMedidas.entreItens),
          BarraPlanoFixo(barra: plano, onTap: _abrirPlano),
        ],
        if (pendente != null) ...[
          const SizedBox(height: TatuMedidas.entreItens),
          BarraPlanoFixo(barra: pendente, onTap: _irAoValor),
        ],
      ],
    );
  }

  /// A barra abre a tela do plano (ou o pedido, enquanto pendente).
  void _abrirPlano() {
    final p = _planoVisivel;
    if (p == null) return;
    if (p.status == StatusPlano.pendente) {
      _tornarFixa();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PlanoFixoPage(plano: p, doChat: true)),
    );
  }

  /// "Tentar de novo": sem internet, espera voltar; recusada pelo servidor
  /// (RN-347), manda de novo quando o limite liberar (RN-352).
  void _tentarDeNovo(MensagemChat m) {
    if (m.envio != EnvioMensagem.recusada) return conversas.reenviar(m);
    if (avisoLimiteChat.travado) return;
    m.envio = EnvioMensagem.enviada;
    conversas.reenviar(m);
    ponte?.enviar({'tipo': 'msg', 'texto': m.texto, 'pedido': ?_c.idPedido});
  }

  void _enviar() {
    final texto = _campo.text.trim();
    // RN-352: nunca manda antes da hora que o servidor deu.
    if (texto.isEmpty || avisoLimiteChat.travado) return;
    // Issue #154: passou do limite, nada entra na conversa e o texto fica.
    if (!limiteChat.podeEnviarMensagem(_c.idPedido ?? _c.nome)) return;
    conversas.enviar(
      _c,
      MensagemChat(texto: texto, minha: true, hora: horaAgora()),
    );
    aoVivo.enviei(_c.canal);
    ponte?.enviar({
      'tipo': 'msg',
      'texto': texto,
      // Issue #95: conversa que voltou do servidor sai pelo pedido dela.
      'pedido': ?_c.idPedido,
    });
    _campo.clear();
  }

  /// RN-119 a RN-122: o arquivo é conferido antes de ir para o servidor; só
  /// fica na conversa se chegou mesmo (#288).
  Future<void> _enviarArquivo(ArquivoEnviado a) async {
    final pedido = _c.idPedido ?? pedidoEmConversa;
    // RN-347: antes de subir, confere o limite de arquivos.
    if (!limiteChat.podeEnviarArquivo(pedido ?? _c.nome)) return;
    final r = await segurancaConteudo.enviarNoChat(a);
    if (!mounted) return;
    if (r == ResultadoEnvio.contaSuspensa || r == ResultadoEnvio.contaBanida) {
      return mostrarContaSuspensa(context);
    }
    if (r == ResultadoEnvio.barrado) {
      return conversas.enviar(_c, MensagemChat(minha: true, bloqueada: true));
    }
    if (avisoDoEnvio(r) case final aviso?) return _avisar(aviso);
    final bytes = a.bytes;
    if (bytes == null) return;
    final anexo = AnexoChat.novo(pedido ?? 'local', a.nome, bytes);
    final m = MensagemChat(texto: anexo.texto, minha: true, hora: horaAgora());
    final c = _c;
    final envio = enviarAnexoNoChat(anexo, bytes, pedido: pedido ?? '');
    conversas.enviar(c, m);
    try {
      await envio;
    } on ErroLogin catch (e) {
      conversas.tirar(c, m);
      if (mounted) _avisar(e.mensagem);
    }
  }

  void _avisar(String texto) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto)));

  /// RN-123: segurar o dedo sobre um arquivo recebido abre a denúncia.
  Future<void> _denunciar(MensagemChat m) async {
    final motivo = await denunciarArquivo(context);
    if (motivo == null || !mounted) return;
    segurancaConteudo.denunciar(
      m.arquivo ?? m.anexo?.caminho ?? 'foto',
      motivo,
    );
    conversas.ocultar(_c, m);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Denúncia enviada ao suporte.')),
      );
  }

  Future<void> _anexar() async {
    try {
      final a = await escolherAnexoDoChat(context);
      if (a != null && mounted) await _enviarArquivo(a);
    } on CameraNegada {
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const CameraDesativadaPage(semAvatar: true),
        ),
      );
    }
  }

  PedidoRecente get _pedidoParaSuporte => PedidoRecente(
    servico: _c.servico,
    profissional: _c.primeiroNome,
    resumo: _c.descricao,
    descricao: _c.descricao,
    quando: _c.quando,
  );

  void _verPedido() {
    final nav = Navigator.of(context);
    final p = pedidos.doProfissional(_c.nome);
    if (_c.emAndamento && p != null) {
      pedidos.abrir(p);
      nav.push(MaterialPageRoute(builder: (_) => const PedidoAndamentoPage()));
      return;
    }
    final concluido = pedidos.concluidos
        .where((p) => p.profissional == _c.nome)
        .firstOrNull;
    if (concluido == null) return _emBreve(context, 'Ver pedido');
    nav.push(
      MaterialPageRoute(builder: (_) => PedidoConcluidoPage(pedido: concluido)),
    );
  }

  /// RN-319: o ⋯ do topo (o menu abre logo abaixo dele).
  final _chaveMais = GlobalKey();

  /// RN-319/RN-169: "Cancelar pedido" existe do pedido aceito até o código
  /// da porta (depois, o serviço já começou).
  bool get _podeCancelar {
    if (!_c.emAndamento || _c.cancelamento != null) return false;
    // RN-103: à distância, até a 1ª entrega (o servidor confere).
    if (_c.distancia) {
      if (_trabalho case final t?) {
        return t.trabalhando && t.entregas.isEmpty;
      }
      return !_cancelaComSinal || (_c.entrega?.enviadas ?? 0) == 0;
    }
    final p = pedidos.doProfissional(_c.nome);
    return p == null ||
        (p.iniciadoEm == null && p.concluidoEm == null && !p.distancia);
  }

  /// RN-103: à distância com o valor confirmado, quem diz o que acontece
  /// com o sinal é o servidor.
  bool get _cancelaComSinal =>
      _c.distancia && _c.valor?.situacao == SituacaoValor.confirmado;

  /// 16b · RN-319: menu suspenso do ⋯, com o ícone à direita.
  Future<void> _menu() async {
    final ela = _c.artigo == 'a' ? 'da' : 'do';
    final escolha = await mostrarMenuSuspenso<int>(
      context,
      alvo: _chaveMais,
      grupos: [
        [
          // RN-136: o perfil também abre pelo nome e pela foto do topo.
          ItemMenuContexto(
            4,
            TablerIcons.user,
            'Ver perfil $ela ${_c.primeiroNome}',
          ),
          // RN-144: tornar o profissional fixo (ou ver o plano).
          ItemMenuContexto(
            5,
            TablerIcons.calendar_repeat,
            _plano == null
                ? 'Tornar ${_c.primeiroNome} fix${_c.artigo}'
                : 'Ver plano fixo',
          ),
          // RN-140: ligar só existe durante o atendimento.
          if (_c.podeLigar)
            ItemMenuContexto(
              0,
              TablerIcons.phone,
              'Ligar para ${_c.primeiroNome}',
            ),
          const ItemMenuContexto(1, TablerIcons.clock, 'Ver pedido'),
          const ItemMenuContexto(
            2,
            TablerIcons.help_circle,
            'Ajuda com o pedido',
          ),
        ],
        [
          // RN-319/RN-169: some depois do código.
          if (_podeCancelar)
            const ItemMenuContexto(
              6,
              TablerIcons.x,
              'Cancelar pedido',
              cor: TatuColors.dangerTexto,
            ),
          const ItemMenuContexto(
            3,
            TablerIcons.flag,
            'Denunciar',
            cor: TatuColors.dangerTexto,
          ),
        ],
      ],
    );
    if (escolha == null || !mounted) return;
    final nav = Navigator.of(context);
    switch (escolha) {
      case 0:
        _ligar();
      case 1:
        _verPedido();
      case 2:
        nav.push(
          MaterialPageRoute(
            builder: (_) => ChatSuportePage(pedido: _pedidoParaSuporte),
          ),
        );
      case 3:
        nav.push(
          MaterialPageRoute(builder: (_) => DenunciarPage(conversa: _c)),
        );
      case 4:
        _verPerfil();
      case 5:
        _tornarFixa();
      case 6:
        _cancelarPedido();
    }
  }

  /// Valor confirmado que está reservado (nulo = ainda sem valor).
  double? get _reserva {
    final v = _c.valor;
    // RN-32: com um novo valor esperando, o reservado é o combinado.
    if (v?.situacao == SituacaoValor.confirmado) return v!.total;
    return v?.anterior?.total;
  }

  /// 16c/16d · RN-320: a folha mostra o custo antes de confirmar; depois,
  /// o chat fica só para leitura com o resumo (16e · RN-321).
  Future<void> _cancelarPedido() async {
    final p = pedidos.doProfissional(_c.nome);
    final reserva = _reserva;
    final id = _c.idPedido ?? pedidoEmConversa;
    CancelarDistancia? distancia;
    CancelamentoEscolhido? escolha;
    if (_cancelaComSinal && id != null) {
      distancia = await mostrarCancelarDistancia(
        context,
        pedido: id,
        profissional: _c.nome,
        servico: _c.servico,
        feminino: _c.feminino,
        pago: (_c.valor?.pix ?? false) ? _c.valor!.total : 0,
      );
      if (distancia != null) escolha = (custo: 0, km: null, motivo: null);
    } else {
      escolha = await mostrarCancelarPedido(
        context,
        profissional: _c.nome,
        servico: _c.servico,
        feminino: _c.feminino,
        pedido: p,
        reserva: reserva,
      );
    }
    if (escolha == null || !mounted) return;
    _timer?.cancel();
    aplicarCancelamentoCliente(
      escolha: escolha,
      profissional: _c.nome,
      profissao: _c.profissao,
      servico: _c.servico,
      descricao: _c.descricao,
      endereco: _c.rua,
      pedido: p,
      conversa: _c,
      reserva: reserva,
      distancia: distancia,
    );
    // 16e: desce até o resumo do cancelamento.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _rolagem.hasClients) {
        _rolagem.jumpTo(_rolagem.position.maxScrollExtent);
      }
    });
  }

  /// 16e · RN-321: "Cobrado R$ X" e "Reserva de R$ Y · Liberada".
  Widget _resumoCancelado(CancelamentoPedido x) {
    final hora = horaMinuto(x.em);
    final dia = diaDoPedido(x.em);
    final r = x.reserva;
    return ResumoCancelamento(
      detalhe:
          '${x.porVoce ? 'Por você' : 'Por ${_c.artigo == 'a' ? 'ela' : 'ele'}'}'
          ' · $dia, $hora',
      linhas: [
        // RN-103: à distância, o sinal fica ou volta.
        if (x.sinal > 0)
          (
            'Sinal de ${reaisInteiros(x.sinal)}',
            x.sinalVolta
                ? 'Volta para você'
                : 'Ficou com ${_c.artigo} ${_c.primeiroNome}',
            false,
          )
        else
          ('Cobrado', reais(x.cobrado), false),
        if (r != null)
          (
            x.sinal > 0
                ? 'Restante de ${reaisInteiros(r - x.sinal)}'
                : 'Reserva de ${reaisInteiros(r)}',
            // #451: no Pix, o restante já estava pago.
            x.sinal > 0 && x.pix
                ? 'Volta para você'
                : x.sinal > 0
                ? 'Não cobrado'
                : x.cobrado == 0
                ? 'Liberada'
                : '${reaisInteiros(r - x.cobrado)} liberados',
            true,
          ),
      ],
    );
  }

  /// RN-144: plano fixo com este profissional (nulo = não tem).
  PlanoFixo? get _plano => planosFixos.planoCom(_c.nome);

  /// RN-144/RN-145: "Tornar [nome] fixa" → folha → o pedido vai para o
  /// chat do profissional, que responde com o valor por visita.
  Future<void> _tornarFixa() async {
    final atual = _plano;
    if (atual != null && atual.status != StatusPlano.pendente) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PlanoFixoPage(plano: atual, doChat: true),
        ),
      );
      return;
    }
    if (atual != null) return;
    final e = await escolherPlano(
      context,
      nome: _c.primeiroNome,
      feminino: _c.feminino,
    );
    if (e == null || !mounted) return;
    final p = planosFixos.pedir(
      cliente: conta.nomeCompleto,
      profissional: _c.nome,
      endereco: _c.rua,
      frequencia: e.frequencia,
      visitasPorSemana: e.vezes,
      dias: e.dias,
      horario: e.horario,
      profissao: _c.profissao,
      feminino: _c.feminino,
    );
    // RN-145: mais de 2 por semana.
    if (p == null) return mostrarLimiteSemana(context);
    // Protótipo: o profissional responde com o valor por visita. No app
    // de verdade (sem exemplos), quem responde é ele, pelo servidor.
    if (!Exemplos.ligados) return;
    _timer?.cancel();
    _timer = Timer(widget.resposta, () => planosFixos.enviarValor(p, 150));
  }

  /// RN-144: o cliente confirma no cartão padrão e o plano fica ativo.
  /// RN-148: num plano ativo, confirma o novo valor.
  void _confirmarPlano(PlanoFixo p) {
    if (p.status == StatusPlano.ativo) {
      planosFixos.aceitarNovoValor(p);
      return;
    }
    planosFixos.confirmar(
      p,
      cartao: pagamentos.padrao?.titulo ?? 'Visa final 4242',
    );
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PlanoFixoPage(plano: p, doChat: true)),
    );
  }

  /// C218 · RN-210: o cliente diz quanto quer pagar por visita; a
  /// profissional aceita ou manda o último valor (protótipo).
  Future<void> _outroValorPlano(PlanoFixo p) async {
    final v = await pedirValorPorVisita(
      context,
      p,
      novoValor: p.status == StatusPlano.ativo,
    );
    if (v == null || !mounted) return;
    if (!planosFixos.pedirOutroValor(p, v)) return;
    if (!Exemplos.ligados) return; // app de verdade
    _timer?.cancel();
    _timer = Timer(
      widget.resposta,
      () => planosFixos.simularRespostaDoProfissional(p),
    );
  }

  /// C219 · RN-210: recusa a última proposta. Sem acordo, o plano não
  /// começa (num plano ativo, fica o valor de hoje).
  void _recusarPlano(PlanoFixo p) => planosFixos.recusarValor(p);

  /// RN-202/RN-205: o plano com esta pessoa, mesmo encerrado.
  PlanoFixo? get _planoVisivel => planosFixos.ultimoCom(profissional: _c.nome);

  /// RN-203: visitas do plano já feitas viram divisores no chat.
  List<Widget> _visitasDoPlano() {
    final p = _planoVisivel;
    if (p == null || _c.encerrada) return const [];
    final feitas = [
      for (final v in p.visitas)
        if (v.situacao == SituacaoVisita.feita) v,
    ];
    if (feitas.isEmpty) return const [];
    return [
      for (final v in feitas) ...[
        const SizedBox(height: 18),
        DivisorChat('Visita do plano · ${diaMes(v.dia)} · feita'),
      ],
      // Espaço antes do 1º balão (ele não tem margem de cima).
      const SizedBox(height: 18),
    ];
  }

  /// C228 · RN-225: "Atualizar pagamento": escolhe o cartão e reserva de
  /// novo; dando certo, a visita volta e a profissional é avisada.
  Future<void> _atualizarPagamentoVisita(PlanoFixo p, VisitaPlano v) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const PagamentoPage()));
    if (!mounted) return;
    if (planosFixos.atualizarPagamentoVisita(p, v)) {
      mostrarAvisoTopo(
        context,
        tipo: TipoAvisoTopo.certo,
        titulo: 'Visita confirmada',
        texto:
            '${_c.artigo == 'a' ? 'A' : 'O'} ${_c.primeiroNome} vai na '
            '${diaLongo(v.dia.weekday)}.',
      );
    }
  }

  /// RN-211: valor do último serviço avulso com a pessoa (economia).
  double? get _ultimoAvulso {
    final c = pedidos.concluidos
        .where((x) => x.profissional == _c.nome)
        .firstOrNull;
    return c == null ? null : lerReais(c.valor);
  }

  /// RN-210 a RN-212: a negociação do plano fica no chat (histórico,
  /// card da vez e, depois, o card confirmado ou o "sem acordo").
  List<Widget> _planoNoChat() {
    final p = _planoVisivel;
    if (p == null || _c.encerrada) return const [];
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
    return [
      const SizedBox(height: 18),
      if (n.propostas.isNotEmpty)
        NegociacaoPlanoChat(
          plano: p,
          souCliente: true,
          novoValor: novo != null,
          ultimoAvulso: _ultimoAvulso,
          cartao: p.cartao ?? pagamentos.padrao?.titulo,
          onConfirmar: () => _confirmarPlano(p),
          onOutroValor: () => _outroValorPlano(p),
          onRecusar: () => _recusarPlano(p),
          onTrocarCartao: () => _emBreve(context, 'Trocar cartão'),
          onVerPlano: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => PlanoFixoPage(plano: p, doChat: true),
            ),
          ),
        )
      else if (!encerrado)
        NotaChat(
          'Pedido de plano fixo enviado ${_c.artigo == 'a' ? 'à' : 'ao'} '
          '${_c.primeiroNome}.',
        ),
      // RN-205: plano encerrado depois de ativo: o divisor embaixo.
      if (encerrado && !p.semAcordo) ...[
        if (n.propostas.isNotEmpty) const SizedBox(height: 18),
        MarcadorChat(
          'Plano fixo encerrado · ${diaMes(p.encerradoEm ?? clock.now())}',
        ),
      ],
      // C228 · RN-225: visita suspensa por pagamento.
      if (p.visitaSuspensa case final v?) ...[
        const SizedBox(height: 18),
        CartaoVisitaSuspensa(
          plano: p,
          visita: v,
          onAtualizar: () => _atualizarPagamentoVisita(p, v),
        ),
      ],
    ];
  }

  /// RN-140: ligação pelo Tatu, sem mostrar o número.
  void _ligar() {
    if (!_c.podeLigar) return;
    conversas.verDicaLigar(_c);
    ligarPeloTatu(context, _c.nome);
  }

  /// Perfil do profissional (C14–C15) a partir do chat.
  void _verPerfil() => verPerfilDaConversa(context, _c);

  /// Chave de cada balão, para o menu abrir no lugar dele (RN-134).
  final _chaves = <MensagemChat, GlobalKey>{};

  /// RN-134: segurar uma mensagem de texto do outro.
  Future<void> _segurar(MensagemChat m) async {
    final texto = m.texto ?? '';
    final motivo = await segurarMensagem(
      context,
      alvo: _chaves.putIfAbsent(m, GlobalKey.new),
      balao: BalaoChat(texto: texto, outro: '${_c.artigo} ${_c.primeiroNome}'),
      texto: texto,
      nome: _c.primeiroNome,
      feminino: _c.feminino,
    );
    if (motivo == null || !mounted) return;
    final textos = [
      for (final x in _c.mensagens)
        if (x.texto != null && !x.denunciada)
          '${x.minha ? 'Eu' : _c.primeiroNome}: ${x.texto}',
    ];
    final i = textos.indexOf('${_c.primeiroNome}: $texto');
    denuncias.denunciarMensagem(
      denunciante: conta.nomeCompleto,
      denunciado: _c.nome,
      motivo: motivo,
      mensagem: texto,
      contexto: RegrasDenuncia.contexto(textos, i < 0 ? 0 : i),
    );
    conversas.denunciarMensagem(m);
  }

  /// RN-130: "Chamar outro profissional" abre a busca com o mesmo pedido.
  void _chamarOutro() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ProcurandoPage(
          servico: _c.servico,
          endereco: _c.rua,
          distancia: _c.distancia,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        conversas,
        pagamentos,
        planosFixos,
        meusRetornos,
        guardados,
        aoVivo,
        trabalhosDistancia,
      ]),
      builder: (context, _) {
        final msgs = _c.mensagens;
        final algumaFalhou = msgs.any((m) => m.envio == EnvioMensagem.falhou);
        final fim = _c.encerramento;
        // RN-321: cancelado, só leitura com o resumo.
        final cancelado = _c.cancelamento;
        // RN-230: cards no lugar em que foram enviados.
        final antes = fim == null && !_c.semAcordo
            ? _cartoesNoLugar()
            : const <int, List<Widget>>{};
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _descerSeChegouMensagem();
          _verValorFora();
          // RN-229: conta a validade do valor que está na tela.
          conversas.conferirValidade(_c);
          _contarValidade();
        });
        return NotificationListener<ScrollNotification>(
          // A rolagem avisa no meio do layout: confere no fim do quadro.
          onNotification: (_) {
            _conferirNoFimDoQuadro();
            return false;
          },
          child: AcompanhaConversa(
            canal: () => _c.canal,
            souCliente: true,
            campo: _campo,
            onLer: () => conversas.marcarLida(_c),
            child: TelaChat(
              controle: _rolagem,
              carregando:
                  _c.mensagens.isEmpty && !guardados.pronto('conversas'),
              // RN-132: encerrada pelo Tatu, o nome vira "Conta indisponível".
              topo: fim != null
                  ? TopoContaIndisponivel(detalhe: _c.servico)
                  : _comBarraDoPlano(
                      _Topo(
                        conversa: _c,
                        onMenu: _menu,
                        chaveMais: _chaveMais,
                        onPerfil: _verPerfil,
                        onLigar: _ligar,
                        // RN-202: "[profissão] · Plano fixo".
                        subtitulo: _barraPlano == null
                            ? null
                            : '${_c.profissao} · Plano fixo',
                      ),
                    ),
              // C104 · RN-140: o ligar acabou de ser liberado.
              sobre: RegrasLigacao.existe && _c.podeLigar && !_c.dicaLigarVista
                  ? BalaoLigarLiberado(
                      onFechar: () => conversas.verDicaLigar(_c),
                    )
                  : null,
              rodapeColado: fim != null || _c.semAcordo || cancelado != null,
              mensagens: [
                CartaoPedidoChat(
                  servico: _c.servico,
                  descricao: _c.descricao,
                  lado: _c.rua,
                ),
                const SizedBox(height: TatuMedidas.entreSecoes),
                if (fim == null)
                  NotaChat(
                    'Você aceitou ${_c.artigo} ${_c.primeiroNome}. '
                    'Combinem os detalhes e o valor por aqui.',
                  ),
                const SizedBox(height: TatuMedidas.entreItens + 4),
                ..._visitasDoPlano(),
                for (final (i, m) in msgs.indexed) ...[
                  ...?antes[i],
                  if (m.concluido != null)
                    // RN-42: o serviço acabou, a conversa continua.
                    Padding(
                      padding: const EdgeInsets.only(top: 18),
                      child: MarcoConcluido(m.concluido!),
                    )
                  else if (m.divisor != null)
                    // RN-179/RN-181: começa um atendimento novo na conversa.
                    Padding(
                      padding: const EdgeInsets.only(top: 18),
                      child: DivisorChat(m.divisor!, nota: m.divisorNota),
                    )
                  else if (m.dia != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 18),
                      child: SeparadorDia(m.dia!),
                    )
                  else if (m.bloqueada)
                    // RN-120: barrado; só quem enviou vê.
                    const Padding(
                      padding: EdgeInsets.only(top: 18),
                      child: BalaoBloqueado(),
                    )
                  else if (m.marcador != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 18),
                      child: MarcadorChat(m.marcador!),
                    )
                  else if (m.previaEm != null)
                    // RN-99: prévia protegida, só no app.
                    Padding(
                      padding: const EdgeInsets.only(top: 18),
                      child: BalaoPrevia(
                        valida: RegrasDistancia.previaValida(
                          m.previaEm!,
                          clock.now(),
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => PreviaProtegidaPage(
                              de: _c.primeiroNome,
                              enviadaEm: m.previaEm!,
                            ),
                          ),
                        ),
                      ),
                    )
                  else if (m.entrega != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 18),
                      child: GestureDetector(
                        onLongPress: () => _denunciar(m),
                        child: _entrega(m),
                      ),
                    )
                  else if (m.anexo case final a?)
                    Padding(
                      padding: const EdgeInsets.only(top: 18),
                      child: GestureDetector(
                        // RN-123: o que a outra pessoa mandou pode ser denunciado.
                        onLongPress: m.minha ? null : () => _denunciar(m),
                        child: BalaoAnexo(
                          anexo: a,
                          minha: m.minha,
                          hora: m.hora,
                          estado: _c.estadoDe(m),
                        ),
                      ),
                    )
                  else if (m.arquivo != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 18),
                      child: GestureDetector(
                        onLongPress: m.minha ? null : () => _denunciar(m),
                        child: BalaoArquivo(
                          nome: m.arquivo!,
                          detalhe: m.arquivoDetalhe ?? '',
                          minha: m.minha,
                          hora: m.hora,
                          estado: _c.estadoDe(m),
                        ),
                      ),
                    )
                  else if (m.denunciada)
                    // RN-134: só quem denunciou vê isso no lugar da mensagem.
                    const Padding(
                      padding: EdgeInsets.only(top: 18),
                      child: MensagemDenunciada(),
                    )
                  else
                    Padding(
                      padding: EdgeInsets.only(
                        top: _primeiroDoBloco(msgs, i)
                            ? (i == 0 ? 0 : 18)
                            : espacoAntesDoBalao(
                                anteriorMinha: msgs[i - 1].minha,
                                minha: m.minha,
                              ),
                      ),
                      child: GestureDetector(
                        key: _chaves.putIfAbsent(m, GlobalKey.new),
                        // RN-123: foto recebida pode ser denunciada.
                        // RN-134: mensagem de texto do outro também.
                        onLongPress: m.minha || _c.encerrada
                            ? null
                            : m.foto
                            ? () => _denunciar(m)
                            : () => _segurar(m),
                        child: OcupaOLugar(
                          agora:
                              i == msgs.length - 1 &&
                              !m.minha &&
                              aoVivo.ocupouOLugar(_c.canal),
                          child: BalaoChat(
                            texto: m.texto,
                            minha: m.minha,
                            outro: '${_c.artigo} ${_c.primeiroNome}',
                            foto: m.foto,
                            imagem: m.imagem,
                            hora: m.hora,
                            estado: _c.estadoDe(m),
                            falhou:
                                m.envio == EnvioMensagem.falhou ||
                                m.envio == EnvioMensagem.recusada,
                            enviando: m.envio == EnvioMensagem.enviando,
                            onTentarDeNovo: () => _tentarDeNovo(m),
                          ),
                        ),
                      ),
                    ),
                ],
                if (fim != null) ...[
                  // RN-130: o Tatu avisa e oferece outro profissional.
                  const SizedBox(height: TatuMedidas.entreSecoes),
                  CartaoTatuChat(
                    texto: fim.mensagem,
                    botao: fim.chamarOutro ? 'Chamar outro profissional' : null,
                    onBotao: _chamarOutro,
                  ),
                  if (fim.nota != null) ...[
                    const SizedBox(height: TatuMedidas.entreSecoes),
                    NotaChat(fim.nota!),
                  ],
                ] else if (_c.semAcordo) ...[
                  // RN-301: só leitura depois da recusa do último valor.
                  const SizedBox(height: TatuMedidas.entreSecoes),
                  const MarcadorChat('Sem acordo de valor'),
                ] else if (cancelado != null) ...[
                  ...?antes[msgs.length],
                  const SizedBox(height: TatuMedidas.entreSecoes),
                  // RN-325: encerrada pelo Tatu, sem custo.
                  if (cancelado.semResposta && _trabalho != null) ...[
                    // RN-105: encerrado sem entrega (a decisão do suporte
                    // já está na conversa).
                    if (_trabalho?.decisao == null)
                      const MarcadorChat(
                        'Pedido encerrado sem entrega. Nada foi cobrado',
                      ),
                  ] else if (cancelado.semResposta)
                    const MarcadorChat(
                      'Conversa encerrada por falta de resposta',
                    )
                  else
                    _resumoCancelado(cancelado),
                ] else ...[
                  // RN-230: os cards enviados depois da última mensagem.
                  ...?antes[msgs.length],
                  ..._semEntrega(),
                ],
                if (fim == null && aoVivo.digitando(_c.canal))
                  Padding(
                    // Entrar mensagem antes na lista não recomeça o movimento.
                    key: const ValueKey('digitando'),
                    padding: const EdgeInsets.only(top: 18),
                    child: BalaoDigitando(nome: _c.primeiroNome),
                  ),
              ],
              // RN-132: só leitura depois que o Tatu encerra.
              // RN-42: fora isso, a conversa nunca fecha.
              rodape: fim != null || _c.semAcordo
                  ? const RodapeConversaEncerrada()
                  : cancelado != null
                  // 16e · RN-321: no lugar do campo, "Pedir de novo".
                  ? RodapeCancelado(
                      // RN-44: ele cancelou sem valor reservado: nada a liberar.
                      nota: cancelado.semResposta && _trabalho?.decisao != null
                          ? 'Conversa encerrada · o banco pode levar 2 dias'
                          : cancelado.semResposta ||
                                (!cancelado.porVoce &&
                                    cancelado.reserva == null)
                          ? 'Nada foi cobrado.'
                          : 'Conversa encerrada · o banco pode levar 2 dias',
                      botao: 'Pedir de novo',
                      onBotao: _pedirDeNovo,
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (conversas.semInternet || algumaFalhou) ...[
                          const FaixaSemInternet(),
                          const SizedBox(height: TatuMedidas.entreItens),
                        ],
                        if (_mostraDicaPedirDeNovo) ...[
                          DicaPedirDeNovo(onPedir: _pedirDeNovo),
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
                                  const SizedBox(
                                    height: TatuMedidas.entreItens,
                                  ),
                                ],
                                // RN-85: contato não passa pelo chat.
                                BarraMensagem(
                                  travado: avisoLimiteChat.travado,
                                  controller: _campo,
                                  onEnviar: _enviar,
                                  onCamera: _anexar,
                                  porQue:
                                      // RN-107: garantia de 24 horas por serviço.
                                      'Pelo Tatu o serviço tem garantia de 24h. Chame '
                                      '${_c.artigo} ${_c.primeiroNome} de novo pelo app.',
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }
}

class _Topo extends StatelessWidget {
  const _Topo({
    required this.conversa,
    required this.onMenu,
    required this.chaveMais,
    required this.onPerfil,
    required this.onLigar,
    this.subtitulo,
  });

  /// RN-202: "Diarista · Plano fixo" (nulo = só a profissão).
  final String? subtitulo;

  final Conversa conversa;
  final VoidCallback onMenu;
  final GlobalKey chaveMais;
  final VoidCallback onPerfil;
  final VoidCallback onLigar;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const BackCircleButton(),
        Expanded(
          // RN-136/RN-319: o nome e a foto abrem o perfil.
          child: Semantics(
            button: true,
            label: 'Ver perfil',
            child: GestureDetector(
              onTap: onPerfil,
              behavior: HitTestBehavior.opaque,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AvatarIniciais(nome: conversa.nome, foto: conversa.foto),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                conversa.primeiroNome,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const SeloVerificado(),
                          ],
                        ),
                        aoVivo.digitando(conversa.canal)
                            ? const Text(
                                'digitando…',
                                style: TatuTexto.digitando,
                              )
                            : Text(
                                subtitulo ?? conversa.profissao,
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
        // RN-140: o telefone só aparece com o valor confirmado e some
        // quando o serviço é concluído.
        if (conversa.podeLigar) ...[
          BotaoLigar(onTap: onLigar),
          const SizedBox(width: 8),
        ],
        // RN-319: as opções ficam no ⋯.
        BotaoMais(key: chaveMais, onTap: onMenu),
      ],
    );
  }
}

/// O balão vem logo depois de um marco, separador ou arquivo?
bool _primeiroDoBloco(List<MensagemChat> msgs, int i) {
  if (i == 0) return true;
  final a = msgs[i - 1];
  return a.concluido != null ||
      a.dia != null ||
      a.arquivo != null ||
      a.divisor != null;
}
