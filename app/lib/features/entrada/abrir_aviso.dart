import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/avaliacoes_servidor.dart';
import '../../data/aviso_mensagem.dart';
import '../../data/avisos_push.dart';
import '../../data/conversas.dart';
import '../../data/conversas_profissional.dart';
import '../../data/conversas_servidor.dart';
import '../../data/ganhos.dart';
import '../../data/login.dart';
import '../../data/meus_retornos.dart';
import '../../data/modo_app.dart';
import '../../data/pedidos.dart';
import '../../data/profissional.dart';
import '../../data/sugestoes_profissao.dart';
import '../cliente/atividade/pedido_andamento_page.dart';
import '../cliente/atividade/pedido_concluido_page.dart';
import '../cliente/chamar/retomar_pedido.dart';
import '../cliente/home_page.dart';
import '../cliente/mensagens/chat_page.dart';
import '../cliente/mensagens/mensagens_page.dart';
import '../profissional/atividade/detalhes_chamado_page.dart';
import '../profissional/chamado/chat_profissional_page.dart';
import '../profissional/home/home_profissional_page.dart';
import '../profissional/mensagens/mensagens_profissional_page.dart';
import 'retorno_ligado.dart';

/// O Navigator do app (para abrir a tela de um aviso de fora de uma tela).
final chaveNavegacao = GlobalKey<NavigatorState>();

/// Issue #87: tocar no aviso abre a tela dele. Aviso de pedido ou de
/// mensagem abre a conversa do pedido, no modo do aviso (cliente ou
/// profissional). RN-343: aviso do pedido ainda sem conversa (alguém
/// aceitou, falta 1 minuto, pedido pausado) abre a tela certa da busca. O aviso do chamado abre o app online (RN-336/RN-337),
/// sem nada a fazer aqui.
void ligarToquesNosAvisos() {
  avisosPush.aparelho.toques().listen(
    (d) => abrirAviso(d).ignore(),
    onError: (_) {},
  );
}

/// Quanto tempo esperar a conversa chegar do servidor (o app pode estar
/// abrindo e entrando na conta).
int tentativasAviso = 10;
Duration intervaloAviso = const Duration(seconds: 2);

Future<void> abrirAviso(Map<String, String> dados) async {
  final tela = dados['tela'];
  // #217: aviso do cadastro (aprovado, nova selfie): relê o cadastro; a
  // Home do profissional mostra o resultado.
  // #181: registro conferido ou não encontrado: também relê.
  if (tela == 'inicio' || tela == 'registro') {
    await profissional.carregarDoServidor();
    return;
  }
  // #233: sugestão de profissão decidida.
  if (tela == 'profissoes') {
    await sugestoesProfissao.carregar(profissional.nome);
    return;
  }
  final pedido = dados['pedido'];
  if (tela == 'retorno' && pedido != null) {
    return _abrirRetorno(pedido, dados['modo'] == 'profissional');
  }
  if (tela == 'encerrado' && pedido != null) {
    return _abrirEncerrado(pedido, dados['modo'] == 'profissional');
  }
  if (pedido == null || (tela != 'chat' && tela != 'pedido')) return;
  final doProfissional = dados['modo'] == 'profissional';
  for (var i = 0; i < tentativasAviso; i++) {
    final nav = chaveNavegacao.currentState;
    if (nav != null && await _abrir(nav, pedido, doProfissional)) return;
    await carregarConversas();
    await Future<void>.delayed(intervaloAviso);
  }
}

/// RN-367: aviso do retorno: abre a página dele, no modo certo, pelo
/// número do pedido. O que o aviso conta pode ainda não ter chegado.
Future<void> _abrirRetorno(String pedido, bool doProfissional) async {
  for (var i = 0; i < tentativasAviso; i++) {
    await meusRetornos.carregar();
    final r = meusRetornos.doPedido(pedido);
    final nav = chaveNavegacao.currentState;
    if (nav != null && r != null && r.souCliente != doProfissional) {
      await _noModo(
        nav,
        doProfissional ? ModoApp.profissional : ModoApp.cliente,
      );
      final n = chaveNavegacao.currentState;
      if (n == null || !n.mounted || _retornoNaFrente(n.context, pedido)) {
        return;
      }
      await n.push(rotaDoRetorno(pedido));
      return;
    }
    await Future<void>.delayed(intervaloAviso);
  }
}

