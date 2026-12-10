import 'package:flutter/material.dart';

import '../../../data/duas_telas/lado_cliente.dart';
import '../../../data/duas_telas/ponte.dart';
import '../../../data/escolha_cliente.dart';
import '../../../data/pedido_servidor.dart';
import '../../../data/pedidos.dart';
import 'encontrado_page.dart';
import 'procurando_page.dart';
import 'tempo_acabou_page.dart';

/// RN-343: a cliente reabriu o app (ou tocou num aviso do pedido) com um
/// pedido aberto no servidor. Nulo = nenhum, sem conexão ou fora do
/// servidor (modo duas telas e testes sem [ponte] do servidor).
Future<PedidoAberto?> pedidoAberto() async {
  final p = ponte;
  if (p is! PonteServidor) return null;
  return p.retomar();
}

/// RN-343: abre a tela certa do pedido [a].
/// - Esperando a escolha: "Encontramos…" com o relógio do servidor.
/// - Buscando: fica no Início, com a faixa "Procurando…" (C13e).
/// - Pausado: "O tempo para escolher acabou" (C13c).
/// [doAviso]: veio do toque num aviso (buscando volta para o Início).
void mostrarPedidoAberto(
  NavigatorState nav,
  PedidoAberto a, {
  bool doAviso = false,
}) {
  // Ao abrir pelo aviso, a entrada no app e o toque podem chegar juntos:
  // a mesma tela não abre duas vezes.
  final agora = DateTime.now();
  final ultimo = _ultimo;
  if (ultimo != null &&
      ultimo.$1 == a.id &&
      ultimo.$2 == a.situacao &&
      agora.difference(ultimo.$3) < const Duration(seconds: 5)) {
    return;
  }
  _ultimo = (a.id, a.situacao, agora);
  // A busca deste pedido sai do segundo plano (volta se a tela fechar).
  final busca = pedidos.buscas.where((b) => b.servico == a.servico);
  for (final b in [...busca]) {
    pedidos.cancelarBusca(b);
  }
  switch (a.situacao) {
    case SituacaoAberto.buscando:
      escolhaCliente.limpar();
      pedidos.buscarEmSegundoPlano(
        BuscaSegundoPlano(
          servico: a.servico,
          endereco: a.endereco,
          descricao: a.descricao,
          distancia: a.distancia,
        ),
      );
      if (doAviso) nav.popUntil((r) => r.isFirst);
    case SituacaoAberto.escolhendo:
      ladoCliente.idChamado = a.recado;
      ladoClienteEncontrado = a.encontrado;
      escolhaRestanteServidor = a.restante;
      nav.push(
        MaterialPageRoute(
          builder: (_) => EncontradoPage(
            servico: a.servico,
            endereco: a.endereco,
            trocas: a.trocas,
            distancia: a.distancia,
            descricao: a.descricao,
          ),
        ),
      );
    case SituacaoAberto.pausado:
      escolhaCliente.pausar(
        PedidoEscolha(
          servico: a.servico,
          endereco: a.endereco,
          descricao: a.descricao,
          distancia: a.distancia,
          indice: 0,
          inicio: 0,
          trocas: a.trocas,
          nome: a.liberado,
          feminino: a.liberadoFeminino,
        ),
      );
      nav.push(MaterialPageRoute(builder: (_) => const TempoAcabouPage()));
  }
}

(String, SituacaoAberto, DateTime)? _ultimo;

/// Há uma tela do pedido em busca na frente agora (busca, encontrado ou
/// tempo acabou)? Ela mesma acompanha o pedido; não abre outra por cima.
bool telaDoPedidoNaFrente(BuildContext raiz) {
  var achou = false;
  void ver(Element e) {
    if (achou) return;
    final w = e.widget;
    if ((w is ProcurandoPage || w is EncontradoPage || w is TempoAcabouPage) &&
        ModalRoute.of(e)?.isCurrent == true) {
      achou = true;
      return;
    }
    e.visitChildElements(ver);
  }

  raiz.visitChildElements(ver);
  return achou;
}
