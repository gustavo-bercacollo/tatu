import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import '../../data/limites_servidor.dart';
import '../../data/limites_uso.dart';
import '../../data/login.dart';
import '../campo_texto.dart';
import 'caixas_codigo.dart';
import 'nota_icone.dart';

/// Digitar o código (RN-371): caixas, linha, colar, reenviar, limites e
/// erros. Uma lógica só para a tela "Digite o código" e para o pop-up de
/// trocar o e-mail (RN-373); quem usa monta o desenho no [builder].
class DigitarCodigo extends StatefulWidget {
  const DigitarCodigo({
    super.key,
    required this.destino,
    required this.porEmail,
    required this.aoConfirmar,
    required this.aoRecusarReenvio,
    required this.builder,
    this.conferir,
    this.carregar,
    this.mandarDeNovo,
    this.envio,
    this.aoFalharEnvio,
    this.contarEnvio = true,
    this.fechaTeclado = true,
    this.naFolha = false,
    this.textoFalha = 'Não deu para entrar. ',
  });

  /// O e-mail, ou o número formatado: (11) 98888-7777.
  final String destino;
  final bool porEmail;

  /// Confere o código no servidor. Nulo (SMS, testes): qualquer um passa.
  final Future<void> Function(String codigo)? conferir;

  /// Depois de aceito, corre junto com o brilho.
  final Future<void> Function()? carregar;

  /// Manda outro código. Nulo: só recomeça a contagem.
  final Future<void> Function()? mandarDeNovo;

  /// Terminou o brilho. Falso = não deu para seguir: fica aqui, com "Tentar
  /// de novo".
  final Future<bool> Function() aoConfirmar;

  /// O servidor recusou mandar outro. Falso = a linha diz e oferece tentar
  /// de novo.
  final bool Function(ErroLogin erro) aoRecusarReenvio;

  /// O envio já começado por quem abriu. Falhou? [aoFalharEnvio] (o limite
  /// aparece aqui mesmo, RN-345).
  final Future<void>? envio;
  final ValueChanged<ErroLogin>? aoFalharEnvio;

  /// Falso: voltou para um código já pedido, que não gasta outro envio.
  final bool contarEnvio;

  /// Falso: depois deste vem outro campo e o teclado fica aberto.
  final bool fechaTeclado;

  /// Num pop-up, no lugar de outro campo: pega o foco dele.
  final bool naFolha;
  final String textoFalha;

  /// As caixas, a linha de baixo e a pílula "Colar código" (nula = não
  /// aparece).
  final Widget Function(
    BuildContext context,
    Widget caixas,
    Widget linha,
    Widget? pilula,
  )
  builder;

  @override
  State<DigitarCodigo> createState() => _DigitarCodigoState();
}

/// O que a linha embaixo das caixas diz, além da contagem.
enum _Aviso { nenhum, errado, semConexao, servidor, semCodigo, naoEnviou }

class _DigitarCodigoState extends State<DigitarCodigo>
    with WidgetsBindingObserver {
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // RN-248: o envio que trouxe a pessoa até aqui conta no limite.
    if (widget.contarEnvio) limitesUso.enviarCodigo(widget.destino);
    _iniciarContagem();
    _conferirBloqueio();
    _focus.addListener(_redesenhar);
    widget.envio?.then((_) {}, onError: _envioFalhou);
    if (widget.naFolha) {
      // Pede o foco com o campo de antes ainda na tela: o teclado não pisca.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _bloqueado == null) _focus.requestFocus();
      });
    }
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
    // Limite de trocas de e-mail (#368): quem abriu a tela é que avisa. Como
    // nada foi enviado, não gasta o limite de códigos deste aparelho.
    if (e is ErroLimite && e.codigo == 'muitas_trocas_email') {
      if (widget.contarEnvio) limitesUso.desfazerEnvio(widget.destino);
    } else if (e is ErroLimite) {
      setState(() => _limite = e.mensagem);
      return;
    }
    widget.aoFalharEnvio?.call(
      e is ErroLogin
          ? e
          : const ErroServidor('Não deu para enviar o código. Tente de novo.'),
    );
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
    if (widget.mandarDeNovo != null) {
      _reenviando = true;
      try {
        await widget.mandarDeNovo!();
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
        if (!widget.aoRecusarReenvio(e)) {
          _falhou(_Aviso.naoEnviou, _reenviar);
        }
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
        await widget.conferir?.call(_controller.text);
        _aceito = true;
        limitesUso.codigoCerto(widget.destino);
      }
      if (!mounted) return;
      // O carregamento corre junto com o brilho.
      final carga = widget.carregar?.call() ?? Future<void>.value();
      if (!jaBrilhou) {
        demora.cancel();
        HapticFeedback.lightImpact().ignore();
        setState(() {
          _pulsar = false;
          _estado = EstadoCaixas.certo;
        });
        if (_anima) {
          carga.ignore(); // a falha aparece no await de baixo
          if (widget.fechaTeclado) _depois(120, _focus.unfocus);
          demora = _depois(710, () => setState(() => _pulsar = true));
          await _pausa(640);
        } else if (widget.fechaTeclado) {
          _focus.unfocus();
        }
      }
      await carga;
      if (!mounted) return;
      // Não conseguiu seguir (ex.: cadastro do profissional): continua aqui
      // e dá para tentar de novo.
      final seguiu = await widget.aoConfirmar();
      if (!seguiu) _falhou(_Aviso.servidor, _enviar);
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

  // ---- Tela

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
                autofocus: _bloqueado == null && !widget.naFolha,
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
        widget.textoFalha,
        acao: 'Tentar de novo',
        onTap: _tentarDeNovo,
      ),
      _Aviso.naoEnviou => _Linha(
        'Não deu para enviar o código. ',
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

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    _campo(),
    _embaixo(),
    _pilula ? _PilulaColar(onTap: _colar) : null,
  );
}

/// Para onde o código foi: o texto e o e-mail ou número. Com [onTrocar], o
/// lápis (volta e troca).
class DestinoCodigo extends StatelessWidget {
  const DestinoCodigo({
    super.key,
    required this.texto,
    required this.destino,
    this.dicaTrocar = 'Trocar e-mail',
    this.ateCaixas = TatuMedidas.ateCaixasCodigo,
    this.onTrocar,
  });

  final String texto;
  final String destino;

  /// O que o leitor de tela diz no lápis.
  final String dicaTrocar;
  final double ateCaixas;
  final VoidCallback? onTrocar;

  /// O toque passa um pouco do texto, para ter altura de dedo.
  static const _sobra = 4.0;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: ateCaixas - _sobra),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: _sobra),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(texto, style: TatuTexto.apoioCodigo),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Flexible(
                      child: Text(destino, style: TatuTexto.destinoCodigo),
                    ),
                    if (onTrocar != null) ...[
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
                  ],
                ),
              ],
            ),
          ),
          if (onTrocar != null)
            Positioned.fill(
              child: Semantics(
                button: true,
                label: dicaTrocar,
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
