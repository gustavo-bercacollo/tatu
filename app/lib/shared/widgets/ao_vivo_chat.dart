import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import '../../data/ao_vivo.dart';
import 'esqueleto.dart' show Brilho;

/// RN-372: um risquinho = enviada; dois = chegou; dois azuis = lida.
class Risquinho extends StatelessWidget {
  const Risquinho(
    this.estado, {
    super.key,
    required this.cor,
    this.corLida = TatuColors.risquinhoLida,
    this.tamanho = TatuMedidas.risquinho,
  });

  final EstadoEnvio estado;

  /// Enviada e chegou.
  final Color cor;
  final Color corLida;
  final double tamanho;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(tamanho),
    painter: _TracoRisquinho(
      dois: estado != EstadoEnvio.enviada,
      cor: estado == EstadoEnvio.lida ? corLida : cor,
    ),
  );
}

/// `check` e `checks` do Tabler, com o traço de 2,2 das telas.
class _TracoRisquinho extends CustomPainter {
  const _TracoRisquinho({required this.dois, required this.cor});

  final bool dois;
  final Color cor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final traco = Paint()
      ..color = cor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final p = Path();
    if (dois) {
      p
        ..moveTo(7, 12)
        ..lineTo(12, 17)
        ..lineTo(22, 7)
        ..moveTo(2, 12)
        ..lineTo(7, 17)
        ..moveTo(12, 12)
        ..lineTo(17, 7);
    } else {
      p
        ..moveTo(5, 12)
        ..lineTo(10, 17)
        ..lineTo(20, 7);
    }
    canvas.drawPath(p, traco);
  }

  @override
  bool shouldRepaint(_TracoRisquinho antes) =>
      antes.dois != dois || antes.cor != cor;
}

/// "14:31 ✓✓": a hora e, nas minhas mensagens, o risquinho.
class HoraDaMensagem extends StatelessWidget {
  const HoraDaMensagem(
    this.hora, {
    super.key,
    this.estado,
    required this.cor,
    this.corLida = TatuColors.risquinhoLida,
  });

  final String hora;

  /// Nulo = só a hora.
  final EstadoEnvio? estado;
  final Color cor;
  final Color corLida;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(hora, maxLines: 1, style: TatuTexto.horaBalao.copyWith(color: cor)),
      if (estado case final e?) ...[
        const SizedBox(width: 3),
        Risquinho(e, cor: cor, corLida: corLida),
      ],
    ],
  );
}

/// O texto do balão com a hora na última linha, à direita; se não couber,
/// ela ganha uma linha só dela.
class TextoComHora extends MultiChildRenderObjectWidget {
  TextoComHora({super.key, required Widget texto, required Widget hora})
    : super(children: [texto, hora]);

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderComHora();
}

class _Parte extends ContainerBoxParentData<RenderBox> {}

