import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import 'esqueleto.dart' show Brilho;

/// Como as caixas do código estão (RN-371).
enum EstadoCaixas {
  digitando,

  /// Números cheios, sem cursor: conferindo, sem internet.
  parado,

  /// O servidor aceitou: o brilho passa uma vez, sem mudar de cor.
  certo,

  /// Vermelhas e tremendo.
  errado,

  /// 5 códigos errados (tela L2).
  apagado,
}

/// As 6 caixas do código, 3 + 3, na largura toda. Só desenho: quem recebe o
/// teclado é o campo escondido da `CodigoPage`.
class CaixasCodigo extends StatefulWidget {
  const CaixasCodigo({
    super.key,
    required this.texto,
    required this.estado,
    this.comFoco = false,
    this.pulsar = false,
    this.sumindo = false,
  });

  static const tamanho = 6;

  final String texto;
  final EstadoCaixas estado;

  /// Mostra a caixa da vez e o cursor.
  final bool comFoco;

  /// O servidor está demorando: os números pulsam de leve.
  final bool pulsar;

  /// Os números do código errado somem antes de limpar.
  final bool sumindo;

  /// Sem movimento: testes e "reduzir movimento" do celular.
  static bool anima(BuildContext context) =>
      Brilho.animar && !MediaQuery.disableAnimationsOf(context);

  @override
  State<CaixasCodigo> createState() => _CaixasCodigoState();
}

class _CaixasCodigoState extends State<CaixasCodigo>
    with TickerProviderStateMixin {
  static const _pisca = (
    Duration(milliseconds: 560),
    Duration(milliseconds: 500),
  );

  late final _tremida = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final _pulso = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 840),
  );

  /// O brilho entra e sai em volta das caixas sem recomeçar as animações.
  final _fileira = GlobalKey();

  Timer? _piscar;
  bool _aceso = true;
  bool _anima = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _anima = CaixasCodigo.anima(context);
    _acenderCursor();
  }

  @override
  void didUpdateWidget(CaixasCodigo antes) {
    super.didUpdateWidget(antes);
    if (widget.estado == EstadoCaixas.errado &&
        antes.estado != EstadoCaixas.errado &&
        _anima) {
      _tremida.forward(from: 0);
    }
    if (widget.pulsar && _anima) {
      if (!_pulso.isAnimating) _pulso.repeat();
    } else if (_pulso.isAnimating || _pulso.value != 0) {
      _pulso.reset();
    }
    if (antes.texto != widget.texto ||
        antes.comFoco != widget.comFoco ||
        antes.estado != widget.estado) {
      _acenderCursor();
    }
  }

  /// Quem digita vê o cursor aceso; depois ele volta a piscar.
  void _acenderCursor() {
    _piscar?.cancel();
    _aceso = true;
    if (!_anima || !widget.comFoco) return;
    void trocar() {
      _piscar = Timer(_aceso ? _pisca.$1 : _pisca.$2, () {
        if (!mounted) return;
        setState(() => _aceso = !_aceso);
        trocar();
      });
    }

    trocar();
  }

  @override
  void dispose() {
    _piscar?.cancel();
    _tremida.dispose();
    _pulso.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fileira = KeyedSubtree(
      key: _fileira,
      child: Row(
        children: [
          for (var i = 0; i < CaixasCodigo.tamanho; i++) ...[
            if (i > 0)
              SizedBox(
                width: i == CaixasCodigo.tamanho ~/ 2
                    ? TatuMedidas.vaoMeioCodigo
                    : TatuMedidas.vaoCodigo,
              ),
            Expanded(child: _caixa(i)),
          ],
        ],
      ),
    );
    return AnimatedBuilder(
      animation: _tremida,
      builder: (context, filho) {
        final p = _tremida.value;
        return Transform.translate(
          offset: Offset(math.sin(p * 7 * math.pi) * 9 * (1 - p), 0),
          child: filho,
        );
      },
      // A faixa já nasce encostada na 1ª caixa, na velocidade de sempre.
      child: widget.estado == EstadoCaixas.certo && _anima
          ? Brilho(vezes: 1, inicio: 0.26, forca: 0.92, child: fileira)
          : fileira,
    );
  }

  Widget _caixa(int i) {
    final texto = widget.texto;
    final errado = widget.estado == EstadoCaixas.errado;
    final apagado = widget.estado == EstadoCaixas.apagado;
    final daVez =
        widget.comFoco &&
        widget.estado == EstadoCaixas.digitando &&
        i == texto.length;
    return AnimatedContainer(
      duration: _anima && errado
          ? const Duration(milliseconds: 120)
          : Duration.zero,
      height: TatuMedidas.alturaCampo,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: errado
            ? TatuColors.dangerSoft
            : apagado
            ? TatuColors.codigoApagado
            : TatuColors.fill,
        borderRadius: BorderRadius.circular(TatuMedidas.raioCodigo),
        border: Border.all(
          color: errado
              ? TatuColors.danger
              : daVez
              ? TatuColors.action
              : Colors.transparent,
          width: 2,
        ),
      ),
      child: daVez
          ? Opacity(
              opacity: _aceso ? 1 : 0,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  color: TatuColors.textPrimary,
                  borderRadius: BorderRadius.all(Radius.circular(1)),
                ),
                child: SizedBox(
                  width: TatuMedidas.larguraCursorCodigo,
                  height: TatuMedidas.alturaCursorCodigo,
                ),
              ),
            )
          : i < texto.length
          ? _numero(
              i,
              errado
                  ? TatuColors.dangerTexto
                  : apagado
                  ? TatuColors.textoTerciario
                  : TatuColors.textPrimary,
            )
          : null,
    );
  }

  Widget _numero(int i, Color cor) => AnimatedOpacity(
    opacity: widget.sumindo ? 0 : 1,
    duration: _anima ? const Duration(milliseconds: 160) : Duration.zero,
    child: TweenAnimationBuilder<double>(
      key: ValueKey('$i${widget.texto[i]}'),
      tween: Tween(begin: 0, end: 1),
      duration: _anima ? const Duration(milliseconds: 140) : Duration.zero,
      curve: Curves.easeOutCubic,
      builder: (context, t, filho) => Opacity(
        opacity: t,
        child: Transform.scale(scale: lerpDouble(0.6, 1, t), child: filho),
      ),
      child: AnimatedBuilder(
        animation: _pulso,
        builder: (context, _) {
          // Cada número começa 67 ms depois do anterior.
          final fase = _pulso.value - i * 67 / 840;
          final onda = widget.pulsar && _anima
              ? (1 - math.cos(2 * math.pi * fase)) / 2
              : 0.0;
          return Text(
            widget.texto[i],
            style: TatuTexto.numeroCodigo.copyWith(
              color: Color.lerp(cor, TatuColors.codigoPulso, onda),
            ),
          );
        },
      ),
    ),
  );
}
