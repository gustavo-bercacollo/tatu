import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/ajuda.dart';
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
import '../../data/pedido_servidor.dart' show pedidoEmConversa;
import '../../data/pedidos.dart';
import '../../data/plano_fixo.dart';
import '../../data/planos_servidor.dart';
import '../../data/profissional.dart';
import '../../data/sugestoes_profissao.dart';
import '../../data/suporte_servidor.dart';
import '../cliente/ajuda/chat_suporte_page.dart';
import '../cliente/atividade/pedido_andamento_page.dart';
import '../cliente/atividade/pedido_concluido_page.dart';
import '../cliente/chamar/retomar_pedido.dart';
import '../cliente/home_page.dart';
import '../cliente/mensagens/chat_page.dart';
import '../cliente/mensagens/mensagens_page.dart';
import '../cliente/plano_fixo/plano_fixo.dart';
import '../profissional/plano_fixo/plano_fixo_profissional.dart';
import '../profissional/atividade/detalhes_chamado_page.dart';
import '../profissional/chamado/chat_profissional_page.dart';
import '../profissional/home/home_profissional_page.dart';
import '../profissional/mensagens/mensagens_profissional_page.dart';
import 'retorno_ligado.dart';

/// O Navigator do app (para abrir a tela de um aviso de fora de uma tela).
final chaveNavegacao = GlobalKey<NavigatorState>();

/// Issues #87 e #116: tocar no aviso abre a tela dele, no modo do aviso
/// (cliente ou profissional).
/// - Mensagem ou valor: a conversa do pedido.
/// - A caminho, chegou, concluiu (RN-165, RN-172): o acompanhamento.
/// - Alguém aceitou, falta 1 minuto, pausado (RN-343): a tela da busca.
/// - Cancelado ou encerrado: o detalhe do pedido.
/// - Resposta do suporte: o chat do suporte.
/// - Visita do plano fixo (RN-206): a tela do plano.
/// O aviso do chamado abre o app online (RN-336/RN-337), sem nada a fazer
/// aqui.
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
    // RN-305: quem não foi escolhido volta ao Início do profissional.
    final nav = chaveNavegacao.currentState;
    if (nav != null &&
        dados['modo'] == 'profissional' &&
        profissional.verificacao != Verificacao.naoEnviada) {
      await _noModo(nav, ModoApp.profissional);
    }
    return;
  }
  // #233: sugestão de profissão decidida.
  if (tela == 'profissoes') {
    await sugestoesProfissao.carregar(profissional.nome);
    return;
  }
  if (tela == 'suporte') return _abrirSuporte(dados['modo'] ?? 'cliente');
  if (tela == 'plano') return _abrirPlano(dados['plano']);
  if (tela == 'plano_profissional') {
    return _abrirPlano(dados['plano'], doProfissional: true);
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
  final acompanhar = tela == 'pedido' && !doProfissional;
  // O que está no celular pode ser de antes do aviso: relê, para não abrir
  // o chat no lugar do acompanhamento.
  if (acompanhar && _andamentoDo(pedido) == null) await carregarConversas();
  for (var i = 0; i < tentativasAviso; i++) {
    final nav = chaveNavegacao.currentState;
    if (nav != null) {
      if (acompanhar && await _abrirAndamento(nav, pedido)) return;
      if (await _abrir(nav, pedido, doProfissional)) return;
    }
    await carregarConversas();
    await Future<void>.delayed(intervaloAviso);
  }
}

/// #147: aviso da visita do plano fixo: abre o plano do lado de quem
/// recebeu (para o cliente, com a etapa e o código da porta).
Future<void> _abrirPlano(String? id, {bool doProfissional = false}) async {
  if (id == null) return;
  // O que está no celular pode ser de antes do aviso.
  await carregarPlanos();
  for (var i = 0; i < tentativasAviso; i++) {
    final nav = chaveNavegacao.currentState;
    final p = planosFixos.planos.where((p) => p.idServidor == id).firstOrNull;
    if (nav != null && p != null) {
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
                w is PlanoFixoPage && w.plano == p ||
                w is PlanoFixoProfissionalPage && w.plano == p,
          )) {
        return;
      }
      n
          .push(
            MaterialPageRoute<void>(
              builder: (_) => doProfissional
                  ? PlanoFixoProfissionalPage(plano: p)
                  : PlanoFixoPage(plano: p),
            ),
          )
          .ignore();
      return;
    }
    await carregarPlanos();
    await Future<void>.delayed(intervaloAviso);
  }
}

