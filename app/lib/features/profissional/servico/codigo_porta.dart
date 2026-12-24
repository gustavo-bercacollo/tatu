import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_theme.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/atendimento_profissional.dart';
import '../../../data/codigo_porta.dart';
import '../../../data/deslocamento.dart' show minSeg;
import '../../../data/limites.dart';
import '../../../data/prazos.dart';
import '../../../data/servico_profissional.dart';
import '../../../shared/widgets/aviso_topo.dart';
import '../../../shared/widgets/mapa_falso.dart';
import '../../cliente/ajuda/abrir_ajuda.dart';
import '../../../shared/widgets/mapa_ruas.dart';
import '../../../shared/widgets/avatar_iniciais.dart';
import '../../../data/conversas_profissional.dart';

import 'package:pointer_interceptor/pointer_interceptor.dart';

/// RN-80/RN-253: a espera pelo cliente, contada por quem abre a tela.
/// [voltarEm] preenchido = longe do endereço (o tempo parou).
typedef EsperaNaPorta = ({Duration restante, Duration? voltarEm});

/// na-porta D1–D5 · RN-39/RN-167: depois do "Cheguei", o profissional pede o
/// código ao cliente e digita. Certo: o serviço começa sozinho
/// ([onIniciou]). Errado: caixas em vermelho e as tentativas que
/// restam; 3 erros bloqueiam e oferecem o suporte. #422: a espera
/// (RN-80, [espera]), a mensagem e a ligação ficam nesta mesma tela.
class DigitarCodigoView extends StatefulWidget {
  const DigitarCodigoView({
    super.key,
    required this.servico,
    required this.espera,
    required this.onIniciou,
    required this.onNaoApareceu,
    required this.onMensagem,
    required this.onLigar,
  });

  final ServicoAceito servico;
  final EsperaNaPorta espera;
  final ValueChanged<DateTime> onIniciou;

  /// RN-81: "Cliente não apareceu".
  final VoidCallback onNaoApareceu;
  final VoidCallback onMensagem;
  final VoidCallback onLigar;

  @override
  State<DigitarCodigoView> createState() => _DigitarCodigoViewState();
}

class _DigitarCodigoViewState extends State<DigitarCodigoView> {
  String _digitos = '';
  bool _errou = false;

  /// Esperando a resposta do servidor (não aceita outra tecla).
  bool _conferindo = false;

  ConferenciaCodigo? get _conferencia => atendimentoProfissional.codigo;
  bool get _bloqueado => _conferencia?.bloqueado ?? false;

  void _tecla(String d) {
    if (_bloqueado || _conferindo) return;
    setState(() {
      // Depois de um erro, o próximo dígito começa de novo.
      if (_errou) {
        _digitos = '';
        _errou = false;
      }
      if (_digitos.length < RegrasCodigo.digitos) _digitos += d;
    });
    if (_digitos.length == RegrasCodigo.digitos) _conferir();
  }

  /// Quanto do mapa a folha cobre.
  double _folha = 0;

  void _apagar() {
    if (_bloqueado || _conferindo || _digitos.isEmpty) return;
    setState(() {
      _errou = false;
      _digitos = _digitos.substring(0, _digitos.length - 1);
    });
  }

  void _conferir() {
    final a = atendimentoProfissional;
    // Protótipo: tela aberta direto (testes).
    if (a.codigo == null) {
      a
        ..irAteCliente(widget.servico)
        ..chegou();
    }
    final servidor = codigoNoServidor;
    if (servidor != null) {
      _conferirNoServidor(servidor).ignore();
      return;
    }
    final agora = DateTime.now();
    final r = a.digitarCodigo(_digitos, agora: agora);
    if (r == ResultadoCodigo.certo) {
      widget.onIniciou(agora);
      return;
    }
    setState(() => _errou = true);
  }

