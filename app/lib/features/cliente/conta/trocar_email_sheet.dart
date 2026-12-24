import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/conta.dart';
import '../../../data/login.dart';
import '../../../data/sugestao_email.dart';
import '../../../data/troca_email.dart';
import '../../../shared/campo_texto.dart';
import '../../../shared/formatadores.dart';
import '../../../shared/widgets/aviso_topo.dart';
import '../../../shared/widgets/cadastro_scaffold.dart';
import '../../../shared/widgets/caixas_codigo.dart';
import '../../../shared/widgets/digitar_codigo.dart';
import '../../../shared/widgets/folha.dart';
import '../../../shared/widgets/tatu_field.dart';

/// Abre o pop-up e avisa quando a troca foi feita (Dados da conta do
/// cliente e do profissional).
Future<void> trocarEmail(BuildContext context) async {
  if (await pedirEmail(context) == null || !context.mounted) return;
  mostrarAvisoTopo(
    context,
    titulo: 'E-mail atualizado',
    texto: 'Use o novo e-mail para entrar.',
  );
}

/// Trocar o e-mail num pop-up só (RN-373, telas 48 a 48h): o novo e-mail, o
/// código do atual e o do novo. Conta sem e-mail: o e-mail e o código dele.
/// Devolve o e-mail novo, já na conta, ou nulo se a pessoa desistiu.
Future<String?> pedirEmail(BuildContext context) async {
  final antes = conta.email;
  await mostrarFolha<void>(
    context,
    tocarForaFecha: false, // a folha decide: só no 1º passo
    builder: (_) => const _FolhaEmail(),
  );
  return conta.email == antes ? null : conta.email;
}

enum _Passo { email, codigoAtual, codigoNovo }

/// Um passo na tela. Voltar ao mesmo passo é outra [_Etapa]: começa limpo.
class _Etapa {
  _Etapa(this.passo, {this.envio, this.contarEnvio = false});
  final _Passo passo;
  final Future<void>? envio;
  final bool contarEnvio;
}

class _FolhaEmail extends StatefulWidget {
  const _FolhaEmail();

  @override
  State<_FolhaEmail> createState() => _FolhaEmailState();
}

