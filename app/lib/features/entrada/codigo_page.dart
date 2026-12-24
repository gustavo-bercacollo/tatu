import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/tatu_medidas.dart';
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
import '../../data/login.dart';
import '../../data/profissional.dart';
import '../../shared/widgets/cadastro_scaffold.dart';
import '../../shared/widgets/caixas_codigo.dart';
import '../../shared/widgets/digitar_codigo.dart';
import '../../shared/widgets/esqueleto.dart' show Brilho;
import '../cliente/home_page.dart';
import 'dados_cliente_page.dart';

/// Código de 6 dígitos, enviado por SMS ou por e-mail (RN-371). O último
/// número já envia: a tela não tem botão.
class CodigoPage extends StatefulWidget {
  /// Código por SMS. [destino] é o número formatado, ex.: (11) 98888-7777.
  const CodigoPage({
    super.key,
    required this.destino,
    this.entrar = false,
    this.onConfirmado,
    this.passo,
  }) : porEmail = false,
       entrarNoServidor = false,
       envio = null;

  /// Código por e-mail. [destino] é o e-mail informado.
  const CodigoPage.email({
    super.key,
    required this.destino,
    this.entrar = false,
    this.onConfirmado,
    this.entrarNoServidor = false,
    this.envio,
    this.passo,
  }) : porEmail = true;

  final String destino;

  /// Cadastro do profissional: as 3 barrinhas (RN-277).
  final double? passo;
  final bool porEmail;

  /// Veio da tela Entrar (conta que já existe), não do cadastro.
  final bool entrar;

  /// Fora do cadastro (1º "Chamar", profissional): o que fazer com o código
  /// confirmado, em vez de seguir para o Nome ou a Home.
  final FutureOr<void> Function(BuildContext context)? onConfirmado;

  /// Com [onConfirmado]: confere o código no servidor e entra na conta
  /// antes (1º "Chamar", RN-274).
  final bool entrarNoServidor;

  /// O envio do código, já começado por quem abriu a tela: a tela aparece
  /// na hora, sem esperar o servidor. Falhou? Volta para a tela anterior com
  /// o aviso (ou mostra o limite, RN-345).
  final Future<void>? envio;

  @override
  State<CodigoPage> createState() => _CodigoPageState();
}

class _CodigoPageState extends State<CodigoPage> {
  bool _subindo = false;

  /// Login de verdade (Fase 1): entrar ou cadastrar por e-mail. O SMS
  /// ainda é simulado (#88).
  bool get _real =>
      login.ativo &&
      widget.porEmail &&
      (widget.onConfirmado == null || widget.entrarNoServidor);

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
    setState(() => _subindo = CaixasCodigo.anima(context));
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
      child: DigitarCodigo(
        destino: widget.destino,
        porEmail: widget.porEmail,
        envio: widget.envio,
        aoFalharEnvio: (e) {
          final aviso = ScaffoldMessenger.of(context);
          Navigator.of(context).maybePop();
          _avisar(aviso, e);
        },
        conferir: _real
            ? (codigo) => login.confirmar(widget.destino, codigo)
            : null,
        carregar: _real ? _carregarConta : null,
        mandarDeNovo: _real ? () => login.enviarCodigo(widget.destino) : null,
        aoRecusarReenvio: (e) {
          _avisar(ScaffoldMessenger.of(context), e);
          return true;
        },
        aoConfirmar: () async {
          await _seguir();
          return !mounted || !(ModalRoute.of(this.context)?.isCurrent ?? false);
        },
        builder: (context, caixas, linha, pilula) => Stack(
          children: [
            CadastroScaffold(
              passo: widget.passo,
              titulo: 'Digite o código',
              subtituloConteudo: DestinoCodigo(
                texto: widget.porEmail
                    ? 'Enviamos para'
                    : 'Enviamos um SMS para',
                destino: widget.porEmail
                    ? widget.destino
                    : '+55 ${widget.destino}',
                dicaTrocar: widget.porEmail ? 'Trocar e-mail' : 'Trocar número',
                onTrocar: () => Navigator.of(context).maybePop(),
              ),
              children: [caixas, linha],
            ),
            if (pilula != null)
              Positioned(
                left: 0,
                right: 0,
                bottom:
                    math.max(teclado, MediaQuery.paddingOf(context).bottom) +
                    TatuMedidas.acimaTeclado,
                child: Center(child: pilula),
              ),
          ],
        ),
      ),
    );
  }

  void _avisar(ScaffoldMessengerState onde, ErroLogin e) => onde
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(e.mensagem)));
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
