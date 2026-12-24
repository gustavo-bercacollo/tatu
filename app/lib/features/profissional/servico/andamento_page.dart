import '../../../data/aviso_mensagem.dart';

import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../../../shared/widgets/mapa_ruas.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:clock/clock.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../data/exemplos.dart';
import '../../../data/conversa_servidor.dart' show horaDe;
import '../../../data/conversas_profissional.dart';
import '../../../data/atendimento_profissional.dart';
import '../../../data/deslocamento.dart';
import '../../../data/duas_telas/ponte.dart';
import '../../../data/fim_atendimento.dart';
import '../../../data/limites.dart';
import '../../../data/login.dart';
import '../../../data/pagamento.dart';
import '../../../data/pedidos.dart';
import '../../../data/prazos.dart';
import '../../../data/regras_distancia.dart';
import '../../../data/regras_valor.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../core/theme/tatu_theme.dart';
import '../../../data/navegacao.dart';
import '../../../data/novo_valor.dart';
import '../../../data/profissional.dart';
import '../../../data/seguranca.dart';
import '../../../data/servico_profissional.dart';
import '../../../shared/formatadores.dart';
import '../../../shared/widgets/marcador_mapa.dart';
import '../../../shared/widgets/avatar_usuario.dart';
import '../../../shared/widgets/avatar_iniciais.dart';
import '../../../shared/widgets/aviso_topo.dart';
import '../../../shared/widgets/back_circle_button.dart';
import '../../../shared/widgets/folha.dart';
import '../../../shared/widgets/grupo_cartao.dart';
import '../../../shared/widgets/mapa_falso.dart';
import '../../../shared/widgets/nota_icone.dart';
import '../../../shared/widgets/opcao_selecionavel.dart';
import '../../../data/retorno.dart';
import '../../entrada/camera_prova_page.dart';
import '../chamado/enviar_valor_sheet.dart' show pedirNovoValor;
import 'cliente_cancelou_page.dart';
import 'codigo_porta.dart';
import 'conclusao_page.dart';
import 'rota.dart';
import '../../entrada/seguranca.dart';
import '../../entrada/ligacao_page.dart';
import '../mensagens/mensagens_profissional_page.dart';

/// #380 · RN-168: a conversa do atendimento, por cima da tela dele.
void _abrirConversa(BuildContext context) {
  final a = atendimentoProfissional;
  final cliente = a.servico?.cliente ?? a.chamado?.cliente;
  // Recém-combinada, a conversa ainda pode estar sem o número do pedido.
  final c =
      conversasProfissional.doCliente(cliente) ??
      conversasProfissional.emAndamento
          .where((c) => c.chamado.cliente == cliente)
          .firstOrNull;
  if (c != null) {
    return abrirConversaProfissional(context, c, doAtendimento: true);
  }
  mostrarAvisoTopo(
    context,
    tipo: TipoAvisoTopo.erro,
    titulo: 'Não deu para abrir',
    texto: 'A conversa ainda não chegou. Tente de novo em instantes.',
  );
}

/// #335: pede o fim ao servidor. Nulo = ele recusou (já avisado) e nada
/// muda na tela; [valor] nulo = sem internet, vai sozinho depois. Sem
/// servidor (exemplos), vale o [local].
Future<({double? valor})?> _encerrarComServidor(
  BuildContext context,
  FimAtendimento fim,
  double local,
) async {
  final servidor = encerrarNoServidor;
  if (servidor == null) return (valor: local);
  try {
    final valor = await servidor(fim);
    // A conversa vai para "Anteriores" (só leitura).
    if (atendimentoProfissional.chamado case final c?) {
      conversasProfissional.cancelar(c);
    }
    return (valor: valor);
  } on ErroLogin catch (e) {
    if (context.mounted) {
      mostrarAvisoTopo(
        context,
        tipo: TipoAvisoTopo.erro,
        titulo: 'Não deu para encerrar',
        texto: e.mensagem,
      );
    }
    return null;
  }
}

/// P24 · A caminho do cliente: rota no mapa, endereço, "Abrir rota" e
/// "Cheguei", que só libera perto do local (protótipo: depois de
/// [chegaEm]) e com a localização ligada. Perto, vira "Quase lá" com o
/// aviso no topo. Depois do "Cheguei": "Peça o código" (RN-39/RN-167);
/// "Ver tempo de espera" mostra "Aguardando a Ana" com a espera de
/// [Prazos.esperaCliente] (RN-80) e "Cliente não apareceu" (RN-81).
/// RN-166: enquanto a tela está aberta, a posição vai para o cliente
/// (só até o código ou o "Cliente não apareceu").
class ACaminhoPage extends StatefulWidget {
  const ACaminhoPage({
    super.key,
    this.servico = servicoExemplo,
    this.chegaEm = const Duration(seconds: 5),
    this.perto = false,
    this.chegou = false,
    this.esperou = Duration.zero,
    this.longe = false,
  });

  /// RN-253: abre com o profissional longe do endereço (testes).
  final bool longe;

  /// Com [chegou]: quanto da espera já passou (testes).
  final Duration esperou;

  final ServicoAceito servico;
  final Duration chegaEm;

  /// Abre já perto do local (testes).
  final bool perto;

  /// Abre já no local (para os testes).
  final bool chegou;

  @override
  State<ACaminhoPage> createState() => _ACaminhoPageState();
}

