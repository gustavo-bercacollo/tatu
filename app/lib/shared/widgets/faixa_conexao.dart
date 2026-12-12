import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../data/conexao.dart';

/// Issue #166, RN-355 (5): faixa vermelha no topo de todas as telas quando
/// não há internet. Empurra a tela para baixo, sem cobrir nada.
class ComFaixaConexao extends StatelessWidget {
  const ComFaixaConexao({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: conexao,
    builder: (context, _) {
      final mostrar = conexao.mostrarFaixa;
      final mq = MediaQuery.of(context);
      // A hora e os ícones do celular: brancos na faixa, pretos sem ela (uma
      // tela que pede outra cor continua valendo).
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: mostrar ? _iconesBrancos : _iconesPretos,
        child: Column(
          children: [
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.bottomCenter,
              child: mostrar
                  ? const _Faixa()
                  : const SizedBox(width: double.infinity),
            ),
            Expanded(
              // A faixa já ocupa o espaço da barra do celular.
              child: MediaQuery(
                data: mostrar ? mq.removePadding(removeTop: true) : mq,
                child: child,
              ),
            ),
          ],
        ),
      );
    },
  );
}

const _iconesBrancos = SystemUiOverlayStyle(
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
);
const _iconesPretos = SystemUiOverlayStyle(
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
);

class _Faixa extends StatelessWidget {
  const _Faixa();

  @override
  Widget build(BuildContext context) => Material(
    color: TatuColors.dangerTexto,
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.only(left: TatuMedidas.margem, right: 4),
        child: Row(
          children: [
            const Icon(
              TablerIcons.wifi_off,
              size: 20,
              color: TatuColors.onAction,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: const Text(
                  'Sem internet. Verifique sua conexão.',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: TatuColors.onAction,
                  ),
                ),
              ),
            ),
            // Sem dica flutuante: a faixa fica fora do Navigator.
            Semantics(
              label: 'Fechar aviso',
              child: IconButton(
                onPressed: conexao.fechar,
                icon: const Icon(
                  TablerIcons.x,
                  size: 20,
                  color: TatuColors.onAction,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
