import 'package:flutter/material.dart';

import '../../data/aviso_mensagem.dart';
import 'aviso_topo.dart';

/// Envolve o app inteiro em `TatuApp`: é aqui que a pílula do topo aparece
/// (RN-374), tanto a dos avisos (`mostrarAvisoTopo`) quanto a da mensagem que
/// chega com o app aberto em outra tela (RN-360).
class ComAvisoMensagem extends StatelessWidget {
  const ComAvisoMensagem({
    super.key,
    required this.child,
    required this.aoAbrir,
  });

  final Widget child;
  final void Function(MensagemChegou m) aoAbrir;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      child,
      AreaAvisos(aoAbrir: aoAbrir),
    ],
  );
}
