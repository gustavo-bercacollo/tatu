import 'package:flutter/material.dart';

import '../../core/theme/tatu_texto.dart';

/// RN-370 · Dentro da caixa da Home, quando o app abre: o oi ("Oi, Ana"; sem
/// conta, "Oi, eu sou o Tatu!" ou "Bom dia!") por 1,5 segundo, que troca para a pergunta. É só desenho: não segura o toque e o
/// leitor de tela não lê (quem fala a pergunta é o campo, embaixo).
class OiNaCaixa extends StatefulWidget {
  const OiNaCaixa({
    super.key,
    required this.oi,
    required this.pergunta,
    required this.onFim,
  });

  /// O texto pronto.
  final String oi;
  final String pergunta;

  /// A troca acabou (ou a tela saiu da frente): fica só a pergunta do campo.
  final VoidCallback onFim;

  /// Desligado nos testes, como a `BordaAnimada.girar`.
  static bool animar = true;

  /// Já abriu a Home desde que o app abriu: não mostra de novo.
  static bool jaMostrou = false;

  static const duracao = Duration(milliseconds: 2070);

  @override
  State<OiNaCaixa> createState() => _OiNaCaixaState();
}

class _OiNaCaixaState extends State<OiNaCaixa>
    with SingleTickerProviderStateMixin {
  late final _tempo = AnimationController(
    vsync: this,
    duration: OiNaCaixa.duracao,
  );

  Animation<double> _trecho(int de, int ate) {
    final total = OiNaCaixa.duracao.inMilliseconds;
    return CurvedAnimation(
      parent: _tempo,
      curve: Interval(de / total, ate / total, curve: Curves.easeOutCubic),
    );
  }

  late final _entra = _trecho(0, 300);
  late final _sai = _trecho(1500, 1750);
  late final _pergunta = _trecho(1720, 2070);

  @override
  void initState() {
    super.initState();
    _tempo.addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onFim();
    });
    _tempo.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Outra tela por cima: ao voltar, já está na pergunta.
    if (TickerMode.valuesOf(context).enabled) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onFim();
    });
  }

  @override
  void dispose() {
    _tempo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _tempo,
        builder: (context, _) => Stack(
          clipBehavior: Clip.none,
          children: [
            Transform.translate(
              offset: Offset(0, -10 * _sai.value),
              child: Opacity(
                opacity: _entra.value * (1 - _sai.value),
                child: Text(
                  widget.oi,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TatuTexto.oiCaixa,
                ),
              ),
            ),
            Transform.translate(
              offset: Offset(0, 12 * (1 - _pergunta.value)),
              child: Opacity(
                opacity: _pergunta.value,
                child: Text(widget.pergunta, style: TatuTexto.perguntaCaixa),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