/// #335: atendimento encerrado sem conclusão: abre o detalhe do pedido, com
/// o que foi cobrado.
Future<void> _abrirEncerrado(String pedido, bool doProfissional) async {
  for (var i = 0; i < tentativasAviso; i++) {
    try {
      await (doProfissional ? carregarServicos() : carregarHistorico());
    } on ErroLogin {
      // Sem internet agora: tenta de novo.
    }
    final meu = ganhos.servicos.where((s) => s.id == pedido).firstOrNull;
    final feito = pedidos.concluidos
        .where((p) => p.idServidor == pedido && p.cancelado)
        .firstOrNull;
    final nav = chaveNavegacao.currentState;
    if (nav != null && (doProfissional ? meu != null : feito != null)) {
      await _noModo(
        nav,
        doProfissional ? ModoApp.profissional : ModoApp.cliente,
      );
      final n = chaveNavegacao.currentState;
      if (n == null ||
          !n.mounted ||
          _naFrente(
            n.context,
            (w) =>
                w is PedidoCanceladoDetalhePage &&
                w.pedido.idServidor == pedido,
          )) {
        return;
      }
      await n.push(
        MaterialPageRoute<void>(
          builder: (_) => doProfissional
              ? DetalhesChamadoPage(servico: meu!)
              : PedidoCanceladoDetalhePage(pedido: feito!),
        ),
      );
      return;
    }
    await Future<void>.delayed(intervaloAviso);
  }
}

/// #278: tocou no aviso do topo: abre a conversa de quem escreveu, mesmo
/// com outro chat na frente.
Future<void> abrirMensagem(MensagemChegou m) async {
  final nav = chaveNavegacao.currentState;
  final pedido = m.pedido;
  if (nav == null || pedido == null) return;
  if (m.abreEncerrado) return _abrirEncerrado(pedido, m.doProfissional);
  if (m.abreRetorno) return _abrirRetorno(pedido, m.doProfissional);
  // #285: "Está a caminho", "Chegou"…: o acompanhamento do pedido.
  final p = m.abreAtendimento ? pedidos.doProfissional(m.nome) : null;
  if (p != null) {
    await _noModo(nav, ModoApp.cliente);
    pedidos.abrir(p);
    await chaveNavegacao.currentState?.push(
      MaterialPageRoute<void>(builder: (_) => const PedidoAndamentoPage()),
    );
    return;
  }
  await _abrir(nav, pedido, m.doProfissional, porCima: true);
}

Future<bool> _abrir(
  NavigatorState nav,
  String pedido,
  bool doProfissional, {
  bool porCima = false,
}) async {
  // O app (em segundo plano) já abriu o chat sozinho (ex.: RN-304): não
  // abre outro por cima.
  if (!porCima && _chatNaFrente(nav.context)) return true;
  if (doProfissional) {
    final c = conversasProfissional.conversas
        .where((c) => c.idPedido == pedido)
        .firstOrNull;
    // Sem cadastro de profissional neste aparelho: nada a abrir.
    if (c == null || profissional.verificacao == Verificacao.naoEnviada) {
      return false;
    }
    await _noModo(nav, ModoApp.profissional);
    final ctx = chaveNavegacao.currentContext;
    if (ctx == null || !ctx.mounted) return false;
    abrirConversaProfissional(ctx, c);
    return true;
  }
  final c = conversas.conversas.where((c) => c.idPedido == pedido).firstOrNull;
  if (c == null) return _abrirPedidoAberto(nav, pedido);
  await _noModo(nav, ModoApp.cliente);
  final ctx = chaveNavegacao.currentContext;
  if (ctx == null || !ctx.mounted) return false;
  abrirConversaCliente(ctx, c);
  return true;
}

/// RN-343: o pedido ainda está na busca (buscando, esperando a escolha ou
/// pausado): abre a tela dele. Falso = ainda não é (talvez a conversa
/// esteja chegando).
Future<bool> _abrirPedidoAberto(NavigatorState nav, String pedido) async {
  // A tela da busca já está aberta e acompanha o pedido sozinha.
  if (telaDoPedidoNaFrente(nav.context)) return true;
  final a = await pedidoAberto();
  if (a == null || a.id != pedido) return false;
  await _noModo(nav, ModoApp.cliente);
  final n = chaveNavegacao.currentState;
  if (n == null) return false;
  mostrarPedidoAberto(n, a, doAviso: true);
  return true;
}

/// O aviso é do outro modo: troca para ele antes (como "Trocar para modo
/// …", sem sair do app).
Future<void> _noModo(NavigatorState nav, ModoApp modo) async {
  if (await guardaModo.ler() == modo) return;
  lembrarModo(modo);
  nav.pushAndRemoveUntil(
    MaterialPageRoute(
      builder: (_) => modo == ModoApp.profissional
          ? const HomeProfissionalPage()
          : const HomeClientePage(),
    ),
    (_) => false,
  );
}

/// Há um chat (cliente ou profissional) na frente agora?
bool _chatNaFrente(BuildContext raiz) =>
    _naFrente(raiz, (w) => w is ChatPage || w is ChatProfissionalPage);

/// A página deste retorno já está aberta? (não abre outra por cima)
bool _retornoNaFrente(BuildContext raiz, String pedido) =>
    _naFrente(raiz, (w) => w is RetornoLigadoPage && w.pedido == pedido);

bool _naFrente(BuildContext raiz, bool Function(Widget w) eh) {
  var achou = false;
  void ver(Element e) {
    if (achou) return;
    final w = e.widget;
    if (eh(w) && ModalRoute.of(e)?.isCurrent == true) {
      achou = true;
      return;
    }
    e.visitChildElements(ver);
  }

  raiz.visitChildElements(ver);
  return achou;
}
