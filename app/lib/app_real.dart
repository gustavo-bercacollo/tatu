import 'data/apresentacao_tatu.dart';
import 'data/alerta_servidor.dart';
import 'data/anexo_chat.dart';
import 'data/anexos.dart';
import 'data/seletor_arquivo_aparelho.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import 'data/ao_vivo_servidor.dart';

import 'data/conexao.dart';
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
import 'data/onde_estou.dart';
import 'data/notificacoes_servidor.dart';
import 'data/contatos_servidor.dart';
import 'data/planos_servidor.dart';
import 'data/meus_retornos.dart';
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
import 'data/guardado/cache_fotos.dart';
import 'data/guardado/fila_acoes.dart';
import 'data/guardado/fila_mensagens.dart';
import 'data/guarda_dica.dart';
import 'data/guardado/guardados.dart';
import 'data/perfil.dart';
import 'data/prazos.dart';
import 'data/profissional.dart';
import 'data/a_distancia.dart';
import 'data/regiao.dart';
import 'data/retorno.dart';
import 'data/seguranca.dart';
import 'data/sugestoes_profissao.dart';
import 'data/sugestoes_profissao_servidor.dart';
import 'data/sugestoes_servidor.dart';
import 'data/sugestoes_tatu.dart';
import 'data/suporte_servidor.dart';
import 'data/verificacao_selfie.dart';
import 'features/cliente/chamar/procurando_page.dart';
import 'features/cliente/chamar/retomar_pedido.dart';
import 'features/entrada/boas_vindas_page.dart';
import 'features/cliente/pagamento/pagar_pix_sheet.dart';
import 'features/cliente/plano_fixo/plano_fixo.dart';
import 'features/profissional/chamado/chat_profissional_page.dart';
import 'features/profissional/home/home_profissional_page.dart';
import 'features/profissional/servico/conclusao_page.dart';
import 'shared/widgets/folha.dart' show avisar;
import 'data/ganhos.dart';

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
  // avaliações, cartões, endereços, contatos nem provas.
  conta.limpar();
  pedidos.limpar();
  conversas.limpar();
  conversasProfissional.limpar();
  ganhos.limpar();
  avaliacoes.limpar();
  avaliacoesProfissional.limpar();
  fotosTrabalho.limpar();
  pagamentos.limpar();
  enderecos.limpar();
  seguranca.limpar();
  provasServico.limpar();
  meusRetornos.limpar();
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
  // #333, RN-52: o alerta silencioso chega ao Tatu.
  AlertaServidor.ligar();
  ligarCanalTatuNoServidor();
  // Issue #119 (RN-355): o que está na fila aparece nas conversas, também
  // depois de reabrir o app.
  filaMensagens
    ..addListener(conversas.mostrarFila)
    ..addListener(conversasProfissional.mostrarFila);
  // Issue #169: o que foi feito sem internet.
  FilaAcoes.aoEsperar = avisarAcaoEsperando;
  FilaAcoes.aoRecusar = desfazerAcaoRecusada;
  // Issue #166: quem diz se há internet é o próprio servidor do Tatu.
  Conexao.provar = () async => switch (login) {
    LoginEmailSupabase l => l.responde(),
    _ => true,
  };
  conexao.addListener(_aoMudarConexao);
  // #92: negociação do plano fixo.
  ligarPlanosNoServidor();
  // RN-144: o pedido do plano não chegou ao profissional: o cliente sabe.
  aoRecusarPedidoPlano = (_, mensagem) {
    final ctx = chaveNavegacao.currentContext;
    if (ctx == null || !ctx.mounted) return;
    avisar(
      ctx,
      titulo: 'Não deu para pedir o plano',
      texto: mensagem,
      icone: TablerIcons.calendar_repeat,
    ).ignore();
  };
  meusRetornos
    ..addListener(conversas.tirarOsDeRetorno)
    ..ligar();
  ligarConversasNoServidor();

  // Nada acontece sozinho: ninguém aceita, sai, chega, digita o código,
  // confirma, paga nem responde. Prazos no tempo de verdade.
  ProcurandoPage.aceitaEm = null;
  EsperaCliente.escolheEm = null;
  PedidosRepo.demoSaida = false;
  PedidosRepo.demoCodigo = false;
  PedidosRepo.demoConclusao = false;
  // #336: quem confirma no fim das 2 horas é o servidor.
  PedidosRepo.confirmaSozinho = false;
  // #335: só o profissional encerra, pelo servidor.
  PedidosRepo.encerraAusente = false;
  ConclusaoServicoPage.clienteConfirmaEm = null;
  // RN-137/RN-138: ditado de verdade (sem a frase de exemplo).
  ditado = DitadoAparelho();
  simularPixPago = null;
  simularPagamentoGarantido = null;
  respostaValorPlano = null;
  Prazos.aceleracao = 1;

  // Fase 1: login de verdade por e-mail (RN-02), sessão guardada no
  // aparelho.
  final supabase = LoginEmailSupabase(
    ativo: true,
    guarda: GuardaPreferencias(),
  );
  login = supabase;
  // RN-372: "digitando…", risquinhos e mensagens na hora.
  ligarAoVivo(RedeSupabase(supabase));
  // O último modo usado fica no aparelho.
  guardaModo = GuardaModoPreferencias();
  // A dica do "Ficar online" aparece uma vez por aparelho (#165).
  guardaDica = GuardaDicaPreferencias();
  // RN-370: o Tatu se apresenta uma vez por aparelho.
  guardaApresentacao = GuardaApresentacaoPreferencias();

  // Fase 5: fotos no Storage (pedido, perfil, verificação).
  // RN-355: fotos já vistas ficam no celular (até 200 MB).
  final cache = criarCacheFotos();
  cacheFotos = cache;
  arquivos = ArquivosComCache(ArquivosSupabase(supabase), cache);
  // #288: documentos (PDF) no pedido e no chat.
  seletorArquivo = const SeletorArquivoAparelho();
  seletorEntrega = const SeletorArquivoAparelho(entrega: true);
  linkDoArquivo = supabase.linkTemporario;
  // RN-355 (5): mensagem sem internet entra na fila ("Enviando…").
  ConversasRepo.filaLigada = true;
  perfil.aoMudarImagem = () => salvarPerfilNoServidor().ignore();
  // #225: "Falar com uma pessoa" chega ao Painel do time.
  canalSuporte = CanalSuporteSupabase(login);
  // #231: sugestões chegam ao Painel do time.
  sugestaoAoServidor = enviarSugestaoAoServidor;
  // #233: profissão sugerida chega ao Painel do time.
  sugestoesProfissaoServidor = SugestoesProfissaoSupabase();

  // RN-315: "Avisar quando chegar" fica guardado no aparelho.
  AvisosChegadaRepo.salvarNoAparelho = true;
  avisosChegada.carregar().ignore();

  // Fase 3: endereço pelo Google Maps e quem está perto pelo servidor
  // (ao trocar de endereço e a cada minuto).
  mapas = MapasGoogle();
  enderecos.addListener(atualizarRegiao);
  regiao.reler = atualizarRegiao;
  // #407: a Home sem endereço procura a pessoa.
  ondeEstou.ligado = true;
  ondeEstou.guarda = GuardaPerguntaPreferencias();
  // #249: voltou para o app: números novos na hora.
  AppLifecycleListener(
    onResume: () {
      atualizarRegiao();
      ondeEstou.voltou().ignore();
    },
  );
  // RN-316/RN-317: online à distância, de todo o Brasil (a Home lê ao
  // abrir a aba e a cada minuto).
  ADistanciaRepo.doServidor = true;
  Timer.periodic(const Duration(minutes: 1), (_) {
    atualizarRegiao();
    aDistancia.carregar().ignore();
  });
  // Abriu sem internet: o esqueleto da Home sai logo que ela volta.
  Timer.periodic(const Duration(seconds: 10), (_) {
    if (regiao.esperando) atualizarRegiao();
    if (aDistancia.esperando) aDistancia.carregar().ignore();
    // #166: sem conta, quase nada vai ao servidor: confere aqui.
    if (!conta.logada) conexao.conferir().ignore();
  });
}

