import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/conta.dart';
import '../../../data/limites.dart';
import '../../../shared/formatadores.dart';
import '../../../shared/widgets/folha.dart';

/// D01 · RN-251: na primeira vez que a conta confirma um valor, a folha
/// "Antes de confirmar" com as 3 regras do deslocamento. Devolve se a
/// pessoa tocou em "Entendi, confirmar R$ X" (que confirma o valor).
/// Depois disso não aparece mais (a marca fica no servidor).
Future<bool> antesDeConfirmar(BuildContext context, double total) async {
  if (conta.viuAvisoDeslocamento) return true;
  final ok =
      await mostrarFolha<bool>(context, builder: (_) => _Folha(total: total)) ??
      false;
  if (ok) conta.marcarAvisoDeslocamento();
  return ok;
}

class _Folha extends StatelessWidget {
  const _Folha({required this.total});

  final double total;

  @override
  Widget build(BuildContext context) {
    final min = Limites.cancelarGratis.inMinutes;
    final conta =
        '${reaisInteiros(Limites.deslocamentoBase)} + '
        '${reaisInteiros(Limites.deslocamentoPorKm)} por km, até '
        '${reaisInteiros(Limites.deslocamentoTeto)}.';
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          TatuMedidas.margemCadastro,
          10,
          TatuMedidas.margemCadastro,
          TatuMedidas.base,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AlcaFolha(),
            const SizedBox(height: TatuMedidas.entreSecoes),
            const Text('Antes de confirmar', style: TatuTexto.tituloFolha),
            const SizedBox(height: 4),
            const Text(
              'Isso vale para todos os seus pedidos.',
              style: TatuTexto.detalhe,
            ),
            const SizedBox(height: TatuMedidas.entreSecoes),
            _Regra(
              TablerIcons.x,
              'Cancelar é grátis até $min min depois',
              ' que o profissional sair.',
            ),
            _Regra(
              TablerIcons.truck,
              'Depois, você paga só o deslocamento:',
              ' $conta',
            ),
            const _Regra(
              TablerIcons.clock,
              'Se você não estiver no local, também',
              ' paga só o deslocamento.',
            ),
            const SizedBox(height: TatuMedidas.entreItens),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text('Entendi, confirmar ${reais(total)}'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ícone num círculo cinza e o texto (começo preto, resto cinza).
class _Regra extends StatelessWidget {
  const _Regra(this.icone, this.forte, this.resto);

  final IconData icone;
  final String forte;
  final String resto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: TatuMedidas.entreSecoes),
    child: Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: const BoxDecoration(
            color: TatuColors.fill,
            shape: BoxShape.circle,
          ),
          child: Icon(icone, size: 18),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text.rich(
            TextSpan(
              style: const TextStyle(fontSize: 16, height: 1.3),
              children: [
                TextSpan(text: forte),
                TextSpan(
                  text: resto,
                  style: const TextStyle(color: TatuColors.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