/// O pedido em andamento de número [pedido], com o valor já confirmado.
PedidoAndamento? _andamentoDo(String pedido) => pedidos.andamentos
    .where((p) => p.etapasFeitas >= 2 && conversas.numeroDoPedido(p) == pedido)
    .firstOrNull;

/// RN-165/RN-172: "está a caminho", "chegou" (o código) e "Confirme o
/// serviço" abrem o acompanhamento. Falso = o pedido não está nessa parte.
Future<bool> _abrirAndamento(NavigatorState nav, String pedido) async {
  if (_andamentoDo(pedido) == null) return false;
  await _noModo(nav, ModoApp.cliente);
  final n = chaveNavegacao.currentState;
  final p = _andamentoDo(pedido);
  if (n == null || !n.mounted || p == null) return false;
  // A tela mostra o pedido aberto: já na frente, só troca o pedido.
  pedidos.abrir(p);
  if (_naFrente(n.context, (w) => w is PedidoAndamentoPage)) return true;
  n
      .push(
        MaterialPageRoute<void>(builder: (_) => const PedidoAndamentoPage()),
      )
      .ignore();
  return true;
}

/// #225: o time respondeu: abre o chat do suporte, que mostra o caso
/// aberto. Espera o servidor responder (o app pode estar entrando na conta).
Future<void> _abrirSuporte(String modo) async {
  final doProfissional = modo == 'profissional';
  for (var i = 0; i < tentativasAviso; i++) {
    final canal = canalSuporte;
    final nav = chaveNavegacao.currentState;
    if (canal != null && nav != null) {
      try {
        await canal.meuCaso(modo);
        // Quem ainda faz o cadastro fala com o suporte sem ter a Home do
        // profissional: não troca de modo.
        if (!doProfissional ||
            profissional.verificacao != Verificacao.naoEnviada) {
          await _noModo(
            nav,
            doProfissional ? ModoApp.profissional : ModoApp.cliente,
          );
        }
        final n = chaveNavegacao.currentState;
        if (n == null ||
            !n.mounted ||
            _naFrente(
              n.context,
              (w) =>
                  w is ChatSuportePage &&
                  w.conteudo.profissional == doProfissional,
            )) {
          return;
        }
        n
            .push(
              MaterialPageRoute<void>(
                builder: (_) => ChatSuportePage(
                  conteudo: doProfissional
                      ? conteudoProfissional
                      : conteudoCliente,
                ),
              ),
            )
            .ignore();
        return;
      } on ErroLogin {
        // Sem internet ou ainda entrando na conta: tenta de novo.
      }
    }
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
  // O app (em segundo plano) já abriu este chat sozinho (ex.: RN-304): não
  // abre outro por cima.
  if (!porCima && _chatNaFrente(nav.context, pedido, doProfissional)) {
    return true;
  }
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

/// O chat deste [pedido] está na frente agora? O chat aberto na hora do
/// aceite pode ainda não ter o número: vale o do pedido em conversa.
bool _chatNaFrente(BuildContext raiz, String pedido, bool doProfissional) {
  if (!_naFrente(
    raiz,
    (w) => doProfissional ? w is ChatProfissionalPage : w is ChatPage,
  )) {
    return false;
  }
  final aberto = doProfissional
      ? conversasProfissional.conversaNaTela?.call()?.idPedido
      : conversas.vendo?.idPedido;
  return (aberto ?? pedidoEmConversa ?? pedido) == pedido;
}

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