bool _estavaSem = false;

/// Issue #166: a internet voltou: as telas se atualizam sozinhas.
void _aoMudarConexao() {
  if (_estavaSem == conexao.semInternet) return;
  _estavaSem = conexao.semInternet;
  if (_estavaSem) return;
  atualizarRegiao();
  aDistancia.carregar().ignore();
  // Abriu sem internet: [retomarSessao] lê tudo.
  if (_sessaoLida && conta.logada) _lerDeNovo().ignore();
}

bool _sessaoLida = false;

Future<void> _lerDeNovo() async {
  // Issue #169: o que esperava na fila chega antes de ler.
  if (!await filaAcoes.tentar()) return;
  filaMensagens.tentar().ignore();
  for (final ler in [
    carregarEnderecos,
    carregarConversas,
    carregarPlanos,
    meusRetornos.carregar,
    carregarFase6,
    carregarContatos,
    AlertaServidor.carregar,
  ]) {
    ler().catchError((Object _) {}).ignore();
  }
}

/// Fase 3: o que há perto do endereço em uso.
void atualizarRegiao() {
  final a = enderecos.atual;
  if (a?.lat == null || a?.lng == null) return regiao.semPosicao();
  regiao.carregar(a!.lat!, a.lng!).ignore();
}

/// RN-370: antes da 1ª tela, para a Home decidir o oi na hora.
Future<void> prepararOi() => apresentacaoTatu.carregar(() async {
  final l = login;
  return l is LoginEmailSupabase && await l.temSessao();
});