class _ACaminhoPageState extends State<ACaminhoPage> {
  /// #285: o aviso do topo não repete o que esta tela já mostra.
  bool _naFrente() => mounted && ModalRoute.of(context)?.isCurrent == true;

  late bool _perto = widget.perto || widget.chegou;
  late bool _chegou = widget.chegou;
  Timer? _timer;

  /// RN-80: quando tocou em "Cheguei" (começa a espera).
  DateTime? _chegouEm;
  Timer? _relogioEspera;

  /// RN-253: espera já contada (relógio do protótipo), desde quando está
  /// contando (nulo = parado, longe do endereço) e desde quando está longe.
  Duration _esperado = Duration.zero;
  DateTime? _contandoDesde;
  DateTime? _longeDesde;
  bool _encerrou = false;

  /// RN-80: com o código pedido, o profissional pode ver a espera.
  bool _verEspera = false;

  /// Quanto do mapa a folha cobre.
  double _folhaAltura = 0;

  /// RN-166: manda a posição ao cliente de tempos em tempos.
  Timer? _posicao;

  @override
  void initState() {
    super.initState();
    telasDoAtendimento.add(_naFrente);
    // 23d · RN-321: o cliente cancelou com ele a caminho.
    atendimentoProfissional
      ..addListener(_clienteCancelou)
      ..addListener(_andou);
    if (widget.longe) atendimentoProfissional.moverPara(300);
    if (widget.chegou) _comecarEspera(widget.esperou);
    _posicao = Timer.periodic(
      const Duration(seconds: 5),
      (_) => atendimentoProfissional.enviarPosicao(),
    );
    // No app de verdade, "perto" vem do GPS (metrosAteCliente).
    if (!_perto && Exemplos.ligados) {
      _timer = Timer(widget.chegaEm, () {
        if (mounted) setState(() => _perto = true);
      });
    }
    // Atendimento novo: o alerta do anterior não continua.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => seguranca.atendimentoNovo(outro: widget.servico.cliente),
    );
    // #242: pede só se a localização do aparelho está mesmo desligada.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!await navegacao.conferirLocalizacao()) await _pedirLocalizacao();
    });
  }

  @override
  void dispose() {
    telasDoAtendimento.remove(_naFrente);
    atendimentoProfissional
      ..removeListener(_clienteCancelou)
      ..removeListener(_andou);
    _timer?.cancel();
    _relogioEspera?.cancel();
    _posicao?.cancel();
    super.dispose();
  }

  /// #238: posição nova: o mapa e o "chegou perto" acompanham.
  void _andou() {
    if (!mounted) return;
    if (atendimentoProfissional.acabouPorDistancia) return _saiuDoEndereco();
    // #335: vale o tempo contado pelo servidor.
    final e = atendimentoProfissional.espera;
    if (e != null && _chegouEm != null && e != _esperaLida) {
      _esperaLida = e;
      _esperado = e.contada;
      _contandoDesde = e.longeHa == null ? e.lida : null;
      _longeDesde = e.longeHa == null ? null : e.lida.subtract(e.longeHa!);
    }
    setState(() {});
  }

  ({Duration contada, Duration? longeHa, DateTime lida})? _esperaLida;

  /// 23d · RN-321: abre a tela cheia "A [cliente] cancelou".
  void _clienteCancelou() {
    final x = atendimentoProfissional.avisoCancelado;
    if (x == null || !mounted) return;
    atendimentoProfissional.consumirAvisoCancelado();
    _timer?.cancel();
    _relogioEspera?.cancel();
    _posicao?.cancel();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => ClienteCancelouPage(cancelamento: x)),
    );
  }

  /// RN-80: começa a contar a espera pelo cliente. Protótipo: o relógio
  /// anda [Prazos.aceleracao] vezes mais rápido.
  void _comecarEspera([Duration jaPassou = Duration.zero]) {
    final agora = clock.now();
    _chegouEm = agora.subtract(jaPassou ~/ Prazos.aceleracao);
    _esperado = jaPassou;
    _contandoDesde = agora;
    _longeDesde = null;
    _conferirEndereco();
    _relogioEspera?.cancel();
    _relogioEspera = Timer.periodic(const Duration(milliseconds: 250), (t) {
      if (!mounted) return t.cancel();
      _conferirEndereco();
      setState(() {});
    });
  }

  static Duration _passou(DateTime desde) =>
      clock.now().difference(desde) * Prazos.aceleracao;

  /// RN-253: o tempo só conta a até 200 m do endereço. Longe, para;
  /// voltando, continua de onde parou. Longe por mais de 5 min, acaba.
  void _conferirEndereco() {
    final longe = atendimentoProfissional.longeDoEndereco;
    final agora = clock.now();
    if (longe && _contandoDesde != null) {
      _esperado += _passou(_contandoDesde!);
      _contandoDesde = null;
      _longeDesde = agora;
    } else if (!longe && _contandoDesde == null) {
      _contandoDesde = agora;
      _longeDesde = null;
    }
    // No app de verdade quem encerra é o servidor (#335).
    if (longe &&
        _voltarEm == Duration.zero &&
        atendimentoProfissional.espera == null) {
      _saiuDoEndereco();
    }
  }

  /// RN-253: quanto falta para voltar ao endereço (zero = acabou).
  Duration get _voltarEm {
    final l = _longeDesde;
    if (l == null) return Limites.voltarAoEndereco;
    final r = Limites.voltarAoEndereco - _passou(l);
    return r.isNegative ? Duration.zero : r;
  }

  bool get _longe => _contandoDesde == null && _chegouEm != null;

  /// Espera contada até agora.
  Duration get _contado =>
      _esperado +
      (_contandoDesde == null ? Duration.zero : _passou(_contandoDesde!));

  /// Quanto falta da espera (zero quando acabou).
  Duration get _restante {
    if (_chegouEm == null) return Prazos.esperaCliente;
    final r = Prazos.esperaCliente - _contado;
    return r.isNegative ? Duration.zero : r;
  }

  /// RN-253: longe do endereço por mais de 5 min: o atendimento acaba,
  /// nada é cobrado do cliente (que vê o aviso de imprevisto, RN-44) e
  /// conta 1 abandono.
  void _saiuDoEndereco() {
    if (_encerrou) return;
    _encerrou = true;
    _relogioEspera?.cancel();
    atendimentoProfissional.encerrar();
    profissional.registrarAbandono();
    // Na mesma conta podem existir pedidos dela como cliente: só no exemplo.
    if (encerrarNoServidor == null) pedidos.profissionalSaiuDoEndereco();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      mostrarAvisoTopo(
        context,
        tipo: TipoAvisoTopo.info,
        titulo: 'Atendimento encerrado',
        texto:
            'Você ficou longe do endereço por mais de '
            '${Limites.voltarAoEndereco.inMinutes} min. Nada foi cobrado e '
            'conta 1 abandono.',
      );
      Navigator.of(context).popUntil((r) => r.isFirst);
    });
    // O aviso do servidor chega sem nada mudar na tela: pede um quadro.
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// RN-81/RN-250: a espera acabou e o cliente não apareceu: encerra o
  /// chamado e recebe só a taxa de deslocamento (nunca a visita), sem
  /// taxa do Tatu. Não conta como visita sem serviço (RN-63); conta para
  /// as ausências suspeitas (RN-255).
  Future<void> _clienteNaoApareceu() async {
    final s = widget.servico;
    final a = s.feminino ? 'A' : 'O';
    final d = Deslocamento(km: s.distanciaKm, visita: s.visita);
    final valor = reais(d.valor);
    final daVisita = d.valor < RegrasDeslocamento.taxa(s.distanciaKm);
    final sim = await confirmar(
      context,
      titulo: '$a ${s.primeiroNome} não apareceu?',
      texto: daVisita
          ? 'Você recebe $valor (o valor da visita), sem taxa do Tatu.'
          : 'Você recebe $valor de deslocamento (${d.conta}), sem taxa '
                'do Tatu.',
      confirmar: 'Encerrar e receber $valor',
      cancelar: 'Esperar mais',
      iconeAviso: false,
    );
    if (!sim || !mounted || _encerrou) return;
    _encerrou = true;
    final r = await _encerrarComServidor(
      context,
      FimAtendimento.naoApareceu,
      d.valor,
    );
    if (r == null) {
      _encerrou = false;
      return;
    }
    if (!mounted) return;
    _relogioEspera?.cancel();
    atendimentoProfissional.encerrar();
    profissional.registrarNaoApareceu();
    if (r.valor case final cobrado?) {
      mostrarAvisoTopo(
        context,
        tipo: TipoAvisoTopo.certo,
        titulo: 'Deslocamento recebido',
        texto: '$a ${s.primeiroNome} pagou ${reais(cobrado)} de deslocamento.',
      );
    }
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Future<void> _pedirLocalizacao() async {
    if (!mounted) return;
    final s = widget.servico;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LocalizacaoCaminhoPage(
          cliente: s.primeiroNome,
          feminino: s.feminino,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.servico;
    // RN-39: chegou: pede o código (o serviço começa sozinho).
    if (_chegou && !_verEspera) {
      return DigitarCodigoView(
        servico: s,
        onVerEspera: () => setState(() => _verEspera = true),
        onIniciou: (agora) => Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => EmAndamentoPage(servico: s, inicio: agora),
          ),
        ),
      );
    }
    final localizacao = navegacao.localizacaoAtiva;
    final metros = atendimentoProfissional.metrosAteCliente;
    final trecho = atendimentoProfissional.trecho;
    final perto =
        (_perto || (metros != null && metros <= Limites.raioEsperaMetros)) &&
        localizacao &&
        !_chegou;
    // "Cheguei" libera perto do endereço; sem resposta do GPS ele também
    // libera (senão o atendimento trava), e enquanto se testa sem
    // pagamento de verdade (PagamentoTeste) libera sempre.
    final podeChegar =
        perto ||
        (!Exemplos.ligados &&
            localizacao &&
            (metros == null || PagamentoTeste.ligado));
    final daCliente = '${s.feminino ? 'da' : 'do'} ${s.primeiroNome}';
    final km = s.distanciaKm.toStringAsFixed(1).replaceAll('.', ',');
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: MapaRuas(
              base: _folhaAltura,
              cliente: atendimentoProfissional.lugar,
              fotoCliente: AvatarIniciais(
                nome: s.cliente,
                tamanho: TatuMedidas.marcadorMapa,
                foto: conversasProfissional.fotoDe(s.cliente),
              ),
              profissional: _chegou ? null : atendimentoProfissional.eu,
              caminho: _chegou ? null : trecho?.pontos,
              fotoProfissional: AvatarUsuario(
                nome: profissional.nome,
                tamanho: TatuMedidas.marcadorMapa,
              ),
              desenho: LayoutBuilder(
                builder: (context, c) => Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: const MapaFalso(),
                        foregroundPainter: _chegou ? _NoLocal() : const _Rota(),
                      ),
                    ),
                    MarcadorMapa(
                      centro: _chegou
                          ? _NoLocal.centro(c.biggest)
                          : _Rota.cliente(c.biggest),
                      avatar: AvatarIniciais(
                        nome: s.cliente,
                        tamanho: TatuMedidas.marcadorMapa,
                        foto: conversasProfissional.fotoDe(s.cliente),
                      ),
                    ),
                    if (!_chegou)
                      MarcadorMapa(
                        centro: _Rota.eu(c.biggest, perto: perto),
                        avatar: AvatarUsuario(
                          nome: profissional.nome,
                          tamanho: TatuMedidas.marcadorMapa,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                TatuMedidas.margem,
                TatuMedidas.topo,
                TatuMedidas.margem,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: PointerInterceptor(
                      child: Semantics(
                        button: true,
                        label: 'Voltar',
                        child: Material(
                          color: TatuColors.bg,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => Navigator.of(context).maybePop(),
                            child: const SizedBox(
                              width: 36,
                              height: 36,
                              child: Icon(TablerIcons.chevron_left, size: 20),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (perto) ...[
                    const SizedBox(height: 8),
                    AvisoEscuro(
                      icone: const Icon(
                        TablerIcons.map_pin,
                        color: TatuColors.onAction,
                        size: 22,
                      ),
                      titulo: 'Você chegou perto $daCliente',
                      texto:
                          'Toque em “Cheguei” para avisá-${s.feminino ? 'la' : 'lo'}.',
                    ),
                  ],
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: PointerInterceptor(
              child: MedirAltura(
                aoMudar: (h) => setState(() => _folhaAltura = h),
                child: Container(
                  constraints: const BoxConstraints(
                    maxWidth: TatuMedidas.larguraMax,
                  ),
                  decoration: const BoxDecoration(
                    color: TatuColors.bg,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(TatuMedidas.raioFolha),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        TatuMedidas.margem,
                        10,
                        TatuMedidas.margem,
                        TatuMedidas.base,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const AlcaFolha(),
                          const SizedBox(height: 16),
                          if (_chegou) ...[
                            ..._aguardando(s),
                            const SizedBox(height: 10),
                            // RN-39: sem botão de começar; o código inicia.
                            FilledButton(
                              onPressed: () =>
                                  setState(() => _verEspera = false),
                              child: const Text('Digitar o código'),
                            ),
                            const SizedBox(height: 10),
                            // RN-81/RN-253: só depois de 10 min contados (e
                            // perto do endereço).
                            FilledButton(
                              style: tatuBotaoSecundario(),
                              onPressed: _restante == Duration.zero && !_longe
                                  ? _clienteNaoApareceu
                                  : null,
                              child: const Text('Cliente não apareceu'),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _longe
                                  ? 'Longe por mais de '
                                        '${Limites.voltarAoEndereco.inMinutes} '
                                        'min, o atendimento acaba sem cobrança.'
                                  : _restante == Duration.zero
                                  ? 'A espera acabou.'
                                  : 'Libera depois de '
                                        '${Prazos.esperaCliente.inMinutes} min '
                                        'de espera.',
                              textAlign: TextAlign.center,
                              style: _longe
                                  ? TatuTexto.nota.copyWith(
                                      color: TatuColors.warningTexto,
                                    )
                                  : TatuTexto.nota,
                            ),
                          ] else ...[
                            Text(
                              perto ? 'Quase lá' : 'A caminho $daCliente',
                              style: TatuTexto.tituloFolha,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              perto
                                  ? '${metros?.round() ?? 200} m $daCliente'
                                  : trecho != null
                                  ? 'Chegada em ${trecho.minutos} min · ${(trecho.metros / 1000).toStringAsFixed(1).replaceAll('.', ',')} km'
                                  : metros != null
                                  ? 'Faltam ${(metros / 1000).toStringAsFixed(1).replaceAll('.', ',')} km'
                                  : s.minutos == 0
                                  ? 'Calculando a distância…'
                                  : 'Chegada em ${s.minutos} min · $km km',
                              style: TatuTexto.detalhe,
                            ),
                            const SizedBox(height: TatuMedidas.entreItens + 4),
                            CartaoEndereco(servico: s),
                            const SizedBox(height: TatuMedidas.entreItens + 4),
                            FilledButton(
                              style: tatuBotaoSecundario(),
                              onPressed: () => abrirRota(
                                context,
                                s,
                                lugar: atendimentoProfissional.lugar,
                              ),
                              // #262: a rota já está na tela.
                              child: Text(
                                trecho == null
                                    ? 'Abrir rota'
                                    : 'Abrir em outro app',
                              ),
                            ),
                            const SizedBox(height: 10),
                            FilledButton(
                              style: podeChegar ? null : tatuBotaoSecundario(),
                              onPressed: podeChegar
                                  ? () {
                                      atendimentoProfissional.chegou();
                                      // RN-80: o cliente vê a porta.
                                      ponte?.enviar({'tipo': 'cheguei'});
                                      _comecarEspera();
                                      setState(() => _chegou = true);
                                    }
                                  : null,
                              child: const Text('Cheguei'),
                            ),
                            const SizedBox(height: 10),
                            if (!localizacao)
                              Center(
                                child: LinkAzul(
                                  'Ativar localização',
                                  onTap: _pedirLocalizacao,
                                ),
                              )
                            else
                              Text(
                                podeChegar ? 'Toque quando estiver na porta.' : '“Cheguei” libera quando você estiver perto.',
                                textAlign: TextAlign.center,
                                style: TatuTexto.nota,
                              ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// RN-80: "Aguardando a Ana" com o tempo de espera.
  List<Widget> _aguardando(ServicoAceito s) {
    final c = _chegouEm ?? clock.now();
    final hora =
        '${c.hour.toString().padLeft(2, '0')}:'
        '${c.minute.toString().padLeft(2, '0')}';
    final r = _restante;
    final acabou = r == Duration.zero;
    final tempo = minSeg(r);
    final passou = 1 - r.inMilliseconds / Prazos.esperaCliente.inMilliseconds;
    // RN-253: longe do endereço, o tempo para (laranja).
    final longe = _longe;
    final cor = longe
        ? TatuColors.warningTexto
        : acabou
        ? TatuColors.danger
        : TatuColors.textPrimary;
    return [
      Text(
        'Aguardando ${s.feminino ? 'a' : 'o'} ${s.primeiroNome}',
        style: TatuTexto.tituloFolha,
      ),
      const SizedBox(height: 4),
      Text(
        'Você chegou às $hora · ${s.feminino ? 'ela' : 'ele'} foi '
        '${s.feminino ? 'avisada' : 'avisado'}',
        style: TatuTexto.detalhe,
      ),
      const SizedBox(height: TatuMedidas.entreItens + 4),
      Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        decoration: BoxDecoration(
          color: TatuColors.fill,
          borderRadius: BorderRadius.circular(TatuMedidas.raioCampo),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    longe ? 'Tempo de espera · parado' : 'Tempo de espera',
                    style: TatuTexto.nota.copyWith(
                      fontWeight: FontWeight.w500,
                      color: longe ? TatuColors.warningTexto : null,
                    ),
                  ),
                ),
                Text(
                  tempo,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: cor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: passou.clamp(0, 1).toDouble(),
                minHeight: 6,
                backgroundColor: TatuColors.circle,
                color: longe
                    ? TatuColors.warning
                    : acabou
                    ? TatuColors.danger
                    : TatuColors.action,
              ),
            ),
          ],
        ),
      ),
      // RN-253: "Você saiu do endereço · Volte em m:ss".
      if (longe) ...[
        const SizedBox(height: TatuMedidas.entreItens),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
          decoration: BoxDecoration(
            color: TatuColors.warningSoft,
            borderRadius: BorderRadius.circular(TatuMedidas.raioCampo),
          ),
          child: Row(
            children: [
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: TatuColors.warning,
                  shape: BoxShape.circle,
                ),
                child: const Text(
                  '!',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: TatuColors.onAction,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Você saiu do endereço',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: TatuColors.warningTexto,
                  ),
                ),
              ),
              Text(
                'Volte em ${minSeg(_voltarEm)}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  fontFeatures: [FontFeature.tabularFigures()],
                  color: TatuColors.warningTexto,
                ),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: TatuMedidas.entreItens + 4),
      Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              style: tatuBotaoSecundario(),
              onPressed: () => _abrirConversa(context),
              icon: const Icon(TablerIcons.message_circle, size: 20),
              label: const Text('Mensagem'),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: FilledButton.icon(
              style: tatuBotaoSecundario(),
              // RN-140: a caminho, no local ou em serviço: ainda não
              // concluiu, então dá para ligar pelo Tatu.
              onPressed: () => ligarPeloTatu(
                context,
                atendimentoProfissional.servico?.cliente ?? 'Cliente',
                profissional: true,
              ),
              icon: const Icon(TablerIcons.phone, size: 20),
              label: const Text('Ligar'),
            ),
          ),
        ],
      ),
    ];
  }
}

/// P25 · Serviço em andamento: cliente, valor, início, escudo de
/// segurança no topo e "Concluir e cobrar". À distância (P111): sem
/// escudo (RN-98), sem visita e com "Enviar a entrega" (RN-96).
class EmAndamentoPage extends StatelessWidget {
  const EmAndamentoPage({
    super.key,
    this.servico = servicoExemplo,
    required this.inicio,
  });

  final ServicoAceito servico;
  final DateTime inicio;

  /// RN-32: o serviço com o novo valor que o cliente já confirmou.
  ServicoAceito get _atual => atendimentoProfissional.comNovoValor(servico);

  /// RN-32/RN-240: pede o novo valor e manda. Ele só aparece como enviado
  /// depois que o servidor guardou.
  Future<void> _novoValor(BuildContext context) async {
    final s = _atual;
    final novo = await pedirNovoValor(
      context,
      cliente: s.primeiroNome,
      feminino: s.feminino,
      visita: s.visita.toDouble(),
      servico: (s.valor - s.visita).toDouble(),
    );
    if (novo == null) return;
    final servidor = enviarNovoValorNoServidor;
    if (servidor == null) {
      final n = atendimentoProfissional.novosValores.length + 1;
      atendimentoProfissional.receberNovoValor(
        NovoValor(
          id: 'aqui-$n',
          visita: s.visita.toDouble(),
          servico: novo,
          valeAte: clock.now().add(RegrasValor.validadeDo(distancia: false)),
        ),
      );
      return;
    }
    try {
      await servidor(novo);
    } on ErroLogin catch (e) {
      if (!context.mounted) return;
      mostrarAvisoTopo(
        context,
        tipo: TipoAvisoTopo.erro,
        titulo: 'O valor não foi enviado',
        texto: e.mensagem,
      );
    }
  }

  /// RN-31/RN-171: conclui, mas não cobra na hora: o cliente recebe a
  /// notificação e confirma. O profissional espera em "Aguardando a Ana
  /// confirmar" (e já pode ficar online).
  Future<void> _concluir(BuildContext context) async {
    final s = servico;
    // P57 · RN-40: no local, só conclui com 1 foto do serviço pronto,
    // pela câmera do app (ela protege o profissional num retorno).
    if (!s.distancia) {
      final foto = await tirarFotoProva(
        context,
        titulo: 'Foto do serviço pronto',
        aviso: 'Obrigatória para concluir',
        texto:
            'Ela protege você se ${s.feminino ? 'a' : 'o'} '
            '${s.cliente.split(' ').first} reclamar depois.',
      );
      if (foto == null || !context.mounted) return;
      provasServico.fotoServicoPronto = foto;
    }
    profissional.registrarVisita(semServico: false);
    // RN-32: o cliente pode ter confirmado um novo valor durante a foto.
    final feito = _atual;
    atendimentoProfissional.encerrar();
    // RN-31: o cliente recebe para confirmar.
    ponte?.enviar({'tipo': 'concluiu'});
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => ConclusaoServicoPage(servico: feito)),
    );
  }

  /// Encerra sem serviço: só a visita é cobrada.
  Future<void> _soVisita(BuildContext context) async {
    final s = servico;
    final nome = s.cliente.split(' ').first;
    final visita = reaisInteiros(s.visita);
    final sim = await confirmar(
      context,
      titulo: 'Encerrar e cobrar só a visita?',
      texto:
          '${s.feminino ? 'A' : 'O'} $nome paga $visita pela visita. '
          'O serviço não é cobrado. Isso fica no seu histórico.',
      aviso: 'Muitas visitas sem serviço pausam sua conta.',
      confirmar: 'Encerrar e cobrar $visita',
      cancelar: 'Voltar',
      esquerda: true,
    );
    if (!sim || !context.mounted) return;
    final r = await _encerrarComServidor(
      context,
      FimAtendimento.soVisita,
      s.visita.toDouble(),
    );
    if (r == null || !context.mounted) return;
    profissional.registrarVisita(semServico: true);
    atendimentoProfissional.encerrar();
    // O aviso fica no Overlay raiz e continua na Home.
    if (r.valor case final cobrado?) {
      mostrarAvisoTopo(
        context,
        tipo: TipoAvisoTopo.certo,
        titulo: 'Visita cobrada',
        texto: '$nome pagou ${reais(cobrado)} pela visita.',
      );
    }
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: atendimentoProfissional,
    builder: (context, _) => _tela(context),
  );

  Widget _tela(BuildContext context) {
    final s = _atual;
    final pendente = s.distancia
        ? null
        : atendimentoProfissional.novoValorPendente;
    final hora =
        '${inicio.hour.toString().padLeft(2, '0')}:'
        '${inicio.minute.toString().padLeft(2, '0')}';
    return Scaffold(
      backgroundColor: TatuColors.surfaceGrouped,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: TatuMedidas.larguraMax),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                TatuMedidas.margem,
                TatuMedidas.topo,
                TatuMedidas.margem,
                TatuMedidas.base,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 36,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: BackCircleButton(),
                        ),
                        const Text(
                          'Em andamento',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        // RN-98: à distância ninguém vai até ninguém.
                        if (!s.distancia)
                          Align(
                            alignment: Alignment.centerRight,
                            child: BotaoEscudo(
                              servico: Atendimento.doServico(s, chegouAs: hora),
                            ),
                          ),
                      ],
                    ),
                  ),
                  ListenableBuilder(
                    listenable: seguranca,
                    builder: (_, _) => seguranca.alertaProfissional
                        ? const Padding(
                            padding: EdgeInsets.only(top: 10),
                            child: Center(
                              child: SeloAlertaAtivo(cliente: false),
                            ),
                          )
                        : const SizedBox(height: 10),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.only(top: 10),
                      children: [
                        // RN-89: valor aberto há mais de 7 dias.
                        if (RegrasValor.vencido(inicio, DateTime.now())) ...[
                          const CaixaAviso(
                            'Este valor está aberto há mais de 7 dias. '
                            'Conclua o serviço ou divida o trabalho em partes, '
                            'com um novo valor para cada uma.',
                          ),
                          const SizedBox(height: TatuMedidas.entreItens),
                        ],
                        Container(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
                          decoration: BoxDecoration(
                            color: TatuColors.bg,
                            borderRadius: BorderRadius.circular(
                              TatuMedidas.raioOpcao,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  AvatarIniciais(
                                    nome: s.cliente,
                                    tamanho: 44,
                                    foto: conversasProfissional.fotoDe(
                                      s.cliente,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          s.cliente,
                                          style: const TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${s.descricao} · ${reais(s.valor)}',
                                          style: TatuTexto.detalhe,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              const Divider(
                                height: 1,
                                color: TatuColors.hairline,
                              ),
                              const SizedBox(height: 16),
                              if (s.distancia)
                                // RN-101/RN-103: sinal e entregas.
                                ListenableBuilder(
                                  listenable: atendimentoProfissional,
                                  builder: (_, _) {
                                    final a = atendimentoProfissional;
                                    return Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            s.sinal > 0
                                                ? 'Sinal ${reaisInteiros(s.sinal)} · '
                                                      '${a.sinalLiberado ? 'liberado' : 'sai na 1ª entrega'}'
                                                : 'À distância · iniciado às $hora',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TatuTexto.nota,
                                          ),
                                        ),
                                        Text(
                                          'Entregas: ${a.entregas} de '
                                          '${RegrasDistancia.maxEntregas}',
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                )
                              else
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Iniciado às $hora',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TatuTexto.detalhe,
                                      ),
                                    ),
                                    const SizedBox(
                                      width: 8,
                                      height: 8,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: TatuColors.online,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const Text(
                                      'Em serviço',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: TatuColors.onlineTexto,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: TatuMedidas.entreItens + 8),
                        if (s.distancia) ...[
                          // RN-99: prévias protegidas à vontade.
                          CartaoAcao(
                            icone: const Icon(TablerIcons.lock, size: 22),
                            titulo: 'Enviar prévia protegida',
                            detalhe:
                                '${s.feminino ? 'A' : 'O'} ${s.primeiroNome} vê, '
                                'mas não baixa. Mande quantas quiser.',
                            onTap: () => Navigator.of(context).pop('previa'),
                          ),
                          const SizedBox(height: TatuMedidas.entreItens),
                        ],
                        if (s.distancia)
                          CartaoAcao(
                            icone: const Icon(TablerIcons.pencil, size: 22),
                            titulo: 'Precisa mudar o valor?',
                            detalhe:
                                'Avise ${s.feminino ? 'a' : 'o'} '
                                '${s.primeiroNome} pelo chat. O novo valor é '
                                'enviado depois de concluir este serviço.',
                            onTap: () => _abrirConversa(context),
                          )
                        else
                          _CartaoNovoValor(
                            servico: s,
                            onMudar: () => _novoValor(context),
                            onConversa: () => _abrirConversa(context),
                          ),
                      ],
                    ),
                  ),
                  if (s.distancia)
                    // RN-96/RN-100: à distância quem conclui é o cliente;
                    // o profissional manda a entrega (no máximo 2).
                    ListenableBuilder(
                      listenable: atendimentoProfissional,
                      builder: (_, _) {
                        final a = atendimentoProfissional;
                        final n = a.entregas;
                        final max = RegrasDistancia.maxEntregas;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              n == 0
                                  ? 'Você tem $max entregas. Mande quando tiver certeza.'
                                  : a.podeEntregar
                                  ? 'Você tem mais ${max - n} entrega. É a última.'
                                  : 'Entregas enviadas. Aguardando '
                                        '${s.feminino ? 'a' : 'o'} '
                                        '${s.primeiroNome} aprovar.',
                              textAlign: TextAlign.center,
                              style: TatuTexto.nota,
                            ),
                            const SizedBox(height: TatuMedidas.entreItens),
                            FilledButton(
                              onPressed: a.podeEntregar
                                  ? () => Navigator.of(context).pop('entrega')
                                  : null,
                              child: const Text('Enviar entrega'),
                            ),
                          ],
                        );
                      },
                    )
                  else ...[
                    Text(
                      pendente != null
                          // RN-32: sem confirmação, vale o combinado.
                          ? 'O novo valor ainda não foi confirmado. Se '
                                'concluir agora, vale ${reais(s.valor)}.'
                          // RN-31: o cliente confirma antes de ser cobrado.
                          : 'Ao concluir, ${s.feminino ? 'a' : 'o'} '
                                '${s.primeiroNome} confirma e é cobrad'
                                '${s.feminino ? 'a' : 'o'}.',
                      textAlign: TextAlign.center,
                      style: TatuTexto.nota,
                    ),
                    const SizedBox(height: TatuMedidas.entreItens),
                    FilledButton(
                      onPressed: () => _concluir(context),
                      child: const Text('Concluir serviço'),
                    ),
                  ],
                  if (s.visita > 0) ...[
                    const SizedBox(height: 4),
                    LinkAzul(
                      'Encerrar e cobrar só a visita',
                      onTap: () => _soVisita(context),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Cliente com avatar de iniciais e botão de mensagem à direita.
class LinhaCliente extends StatelessWidget {
  const LinhaCliente({
    super.key,
    required this.titulo,
    required this.detalhe,
    required this.onMensagem,
  });

  final String titulo;
  final String detalhe;
  final VoidCallback onMensagem;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        AvatarIniciais(nome: titulo, tamanho: 44),
        const SizedBox(width: TatuMedidas.entreItens),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(detalhe, style: TatuTexto.nota),
            ],
          ),
        ),
        Semantics(
          button: true,
          label: 'Mensagem',
          child: GestureDetector(
            onTap: onMensagem,
            child: const IconeCirculo(TablerIcons.message_circle),
          ),
        ),
      ],
    );
  }
}

