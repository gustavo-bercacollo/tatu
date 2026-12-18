import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import '../../data/aviso_mensagem.dart';
import 'avatar_iniciais.dart';

/// #278: com o app aberto em outra tela, a mensagem que chega aparece no
/// topo (foto, nome e texto). Tocar abre a conversa; arrastar para cima
/// fecha. Envolve o app inteiro em `TatuApp`.
class ComAvisoMensagem extends StatefulWidget {
  const ComAvisoMensagem({
    super.key,
    required this.child,
    required this.aoAbrir,
  });

  final Widget child;
  final void Function(MensagemChegou m) aoAbrir;

  static Duration duracao = const Duration(seconds: 5);

  @override
  State<ComAvisoMensagem> createState() => _ComAvisoMensagemState();
}

class _ComAvisoMensagemState extends State<ComAvisoMensagem> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    avisoMensagem.addListener(_mudou);
  }

  @override
  void dispose() {
    avisoMensagem.removeListener(_mudou);
    _timer?.cancel();
    super.dispose();
  }

  void _mudou() {
    _timer?.cancel();
    if (avisoMensagem.atual != null) {
      _timer = Timer(ComAvisoMensagem.duracao, avisoMensagem.fechar);
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final m = avisoMensagem.atual;
    return Stack(
      children: [
        widget.child,
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            transitionBuilder: (filho, anim) => SlideTransition(
              position: Tween(
                begin: const Offset(0, -1),
                end: Offset.zero,
              ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOut)),
              child: filho,
            ),
            child: m == null
                ? const SizedBox(width: double.infinity)
                : _Cartao(
                    key: ValueKey(m.pedido ?? m.nome),
                    mensagem: m,
                    onTap: () {
                      avisoMensagem.fechar();
                      widget.aoAbrir(m);
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

class _Cartao extends StatelessWidget {
  const _Cartao({super.key, required this.mensagem, required this.onTap});

  final MensagemChegou mensagem;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: TatuMedidas.larguraMax),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            TatuMedidas.entreItens,
            TatuMedidas.entreItens,
            TatuMedidas.entreItens,
            TatuMedidas.base,
          ),
          child: Semantics(
            button: true,
            liveRegion: true,
            label: 'Mensagem de ${mensagem.nome}: ${mensagem.texto}',
            excludeSemantics: true,
            onTap: onTap,
            child: GestureDetector(
              onTap: onTap,
              onVerticalDragEnd: (d) {
                if ((d.primaryVelocity ?? 0) < 0) avisoMensagem.fechar();
              },
              child: Material(
                type: MaterialType.transparency,
                child: Container(
                  padding: const EdgeInsets.all(TatuMedidas.entreItens),
                  decoration: BoxDecoration(
                    color: TatuColors.bg,
                    borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
                    boxShadow: const [
                      BoxShadow(
                        color: TatuColors.sombra,
                        blurRadius: 16,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      AvatarIniciais(
                        nome: mensagem.nome,
                        foto: mensagem.foto,
                        tamanho: 40,
                      ),
                      const SizedBox(width: TatuMedidas.entreItens),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              mensagem.nome,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TatuTexto.corpo.copyWith(
                                fontWeight: FontWeight.w600,
                                color: TatuColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              mensagem.texto,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TatuTexto.detalhe,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
