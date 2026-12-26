import 'trabalho_distancia.dart';
import 'conversas_profissional.dart';

import 'dart:async';

import '../core/localizacao.dart';

import 'package:flutter/foundation.dart';

import 'package:clock/clock.dart';

import 'codigo_porta.dart';
import 'base_tecnica.dart';
import 'limites.dart';
import 'novo_valor.dart';
import 'pedido_servidor.dart' show pedidoEmConversa;
import 'prazos.dart';
import 'regras_distancia.dart';
import 'servico_profissional.dart';
import 'suspensao.dart';
import 'rota.dart';

/// Em que ponto está o chamado que o profissional aceitou.
enum EtapaAtendimento { combinando, aCaminho, noLocal, emServico }

extension EtapaAtendimentoTexto on EtapaAtendimento {
  /// Selo do cartão na Atividade.
  String get selo => switch (this) {
    EtapaAtendimento.combinando => 'Combinando',
    EtapaAtendimento.aCaminho => 'A caminho',
    EtapaAtendimento.noLocal => 'No local',
    EtapaAtendimento.emServico => 'Em serviço',
  };

  /// Quantas de [etapasAtendimento] já aconteceram.
  int get feitas => switch (this) {
    EtapaAtendimento.combinando => 1,
    EtapaAtendimento.aCaminho => 3,
    EtapaAtendimento.noLocal => 3,
    EtapaAtendimento.emServico => 4,
  };
}

/// Etapas na linha do tempo do cartão (profissional).
const etapasAtendimento = [
  'Aceito',
  'Combinado',
  'A caminho',
  'Serviço',
  'Pagamento',
];

/// 23c/23d · RN-321: o cliente cancelou. O profissional recebe só o
/// deslocamento (100% dele, sem taxa do Tatu, RN-250), não conta contra
/// ele e continua online. O motivo do cliente nunca chega aqui.
@immutable
class ClienteCancelou {
  const ClienteCancelou({
    required this.cliente,
    required this.feminino,
    required this.em,
    this.recebe = 0,
    this.km,
    this.aCaminho = false,
    this.semResposta = false,
    this.distancia = false,
  });

  /// RN-103: à distância, o que ele recebe é o sinal.
  final bool distancia;

  final String cliente;
  final bool feminino;
  final DateTime em;

  /// Deslocamento que o profissional recebe (zero = nada).
  final double recebe;
  final double? km;

  /// Já tinha saído para o endereço (abre a tela cheia, 23d).
  final bool aCaminho;

  /// RN-325: o Tatu encerrou a negociação parada há 30 min (não conta
  /// contra ninguém).
  final bool semResposta;

  String get primeiroNome => cliente.split(' ').first;
}

/// Chamado em andamento do profissional (um por vez). Versão simulada.
class AtendimentoProfissionalRepo extends ChangeNotifier {
  ChamadoNovo? chamado;
  ServicoAceito? servico;
  EtapaAtendimento etapa = EtapaAtendimento.combinando;
  DateTime? inicio;

  /// Quando chegou ao endereço (a espera conta daqui).
  DateTime? chegouEm;

  /// RN-80: espera que já passou (no relógio da tela).
  Duration get jaEsperou => chegouEm == null
      ? Duration.zero
      : clock.now().difference(chegouEm!) * Prazos.aceleracao;

  /// RN-101: entregas enviadas neste valor (à distância).
  int get entregas => _trabalho?.entregas.length ?? _entregas;
  int _entregas = 0;

  /// O trabalho à distância como está no servidor (nulo = demonstração).
  TrabalhoDistancia? get _trabalho {
    final c = chamado;
    return c == null || !c.distancia
        ? null
        : trabalhosDistancia.doPedido(
            conversasProfissional.doCliente(c.cliente)?.idPedido,
          );
  }

  /// Chegou novidade do trabalho à distância.
  void mudouTrabalho() {
    if (_trabalho != null) notifyListeners();
  }

  /// RN-99: prévias protegidas enviadas (sem limite).
  int get previas => _trabalho?.previas ?? _previas;
  int _previas = 0;

  /// RN-32/RN-240: os novos valores mandados neste serviço, na ordem. A
  /// situação é a do servidor.
  final _novosValores = <NovoValor>[];
  Timer? _venceNovoValor;

