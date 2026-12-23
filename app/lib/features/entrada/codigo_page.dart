import 'dart:async';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import '../../data/alerta_servidor.dart';
import '../../data/guardado/guardados.dart';
import '../../data/aceites_servidor.dart';
import '../../data/avaliacoes_servidor.dart';
import '../../data/avisos_push.dart';
import '../../data/canal_tatu_servidor.dart';
import '../../data/enderecos_servidor.dart';
import '../../data/notificacoes_servidor.dart';
import '../../data/contatos_servidor.dart';
import '../../data/planos_servidor.dart';
import '../../data/meus_retornos.dart';
import '../../data/conversas_servidor.dart';
import '../../data/conta.dart';
import '../../data/fotos_servidor.dart';
import '../../data/limites_servidor.dart';
import '../../data/limites_uso.dart';
import '../../data/login.dart';
import '../../data/profissional.dart';
import '../../shared/widgets/cadastro_scaffold.dart';
import '../../shared/widgets/caixas_codigo.dart';
import '../../shared/widgets/esqueleto.dart' show Brilho;
import '../../shared/widgets/nota_icone.dart';
import '../cliente/home_page.dart';
import 'dados_cliente_page.dart';
import '../../shared/campo_texto.dart';

/// Código de 6 dígitos, enviado por SMS ou por e-mail (RN-371). O último
/// número já envia: a tela não tem botão.
class CodigoPage extends StatefulWidget {
  /// Código por SMS. [destino] é o número formatado, ex.: (11) 98888-7777.
  const CodigoPage({
    super.key,
    required this.destino,
    this.entrar = false,
    this.onConfirmado,
  }) : porEmail = false,
       entrarNoServidor = false,
       conferir = null,
       mandarDeNovo = null,
       envio = null;

  /// Código por e-mail. [destino] é o e-mail informado.
  const CodigoPage.email({
    super.key,
    required this.destino,
    this.entrar = false,
    this.onConfirmado,
    this.entrarNoServidor = false,
    this.conferir,
    this.mandarDeNovo,
    this.envio,
  }) : porEmail = true;

  final String destino;
  final bool porEmail;

  /// Veio da tela Entrar (conta que já existe), não do cadastro.
  final bool entrar;

  /// Fora do cadastro (trocar celular/e-mail): o que fazer com o código
  /// confirmado, em vez de seguir para o Nome ou a Home.
  final FutureOr<void> Function(BuildContext context)? onConfirmado;

  /// Com [onConfirmado]: confere o código no servidor e entra na conta
  /// antes (1º "Chamar", RN-274).
  final bool entrarNoServidor;

  /// Quem já está na conta e troca o e-mail (#337): como conferir o código
  /// e como mandar outro, no lugar do login.
  final Future<void> Function(String codigo)? conferir;
  final Future<void> Function()? mandarDeNovo;

  /// O envio do código, já começado por quem abriu a tela: a tela aparece
  /// na hora, sem esperar o servidor. Falhou? Volta para a tela anterior com
  /// o aviso (ou mostra o limite, RN-345).
  final Future<void>? envio;

  @override
  State<CodigoPage> createState() => _CodigoPageState();
}

/// O que a linha embaixo das caixas diz, além da contagem.
enum _Aviso { nenhum, errado, semConexao, servidor, semCodigo }

class _CodigoPageState extends State<CodigoPage> with WidgetsBindingObserver {
  static const _tamanho = CaixasCodigo.tamanho;
  static const _espera = 60;

  final _controller = TextEditingController();
  final _focus = FocusNode();
  Timer? _timer;
  int _segundos = _espera;

  EstadoCaixas _estado = EstadoCaixas.digitando;
  _Aviso _aviso = _Aviso.nenhum;

  /// O que "Tentar de novo" refaz.
  late VoidCallback _tentarDeNovo = _enviar;