/// Fase 1: ao abrir o app, volta a sessão guardada e lê a conta do
/// servidor. Sem sessão, segue sem conta (RN-271). Sem internet, a pessoa
/// continua na conta com o que está guardado (RN-355) e o app tenta de novo
/// sozinho; só termina quando o servidor responde, então ninguém vê a folha
/// dos Termos à toa (`aceitesProntos`).
Future<void> retomarSessao() async {
  // RN-355: com sessão guardada e nada na tela ainda, o esqueleto aparece
  // até o servidor responder.
  if (login case LoginEmailSupabase l when conta.pessoaId == null) {
    if (await l.temSessao()) guardados.esperarConta(true);
  }
  var espera = esperaRetomar;
  for (var primeira = true; ; primeira = false) {
    final bool pronto;
    try {
      pronto = await _retomarSessao(primeira: primeira);
    } finally {
      guardados.esperarConta(false);
    }
    _sessaoLida = pronto;
    if (pronto) return;
    // #166: voltou a internet: não espera o resto do tempo.
    await Future.any([Future<void>.delayed(espera), conexao.quandoVoltar()]);
    if (espera < const Duration(seconds: 30)) espera *= 2;
  }
}

/// Espera antes de tentar de novo ao abrir sem internet (dobra até 30 s).
Duration esperaRetomar = const Duration(seconds: 5);

/// Falso = não chegou ao servidor: tenta de novo depois.
Future<bool> _retomarSessao({required bool primeira}) async {
  try {
    if (!await login.retomar()) {
      _esquecerConta();
      return true;
    }
    final p = await login.minhaPessoa();
    if (p == null) {
      _esquecerConta();
      return true;
    }
    // RN-355: o guardado era de outra conta? Sai da tela antes.
    if (await guardados.conferirConta(p.id)) _limparTelas();
    conta.entrouPeloServidor(p);
    guardados.chegou('perfil');
    // Issue #169: o que foi feito sem internet chega antes de ler o resto
    // (senão o servidor desfaria na tela).
    if (!await filaAcoes.tentar()) return false;
    // RN-355 (5): mensagens escritas sem internet saem agora.
    filaMensagens.tentar().ignore();
    // Fase 5: a foto do perfil (sem esperar).
    carregarFotoDoPerfil(p).ignore();
    // Fase 2: quem já é profissional volta com o cadastro do servidor.
    // RN-10: volta online se ficou online quando o app fechou.
    await profissional.carregarDoServidor();
    // RN-151: o aceite dos Termos já feito (antes de abrir a Home).
    if (!await carregarAceites()) return false;
    // Endereços salvos e o em uso (sem esperar).
    carregarEnderecos().ignore();
    // #203: selo "Cliente verificada" vem do servidor (sem esperar).
    identidadeVerificadaNoServidor().then((v) {
      if (v != null) seguranca.definirIdentidadeVerificada(v);
    }).ignore();
    // #82: escolhas de notificação (sem esperar).
    carregarNotificacoes().ignore();
    // #87: renova os avisos com o app fechado (quem já permitiu).
    avisosPush.ativar().ignore();
    carregarContatos().ignore();
    AlertaServidor.carregar().ignore();
    // #92: planos fixos (sem esperar).
    carregarPlanos().ignore();
    meusRetornos.carregar().ignore();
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
      abrirPedidoAoEntrar(soNoInicio: !primeira).ignore();
    }
    return true;
  } on ErroLogin catch (e) {
    if (e is ErroSemConexao) conexao.falhou();
    return false;
  } on FormatException {
    // Resposta que não é do servidor (ex.: página de entrada do Wi-Fi).
    return false;
  }
}