  List<NovoValor> get novosValores => [
    for (final n in _novosValores)
      if (n.pedido == null || n.pedido == pedidoEmConversa) n,
  ];

  /// O que ainda espera o cliente (só um por vez).
  NovoValor? get novoValorPendente =>
      novosValores.where((n) => n.esperando).firstOrNull;

  int get novosValoresRecusados => novosValores
      .where((n) => n.situacao == SituacaoNovoValor.recusada)
      .length;

  /// RN-240: "Novo valor" ativo? (Não vale para serviço novo depois de
  /// concluído, RN-181: esse começa outro atendimento.)
  bool get podeEnviarNovoValor =>
      novoValorPendente == null &&
      novosValoresRecusados < Limites.novosValoresRecusados;

  /// RN-240: texto do "Novo valor" desativado (nulo = ativo ou só
  /// esperando a resposta).
  String? avisoNovoValor({required String cliente, required bool feminino}) =>
      novosValoresRecusados < Limites.novosValoresRecusados
      ? null
      : '${feminino ? 'A' : 'O'} $cliente recusou '
            '$novosValoresRecusados valores. Conclua o combinado ou encerre '
            'cobrando a visita.';

  /// Chegou um novo valor ou a resposta dele. Falso = nada mudou.
  bool receberNovoValor(NovoValor n) {
    final i = _novosValores.indexWhere((x) => x.id == n.id);
    if (i >= 0 && _novosValores[i].situacao == n.situacao) return false;
    if (i < 0) {
      _novosValores.add(n);
    } else {
      _novosValores[i] = n;
    }
    // RN-246: entra na linha do tempo.
    final cliente = servico?.cliente ?? chamado?.cliente ?? '';
    switch (n.situacao) {
      case SituacaoNovoValor.pendente:
        registroAtendimentos.registrar(
          cliente,
          'novo valor',
          quem: 'profissional',
        );
      case SituacaoNovoValor.confirmada:
        registroAtendimentos.registrar(
          cliente,
          'novo valor confirmado',
          quem: 'cliente',
        );
      case SituacaoNovoValor.recusada:
        registroAtendimentos.registrar(
          cliente,
          'novo valor recusado',
          quem: 'cliente',
        );
      case SituacaoNovoValor.expirada:
    }
    if (servico case final s?) servico = comNovoValor(s);
    // RN-229: venceu sem resposta: a tela libera mandar outro.
    _venceNovoValor?.cancel();
    if (novoValorPendente case final p?) {
      _venceNovoValor = Timer(
        p.valeAte.difference(clock.now()) + const Duration(milliseconds: 50),
        notifyListeners,
      );
    }
    notifyListeners();
    return true;
  }

  /// O serviço com o último novo valor confirmado (ou como estava).
  ServicoAceito comNovoValor(ServicoAceito s) {
    final n = novosValores
        .where((n) => n.situacao == SituacaoNovoValor.confirmada)
        .lastOrNull;
    return n == null || n.total == s.valor ? s : s.comValor(n.total);
  }

  /// RN-101: ainda pode mandar entrega?
  bool get podeEntregar =>
      _trabalho?.podeEntregar ?? entregas < RegrasDistancia.maxEntregas;

  /// Pode mandar prévia (parado enquanto o cliente ou o suporte responde).
  bool get podeMandarPrevia => _trabalho?.trabalhando ?? true;

  /// RN-103: o sinal é liberado na 1ª entrega.
  bool get sinalLiberado => entregas > 0;

  bool get ativo => chamado != null || servico != null;

  /// RN-39/RN-167: conferência do código na porta (nula à distância).
  ConferenciaCodigo? codigo;

  /// RN-166: a posição só é enviada entre "Estou a caminho" e o código
  /// digitado (ou "Cliente não apareceu", que encerra o atendimento).
  bool get enviandoLocalizacao {
    final s = servico;
    if (s == null || s.distancia) return false;
    return etapa == EtapaAtendimento.aCaminho ||
        etapa == EtapaAtendimento.noLocal;
  }

  /// Quantas posições foram enviadas ao cliente (protótipo).
  int posicoesEnviadas = 0;

  /// RN-166: manda a posição ao cliente; fora do trecho permitido, não
  /// manda nada (devolve false).
  bool enviarPosicao() {
    if (!enviandoLocalizacao) return false;
    posicoesEnviadas++;
    return true;
  }

