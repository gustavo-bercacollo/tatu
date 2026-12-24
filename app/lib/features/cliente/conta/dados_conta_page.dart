import 'package:flutter/material.dart';

import '../../../core/theme/tatu_medidas.dart';
import '../../../data/conta.dart';
import '../../../shared/widgets/aviso_topo.dart';
import '../../../shared/widgets/grupo_cartao.dart';
import '../../../shared/widgets/tela_interna.dart';
import 'editar_nome_page.dart';
import 'excluir_bloqueado_page.dart';
import 'excluir_conta_page.dart';
import 'novo_celular_page.dart';
import 'trocar_email_sheet.dart';

/// Dados da conta: nome, celular, e-mail (com ✓ de confirmado; o celular
/// não tem enquanto não houver SMS, #88) e "Excluir conta".
class DadosContaPage extends StatelessWidget {
  const DadosContaPage({super.key});

  Future<void> _trocarCelular(BuildContext context) async {
    final salvou = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const NovoCelularPage()));
    if (salvou != true || !context.mounted) return;
    mostrarAvisoTopo(
      context,
      titulo: 'Celular atualizado',
      texto: conta.celularFormatado ?? '',
    );
  }

  void _excluir(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => conta.pedidoEmAndamento
          ? const ExcluirBloqueadoPage()
          : const ExcluirContaPage(),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: conta,
      builder: (context, _) => TelaInterna(
        titulo: 'Dados da conta',
        fundoCinza: true,
        corpo: ListView(
          padding: const EdgeInsets.only(top: TatuMedidas.topo * 2),
          children: [
            GrupoCartao(
              nota: 'Você entra pelo e-mail. O celular é para falar com você.',
              linhas: [
                LinhaDado(
                  rotulo: 'Nome',
                  valor: conta.nomeCompleto,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const EditarNomePage()),
                  ),
                ),
                LinhaDado(
                  rotulo: 'Celular',
                  valor: conta.celularFormatado ?? 'Adicionar',
                  onTap: () => _trocarCelular(context),
                ),
                LinhaDado(
                  rotulo: 'E-mail',
                  valor: conta.email ?? 'Adicionar',
                  confirmado: conta.email != null,
                  onTap: () => trocarEmail(context),
                ),
              ],
            ),
            const SizedBox(height: TatuMedidas.entreSecoes + 8),
            CartaoBotao(texto: 'Excluir conta', onTap: () => _excluir(context)),
          ],
        ),
      ),
    );
  }
}