  /// Conferindo, brilhando, tremendo ou colando: o que for digitado não
  /// entra. Sem `readOnly`, que fecharia o teclado.
  bool _ocupado = false;
  bool _pulsar = false;
  bool _sumindo = false;
  bool _subindo = false;
  bool _reenviando = false;

  /// O servidor já aceitou o código (cada um só vale uma vez): se algo
  /// falhar depois, tentar de novo só refaz o carregamento (#319).
  bool _aceito = false;

  /// RN-345 (tela L1): passou do limite de códigos pedidos.
  String? _limite;

  /// RN-345 (tela L2): bloqueado depois de 5 códigos errados.
  DateTime? _bloqueado;

  /// Segurou as caixas: balão "Colar".
  bool _balao = false;

  /// Voltou ao app com algo copiado: pílula "Colar código".
  bool _pilula = false;
  bool _saiuDoApp = false;

  final _esperas = <Timer>{};

  /// Depois de [ms], se a tela ainda existir.
  Timer _depois(int ms, VoidCallback fazer) {
    late final Timer t;
    t = Timer(Duration(milliseconds: ms), () {
      _esperas.remove(t);
      if (mounted) fazer();
    });
    _esperas.add(t);
    return t;
  }

  Future<void> _pausa(int ms) {
    final c = Completer<void>();
    _depois(ms, c.complete);
    return c.future;
  }

  bool get _anima => CaixasCodigo.anima(context);

  /// Login de verdade (Fase 1): entrar ou cadastrar por e-mail. O SMS
  /// ainda é simulado (#88).
  bool get _real =>
      login.ativo &&
      widget.porEmail &&
      (widget.onConfirmado == null || widget.entrarNoServidor);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // RN-248: o envio que trouxe a pessoa até aqui conta no limite.
    limitesUso.enviarCodigo(widget.destino);
    _iniciarContagem();
    _conferirBloqueio();
    _focus.addListener(_redesenhar);
    widget.envio?.then((_) {}, onError: _envioFalhou);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    for (final t in _esperas) {
      t.cancel();
    }
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _redesenhar() {
    if (mounted) setState(() {});
  }