  /// RN-39/RN-167: o profissional digitou o código. Certo: o serviço
  /// começa sozinho ("Em andamento"). Errado 3 vezes: bloqueia.
  ResultadoCodigo digitarCodigo(String digitado, {DateTime? agora}) {
    final c = codigo;
    if (c == null) return ResultadoCodigo.bloqueado;
    return _depoisDoCodigo(c.conferir(digitado), agora);
  }

  /// RN-39/RN-167: resultado do código conferido no servidor
  /// ([codigoNoServidor]): o mesmo efeito de [digitarCodigo].
  ResultadoCodigo resultadoCodigo(ResultadoCodigo r, {DateTime? agora}) {
    codigo?.marcar(r);
    return _depoisDoCodigo(r, agora);
  }

  ResultadoCodigo _depoisDoCodigo(ResultadoCodigo r, DateTime? agora) {
    if (r == ResultadoCodigo.certo) {
      iniciar(agora ?? clock.now());
      // RN-246: o código na porta entra na linha do tempo.
      registroAtendimentos.registrar(
        servico?.cliente ?? chamado?.cliente ?? '',
        'código',
        quem: 'profissional',
      );
    }
    notifyListeners();
    return r;
  }

  /// RN-131/RN-132: chats encerrados pelo Tatu porque o cliente foi
  /// suspenso, pelo nome do cliente. Só leitura; o histórico fica.
  final encerrados = <String, Encerramento>{};

  /// RN-321: conversas em que o cliente cancelou, pelo nome do cliente.
  /// Só leitura, com o resumo do que o profissional recebe.
  final cancelados = <String, ClienteCancelou>{};

  /// 23d · RN-321: cancelamento com o profissional a caminho, esperando a
  /// tela cheia (a tela de "A caminho" consome com [consumirAvisoCancelado]).
  ClienteCancelou? avisoCancelado;

  /// RN-321: chegou o cancelamento do cliente (servidor ou outra janela).
  /// O atendimento acaba e o profissional continua online.
  void clienteCancelou({
    required double recebe,
    double? km,
    bool aCaminho = false,
    bool distancia = false,
    DateTime? agora,
  }) {
    final c = chamado;
    final cliente = c?.cliente ?? servico?.cliente;
    if (cliente == null) return;
    final x = ClienteCancelou(
      cliente: cliente,
      feminino: c?.feminino ?? servico?.feminino ?? false,
      em: agora ?? clock.now(),
      recebe: recebe,
      km: km,
      aCaminho: aCaminho || etapa != EtapaAtendimento.combinando,
      distancia: distancia,
    );
    registroAtendimentos.registrar(cliente, 'cancelado', quem: 'cliente');
    _limpar();
    cancelados[cliente] = x;
    if (x.aCaminho) avisoCancelado = x;
    notifyListeners();
  }

  void consumirAvisoCancelado() => avisoCancelado = null;

  /// RN-325: negociação parada há 30 min, encerrada pelo Tatu. Nada é
  /// cobrado, não conta contra ninguém e ele continua online.
  void encerradaSemResposta({DateTime? agora}) {
    final c = chamado;
    // À distância, o prazo pode acabar sem entrega no meio do trabalho.
    if (c == null || (servico != null && !c.distancia)) return;
    _limpar();
    cancelados[c.cliente] = ClienteCancelou(
      cliente: c.cliente,
      feminino: c.feminino,
      em: agora ?? clock.now(),
      semResposta: true,
    );
    notifyListeners();
  }

  /// Ponto do atendimento atual (RN-131: a visita conta a partir do "a
  /// caminho").
  PontoAtendimento get ponto => switch (etapa) {
    EtapaAtendimento.combinando =>
      servico == null
          ? PontoAtendimento.combinando
          : PontoAtendimento.confirmado,
    EtapaAtendimento.aCaminho => PontoAtendimento.aCaminho,
    EtapaAtendimento.noLocal => PontoAtendimento.noLocal,
    EtapaAtendimento.emServico => PontoAtendimento.emServico,
  };

