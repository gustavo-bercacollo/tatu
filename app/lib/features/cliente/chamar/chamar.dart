import 'package:flutter/material.dart';

import '../../../data/anexos.dart';
import '../../../data/chamado.dart';
import '../../../data/conta.dart';
import '../../../data/enderecos.dart';
import '../../../data/limites_uso.dart';
import '../../../data/pagamentos.dart';
import '../../../data/pedidos.dart';
import '../../../shared/widgets/folha.dart';
import '../atividade/pedido_andamento_page.dart';
import '../endereco/campo_endereco.dart';
import '../endereco/onde_sheet.dart';
import '../pagamento/pagamento_page.dart';
import 'confirmar_celular_sheet.dart';
import 'fora_da_area_page.dart';
import 'localizacao_chamar_page.dart';
import 'procurando_page.dart';
import '../../../data/exemplos.dart';

/// "Chamar (serviço)": antes de procurar, confere localização, região,
/// celular para contato e se já há um pedido igual a caminho.
/// Com [distancia] (RN-93), endereço e localização não contam.
Future<void> chamarProfissional(
  BuildContext context,
  String servico, {
  bool distancia = false,
  String? endereco,
  String descricao = '',
  List<AnexoPedido> anexos = const [],
}) async {
  final nav = Navigator.of(context);

  // 0. RN-226: com pagamento pendente, não faz pedido novo.
  if (pagamentos.temPendencia) {
    final atualizar = await confirmar(
      context,
      titulo: 'Pagamento pendente',
      texto: 'Atualize o cartão para fazer novos pedidos.',
      confirmar: 'Atualizar cartão',
      cancelar: 'Agora não',
      iconeAviso: false,
    );
    if (atualizar && context.mounted) {
      await nav.push(MaterialPageRoute(builder: (_) => const PagamentoPage()));
    }
    return;
  }

  // 1. Sem localização não achamos profissionais perto.
  if (!distancia && !enderecos.localizacaoPermitida) {
    final usarSalvo = await nav.push<bool>(
      MaterialPageRoute(builder: (_) => const LocalizacaoChamarPage()),
    );
    if (usarSalvo == true && context.mounted) await abrirOndeServico(context);
    return;
  }

  // 1b. Ainda sem endereço (app novo): escolhe antes de procurar.
  // #407: ou só com o bairro (localização aproximada): confirma a rua.
  if (!distancia &&
      (endereco == null || endereco.isEmpty) &&
      !CampoEndereco.pronto(enderecos.atual)) {
    endereco = null;
    await abrirOndeServico(context);
    if (!CampoEndereco.pronto(enderecos.atual) || !context.mounted) return;
  }

  // 2. Região ainda não atendida.
  if (!distancia && !chamado.regiaoAtendida) {
    final mudar = await nav.push<bool>(
      MaterialPageRoute(builder: (_) => const ForaDaAreaPage()),
    );
    if (mudar == true && context.mounted) await abrirOndeServico(context);
    return;
  }

  // 3. Cadastro pelo e-mail: pedimos o celular uma vez.
  if (conta.celular == null) {
    if (!context.mounted) return;
    final confirmou = await confirmarCelular(context);
    if (confirmou != true) return;
  }

  // 4. Já existe um pedido do mesmo serviço a caminho.
  // RN-23/RN-90: pergunta só se já tem um pedido do mesmo serviço.
  final atual = pedidos.andamentos
      .where((p) => p.servico == servico)
      .firstOrNull;
  if (atual != null && context.mounted) {
    final chamarOutro = await perguntar(
      context,
      titulo: atual.distancia
          ? 'Já tem um ${servico.toLowerCase()} atendendo'
          : 'Já tem um ${servico.toLowerCase()} a caminho',
      texto: atual.distancia
          ? '${atual.artigoNome} está com o seu pedido.\nQuer chamar outro mesmo assim?'
          : !Exemplos.ligados
          ? '${atual.artigoNome} está com o seu pedido.\nQuer chamar outro mesmo assim?'
          : '${atual.artigoNome} chega em ${atual.chegaEm}.\nQuer chamar outro mesmo assim?',
      confirmar: 'Chamar outro',
      cancelar: 'Ver pedido atual',
      destacarCancelar: true,
    );
    if (chamarOutro == null) return;
    if (!chamarOutro) {
      pedidos.abrir(atual);
      nav.push(MaterialPageRoute(builder: (_) => const PedidoAndamentoPage()));
      return;
    }
  }

  // RN-248: até 5 pedidos novos por hora por conta.
  final libera = limitesUso.pedidoLiberadoEm();
  if (libera != null) {
    if (!context.mounted) return;
    return avisar(
      context,
      titulo: 'Muitos pedidos seguidos',
      texto:
          'Por segurança, você pode fazer um pedido novo a partir das '
          '${libera.hour.toString().padLeft(2, '0')}:'
          '${libera.minute.toString().padLeft(2, '0')}.',
    );
  }
  limitesUso.registrarPedido();

  // 5. Procura: pedido vai a todos os ativos por perto.
  nav.push(
    MaterialPageRoute(
      builder: (_) => ProcurandoPage(
        servico: servico,
        // RN-176: "Pedir de novo" já vem com o endereço escolhido.
        endereco: distancia ? 'À distância' : endereco ?? enderecos.atual!.rua,
        distancia: distancia,
        descricao: descricao,
        anexos: anexos,
      ),
    ),
  );
}
