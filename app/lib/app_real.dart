import 'dart:async';

import 'package:flutter/widgets.dart';

import 'data/notificacoes_profissional.dart';
import 'data/aviso_chamado.dart';
import 'features/entrada/abrir_aviso.dart';
import 'data/aviso_chamado_android.dart';
import 'data/firebase_tatu.dart';
import 'core/localizacao_fundo.dart';
import 'data/aceites.dart';
import 'data/aceites_servidor.dart';
import 'data/avaliacoes.dart';
import 'data/avaliacoes_profissional.dart';
import 'data/arquivos_servidor.dart';
import 'data/avaliacoes_servidor.dart';
import 'data/avisos_chegada.dart';
import 'data/avisos_push.dart';
import 'data/canal_tatu.dart';
import 'data/canal_tatu_servidor.dart';
import 'data/conta.dart';
import 'data/conversas.dart';
import 'data/conversas_profissional.dart';
import 'data/ditado.dart';
import 'data/ditado_aparelho.dart';
import 'data/enderecos.dart';
import 'data/enderecos_servidor.dart';
import 'data/notificacoes_servidor.dart';
import 'data/contatos_servidor.dart';
import 'data/planos_servidor.dart';
import 'data/retornos_servidor.dart';
import 'data/conversas_servidor.dart';
import 'data/espera_cliente.dart';
import 'data/exemplos.dart';
import 'data/fotos_servidor.dart';
import 'data/fotos_trabalho.dart';
import 'data/login.dart';
import 'data/mapas.dart';
import 'data/modo_app.dart';
import 'data/pagamentos.dart';
import 'data/pedidos.dart';
import 'data/perfil.dart';
import 'data/prazos.dart';
import 'data/profissional.dart';
import 'data/a_distancia.dart';
import 'data/regiao.dart';
import 'data/retorno.dart';
import 'data/seguranca.dart';
import 'features/cliente/chamar/procurando_page.dart';
import 'features/cliente/chamar/retomar_pedido.dart';
import 'features/entrada/boas_vindas_page.dart';
import 'features/cliente/pagamento/pagar_pix_sheet.dart';
import 'features/cliente/plano_fixo/plano_fixo.dart';
import 'features/cliente/retorno/retorno_cliente.dart';
import 'features/profissional/chamado/chat_profissional_page.dart';
import 'features/profissional/home/home_profissional_page.dart';
import 'features/profissional/servico/conclusao_page.dart';

/// Fase real (desde 05/12/2026): o app abre vazio, sem dados de exemplo
/// e sem simulações. O que aparecer veio da pessoa (ou, nas próximas
/// fases, do servidor). Os testes não chamam isto: lá os exemplos ficam.
void comecarSemExemplos() {
  Exemplos.ligados = false;
  // RN-337: localização do profissional online com o app fechado.
  localizacaoFundo = LocalizacaoFundoAparelho();
  // RN-339 a RN-341: o aviso do chamado com o app fechado (Android).
  if (firebaseConfigurado) _ligarAvisoChamado();
  // #87: tocar num aviso de pedido ou mensagem abre a conversa dele.
  ligarToquesNosAvisos();

  // Ninguém inventado: sem conta logada (RN-271), pedidos, conversas,
  // avaliações, cartões, endereços, contatos nem retornos.
  conta.limpar();
  pedidos.limpar();
  conversas.limpar();
  conversasProfissional.limpar();
  avaliacoes.limpar();
  avaliacoesProfissional.limpar();
  fotosTrabalho.limpar();
  pagamentos.limpar();
  enderecos.limpar();
  seguranca.limpar();
  retornos.limpar();
  canalTatu.cliente.limpar();
  canalTatu.profissional.limpar();
  aceites.restaurar(comDemo: false);
  // RN-150: cada aceite vai para a conta no servidor.
  ligarAceitesNoServidor();
  // Endereços e canal do Tatu na conta (08/12/2026).
  ligarEnderecosNoServidor();
  // #82: escolhas de notificação.
  ligarNotificacoesNoServidor();
  // RN-329/RN-330: contatos de confiança.
  ligarContatosNoServidor();
  ligarCanalTatuNoServidor();
  // #92: negociação do plano fixo.
  ligarPlanosNoServidor();
  ligarRetornosNoServidor();
  ligarConversasNoServidor();

  // Nada acontece sozinho: ninguém aceita, sai, chega, digita o código,
  // confirma, paga nem responde. Prazos no tempo de verdade.
  ProcurandoPage.aceitaEm = null;
  EsperaCliente.escolheEm = null;
  PedidosRepo.demoSaida = false;
  PedidosRepo.demoCodigo = false;
  PedidosRepo.demoConclusao = false;
  ConclusaoServicoPage.clienteConfirmaEm = null;
  // RN-137/RN-138: ditado de verdade (sem a frase de exemplo).
  ditado = DitadoAparelho();
  simularPixPago = null;
  simularPagamentoGarantido = null;
  respostaValorPlano = null;
  simularAceiteRetorno = null;
  Prazos.aceleracao = 1;

  // Fase 1: login de verdade por e-mail (RN-02), sessão guardada no
  // aparelho.
  final supabase = LoginEmailSupabase(
    ativo: true,
    guarda: GuardaPreferencias(),
  );
  login = supabase;
  // O último modo usado fica no aparelho.
  guardaModo = GuardaModoPreferencias();

  // Fase 5: fotos no Storage (pedido, perfil, verificação).
  arquivos = ArquivosSupabase(supabase);
  perfil.aoMudarImagem = () => salvarPerfilNoServidor().ignore();

  // RN-315: "Avisar quando chegar" fica guardado no aparelho.
  AvisosChegadaRepo.salvarNoAparelho = true;
  avisosChegada.carregar().ignore();

  // Fase 3: endereço pelo Google Maps e quem está perto pelo servidor
  // (ao trocar de endereço e a cada minuto).
  mapas = MapasGoogle();
  enderecos.addListener(atualizarRegiao);
  // RN-316/RN-317: online à distância, de todo o Brasil (a Home lê ao
  // abrir a aba e a cada minuto).
  ADistanciaRepo.doServidor = true;
  Timer.periodic(const Duration(minutes: 1), (_) {
    atualizarRegiao();
    aDistancia.carregar().ignore();
  });
}