  AtendimentoAberto get _aberto {
    final s = servico;
    return AtendimentoAberto(
      ponto: ponto,
      visita: s?.visita ?? 0,
      servico: s?.valor ?? 0,
      sinal: s?.sinal ?? 0,
      entregas: entregas,
    );
  }

  /// RN-129/RN-131: o cliente deste atendimento foi suspenso. O Tatu
  /// encerra o atendimento; o profissional recebe pelo que já fez e pode
  /// ficar online de novo.
  Encerramento? clienteSuspenso() {
    final cliente = chamado?.cliente ?? servico?.cliente;
    if (cliente == null) return null;
    final e = RegrasSuspensao.clienteSuspenso(_aberto);
    _limpar();
    encerrados[cliente] = e;
    notifyListeners();
    return e;
  }

  /// RN-56/RN-129: [cliente] ficou suspenso por uma denúncia de assédio
  /// ou discriminação. Se é o atendimento atual, vale a RN-131; se não,
  /// a conversa só fica encerrada (nada a cobrar).
  Encerramento clienteSuspensoNo(String cliente) {
    if ((chamado?.cliente ?? servico?.cliente) == cliente) {
      return clienteSuspenso()!;
    }
    final e = RegrasSuspensao.clienteSuspenso(
      const AtendimentoAberto(ponto: PontoAtendimento.combinando),
    );
    encerrados[cliente] = e;
    notifyListeners();
    return e;
  }

  /// RN-129/RN-130: a conta deste profissional foi suspensa: o
  /// atendimento acaba na hora (reserva liberada, sinal sem entrega
  /// devolvido ao cliente).
  Encerramento? profissionalSuspenso({DateTime? agora}) {
    if (!ativo) return null;
    final e = RegrasSuspensao.profissionalSuspenso(
      _aberto,
      agora ?? clock.now(),
    );
    restaurar();
    return e;
  }

  void restaurar() {
    encerrados.clear();
    cancelados.clear();
    avisoCancelado = null;
    _limpar();
    notifyListeners();
  }

  /// Sem atendimento em andamento (os encerrados ficam).
  void _limpar() {
    valorCombinado = false;
    chamado = null;
    servico = null;
    etapa = EtapaAtendimento.combinando;
    inicio = null;
    chegouEm = null;
    _entregas = 0;
    _previas = 0;
    _venceNovoValor?.cancel();
    _novosValores.clear();
    codigo = null;
    posicoesEnviadas = 0;
    metrosDoEndereco = 0;
    espera = null;
    metrosAteCliente = null;
    lugar = null;
    eu = null;
    rota = null;
  }

  /// RN-99: mandou uma prévia protegida.
  void enviarPrevia() {
    _previas++;
    notifyListeners();
  }

  /// RN-101: mandou uma entrega (no máximo 2).
  void enviarEntrega() {
    if (!podeEntregar) return;
    _entregas++;
    notifyListeners();
  }

  /// Aceitou o chamado: começa a combinar o valor no chat.
  void aceitar(ChamadoNovo c) {
    // RN-321: chamado novo com o mesmo cliente: o cancelado anterior sai.
    cancelados.remove(c.cliente);
    chamado = c;
    servico = null;
    valorCombinado = false;
    etapa = EtapaAtendimento.combinando;
    inicio = null;
    chegouEm = null;
    _entregas = 0;
    _previas = 0;
    notifyListeners();
  }

  /// #272: o cliente já confirmou o valor, mas ele ainda não saiu.
  bool valorCombinado = false;

  void combinou() {
    if (valorCombinado) return;
    valorCombinado = true;
    notifyListeners();
  }

  /// Selo da Atividade e do Início: a etapa, com "Combinado" quando o
  /// valor já foi confirmado (o cliente vê o mesmo).
  String get selo => etapa == EtapaAtendimento.combinando && valorCombinado
      ? 'Combinado'
      : etapa.selo;

  /// Quantas de [etapasAtendimento] já aconteceram.
  int get feitas =>
      etapa == EtapaAtendimento.combinando && valorCombinado ? 2 : etapa.feitas;