/// Cartão cinza com o endereço revelado.
class CartaoEndereco extends StatelessWidget {
  const CartaoEndereco({super.key, required this.servico});

  final ServicoAceito servico;

  @override
  Widget build(BuildContext context) => _CartaoCinza(
    icone: TablerIcons.map_pin,
    titulo: servico.rua,
    detalhe: servico.referencia.isEmpty ? null : servico.referencia,
  );
}

/// Cartão cinza com o serviço e o valor combinado.
class CartaoServico extends StatelessWidget {
  const CartaoServico({
    super.key,
    required this.servico,
    this.comObservacao = false,
  });

  final ServicoAceito servico;
  final bool comObservacao;

  @override
  Widget build(BuildContext context) => _CartaoCinza(
    icone: TablerIcons.tool,
    titulo: servico.descricao,
    detalhe: comObservacao && servico.observacao.isNotEmpty
        ? servico.observacao
        : null,
    direita: reais(servico.valor),
  );
}

class _CartaoCinza extends StatelessWidget {
  const _CartaoCinza({
    required this.icone,
    required this.titulo,
    this.detalhe,
    this.direita,
  });

  final IconData icone;
  final String titulo;
  final String? detalhe;
  final String? direita;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: TatuColors.fill,
        borderRadius: BorderRadius.circular(TatuMedidas.raioCampo),
      ),
      child: Row(
        children: [
          Icon(icone, size: 20, color: TatuColors.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: detalhe != null
                        ? FontWeight.w600
                        : FontWeight.w400,
                  ),
                ),
                if (detalhe != null) ...[
                  const SizedBox(height: 2),
                  Text(detalhe!, style: TatuTexto.nota),
                ],
              ],
            ),
          ),
          if (direita != null) ...[
            const SizedBox(width: 8),
            Text(
              direita!,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ],
        ],
      ),
    );
  }
}

