import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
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
import '../../shared/widgets/nota_icone.dart';
import '../cliente/home_page.dart';
import 'dados_cliente_page.dart';
import '../../shared/campo_texto.dart';

/// Cadastro · código de 6 dígitos, enviado por SMS ou por e-mail.
class CodigoPage extends StatefulWidget {
  /// Código por SMS. [destino] é o número formatado, ex.: (11) 98888-7777.
  const CodigoPage({
    super.key,
    required this.destino,
    this.entrar = false,
    this.botao = 'Continuar',
    this.onConfirmado,
  }) : porEmail = false,
       entrarNoServidor = false,
       envio = null;

  /// Código por e-mail. [destino] é o e-mail informado.
  const CodigoPage.email({
    super.key,
    required this.destino,
    this.entrar = false,
    this.botao = 'Continuar',
    this.onConfirmado,
    this.entrarNoServidor = false,
    this.envio,
  }) : porEmail = true;

  final String destino;
  final bool porEmail;

  /// Veio da tela Entrar (conta que já existe), não do cadastro.
  final bool entrar;

  /// Texto do botão (ex.: "Confirmar" ao trocar celular ou e-mail).
  final String botao;

  /// Fora do cadastro (trocar celular/e-mail): o que fazer com o código
  /// confirmado, em vez de seguir para o Nome ou a Home.
  final void Function(BuildContext context)? onConfirmado;

  /// Com [onConfirmado]: confere o código no servidor e entra na conta
  /// antes (1º "Chamar", RN-274). Sem ele, [onConfirmado] é simulado
  /// (trocar e-mail no Perfil).
  final bool entrarNoServidor;

  /// O envio do código, já começado por quem abriu a tela: a tela aparece
  /// na hora, sem esperar o servidor. Falhou? Volta para a tela anterior com
  /// o aviso (ou mostra o limite, RN-345).
  final Future<void>? envio;

  @override
  State<CodigoPage> createState() => _CodigoPageState();
}

class _CodigoPageState extends State<CodigoPage> {
  static const _tamanho = 6;
  static const _espera = 60;

  final _controller = TextEditingController();
  final _focus = FocusNode();
  Timer? _timer;
  int _segundos = _espera;
  bool _conferindo = false;

  /// O servidor já aceitou o código (cada um só vale uma vez): se algo
  /// falhar depois, tentar de novo só refaz o carregamento (#319).
  bool _aceito = false;

  /// Sem internet ou servidor fora do ar: texto antes de "Tentar de novo".
  /// Não é código errado e não conta como erro.
  String? _falha;

  /// RN-345 (tela L2): bloqueado depois de 5 códigos errados.
  DateTime? _bloqueado;
  Timer? _desbloqueio;

  void _conferirBloqueio() {
    _desbloqueio?.cancel();
    _bloqueado = limitesUso.codigoBloqueadoAte(widget.destino);
    if (_bloqueado == null) return;
    _focus.unfocus();
    _desbloqueio = Timer(_bloqueado!.difference(clock.now()), () {
      if (!mounted) return;
      _controller.clear();
      setState(_conferirBloqueio);
    });
  }

  /// Login de verdade (Fase 1): entrar ou cadastrar por e-mail. Trocar
  /// e-mail no Perfil ([onConfirmado]) e o SMS ainda são simulados.
  bool get _real =>
      login.ativo &&
      widget.porEmail &&
      (widget.onConfirmado == null || widget.entrarNoServidor);