  /// RN-39/RN-167: no app de verdade quem confere é o servidor.
  Future<void> _conferirNoServidor(
    Future<ResultadoCodigo?> Function(String) servidor,
  ) async {
    setState(() => _conferindo = true);
    final r = await servidor(_digitos);
    if (!mounted) return;
    setState(() => _conferindo = false);
    if (r == null) {
      setState(() => _digitos = '');
      mostrarAvisoTopo(
        context,
        tipo: TipoAvisoTopo.erro,
        titulo: 'Sem conexão',
        texto: 'O código não foi conferido. Tente de novo.',
      );
      return;
    }
    final agora = DateTime.now();
    atendimentoProfissional.resultadoCodigo(r, agora: agora);
    if (r == ResultadoCodigo.certo) {
      widget.onIniciou(agora);
      return;
    }
    setState(() => _errou = true);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.servico;
    final nome = s.primeiroNome;
    final restam = _conferencia?.restam ?? RegrasCodigo.tentativas;
    final vermelho = _errou || _bloqueado;
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: MapaRuas(
                    base: _folha,
                    cliente: atendimentoProfissional.lugar,
                    fotoCliente: AvatarIniciais(
                      nome: s.cliente,
                      tamanho: TatuMedidas.marcadorMapa,
                      foto: conversasProfissional.fotoDe(s.cliente),
                    ),
                    desenho: const CustomPaint(
                      painter: MapaFalso(),
                      foregroundPainter: _NaPorta(),
                    ),
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      TatuMedidas.margem,
                      TatuMedidas.topo,
                      TatuMedidas.margem,
                      0,
                    ),
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: PointerInterceptor(
                        child: Semantics(
                          button: true,
                          label: 'Voltar',
                          child: Material(
                            color: TatuColors.bg,
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => Navigator.of(context).maybePop(),
                              child: const SizedBox(
                                width: 36,
                                height: 36,
                                child: Icon(TablerIcons.chevron_left, size: 20),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: PointerInterceptor(
                    child: MedirAltura(
                      aoMudar: (h) => setState(() => _folha = h),
                      child: Container(
                        constraints: const BoxConstraints(
                          maxWidth: TatuMedidas.larguraMax,
                        ),
                        decoration: const BoxDecoration(
                          color: TatuColors.bg,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(TatuMedidas.raioFolha),
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        // Tela baixa ou letra maior: esta parte rola e o
                        // teclado fica inteiro.
                        child: SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(
                            TatuMedidas.margem,
                            TatuMedidas.topo,
                            TatuMedidas.margem,
                            // Sem o teclado, a folha encosta no fim da tela.
                            TatuMedidas.entreItens +
                                (_bloqueado
                                    ? MediaQuery.paddingOf(context).bottom
                                    : 0),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _bloqueado
                                              ? 'Código bloqueado'
                                              : 'Peça o código',
                                          style: TatuTexto.tituloFolha,
                                        ),
                                        const SizedBox(height: 4),
                                        Semantics(
                                          liveRegion: _errou || _bloqueado,
                                          child: Text(
                                            _bloqueado
                                                ? 'Foram ${RegrasCodigo.tentativas} '
                                                      'códigos incorretos.'
                                                : _errou
                                                ? 'Incorreto. ${restam == 1 ? 'Resta 1 tentativa' : 'Restam $restam tentativas'}.'
                                                : 'Está no app ${s.feminino ? 'da' : 'do'} $nome.',
                                            style: TatuTexto.nota.copyWith(
                                              color: _errou && !_bloqueado
                                                  ? TatuColors.danger
                                                  : null,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _BotaoRedondo(
                                    icone: TablerIcons.message_circle,
                                    rotulo: 'Mensagem para $nome',
                                    onTap: widget.onMensagem,
                                  ),
                                  const SizedBox(width: 8),
                                  _BotaoRedondo(
                                    icone: TablerIcons.phone,
                                    rotulo: 'Ligar para $nome',
                                    onTap: widget.onLigar,
                                  ),
                                ],
                              ),
                              const SizedBox(
                                height: TatuMedidas.entreItens + 4,
                              ),
                              Row(
                                children: [
                                  for (
                                    var i = 0;
                                    i < RegrasCodigo.digitos;
                                    i++
                                  ) ...[
                                    if (i > 0) const SizedBox(width: 8),
                                    Expanded(
                                      child: _Caixa(
                                        digito: i < _digitos.length
                                            ? _digitos[i]
                                            : '',
                                        atual:
                                            !vermelho && i == _digitos.length,
                                        erro: vermelho,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: TatuMedidas.entreItens),
                              _Espera(
                                espera: widget.espera,
                                onNaoApareceu: widget.onNaoApareceu,
                              ),
                              // RN-167: bloqueado, oferece o suporte.
                              if (_bloqueado) ...[
                                const SizedBox(height: TatuMedidas.entreItens),
                                FilledButton(
                                  onPressed: () =>
                                      abrirSuporteDoChamado(context),
                                  child: const Text('Falar com o suporte'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (!_bloqueado) _Teclado(onTecla: _tecla, onApagar: _apagar),
        ],
      ),
    );
  }
}

class _Caixa extends StatelessWidget {
  const _Caixa({required this.digito, required this.atual, required this.erro});

  final String digito;
  final bool atual;
  final bool erro;

  @override
  Widget build(BuildContext context) => Container(
    height: TatuMedidas.codigoDigitarAltura,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: TatuColors.fill,
      borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
      border: erro
          ? Border.all(color: TatuColors.danger, width: 1.5)
          : atual
          ? Border.all(color: TatuColors.action, width: 1.5)
          : null,
    ),
    child: Text(digito, style: TatuTexto.digito),
  );
}

class _BotaoRedondo extends StatelessWidget {
  const _BotaoRedondo({
    required this.icone,
    required this.rotulo,
    required this.onTap,
  });

  final IconData icone;
  final String rotulo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: rotulo,
    child: Material(
      color: TatuColors.fill,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox.square(
          dimension: TatuMedidas.botaoRedondo,
          child: Icon(icone, size: 20),
        ),
      ),
    ),
  );
}

/// Embaixo das caixas: o tempo de espera (RN-80), "Você saiu do endereço"
/// (RN-253) ou, com o tempo contado, "Cliente não apareceu" (RN-81). A
/// altura é a mesma nos três, para nada sair do lugar.
class _Espera extends StatelessWidget {
  const _Espera({required this.espera, required this.onNaoApareceu});

  final EsperaNaPorta espera;
  final VoidCallback onNaoApareceu;

  @override
  Widget build(BuildContext context) {
    final voltarEm = espera.voltarEm;
    final longe = voltarEm != null;
    final acabou = !longe && espera.restante == Duration.zero;
    final passou =
        1 -
        espera.restante.inMilliseconds / Prazos.esperaCliente.inMilliseconds;
    final laranja = longe ? TatuColors.warningTexto : null;
    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 250),
      child: ConstrainedBox(
        key: ValueKey(acabou),
        constraints: const BoxConstraints(minHeight: TatuMedidas.alturaBotao),
        child: acabou
            ? SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: tatuBotaoSecundario(),
                  onPressed: onNaoApareceu,
                  child: const Text('Cliente não apareceu'),
                ),
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Letra muito grande: o tempo desce para a linha de baixo.
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      Text(
                        longe ? 'Você saiu do endereço' : 'Tempo de espera',
                        style: TatuTexto.nota.copyWith(
                          color: laranja,
                          fontWeight: longe ? FontWeight.w600 : null,
                        ),
                      ),
                      Text(
                        longe
                            ? 'Volte em ${minSeg(voltarEm)}'
                            : minSeg(espera.restante),
                        style: TatuTexto.corpo.copyWith(
                          fontWeight: longe ? FontWeight.w600 : FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: laranja ?? TatuColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: passou.clamp(0, 1).toDouble(),
                      minHeight: 5,
                      backgroundColor: TatuColors.circle,
                      color: longe ? TatuColors.warning : TatuColors.action,
                    ),
                  ),
                  if (longe) ...[
                    const SizedBox(height: 6),
                    Text(
                      'O tempo parou. Longe por '
                      '${Limites.voltarAoEndereco.inMinutes} min, o '
                      'atendimento acaba.',
                      style: TatuTexto.nota.copyWith(color: laranja),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

/// Teclado numérico do desenho (1–9, 0 e apagar).
class _Teclado extends StatelessWidget {
  const _Teclado({required this.onTecla, required this.onApagar});

  final ValueChanged<String> onTecla;
  final VoidCallback onApagar;

  @override
  Widget build(BuildContext context) {
    Widget tecla(String t) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Material(
          color: TatuColors.bg,
          borderRadius: BorderRadius.circular(TatuMedidas.raioTecla),
          child: InkWell(
            borderRadius: BorderRadius.circular(TatuMedidas.raioTecla),
            onTap: () => onTecla(t),
            child: SizedBox(
              height: TatuMedidas.teclaAltura,
              child: Center(child: Text(t, style: TatuTexto.tecla)),
            ),
          ),
        ),
      ),
    );
    return Container(
      color: TatuColors.teclado,
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            for (final linha in const [
              ['1', '2', '3'],
              ['4', '5', '6'],
              ['7', '8', '9'],
            ])
              Row(children: [for (final t in linha) tecla(t)]),
            Row(
              children: [
                const Expanded(child: SizedBox()),
                tecla('0'),
                Expanded(
                  child: Semantics(
                    button: true,
                    label: 'Apagar',
                    excludeSemantics: true,
                    child: InkWell(
                      onTap: onApagar,
                      child: const SizedBox(
                        height: TatuMedidas.teclaAltura,
                        child: Icon(TablerIcons.backspace, size: 26),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Ponto verde (você) colado no ponto preto (cliente).
class _NaPorta extends CustomPainter {
  const _NaPorta();

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 393;
    final sy = size.height / 580;
    final cliente = Offset(262 * sx, 250 * sy);
    final eu = Offset(250 * sx, 232 * sy);
    canvas.drawCircle(cliente, 13, Paint()..color = TatuColors.bg);
    canvas.drawCircle(cliente, 10, Paint()..color = TatuColors.action);
    canvas.drawCircle(eu, 10, Paint()..color = TatuColors.bg);
    canvas.drawCircle(eu, 7.5, Paint()..color = TatuColors.online);
  }

  @override
  bool shouldRepaint(_NaPorta old) => false;
}