/// Rota no mapa, de você até o cliente; as fotos vão por cima, em [eu] e
/// [cliente].
class _Rota extends CustomPainter {
  const _Rota();

  static Offset _o(Size s, double x, double y) =>
      Offset(x * s.width / 393, y * s.height / 852);

  static Offset cliente(Size s) => _o(s, 262, 380);

  /// [perto]: quase no endereço.
  static Offset eu(Size s, {required bool perto}) =>
      perto ? _o(s, 222, 322) : _o(s, 90, 90);

  @override
  void paint(Canvas canvas, Size size) {
    // Medidas do desenho (393 × 852).
    final sx = size.width / 393;
    final sy = size.height / 852;
    final a = eu(size, perto: false);
    final d = cliente(size);
    final rota = Path()
      ..moveTo(a.dx, a.dy)
      ..cubicTo(120 * sx, 130 * sy, 140 * sx, 230 * sy, 175 * sx, 275 * sy)
      ..cubicTo(205 * sx, 315 * sy, 255 * sx, 330 * sy, d.dx, d.dy);
    canvas.drawPath(
      rota,
      Paint()
        ..color = TatuColors.action
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_Rota oldDelegate) => false;
}

/// No local: círculo verde em volta da foto do cliente.
class _NoLocal extends CustomPainter {
  static Offset centro(Size s) => Offset(s.width * .5, s.height * .25);