  void _avisar(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(texto)));
  }

  bool get _completo => _controller.text.length == _tamanho;

  /// RN-345 (tela L1): passou do limite de códigos pedidos.
  String? _limite;

  @override
  void initState() {
    super.initState();
    // RN-248: o envio que trouxe a pessoa até aqui conta no limite.
    limitesUso.enviarCodigo(widget.destino);
    _iniciarContagem();
    _conferirBloqueio();
    widget.envio?.then((_) {}, onError: _envioFalhou);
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

  /// Cola o código copiado (do e-mail). Aceita o código com espaços ou no
  /// meio de um texto; seguem só os 6 dígitos, e a tela confere sozinha.
  Future<void> _colar() async {
    if (_bloqueado != null) return;
    final dados = await Clipboard.getData(Clipboard.kTextPlain);
    final codigo = codigoDoTexto(dados?.text ?? '');
    if (!mounted) return;
    if (codigo == null) {
      return _avisar('Copie o código do e-mail e toque em Colar.');
    }
    _controller.text = codigo;
    setState(() {});
    _continuar();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _desbloqueio?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _iniciarContagem() {
    _timer?.cancel();
    setState(() => _segundos = _espera);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_segundos <= 1) t.cancel();
      setState(() => _segundos--);
    });
  }

  Future<void> _reenviar() async {
    // RN-248: até 3 envios a cada 15 min e 10 por dia (número e aparelho).
    final libera = limitesUso.codigoLiberadoEm(widget.destino);
    if (libera != null) {
      // RN-345 (tela L1): cartão laranja no lugar de "Reenviar código".
      setState(() => _limite = textoLimite('muitos_codigos', libera));
      return;
    }
    limitesUso.enviarCodigo(widget.destino);
    if (_real) {
      try {
        await login.enviarCodigo(widget.destino);
      } on ErroLimite catch (e) {
        if (mounted) setState(() => _limite = e.mensagem);
        return;
      } on ErroLogin catch (e) {
        return _avisar(e.mensagem);
      }
      if (!mounted) return;
    }
    _iniciarContagem();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Código reenviado')));
  }

  Future<void> _continuar() async {
    if (!_completo || _conferindo || _bloqueado != null) return;
    if (_real) {
      setState(() {
        _conferindo = true;
        _falha = null;
      });
      try {
        if (!_aceito) {
          await login.confirmar(widget.destino, _controller.text);
          _aceito = true;
          limitesUso.codigoCerto(widget.destino);
        }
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
      } on ErroCodigo catch (e) {
        limitesUso.codigoErrado(widget.destino);
        if (!mounted) return;
        setState(_conferirBloqueio);
        if (_bloqueado == null) _avisar(e.mensagem);
        return;
      } on ErroLimite catch (e) {
        return _avisar(e.mensagem);
      } on ErroSemConexao {
        _falha = 'Sem conexão.';
        return;
      } on Exception {
        _falha = 'Não deu para entrar.';
        return;
      } finally {
        if (mounted) setState(() => _conferindo = false);
      }
      if (!mounted) return;
      if (widget.onConfirmado != null) return widget.onConfirmado!(context);
      // Conta que já tem nome (CPF, RN-111) não refaz o cadastro.
      if (widget.entrar || conta.nome.isNotEmpty || conta.cpf != null) {
        return _irParaHome();
      }
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const DadosClientePage()),
      );
      return;
    }
    // Testes: qualquer código de 6 dígitos é aceito.
    if (widget.onConfirmado != null) {
      widget.onConfirmado!(context);
      return;
    }
    if (widget.entrar) {
      // Conta que já existe: vai direto para a Home (nome de exemplo).
      conta.entrar();
      return _irParaHome();
    }
    conta.cadastrou(
      celular: widget.porEmail ? null : widget.destino,
      email: widget.porEmail ? widget.destino : null,
    );
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const DadosClientePage()),
    );
  }

  void _irParaHome() => Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const HomeClientePage()),
    (_) => false,
  );

  String get _tempo =>
      '${_segundos ~/ 60}:${(_segundos % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return CadastroScaffold(
      titulo: 'Digite o código',
      subtitulo: widget.porEmail
          ? 'Enviamos um e-mail para\n${widget.destino}'
          : 'Enviamos um SMS para\n+55 ${widget.destino}',
      botao: widget.botao,
      onBotao: _completo && !_conferindo && _bloqueado == null
          ? _continuar
          : null,
      children: [
        const SizedBox(height: 18),
        _CaixasCodigo(
          controller: _controller,
          focus: _focus,
          tamanho: _tamanho,
          bloqueado: _bloqueado != null,
          onChanged: () => setState(() => _falha = null),
          onCompleto: _continuar,
        ),
        const SizedBox(height: 14),
        if (_falha != null) ...[
          Semantics(
            liveRegion: true,
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                Text(_falha!, style: TatuTexto.detalhe),
                _Link('Tentar de novo', onTap: _continuar),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (_bloqueado == null) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: _Link('Colar código', onTap: _colar),
          ),
          const SizedBox(height: 12),
        ],
        if (_bloqueado != null)
          CaixaAviso(
            'Por segurança, tente de novo às ${horaBrasilia(_bloqueado!)}. '
            'Pedir outro código não libera antes.',
            titulo: 'Muitas tentativas erradas',
            icone: TablerIcons.lock,
            perigo: true,
          )
        else if (_limite != null)
          CaixaAviso(_limite!, icone: TablerIcons.clock)
        else
          Align(
            alignment: Alignment.centerLeft,
            child: _segundos > 0
                ? Text(
                    'Reenviar código em $_tempo',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: TatuColors.textSecondary,
                    ),
                  )
                : _Link('Reenviar código', onTap: _reenviar),
          ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: _Link(
            widget.porEmail ? 'Trocar e-mail' : 'Trocar número',
            onTap: () => Navigator.of(context).maybePop(),
          ),
        ),
        if (widget.porEmail) ...[
          const SizedBox(height: 12),
          const Text(
            'Não chegou? Veja a caixa de spam.',
            style: TextStyle(fontSize: 13, color: TatuColors.textSecondary),
          ),
        ],
      ],
    );
  }
}