/// Fase 3: o que há perto do endereço em uso.
void atualizarRegiao() {
  final a = enderecos.atual;
  if (a?.lat == null || a?.lng == null) return regiao.semPosicao();
  regiao.carregar(a!.lat!, a.lng!).ignore();
}

/// Fase 1: ao abrir o app, volta a sessão guardada e lê a conta do
/// servidor. Sem sessão ou sem internet, segue sem conta (RN-271).
Future<void> retomarSessao() async {
  try {
    if (!await login.retomar()) return;
    final p = await login.minhaPessoa();
    if (p == null) return;
    conta.entrouPeloServidor(p);
    // Fase 5: a foto do perfil (sem esperar).
    carregarFotoDoPerfil(p).ignore();
    // Fase 2: quem já é profissional volta com o cadastro do servidor.
    // RN-10: volta online se ficou online quando o app fechou.
    await profissional.carregarDoServidor();
    // RN-151: o aceite dos Termos já feito (antes de abrir a Home).
    await carregarAceites();
    // Endereços salvos e o em uso (sem esperar).
    carregarEnderecos().ignore();
    // #82: escolhas de notificação (sem esperar).
    carregarNotificacoes().ignore();
    // #87: renova os avisos com o app fechado (quem já permitiu).
    avisosPush.ativar().ignore();
    carregarContatos().ignore();
    // #92: planos fixos (sem esperar).
    carregarPlanos().ignore();
    carregarRetornos().ignore();
    carregarConversas().ignore();
    // RN-115 a RN-117: o canal do Tatu e as boas-vindas (sem esperar).
    carregarCanalTatu(
      cliente: conta.nome,
      profissional: profissional.verificacao == Verificacao.naoEnviada
          ? null
          : profissional.primeiroNome,
    ).ignore();
    // Fase 6: avaliações e histórico (sem esperar).
    carregarFase6().ignore();
    // RN-343: pedido aberto (buscando, esperando a escolha ou pausado).
    if (await guardaModo.ler() == ModoApp.cliente) {
      abrirPedidoAoEntrar().ignore();
    }
  } on ErroLogin {
    // Sem conexão: abre sem conta; a sessão continua guardada.
  }
}

/// RN-343: ao abrir o app no modo cliente, volta para o pedido aberto no
/// servidor (a Home já está na tela; espera o Navigator existir).
Future<void> abrirPedidoAoEntrar() async {
  final a = await pedidoAberto();
  if (a == null) return;
  for (var i = 0; i < 25; i++) {
    final nav = chaveNavegacao.currentState;
    final ctx = chaveNavegacao.currentContext;
    if (nav != null && ctx != null && ctx.mounted) {
      if (!telaDoPedidoNaFrente(ctx)) mostrarPedidoAberto(nav, a);
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
}

/// Pedidos do Gustavo (06/12 e 08/12/2026, mudam a RN-271): o app reabre
/// no último modo usado neste aparelho. Profissional: a Home dele, sempre
/// offline. Cliente: a Home do cliente (nulo). Sem modo salvo, "Como você
/// quer usar o Tatu?" (uma vez: escolher já guarda o modo). Não usa a
/// internet.
Future<Widget?> telaDeEntrada(GuardaModo guarda) async {
  switch (await guarda.ler()) {
    case ModoApp.profissional:
      // RN-10: o online volta do servidor em retomarSessao.
      return const HomeProfissionalPage();
    case ModoApp.cliente:
      return null;
    case null:
      return const BoasVindasPage();
  }
}

/// RN-339: o tipo "Chamados" acompanha o som e a vibração escolhidos.
void _ligarAvisoChamado() {
  final a = AvisoChamadoAndroid();
  avisoChamado = a;
  String? atual;
  void preparar() {
    final n = notificacoesProfissional;
    final chave = '${n.som.name}-${n.vibrar}-${n.tocar.name}';
    if (chave == atual) return;
    atual = chave;
    a.prepararCanal(n.som, vibrar: n.vibrar, tocar: n.tocar).catchError((_) {});
  }

  preparar();
  notificacoesProfissional.addListener(preparar);
}
