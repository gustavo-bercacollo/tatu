import 'package:flutter/material.dart';

import '../../core/theme/tatu_colors.dart';
import 'esqueleto.dart' show Brilho;

/// RN-277: quanto do cadastro do profissional cada tela enche. A parte
/// inteira são as barrinhas cheias; o resto, a barrinha da vez.
abstract final class ParteCadastro {
  static const servicos = 1 / 3;
  static const regiao = 2 / 3;

  /// Especialidades, "Como você atende?" e registro.
  static const especialidades = 1.0;
  static const dados = 1.5;
  static const codigo = 2.0;
  static const selfie = 2.5;
  static const enviar = 3.0;
}

/// RN-277: as 3 barrinhas do cadastro do profissional (Serviços, Seus
/// dados e Selfie), ao lado do voltar. A da vez enche a partir de onde a
/// tela anterior parou e recua quando a pessoa volta.
class BarrinhasCadastro extends StatefulWidget {
  const BarrinhasCadastro(this.parte, {super.key});

  /// Um valor de [ParteCadastro].
  final double parte;

  static const total = 3;

  @override
  State<BarrinhasCadastro> createState() => _BarrinhasCadastroState();
}

class _BarrinhasCadastroState extends State<BarrinhasCadastro> {
  /// Onde a última tela do cadastro parou.
  static double _ultima = 0;

  late double _de = _ultima > widget.parte + 1 ? 0 : _ultima;
  bool _naFrente = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final naFrente = ModalRoute.isCurrentOf(context) ?? true;
    if (naFrente && !_naFrente) {
      // Voltou para esta tela: parte de onde a outra estava.
      if (_ultima <= widget.parte + 1) _de = _ultima;
      _ultima = widget.parte;
    }
    _naFrente = naFrente;
  }

  @override
  Widget build(BuildContext context) {
    final anima = Brilho.animar && !MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: 'Passo ${widget.parte.ceil()} de ${BarrinhasCadastro.total}',
      child: TweenAnimationBuilder<double>(
        key: ValueKey(_de),
        tween: Tween(begin: anima ? _de : widget.parte, end: widget.parte),
        duration: anima ? const Duration(milliseconds: 450) : Duration.zero,
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => Row(
          spacing: 8,
          children: [
            for (var i = 0; i < BarrinhasCadastro.total; i++)
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: Container(
                    height: 4,
                    alignment: Alignment.centerLeft,
                    color: TatuColors.fillStrong,
                    child: FractionallySizedBox(
                      widthFactor: (v - i).clamp(0.0, 1.0),
                      child: Container(
                        decoration: BoxDecoration(
                          color: TatuColors.action,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