  /// #239: reabriu o app no meio do atendimento: o selo mostra a etapa
  /// do servidor (antes voltava "Combinando").
  void etapaDoServidor(
    String situacao, {
    DateTime? chegouEm,
    DateTime? iniciadoEm,
  }) {
    this.chegouEm = chegouEm;
    inicio = iniciadoEm;
    if (situacao == 'valor_confirmado') return combinou();
    final e = switch (situacao) {
      'a_caminho' => EtapaAtendimento.aCaminho,
      'chegou' => EtapaAtendimento.noLocal,
      'em_servico' || 'aguardando_confirmacao' => EtapaAtendimento.emServico,
      _ => null,
    };
    if (e == null || e == etapa) return;
    etapa = e;
    notifyListeners();
  }

  /// Valor combinado: indo até o cliente. [continuando]: reabriu o app e
  /// já tinha saído; fica na etapa em que estava (#243).
  void irAteCliente(ServicoAceito s, {bool continuando = false}) {
    metrosAteCliente = null;
    servico = comNovoValor(s);
    if (!continuando || etapa == EtapaAtendimento.combinando) {
      etapa = EtapaAtendimento.aCaminho;
    }
    // RN-95: à distância não tem código.
    codigo = s.distancia ? null : ConferenciaCodigo(s.codigo);
    notifyListeners();
  }

  void chegou() {
    etapa = EtapaAtendimento.noLocal;
    chegouEm = clock.now();
    metrosDoEndereco = 0;
    notifyListeners();
  }

  /// #238: metros até o cliente enquanto está a caminho (o servidor
  /// calcula a cada posição mandada); nulo = ainda não se sabe.
  double? metrosAteCliente;

  /// Pontos no mapa: o endereço do cliente (RN-28: só depois do valor
  /// confirmado) e onde o profissional está.
  Posicao? lugar;
  Posicao? eu;

  void noMapa({Posicao? lugar, Posicao? eu}) {
    this.lugar = lugar ?? this.lugar;
    this.eu = eu ?? this.eu;
    notifyListeners();
  }

  /// #262: o caminho pelas ruas até o cliente (nulo = só as fotos).
  Rota? rota;

  /// O que falta do caminho (nulo sem rota ou fora dela).
  TrechoRota? get trecho {
    final r = rota, p = eu;
    if (r == null || p == null) return null;
    final t = r.daqui(p);
    return t.fora ? null : t;
  }

  void comRota(Rota r) {
    rota = r;
    notifyListeners();
  }

  void andou(double metros) {
    metrosAteCliente = metros;
    notifyListeners();
  }

  /// RN-253: distância até o endereço (do GPS; no protótipo, simulada).
  double metrosDoEndereco = 0;

  /// RN-253: longe do endereço o tempo de espera para.
  bool get longeDoEndereco => metrosDoEndereco > Limites.raioEsperaMetros;

  /// RN-253: posição nova (protótipo e testes).
  void moverPara(double metros) {
    metrosDoEndereco = metros;
    notifyListeners();
  }

  /// #335: a espera contada pelo servidor (nula = contada na tela, nos
  /// exemplos): quanto já valeu, há quanto tempo está longe e quando chegou.
  ({Duration contada, Duration? longeHa, DateTime lida})? espera;

  void esperaDoServidor({required Duration contada, Duration? longeHa}) {
    if (!ativo) return;
    espera = (contada: contada, longeHa: longeHa, lida: clock.now());
    metrosDoEndereco = longeHa == null ? 0 : Limites.raioEsperaMetros + 1;
    notifyListeners();
  }

  /// RN-253: o servidor encerrou por distância. A tela da espera, se
  /// estiver aberta, avisa e fecha.
  bool acabouPorDistancia = false;

  void encerradoPorDistancia() {
    if (!ativo) return;
    acabouPorDistancia = true;
    notifyListeners();
    acabouPorDistancia = false;
    encerrar();
  }

  void iniciar(DateTime quando) {
    etapa = EtapaAtendimento.emServico;
    inicio = quando;
    notifyListeners();
  }

  /// Cancelou, saiu, não houve acordo ou terminou.
  void encerrar() {
    if (!ativo) return;
    _limpar();
    notifyListeners();
  }
}

final atendimentoProfissional = AtendimentoProfissionalRepo();

/// RN-39/RN-167: no app de verdade o código é conferido no servidor (o
/// profissional nunca o recebe). Nulo = conferido aqui mesmo (modo duas
/// telas e testes). A resposta nula é falta de internet.
Future<ResultadoCodigo?> Function(String digitado)? codigoNoServidor;
