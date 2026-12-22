import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import '../../data/plano_fixo.dart' show diaMes;
import '../../data/retorno.dart';

/// Foto de prova com a data em cima ("24 nov").
class MiniaturaProva extends StatelessWidget {
  const MiniaturaProva({super.key, required this.foto, this.pequena = false});

  final FotoProva foto;

  /// Para dentro do cartão do chat (sem data).
  final bool pequena;

  @override
  Widget build(BuildContext context) {
    final lado = pequena ? 36.0 : TatuMedidas.quadradoFoto;
    final img = foto.imagem;
    return Semantics(
      label: 'Foto de ${diaMes(foto.tiradaEm)}',
      child: Container(
        width: pequena ? 48 : lado,
        height: lado,
        decoration: BoxDecoration(
          color: TatuColors.fill,
          borderRadius: BorderRadius.circular(
            pequena ? 8 : TatuMedidas.raioCampo,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (img != null)
              Image.memory(img, fit: BoxFit.cover)
            else
              Icon(
                TablerIcons.photo,
                size: pequena ? 18 : 24,
                color: TatuColors.textSecondary,
              ),
            if (!pequena)
              Positioned(
                left: 6,
                right: 6,
                bottom: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 1),
                  decoration: BoxDecoration(
                    color: TatuColors.textSecondary,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    diaMes(foto.tiradaEm),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: TatuColors.onAction,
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

/// RN-198: "Pedir revisão" de uma decisão tomada só pelo sistema. Vale
/// por 7 dias; depois de pedir, mostra até quando uma pessoa responde.
/// A decisão da mediação (RN-191) é de uma pessoa e não usa isto.
class PedirRevisao extends StatelessWidget {
  const PedirRevisao({
    super.key,
    required this.decisao,
    required this.quem,
    required this.decididoEm,
    this.servico,
    this.texto = 'Não foi isso? Pedir revisão',
  });

  final DecisaoAutomatica decisao;

  /// Quem pede (nome da conta).
  final String quem;
  final DateTime decididoEm;
  final String? servico;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: provasServico,
      builder: (context, _) {
        final pedido = provasServico.revisaoDe(quem, decisao, servico);
        if (pedido != null) {
          return Text(
            'Revisão pedida · uma pessoa do Tatu responde até '
            '${dataCurta(pedido.respostaAte)}',
            style: TatuTexto.nota,
          );
        }
        if (!RegrasRetorno.podePedirRevisao(decididoEm, clock.now())) {
          return const SizedBox.shrink();
        }
        return Semantics(
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => provasServico.pedirRevisao(
              decisao: decisao,
              quem: quem,
              decididoEm: decididoEm,
              servico: servico,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                texto,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: TatuColors.verified,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