class _FolhaEmailState extends State<_FolhaEmail>
    with SingleTickerProviderStateMixin {
  static const _troca = Duration(milliseconds: 320);
  static const _sai = Interval(0, 110 / 320, curve: Curves.easeOutCubic);
  static const _entra = Interval(
    100 / 320,
    280 / 320,
    curve: Curves.easeOutCubic,
  );

  /// O e-mail da conta ao abrir.
  final _atual = conta.email;
  late final _campo = TextEditingController(
    text: TrocaDeEmail.aberta(_atual)?.para ?? '',
  );
  final _focoCampo = FocusNode();

  late _Etapa _etapa = _Etapa(_Passo.email);
  _Etapa? _saindo;
  late final _mov = AnimationController(
    vsync: this,
    duration: _troca,
    value: 1,
  );

  Timer? _pausaDigitando;
  String? _sugestao;
  String? _erro;

  /// O erro é do que está escrito (borda vermelha), não da conexão.
  bool _erroNoCampo = false;

  /// Nulo nos testes sem servidor: qualquer código de 6 números passa.
  LoginEmailSupabase? get _servidor {
    final l = login;
    return l is LoginEmailSupabase && l.ativo ? l : null;
  }

  String get _novo => _campo.text.trim();
  int get _total => _atual == null ? 2 : 3;

  @override
  void dispose() {
    _pausaDigitando?.cancel();
    _mov.dispose();
    _campo.dispose();
    _focoCampo.dispose();
    super.dispose();
  }

  // ---- Passos

  void _irPara(_Etapa nova) {
    final anima = CaixasCodigo.anima(context);
    setState(() {
      _saindo = _etapa;
      _etapa = nova;
    });
    if (anima) {
      _mov.forward(from: 0).whenComplete(() {
        if (mounted) setState(() => _saindo = null);
      });
    }
    // O passo que sai só some depois que o novo pegou o foco: sem isso o
    // teclado piscaria.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_etapa.passo == _Passo.email) _focoCampo.requestFocus();
      if (!anima) setState(() => _saindo = null);
    });
  }

  void _voltarAoEmail({String? erro, bool noCampo = false}) {
    if (_etapa.passo != _Passo.email) {
      // Recusa rápida: o 1º passo ainda está saindo, é ele que volta.
      final antes = _saindo;
      _irPara(antes?.passo == _Passo.email ? antes! : _Etapa(_Passo.email));
    }
    setState(() {
      _sugestao = null;
      _erro = erro;
      _erroNoCampo = noCampo;
    });
  }

  void _tocouFora() {
    if (_etapa.passo == _Passo.email &&
        (ModalRoute.of(context)?.isCurrent ?? false)) {
      Navigator.of(context).pop();
    }
  }

  // ---- Passo 1

  void _digitou(String _) {
    _pausaDigitando?.cancel();
    setState(() {
      _sugestao = _erro = null;
      _erroNoCampo = false;
    });
    _pausaDigitando = Timer(const Duration(milliseconds: 800), () {
      if (mounted && _etapa.passo == _Passo.email) {
        setState(() => _sugestao = sugestaoDeEmail(_novo));
      }
    });
  }

  void _corrigir() {
    final certo = _sugestao!;
    _campo.value = TextEditingValue(
      text: certo,
      selection: TextSelection.collapsed(offset: certo.length),
    );
    setState(() => _sugestao = null);
  }

  void _continuar() {
    if (_novo.isEmpty || _etapa.passo != _Passo.email) return;
    _pausaDigitando?.cancel();
    final novo = _novo;
    if (novo.toLowerCase() == _atual?.toLowerCase()) {
      return _voltarAoEmail(erro: 'Este já é o seu e-mail.', noCampo: true);
    }
    final sugestao = sugestaoDeEmail(novo);
    final valido = emailValido(novo);
    // Já viu a sugestão e o formato está certo: segue com o que escreveu.
    if (sugestao != null && !(valido && _sugestao != null)) {
      return setState(() => _sugestao = sugestao);
    }
    if (!valido) {
      return _voltarAoEmail(
        erro: 'Confira o e-mail. Exemplo: nome@email.com',
        noCampo: true,
      );
    }
    setState(() => _sugestao = _erro = null);

    // Mesmo e-mail: segue de onde parou, sem gastar outro envio.
    final aberta = TrocaDeEmail.aberta(_atual);
    if (aberta != null && aberta.para == novo) {
      return _irPara(_Etapa(_passoDe(aberta)));
    }
    final troca = TrocaDeEmail.abrir(de: _atual, para: novo);
    final envio = _servidor?.pedirTrocaDeEmail(novo);
    _irPara(_Etapa(_passoDe(troca), envio: envio, contarEnvio: true));
    // Falhou: "Continuar" pede de novo.
    envio?.then(
      (_) {},
      onError: (_) {
        if (identical(TrocaDeEmail.aberta(_atual), troca)) {
          TrocaDeEmail.encerrar();
        }
      },
    );
  }

  _Passo _passoDe(TrocaDeEmail t) =>
      t.falta == t.para ? _Passo.codigoNovo : _Passo.codigoAtual;

  // ---- Passos 2 e 3

  Future<void> _conferir(String destino, String codigo) async {
    final servidor = _servidor;
    final mudou = servidor == null
        ? destino == _novo
        : await servidor.confirmarTrocaDeEmail(destino, codigo);
    if (mudou) {
      TrocaDeEmail.encerrar();
      // Já vale no servidor, mesmo que a pessoa feche a folha agora.
      conta.definirEmail(_novo);
    } else {
      TrocaDeEmail.aberta(_atual)
        ?..falta = _novo
        ..enviouOutro();
    }
  }

  Future<bool> _confirmou(_Etapa etapa) async {
    // Voltou durante o brilho: fica onde está.
    if (!identical(etapa, _etapa)) return true;
    if (conta.email != _atual) {
      Navigator.of(context).pop();
      return true;
    }
    if (etapa.passo == _Passo.codigoNovo) {
      _venceu();
      return true;
    }
    _irPara(_Etapa(_Passo.codigoNovo, contarEnvio: true));
    return true;
  }

  Future<void> _reenviar(_Passo passo) async {
    final servidor = _servidor;
    if (servidor == null) return;
    // O do novo só existe depois que o atual foi conferido.
    if (_atual != null && passo == _Passo.codigoNovo) {
      await servidor.reenviarCodigoDaTroca();
    } else {
      await servidor.pedirTrocaDeEmail(_novo);
    }
    TrocaDeEmail.aberta(_atual)?.enviouOutro();
  }

  void _venceu() {
    TrocaDeEmail.encerrar();
    _voltarAoEmail(
      erro: 'O código venceu. Toque em Continuar para receber outro.',
    );
  }

  bool _recusouReenvio(ErroLogin e) {
    if (e.mensagem != mensagensDoServidor['troca_vencida']) return false;
    _venceu();
    return true;
  }

  // ---- Tela

  @override
  Widget build(BuildContext context) {
    final saindo = _saindo;
    return PopScope(
      canPop: _etapa.passo == _Passo.email,
      onPopInvokedWithResult: (saiu, _) {
        if (!saiu) _voltarAoEmail();
      },
      // No grupo do campo: tocar em "Colar" no menu dele não é tocar fora.
      child: TapRegion(
        groupId: EditableText,
        onTapOutside: (_) => _tocouFora(),
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: TatuMedidas.topoAlca),
                const AlcaFolha(),
                const SizedBox(height: TatuMedidas.ateBarraFolha),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: TatuMedidas.margemCadastro,
                  ),
                  child: BarraPassos(
                    passo: switch (_etapa.passo) {
                      _Passo.email => 1,
                      _Passo.codigoAtual => 2,
                      _Passo.codigoNovo => _total,
                    },
                    total: _total,
                    duracao: CaixasCodigo.anima(context)
                        ? _troca
                        : Duration.zero,
                  ),
                ),
                Flexible(
                  // Em tela baixa rola; o de baixo (botão, caixas) aparece
                  // primeiro, nunca atrás do teclado.
                  child: SingleChildScrollView(
                    reverse: true,
                    padding: const EdgeInsets.fromLTRB(
                      TatuMedidas.margemCadastro,
                      TatuMedidas.ateTituloFolha,
                      TatuMedidas.margemCadastro,
                      0,
                    ),
                    child: Stack(
                      clipBehavior: Clip.none,
                      fit: StackFit.passthrough,
                      children: [
                        if (saindo != null)
                          Positioned(
                            key: ObjectKey(saindo),
                            left: 0,
                            right: 0,
                            top: 0,
                            child: _movendo(saindo, saida: true),
                          ),
                        Positioned(
                          key: ObjectKey(_etapa),
                          child: _movendo(_etapa, saida: false),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// O que sai anda para a esquerda e some; o que entra vem da direita.
  Widget _movendo(_Etapa etapa, {required bool saida}) => IgnorePointer(
    ignoring: saida,
    child: ExcludeSemantics(
      excluding: saida,
      child: AnimatedBuilder(
        animation: _mov,
        builder: (context, filho) {
          final p = (saida ? _sai : _entra).transform(_mov.value);
          return Opacity(
            opacity: saida ? 1 - p : p,
            alwaysIncludeSemantics: true,
            child: Transform.translate(
              offset: Offset(
                saida
                    ? -TatuMedidas.saidaPasso * p
                    : TatuMedidas.entradaPasso * (1 - p),
                0,
              ),
              child: filho,
            ),
          );
        },
        child: etapa.passo == _Passo.email
            ? _passoEmail()
            : _passoCodigo(etapa),
      ),
    ),
  );

  Widget _titulo(String texto) => Semantics(
    header: true,
    liveRegion: true,
    child: Text(texto, style: TatuTexto.tituloPasso),
  );

  Widget _passoEmail() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _titulo(
        _atual == null ? 'Qual é o seu e-mail?' : 'Qual é o novo e-mail?',
      ),
      const SizedBox(height: TatuMedidas.ateCampoFolha),
      TatuField(
        tipo: CampoTexto.email,
        label: _atual == null ? 'E-mail' : 'Novo e-mail',
        hintText: 'nome@email.com',
        controller: _campo,
        focusNode: _focoCampo,
        autofocus: true,
        comErro: _erroNoCampo,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.email],
        onChanged: _digitou,
        // "OK" do teclado não o fecha.
        onEditingComplete: _continuar,
      ),
      _ajuda(),
      ListenableBuilder(
        listenable: _campo,
        builder: (context, _) => FilledButton(
          onPressed: _novo.isEmpty ? null : _continuar,
          child: const Text('Continuar'),
        ),
      ),
      const SizedBox(height: TatuMedidas.base),
    ],
  );

  /// O texto embaixo do campo. O espaço fica reservado: o botão não pula.
  Widget _ajuda() {
    final sugestao = _sugestao;
    final erro = _erro;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: TatuMedidas.ajudaCampo),
      child: sugestao == null && erro == null
          ? null
          : Semantics(
              liveRegion: true,
              button: sugestao != null,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: sugestao == null ? null : _corrigir,
                child: Padding(
                  padding: const EdgeInsets.only(
                    top: TatuMedidas.tituloSecao,
                    bottom: TatuMedidas.entreItens,
                  ),
                  child: sugestao == null
                      ? Text(
                          erro!,
                          style: TatuTexto.ajudaCampo.copyWith(
                            color: TatuColors.dangerTexto,
                          ),
                        )
                      : Text.rich(
                          TextSpan(
                            text: 'Você quis dizer ',
                            children: [
                              TextSpan(
                                text: sugestao,
                                style: const TextStyle(
                                  color: TatuColors.verified,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const TextSpan(text: '?'),
                            ],
                          ),
                          style: TatuTexto.ajudaCampo,
                        ),
                ),
              ),
            ),
    );
  }

  Widget _passoCodigo(_Etapa etapa) {
    final doNovo = etapa.passo == _Passo.codigoNovo;
    final destino = doNovo ? _novo : _atual!;
    final servidor = _servidor;
    return DigitarCodigo(
      destino: destino,
      porEmail: true,
      naFolha: true,
      // Depois do código do atual vem o do novo: o teclado fica.
      fechaTeclado: doNovo,
      contarEnvio: etapa.contarEnvio,
      envio: etapa.envio,
      aoFalharEnvio: (e) => _voltarAoEmail(
        erro: e.mensagem,
        noCampo: e is! ErroSemConexao && e is! ErroServidor && e is! ErroLimite,
      ),
      conferir: (codigo) => _conferir(destino, codigo),
      mandarDeNovo: servidor == null ? null : () => _reenviar(etapa.passo),
      aoRecusarReenvio: _recusouReenvio,
      aoConfirmar: () => _confirmou(etapa),
      textoFalha: 'Não deu para conferir. ',
      builder: (context, caixas, linha, pilula) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _titulo(
            !doNovo
                ? 'Confirme que é você'
                : _atual == null
                ? 'Confirme o e-mail'
                : 'Confirme o novo e-mail',
          ),
          const SizedBox(height: TatuMedidas.tituloSecao),
          DestinoCodigo(
            texto: !doNovo
                ? 'Enviamos um código para o e-mail atual'
                : _atual == null
                ? 'Enviamos um código para'
                : 'Enviamos outro código para',
            destino: destino,
            ateCaixas: TatuMedidas.entreSecoes,
            onTrocar: doNovo ? _voltarAoEmail : null,
          ),
          caixas,
          linha,
          if (pilula != null) Center(child: pilula),
          SizedBox(
            height: pilula == null
                ? TatuMedidas.baseCodigoFolha
                : TatuMedidas.basePilulaFolha,
          ),
        ],
      ),
    );
  }
}