class _RenderComHora extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _Parte>,
        RenderBoxContainerDefaultsMixin<RenderBox, _Parte> {
  static const _vao = 9.0;

  /// A hora fica um pouco abaixo da linha do texto, como nas telas.
  static const _abaixo = 2.0;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Parte) child.parentData = _Parte();
  }

  static RenderParagraph? _paragrafo(RenderObject r) {
    if (r is RenderParagraph) return r;
    RenderParagraph? achou;
    r.visitChildren((c) => achou ??= _paragrafo(c));
    return achou;
  }

  @override
  void performLayout() {
    final texto = firstChild!;
    final hora = lastChild!;
    final livre = constraints.loosen();
    hora.layout(livre, parentUsesSize: true);
    texto.layout(livre, parentUsesSize: true);
    final h = hora.size;
    final t = texto.size;

    // Onde a última linha do texto termina.
    var fim = t.width;
    if (_paragrafo(texto) case final p?) {
      final caixas = p.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: p.text.toPlainText().length),
      );
      if (caixas.isNotEmpty) {
        final base = caixas.map((c) => c.bottom).reduce(math.max);
        fim = caixas
            .where((c) => c.bottom > base - t.height * 0.01 - 4)
            .map((c) => c.right)
            .reduce(math.max);
      }
    }
    final cabe = fim + _vao + h.width <= constraints.maxWidth;
    final largura = math.max(t.width, cabe ? fim + _vao + h.width : h.width);
    final altura = cabe ? math.max(t.height, h.height) : t.height + h.height;
    size = constraints.constrain(Size(largura, altura));
    (texto.parentData! as _Parte).offset = Offset.zero;
    (hora.parentData! as _Parte).offset = Offset(
      size.width - h.width,
      size.height - h.height + _abaixo,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

bool _mexe(BuildContext context) =>
    Brilho.animar && !MediaQuery.disableAnimationsOf(context);

/// RN-372: três pontinhos no fim da conversa enquanto a outra pessoa
/// escreve. Com "reduzir movimento", não pulam: acendem um depois do outro,
/// no mesmo ritmo. Só nos testes ficam parados ([Brilho.animar]).
class BalaoDigitando extends StatefulWidget {
  const BalaoDigitando({super.key, required this.nome});

  /// Para o leitor de tela: "Luiza está digitando".
  final String nome;

  /// Um ciclo; cada ponto sobe e desce em [_salto], um depois do outro.
  static const ciclo = Duration(milliseconds: 1200);
  static const _salto = 520;
  static const _atraso = 160;

  /// Com "reduzir movimento": o ponto apagado.
  static const _apagado = 0.35;

  @override
  State<BalaoDigitando> createState() => _BalaoDigitandoState();
}

class _BalaoDigitandoState extends State<BalaoDigitando>
    with SingleTickerProviderStateMixin {
  late final _controle = AnimationController(
    vsync: this,
    duration: BalaoDigitando.ciclo,
    // O ritmo é o mesmo com as animações do aparelho desligadas.
    animationBehavior: AnimationBehavior.preserve,
  );
  bool _pula = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pula = !MediaQuery.disableAnimationsOf(context);
    if (Brilho.animar && !_controle.isAnimating) _controle.repeat();
  }

  @override
  void dispose() {
    _controle.dispose();
    super.dispose();
  }

  double _opacidade(int ponto) {
    if (!_controle.isAnimating) return 1;
    final base = _pula ? 0.5 : BalaoDigitando._apagado;
    return base + (1 - base) * _altura(ponto);
  }

  /// 0 = embaixo (ou apagado); 1 = no alto (ou aceso).
  double _altura(int ponto) {
    final ms =
        _controle.value * BalaoDigitando.ciclo.inMilliseconds -
        ponto * BalaoDigitando._atraso;
    if (ms < 0 || ms > BalaoDigitando._salto) return 0;
    return math.sin(math.pi * ms / BalaoDigitando._salto);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${widget.nome} está digitando',
    liveRegion: true,
    child: Align(
      alignment: Alignment.centerLeft,
      child: _Entrada(
        ligada: true,
        de: 0.85,
        duracao: const Duration(milliseconds: 200),
        child: Container(
          width: TatuMedidas.larguraDigitando,
          height: TatuMedidas.alturaDigitando,
          decoration: BoxDecoration(
            color: TatuColors.fill,
            borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
          ),
          child: AnimatedBuilder(
            animation: _controle,
            builder: (context, _) => Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: TatuMedidas.vaoDigitando,
              children: [
                for (var i = 0; i < 3; i++)
                  Transform.translate(
                    offset: Offset(0, _pula ? -6 * _altura(i) : 0),
                    child: Container(
                      width: TatuMedidas.pontoDigitando,
                      height: TatuMedidas.pontoDigitando,
                      decoration: BoxDecoration(
                        color: TatuColors.textSecondary.withValues(
                          alpha: _opacidade(i),
                        ),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// A mensagem que chegou ocupa o lugar dos pontinhos.
class OcupaOLugar extends StatelessWidget {
  const OcupaOLugar({super.key, required this.agora, required this.child});

  /// Só vale quando a mensagem aparece pela primeira vez.
  final bool agora;
  final Widget child;

  @override
  Widget build(BuildContext context) => _Entrada(
    ligada: agora,
    de: 0.92,
    duracao: const Duration(milliseconds: 220),
    child: child,
  );
}

/// Cresce de [de] até o tamanho normal, uma vez, a partir da esquerda.
class _Entrada extends StatefulWidget {
  const _Entrada({
    required this.ligada,
    required this.de,
    required this.duracao,
    required this.child,
  });

  final bool ligada;
  final double de;
  final Duration duracao;
  final Widget child;

  @override
  State<_Entrada> createState() => _EntradaState();
}

class _EntradaState extends State<_Entrada>
    with SingleTickerProviderStateMixin {
  late final _controle = AnimationController(
    vsync: this,
    duration: widget.duracao,
    value: 1,
  );
  bool _comecou = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_comecou) return;
    _comecou = true;
    if (widget.ligada && _mexe(context)) _controle.forward(from: 0);
  }

  @override
  void dispose() {
    _controle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _controle,
    child: ScaleTransition(
      alignment: Alignment.bottomLeft,
      scale: Tween(
        begin: widget.de,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeOut)).animate(_controle),
      child: widget.child,
    ),
  );
}

/// RN-372: a tela de conversa do cliente e do profissional avisa quando eu
/// escrevo e marca como lida só o que está mesmo na tela: na frente das
/// outras telas e com o app aberto.
class AcompanhaConversa extends StatefulWidget {
  const AcompanhaConversa({
    super.key,
    required this.canal,
    required this.souCliente,
    required this.campo,
    required this.onLer,
    required this.child,
  });

  /// O número da conversa no servidor (pode chegar depois).
  final String? Function() canal;
  final bool souCliente;
  final TextEditingController campo;

  /// A conversa ficou à vista: marca como lida.
  final VoidCallback onLer;
  final Widget child;

  @override
  State<AcompanhaConversa> createState() => _AcompanhaConversaState();
}

class _AcompanhaConversaState extends State<AcompanhaConversa> {
  late String _texto = widget.campo.text;
  bool _vista = false;

  @override
  void initState() {
    super.initState();
    widget.campo.addListener(_mudouTexto);
    aoVivo.addListener(_conferir);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Muda também quando outra tela abre por cima ou fecha.
    ModalRoute.isCurrentOf(context);
    WidgetsBinding.instance.addPostFrameCallback((_) => _conferir());
  }

  void _conferir() {
    if (!mounted) return;
    final vista =
        !aoVivo.segundoPlano && ModalRoute.of(context)?.isCurrent == true;
    if (vista == _vista) return;
    _vista = vista;
    if (vista) widget.onLer();
    aoVivo.telaMudou();
  }

  void _mudouTexto() {
    final t = widget.campo.text;
    if (t == _texto) return; // Só o cursor andou.
    _texto = t;
    if (t.trim().isEmpty) {
      aoVivo.pareiDeEscrever(widget.canal());
    } else {
      aoVivo.escrevi(widget.canal(), souCliente: widget.souCliente);
    }
  }

  @override
  void dispose() {
    widget.campo.removeListener(_mudouTexto);
    aoVivo
      ..removeListener(_conferir)
      ..pareiDeEscrever(widget.canal())
      ..telaMudou();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