/// O código de 6 dígitos dentro de [texto] (com ou sem espaços); nulo se
/// não houver.
String? codigoDoTexto(String texto) {
  final junto = RegExp(r'(?<!\d)\d{6}(?!\d)').firstMatch(texto);
  if (junto != null) return junto.group(0);
  final digitos = texto.replaceAll(RegExp(r'\D'), '');
  return digitos.length == 6 ? digitos : null;
}

/// Seis caixinhas; um campo invisível por trás recebe o teclado.
class _CaixasCodigo extends StatelessWidget {
  const _CaixasCodigo({
    required this.controller,
    required this.focus,
    required this.tamanho,
    required this.bloqueado,
    required this.onChanged,
    required this.onCompleto,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final int tamanho;

  /// RN-345 (tela L2): caixas apagadas, sem digitar.
  final bool bloqueado;
  final VoidCallback onChanged;
  final VoidCallback onCompleto;

  @override
  Widget build(BuildContext context) {
    final texto = controller.text;
    return SizedBox(
      height: 58,
      child: Stack(
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: 0,
              child: TextField(
                controller: controller,
                enabled: !bloqueado,
                // RN-354: dado, sem correção.
                spellCheckConfiguration: CampoTexto.dado.correcao,
                autocorrect: CampoTexto.dado.autocorrige,
                enableSuggestions: CampoTexto.dado.sugestoes,
                focusNode: focus,
                autofocus: true,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                showCursor: false,
                enableInteractiveSelection: false,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(tamanho),
                ],
                onChanged: (_) => onChanged(),
                onSubmitted: (_) => onCompleto(),
                decoration: const InputDecoration.collapsed(hintText: ''),
              ),
            ),
          ),
          IgnorePointer(
            child: ListenableBuilder(
              listenable: focus,
              builder: (context, _) => LayoutBuilder(
                builder: (context, c) {
                  const gap = 10.0;
                  final largura = ((c.maxWidth - gap * (tamanho - 1)) / tamanho)
                      .clamp(0.0, 48.0);
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < tamanho; i++) ...[
                        if (i > 0) const SizedBox(width: gap),
                        _Caixa(
                          largura: largura,
                          digito: i < texto.length ? texto[i] : '',
                          atual: focus.hasFocus && i == texto.length,
                          apagada: bloqueado,
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Caixa extends StatelessWidget {
  const _Caixa({
    required this.largura,
    required this.digito,
    required this.atual,
    required this.apagada,
  });

  final double largura;
  final String digito;
  final bool atual;
  final bool apagada;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: largura,
      height: 58,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: apagada ? TatuColors.celulaApagada : TatuColors.fill,
        borderRadius: BorderRadius.circular(TatuMedidas.raioCodigo),
        border: Border.all(
          color: atual ? TatuColors.textPrimary : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: Text(
        digito,
        style: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w600,
          color: apagada ? TatuColors.textDisabled : TatuColors.textPrimary,
        ),
      ),
    );
  }
}

class _Link extends StatelessWidget {
  const _Link(this.texto, {required this.onTap});

  final String texto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(
          texto,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: TatuColors.verified,
          ),
        ),
      ),
    );
  }
}