/// A sessão não voltou (saiu ou venceu): o que o guardado pôs na tela ao
/// abrir sai dela e do aparelho (RN-355).
void _esquecerConta() {
  if (conta.pessoaId == null) return;
  guardados.esquecer().ignore();
  _limparTelas();
}

void _avisoCurto(String texto) {
  final ctx = chaveNavegacao.currentContext;
  if (ctx == null || !ctx.mounted) return;
  ScaffoldMessenger.of(ctx)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto)));
}

/// Issue #169: a ação ficou para quando a internet voltar. Ficar offline
/// aparece na própria Home; desistir não muda nada para quem desistiu.
void avisarAcaoEsperando(String alvo) {
  // A saída por segurança avisa na própria tela "Você saiu" (#334).
  if (alvo == FilaAcoes.online ||
      alvo.startsWith('desistir:') ||
      alvo.startsWith('sair:')) {
    return;
  }
  _avisoCurto(switch (alvo.split(':').first) {
    'cancelar' => 'Sem internet. Seu pedido é cancelado assim que ela voltar.',
    'encerrar' =>
      'Sem internet. O atendimento é encerrado assim que ela voltar.',
    _ => 'Sem internet. A mudança é salva assim que ela voltar.',
  });
}

/// Issue #169: o servidor não aceitou: a tela volta ao que vale na conta.
void desfazerAcaoRecusada(String alvo, String mensagem) {
  _avisoCurto(mensagem);
  final tipo = alvo.split(':').first;
  final Future<void> ler = switch (tipo) {
    'online' || FilaAcoes.chamadosDe => profissional.carregarDoServidor(),
    'endereco' || 'endereco_em_uso' => carregarEnderecos(),
    'notificacoes' => carregarNotificacoes(),
    'contato' => carregarContatos(),
    'encerrar' => carregarConversas(),
    _ => Future<void>.value(),
  };
  ler.catchError((Object _) {}).ignore();
}

/// Tira da tela tudo o que é da conta (outra conta ou sessão vencida).
void _limparTelas() {
  conta.limpar();
  perfil.doServidor();
  enderecos.limpar();
  conversas.limpar();
  conversasProfissional.limpar();
  ganhos.limpar();
  pedidos.limpar();
  profissional.restaurar();
  seguranca.esquecerAlertas();
}

/// RN-343: ao abrir o app no modo cliente, volta para o pedido aberto no
/// servidor (a Home já está na tela; espera o Navigator existir).
/// [soNoInicio]: a internet voltou depois; não tira a pessoa da tela em que
/// ela já está.
Future<void> abrirPedidoAoEntrar({bool soNoInicio = false}) async {
  final a = await pedidoAberto();
  if (a == null) return;
  for (var i = 0; i < 25; i++) {
    final nav = chaveNavegacao.currentState;
    final ctx = chaveNavegacao.currentContext;
    if (nav != null && ctx != null && ctx.mounted) {
      if (soNoInicio && nav.canPop()) return;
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
  // #181: aviso do registro ou do cadastro com o app aberto: relê na hora.
  avisoNaFrente = (d) {
    if (d['tela'] == 'registro' || d['tela'] == 'inicio') {
      profissional.carregarDoServidor().ignore();
    }
    // #233: sugestão de profissão decidida.
    if (d['tela'] == 'profissoes') {
      sugestoesProfissao.carregar(profissional.nome).ignore();
    }
  };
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