  void _envioFalhou(Object e) {
    if (!mounted) return;
    if (e is ErroLimite) {
      setState(() => _limite = e.mensagem);
      return;
    }
    final texto = e is ErroLogin
        ? e.mensagem
        : 'Não deu para enviar o código. Tente de novo.';
    final aviso = ScaffoldMessenger.of(context);
    Navigator.of(context).maybePop();
    aviso
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(texto)));
  }

  void _conferirBloqueio() {
    _bloqueado = limitesUso.codigoBloqueadoAte(widget.destino);
    if (_bloqueado == null) return;
    _estado = EstadoCaixas.apagado;
    _aviso = _Aviso.nenhum;
    _balao = _pilula = false;
    _focus.unfocus();
    _depois(_bloqueado!.difference(clock.now()).inMilliseconds + 1, () {
      setState(() {
        _bloqueado = null;
        _estado = EstadoCaixas.digitando;
        _controller.clear();
        _conferirBloqueio();
      });
      if (_bloqueado == null) _abrirTeclado();
    });
  }

  // ---- Colar

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _saiuDoApp = true;
    if (state != AppLifecycleState.resumed || !_saiuDoApp) return;
    _saiuDoApp = false;
    // No navegador, perguntar já pediria licença à pessoa.
    if (!kIsWeb) _oferecerColar();
  }

  bool get _vazioEDigitando =>
      _estado == EstadoCaixas.digitando &&
      !_ocupado &&
      _controller.text.isEmpty;

  /// Só pergunta se há algo copiado; ler, só depois do toque (senão o
  /// celular avisa que o app leu).
  Future<void> _oferecerColar() async {
    if (!mounted || !_vazioEDigitando) return;
    var tem = await Clipboard.hasStrings();
    if (!tem && mounted) {
      // O Android às vezes só responde certo um instante depois de voltar.
      await _pausa(300);
      tem = await Clipboard.hasStrings();
    }
    if (tem && mounted && _vazioEDigitando) setState(() => _pilula = true);
  }

  Future<void> _segurou() async {
    if (_ocupado || _aceito || _bloqueado != null) return;
    final tem = await Clipboard.hasStrings();
    if (tem && mounted && !_ocupado) setState(() => _balao = true);
  }

  /// Aceita o código com espaços ou no meio de um texto. Entra um número
  /// por vez e envia no fim.
  Future<void> _colar() async {
    if (_ocupado || _aceito || _bloqueado != null) return;
    setState(() => _balao = _pilula = false);
    final dados = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted || _ocupado) return;
    final codigo = codigoDoTexto(dados?.text ?? '');
    if (codigo == null) return setState(() => _aviso = _Aviso.semCodigo);
    _ocupado = true;
    _aviso = _Aviso.nenhum;
    if (_anima) {
      for (var i = 0; i < _tamanho; i++) {
        setState(() => _escrever(codigo.substring(0, i + 1)));
        await _pausa(35);
      }
    } else {
      setState(() => _escrever(codigo));
    }
    _enviar();
  }

  void _escrever(String texto) => _controller.value = TextEditingValue(
    text: texto,
    selection: TextSelection.collapsed(offset: texto.length),
  );

  void _abrirTeclado() {
    if (_estado == EstadoCaixas.certo || _bloqueado != null) return;
    if (_focus.hasFocus) {
      // Teclado fechado pelo "voltar" do Android: o foco continua aqui.
      SystemChannels.textInput.invokeMethod<void>('TextInput.show');
    } else {
      _focus.requestFocus();
    }
  }

  // ---- Reenviar

  void _iniciarContagem() {
    _timer?.cancel();
    setState(() => _segundos = _espera);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_segundos <= 1) t.cancel();
      setState(() => _segundos--);
    });
  }

  Future<void> _reenviar() async {
    if (_reenviando) return;
    // RN-248: até 3 envios a cada 15 min e 10 por dia (número e aparelho).
    final libera = limitesUso.codigoLiberadoEm(widget.destino);
    if (libera != null) {
      // RN-345 (tela L1): cartão laranja no lugar da linha.
      setState(() {
        _aviso = _Aviso.nenhum;
        _limite = textoLimite('muitos_codigos', libera);
      });
      return;
    }
    limitesUso.enviarCodigo(widget.destino);
    if (_real || widget.mandarDeNovo != null) {
      _reenviando = true;
      try {
        await (widget.mandarDeNovo?.call() ??
            login.enviarCodigo(widget.destino));
      } on ErroLimite catch (e) {
        if (!mounted) return;
        return setState(() {
          _aviso = _Aviso.nenhum;
          _limite = e.mensagem;
        });
      } on ErroSemConexao {
        return _falhou(_Aviso.semConexao, _reenviar);
      } on ErroLogin catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.mensagem)));
        return;
      } finally {
        _reenviando = false;
      }
      if (!mounted) return;
    }
    _aviso = _Aviso.nenhum;
    _iniciarContagem();
  }

  // ---- Enviar

  void _digitou(String texto) {
    setState(() {
      _aviso = _Aviso.nenhum;
      _balao = _pilula = false;
      _estado = EstadoCaixas.digitando;
    });
    if (texto.length == _tamanho) _enviar();
  }

  void _falhou(_Aviso aviso, VoidCallback deNovo) {
    if (!mounted) return;
    setState(() {
      _ocupado = _pulsar = false;
      _aviso = aviso;
      _tentarDeNovo = deNovo;
      if (_controller.text.length == _tamanho) _estado = EstadoCaixas.parado;
    });
  }

  /// Confere o código e entra. Também é o "Tentar de novo": depois de
  /// aceito, só refaz o carregamento.
  Future<void> _enviar() async {
    if (_controller.text.length != _tamanho || _bloqueado != null) return;
    final jaBrilhou = _aceito;
    setState(() {
      _ocupado = true;
      _aviso = _Aviso.nenhum;
      _balao = _pilula = false;
      _estado = EstadoCaixas.parado;
    });
    // Resposta rápida não muda nada na tela; só a demora pulsa.
    var demora = _depois(350, () => setState(() => _pulsar = true));
    try {
      if (!_aceito) {
        if (widget.conferir != null) {
          await widget.conferir!(_controller.text);
        } else if (_real) {
          await login.confirmar(widget.destino, _controller.text);
        }
        _aceito = true;
        limitesUso.codigoCerto(widget.destino);
      }
      if (!mounted) return;
      // O carregamento corre junto com o brilho.
      final carga = _real ? _carregarConta() : Future<void>.value();
      if (!jaBrilhou) {
        demora.cancel();
        HapticFeedback.lightImpact().ignore();
        setState(() {
          _pulsar = false;
          _estado = EstadoCaixas.certo;
        });
        if (_anima) {
          carga.ignore(); // a falha aparece no await de baixo
          _depois(120, _focus.unfocus);
          demora = _depois(710, () => setState(() => _pulsar = true));
          await _pausa(640);
        } else {
          _focus.unfocus();
        }
      }
      await carga;
      if (!mounted) return;
      await _seguir();
      // Quem abriu a tela não conseguiu seguir (ex.: cadastro do
      // profissional): continua aqui e dá para tentar de novo.
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
        _falhou(_Aviso.servidor, _enviar);
      }
    } on ErroCodigo {
      _errado();
    } on ErroLimite catch (e) {
      if (!mounted) return;
      setState(() {
        _ocupado = _pulsar = false;
        _limite = e.mensagem;
      });
    } on ErroSemConexao {
      _falhou(_Aviso.semConexao, _enviar);
    } on Exception {
      _falhou(_Aviso.servidor, _enviar);
    } finally {
      demora.cancel();
    }
  }

  /// Vermelho, tremida e vibração; as caixas limpam sozinhas.
  void _errado() {
    limitesUso.codigoErrado(widget.destino);
    if (!mounted) return;
    HapticFeedback.errorNotification().ignore();
    setState(() {
      _pulsar = false;
      _aviso = _Aviso.errado;
      _estado = EstadoCaixas.errado;
    });
    _depois(950, () {
      // RN-345: no 5º erro, os números ficam apagados com o cartão.
      if (limitesUso.codigoBloqueadoAte(widget.destino) != null) {
        return setState(() {
          _ocupado = false;
          _conferirBloqueio();
        });
      }
      setState(() => _sumindo = true);
      _depois(170, () {
        setState(() {
          _controller.clear();
          _sumindo = _ocupado = false;
          _estado = EstadoCaixas.digitando;
        });
        if (!_focus.hasFocus) _focus.requestFocus();
      });
    });
  }

  Future<void> _carregarConta() async {
    // A conta vem do servidor (criada no 1º código, RN-01).
    final pessoa = await login.minhaPessoa();
    if (pessoa == null) throw const ErroLogin('Não deu para entrar.');
    // RN-355: abre o cofre desta conta já no login. Antes só abria ao
    // reabrir o app com internet: quem entrava pelo código e ficava sem
    // internet via a conta sumir (pedia para entrar de novo) e o Pix
    // ser pedido de novo no modo profissional.
    await guardados.conferirConta(pessoa.id);
    conta.entrouPeloServidor(pessoa);
    // Fase 5: a foto do perfil (sem esperar).
    carregarFotoDoPerfil(pessoa).ignore();
    // Fase 2: quem já é profissional volta com o cadastro. Falhou?
    // Entra mesmo assim; o cadastro volta ao abrir o app de novo.
    try {
      await profissional.carregarDoServidor();
    } on ErroLogin {
      // segue
    }
    // RN-151: o aceite dos Termos já feito (antes de abrir a Home).
    await carregarAceites();
    // Endereços salvos e o em uso (sem esperar).
    carregarEnderecos().ignore();
    // #82: escolhas de notificação (sem esperar).
    carregarNotificacoes().ignore();
    // #87: avisos com o app fechado (quem já permitiu neste aparelho).
    avisosPush.ativar().ignore();
    carregarContatos().ignore();
    AlertaServidor.carregar().ignore();
    // #92: planos fixos (sem esperar).
    carregarPlanos().ignore();
    meusRetornos.carregar().ignore();
    carregarConversas().ignore();
    // RN-115 a RN-117: o canal do Tatu e as boas-vindas (sem esperar).
    carregarCanalTatu(
      cliente: conta.nome,
      profissional: profissional.verificacao == Verificacao.naoEnviada
          ? null
          : profissional.primeiroNome,
    ).ignore();
    // Fase 6: avaliações e histórico (sem esperar).
    carregarFase6().ignore();
  }

  Future<void> _seguir() async {
    if (widget.onConfirmado != null) {
      await widget.onConfirmado!(context);
      return;
    }
    // Conta que já tem nome (CPF, RN-111) não refaz o cadastro.
    final paraHome = _real
        ? widget.entrar || conta.nome.isNotEmpty || conta.cpf != null
        : widget.entrar;
    if (!_real) {
      // Testes: qualquer código de 6 dígitos é aceito.
      if (widget.entrar) {
        conta.entrar();
      } else {
        conta.cadastrou(
          celular: widget.porEmail ? null : widget.destino,
          email: widget.porEmail ? widget.destino : null,
        );
      }
    }
    final nav = Navigator.of(context);
    setState(() => _subindo = _anima);
    if (paraHome) {
      nav.pushAndRemoveUntil(
        rotaDepoisDoCodigo((_) => const HomeClientePage()),
        (_) => false,
      );
    } else {
      nav.pushReplacement(rotaDepoisDoCodigo((_) => const DadosClientePage()));
    }
  }

  // ---- Tela

  @override
  Widget build(BuildContext context) {
    final teclado = MediaQuery.viewInsetsOf(context).bottom;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: _subindo ? -10 : 0),
      duration: _duracaoTroca,
      curve: Curves.easeOutCubic,
      builder: (context, y, filho) =>
          Transform.translate(offset: Offset(0, y), child: filho),
      child: Stack(
        children: [
          CadastroScaffold(
            titulo: 'Digite o código',
            subtituloConteudo: _Destino(
              porEmail: widget.porEmail,
              destino: widget.destino,
              onTrocar: () => Navigator.of(context).maybePop(),
            ),
            children: [_campo(), _embaixo()],
          ),
          if (_pilula)
            Positioned(
              left: 0,
              right: 0,
              bottom:
                  math.max(teclado, MediaQuery.paddingOf(context).bottom) +
                  TatuMedidas.acimaTeclado,
              child: Center(child: _PilulaColar(onTap: _colar)),
            ),
        ],
      ),
    );
  }

  /// As caixas; um campo invisível por trás recebe o teclado.
  Widget _campo() => SizedBox(
    height: TatuMedidas.alturaCampo,
    child: Stack(
      children: [
        Positioned.fill(
          child: Opacity(
            opacity: 0,
            // Sem isto o leitor de tela não acharia o campo.
            alwaysIncludeSemantics: true,
            child: Semantics(
              label: 'Código de 6 números',
              child: TextField(
                controller: _controller,
                enabled: _bloqueado == null,
                // RN-354: dado, sem correção.
                spellCheckConfiguration: CampoTexto.dado.correcao,
                autocorrect: CampoTexto.dado.autocorrige,
                enableSuggestions: CampoTexto.dado.sugestoes,
                focusNode: _focus,
                autofocus: _bloqueado == null,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                showCursor: false,
                enableInteractiveSelection: false,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(_tamanho),
                  TextInputFormatter.withFunction(
                    (antes, novo) => _ocupado || _aceito ? antes : novo,
                  ),
                ],
                onChanged: _digitou,
                onEditingComplete: () {}, // "OK" do teclado não o fecha
                decoration: const InputDecoration.collapsed(hintText: ''),
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: TextFieldTapRegion(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: _abrirTeclado,
              onLongPress: _segurou,
              child: ExcludeSemantics(
                child: CaixasCodigo(
                  texto: _controller.text,
                  estado: _estado,
                  comFoco: _focus.hasFocus,
                  pulsar: _pulsar,
                  sumindo: _sumindo,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _embaixo() {
    if (_balao) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: TapRegion(
            onTapOutside: (_) => setState(() => _balao = false),
            child: _BalaoColar(onTap: _colar),
          ),
        ),
      );
    }
    if (_bloqueado != null) {
      return Padding(
        padding: const EdgeInsets.only(top: TatuMedidas.ateLinhaCodigo),
        child: CaixaAviso(
          'Por segurança, tente de novo às ${horaBrasilia(_bloqueado!)}. '
          'Pedir outro código não libera antes.',
          titulo: 'Muitas tentativas erradas',
          icone: TablerIcons.lock,
          perigo: true,
        ),
      );
    }
    if (_limite != null && _aviso == _Aviso.nenhum) {
      const titulo = 'Muitos códigos pedidos';
      final comTitulo = _limite!.startsWith('$titulo. ');
      return Padding(
        padding: const EdgeInsets.only(top: TatuMedidas.ateLinhaCodigo),
        child: CaixaAviso(
          comTitulo ? _limite!.substring(titulo.length + 2) : _limite!,
          titulo: comTitulo ? titulo : null,
          icone: TablerIcons.clock,
        ),
      );
    }
    final acabou = _segundos <= 0;
    return switch (_aviso) {
      _Aviso.errado when !acabou => const _Linha(
        'Código errado. Confira e tente de novo.',
        erro: true,
      ),
      _Aviso.errado => _Linha(
        'Código errado ou vencido. Tente de novo ou ',
        acao: 'reenvie o código',
        onTap: _reenviar,
        erro: true,
      ),
      _Aviso.semConexao => _Linha(
        'Sem conexão. ',
        acao: 'Tentar de novo',
        onTap: _tentarDeNovo,
      ),
      _Aviso.servidor => _Linha(
        widget.conferir == null
            ? 'Não deu para entrar. '
            : 'Não deu para conferir. ',
        acao: 'Tentar de novo',
        onTap: _tentarDeNovo,
      ),
      _Aviso.semCodigo => const _Linha(
        'Não achei um código no que você copiou.',
      ),
      _Aviso.nenhum when !acabou => _Linha(
        'Reenviar em ${_segundos ~/ 60}:'
        '${(_segundos % 60).toString().padLeft(2, '0')}',
        fala: false, // senão o leitor de tela contaria cada segundo
      ),
      _Aviso.nenhum => _Linha(
        widget.porEmail ? 'Não chegou? Veja o spam ou ' : 'Não chegou? ',
        acao: widget.porEmail ? 'reenvie o código' : 'Reenvie o código',
        onTap: _reenviar,
      ),
    };
  }
}

const _duracaoTroca = Duration(milliseconds: 320);

/// A tela depois do código aparece por cima, de transparente a cheia.
Route<T> rotaDepoisDoCodigo<T>(WidgetBuilder tela) => PageRouteBuilder<T>(
  transitionDuration: Brilho.animar ? _duracaoTroca : Duration.zero,
  pageBuilder: (context, _, _) => tela(context),
  transitionsBuilder: (context, entrada, _, filho) =>
      MediaQuery.disableAnimationsOf(context)
      ? filho
      : FadeTransition(
          opacity: CurvedAnimation(parent: entrada, curve: Curves.easeOutCubic),
          child: filho,
        ),
);

/// "Enviamos para" e o e-mail ou número com o lápis (volta e troca).
class _Destino extends StatelessWidget {
  const _Destino({
    required this.porEmail,
    required this.destino,
    required this.onTrocar,
  });

  final bool porEmail;
  final String destino;
  final VoidCallback onTrocar;

  /// O toque passa um pouco do texto, para ter altura de dedo.
  static const _sobra = 4.0;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(
      bottom: TatuMedidas.ateCaixasCodigo - _sobra,
    ),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: _sobra),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  porEmail ? 'Enviamos para' : 'Enviamos um SMS para',
                  style: TatuTexto.apoioCodigo,
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Flexible(
                      child: Text(
                        porEmail ? destino : '+55 $destino',
                        style: TatuTexto.destinoCodigo,
                      ),
                    ),
                    const SizedBox(width: 7),
                    const Padding(
                      padding: EdgeInsets.only(bottom: 3),
                      child: Icon(
                        TablerIcons.pencil,
                        size: 16,
                        color: TatuColors.textoApoio,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Positioned.fill(
            child: Semantics(
              button: true,
              label: porEmail ? 'Trocar e-mail' : 'Trocar número',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTrocar,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// A linha embaixo das caixas: uma por vez, com o que se toca em azul.
class _Linha extends StatelessWidget {
  const _Linha(
    this.texto, {
    this.acao,
    this.onTap,
    this.erro = false,
    this.fala = true,
  });

  final String texto;
  final String? acao;
  final VoidCallback? onTap;
  final bool erro;

  /// O leitor de tela lê quando ela muda.
  final bool fala;

  /// Aumenta a área do toque sem mudar o desenho.
  static const _toque = 14.0;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Semantics(
      liveRegion: fala,
      button: onTap != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            0,
            TatuMedidas.ateLinhaCodigo,
            _toque,
            _toque,
          ),
          child: Text.rich(
            TextSpan(
              text: texto,
              style: erro
                  ? const TextStyle(
                      color: TatuColors.dangerTexto,
                      fontWeight: FontWeight.w500,
                    )
                  : null,
              children: [
                if (acao != null)
                  TextSpan(
                    text: acao,
                    style: const TextStyle(
                      color: TatuColors.verified,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
            style: TatuTexto.linhaCodigo,
          ),
        ),
      ),
    ),
  );
}

/// Balão preto "Colar", igual nos dois sistemas.
class _BalaoColar extends StatelessWidget {
  const _BalaoColar({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: TatuMedidas.alturaColar),
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 10),
        decoration: BoxDecoration(
          color: TatuColors.action,
          borderRadius: BorderRadius.circular(TatuMedidas.raioBalao),
        ),
        child: Text(
          'Colar',
          style: TatuTexto.linhaCodigo.copyWith(
            letterSpacing: 0,
            fontWeight: FontWeight.w600,
            color: TatuColors.onAction,
          ),
        ),
      ),
    ),
  );
}

/// "Colar código", acima do teclado, para quem voltou com algo copiado.
class _PilulaColar extends StatelessWidget {
  const _PilulaColar({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: TatuColors.bg,
    shape: const StadiumBorder(),
    clipBehavior: Clip.antiAlias,
    child: Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: TatuMedidas.alturaPilulaColar,
          ),
          padding: const EdgeInsets.fromLTRB(18, 8, 16, 8),
          color: TatuColors.fill,
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                TablerIcons.clipboard,
                size: 18,
                color: TatuColors.textPrimary,
              ),
              SizedBox(width: 8),
              Text('Colar código', style: TatuTexto.destinoCodigo),
            ],
          ),
        ),
      ),
    ),
  );
}

/// O código de 6 dígitos dentro de [texto] (com ou sem espaços); nulo se
/// não houver.
String? codigoDoTexto(String texto) {
  final junto = RegExp(r'(?<!\d)\d{6}(?!\d)').firstMatch(texto);
  if (junto != null) return junto.group(0);
  final digitos = texto.replaceAll(RegExp(r'\D'), '');
  return digitos.length == 6 ? digitos : null;
}