  @override
  void paint(Canvas canvas, Size size) {
    final c = centro(size);
    canvas.drawCircle(c, 44, Paint()..color = TatuColors.radar);
    canvas.drawCircle(
      c,
      44,
      Paint()
        ..color = TatuColors.online.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_NoLocal oldDelegate) => false;
}

/// RN-32/RN-240: "Precisa mudar o valor?": manda, espera a resposta ou diz
/// por que não dá mais.
class _CartaoNovoValor extends StatelessWidget {
  const _CartaoNovoValor({
    required this.servico,
    required this.onMudar,
    required this.onConversa,
  });

  final ServicoAceito servico;
  final VoidCallback onMudar;
  final VoidCallback onConversa;

  @override
  Widget build(BuildContext context) {
    final a = atendimentoProfissional;
    final s = servico;
    final ela = '${s.feminino ? 'a' : 'o'} ${s.primeiroNome}';
    if (a.novoValorPendente case final n?) {
      return CartaoAcao(
        icone: const Icon(
          TablerIcons.clock,
          size: 22,
          color: TatuColors.warningTexto,
        ),
        titulo: 'Novo valor: ${reais(n.total)}',
        detalhe:
            'Aguardando $ela confirmar. '
            'Vale até ${horaDe(n.valeAte)}.',
        onTap: onConversa,
      );
    }
    final parou = a.avisoNovoValor(
      cliente: s.primeiroNome,
      feminino: s.feminino,
    );
    if (parou != null) {
      return CartaoAcao(
        icone: const Icon(
          TablerIcons.pencil,
          size: 22,
          color: TatuColors.textDisabled,
        ),
        titulo: 'Precisa mudar o valor?',
        corTitulo: TatuColors.textDisabled,
        detalhe: parou,
        onTap: onConversa,
      );
    }
    final ultimo = a.novosValores.lastOrNull;
    final quem = '${s.feminino ? 'A' : 'O'} ${s.primeiroNome}';
    return CartaoAcao(
      icone: const Icon(TablerIcons.pencil, size: 22),
      titulo: 'Precisa mudar o valor?',
      detalhe: switch (ultimo?.situacao) {
        SituacaoNovoValor.recusada =>
          '$quem recusou ${reais(ultimo!.total)}. Vale o combinado. Dá para '
              'mandar mais um.',
        SituacaoNovoValor.confirmada =>
          '$quem confirmou ${reais(ultimo!.total)}.',
        SituacaoNovoValor.expirada || SituacaoNovoValor.pendente =>
          '${reais(ultimo!.total)} venceu sem resposta. Vale o combinado.',
        null => 'Mande o novo total e $ela confirma.',
      },
      onTap: onMudar,
    );
  }
}
