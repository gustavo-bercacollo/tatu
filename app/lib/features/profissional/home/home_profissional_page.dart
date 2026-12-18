import '../../../data/conexao.dart';
import '../../../data/exemplos.dart';
import '../../../data/dicas.dart' show RegrasDicas;
import '../../../data/guardado/fila_acoes.dart';
import '../../../data/guardado/guardados.dart';
import '../../../shared/widgets/esqueleto.dart';
import '../../../data/ganhos.dart' show ganhos;
import '../../../shared/widgets/dica.dart';
import '../../entrada/dicas/dicas_page.dart' show abrirSecaoDicas;
import '../../../data/duas_telas/ponte.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../data/seguranca.dart';
import '../../entrada/seguranca.dart';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../core/theme/tatu_theme.dart';
import '../../../data/ajuda.dart';
import '../../../data/modo_app.dart';
import '../../../data/conversa_servidor.dart' show horaDe;
import '../../../data/profissional.dart';
import '../../../shared/widgets/nota_icone.dart';
import 'localizacao_sempre_page.dart';
import '../../../data/servico_profissional.dart';
import '../../../shared/widgets/conta_pausada.dart';
import '../../../data/retorno.dart';
import '../../../shared/widgets/retorno.dart' show PedirRevisao;
import '../../../shared/formatadores.dart';
import '../../../shared/widgets/abas_cliente.dart';
import '../../../data/atendimento_profissional.dart';
import '../../cliente/ajuda/abrir_ajuda.dart';
import '../../../shared/widgets/avatar_usuario.dart';
import '../../../shared/widgets/aviso_topo.dart';
import '../../../shared/widgets/folha.dart';
import '../../../shared/widgets/mapa_falso.dart';
import '../abas.dart';
import 'receber_chamados.dart';
import '../cadastro/resultado_page.dart';
import '../cadastro/verificacao_page.dart';
import 'situacao_cadastro.dart';
import '../cadastro/boas_vindas_profissional_page.dart';
import '../cadastro/pix_page.dart';
import '../perfil/perfil_profissional_page.dart';
import '../../../data/conversas_profissional.dart';
import '../chamado/chat_profissional_page.dart';
import '../chamado/novo_chamado_page.dart';
import '../../../data/espera_cliente.dart';
import '../../../data/aviso_chamado.dart';
import 'espera_cliente_painel.dart';
import '../../../data/aceites.dart';
import '../../entrada/documentos_legais_page.dart';
import '../../../core/localizacao.dart';
import '../../../shared/widgets/mapa_ruas.dart';
import '../../../shared/widgets/ponto_buscando.dart';
import '../atividade/atividade_profissional_page.dart';

import 'package:pointer_interceptor/pointer_interceptor.dart';

/// P19–P21 · Home do profissional: mapa e painel offline/online.
/// O app sempre abre offline. Na primeira vez, mostra a dica do botão.
class HomeProfissionalPage extends StatefulWidget {
  const HomeProfissionalPage({
    super.key,
    this.chamadoEm = const Duration(seconds: 5),
  });

  /// Protótipo: tempo online até chegar um chamado de exemplo.
  final Duration chamadoEm;

  @override
  State<HomeProfissionalPage> createState() => _HomeProfissionalPageState();
}

class _HomeProfissionalPageState extends State<HomeProfissionalPage>
    with SingleTickerProviderStateMixin {
  /// #287: online, os anéis do mapa respiram bem de leve.
  late final AnimationController _pulso = AnimationController(
    vsync: this,
    duration: TatuMedidas.duracaoPulsoMapa,
  );
  late final Animation<double> _respira = CurvedAnimation(
    parent: _pulso,
    curve: Curves.easeInOut,
  ).drive(Tween(begin: 0, end: .6));

  void _pulsar() {
    final mexer =
        profissional.online &&
        PontoBuscando.pulsar &&
        !MediaQuery.disableAnimationsOf(context);
    if (mexer == _pulso.isAnimating) return;
    mexer ? _pulso.repeat(reverse: true) : _pulso.reset();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pulsar();
  }

  /// Chamados de demonstração que já chegaram nesta tela.
  int _chamadosNaDemo = 0;

  Timer? _chamado;

  // Modo duas telas: chamados vindos da janela do cliente.
  StreamSubscription<Recado>? _recados;
  final _vistos = <String>{};
  bool _online = false;

  @override
  void initState() {
    super.initState();
    // Reabre neste modo na próxima vez (sempre offline).
    lembrarModo(ModoApp.profissional);
    profissional.addListener(_mudou);
    esperaCliente.addListener(_escolheu);
    _recados = ponte?.recados.listen(_chegou);
    chamadoIndisponivel.addListener(_indisponivel);
    _mudou();
    // #247: o mapa do Início mostra onde ele está (sem pedir nada).
    if (!Exemplos.ligados) conhecerPosicao().ignore();
    // #275: voltou dos Ajustes: confere a localização de novo.
    _aoVoltar = AppLifecycleListener(
      onResume: () {
        if (!Exemplos.ligados) conhecerPosicao().ignore();
      },
    );
    // RN-151: versão nova dos documentos bloqueia até aceitar.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) verificarDocumentos(context, tipo: TipoAceite.profissional);
    });
  }

  late final AppLifecycleListener _aoVoltar;

  @override
  void dispose() {
    _aoVoltar.dispose();
    _pulso.dispose();
    profissional.removeListener(_mudou);
    esperaCliente.removeListener(_escolheu);
    chamadoIndisponivel.removeListener(_indisponivel);
    _recados?.cancel();
    _chamado?.cancel();
    super.dispose();
  }

  /// RN-304: o cliente escolheu: o chat abre sozinho, de qualquer aba.
  void _escolheu() {
    if (!mounted || esperaCliente.escolhido == null) return;
    final c = esperaCliente.pegarEscolhido()!;
    // Modo duas telas: a conversa fica guardada na lista de Mensagens,
    // com a mesma 1ª mensagem que o cliente vê.
    final conversa = esperaCliente.idRemoto == null
        ? null
        : conversasProfissional.comecarAoVivo(
            c,
            mensagens: const [
              ('Oi! Aceitei seu pedido. Posso ir agora.', true),
            ],
          );
    final nav = Navigator.of(context);
    final rota = ModalRoute.of(context);
    nav.popUntil((r) => r == rota);
    nav.push(
      MaterialPageRoute(
        builder: (_) => ChatProfissionalPage(
          chamado: c,
          escolheuVoce: true,
          mensagens: const [],
          conversa: conversa,
        ),
      ),
    );
  }

  /// RN-340: abriu por "Ver chamado", mas o chamado já saiu.
  void _indisponivel() {
    if (!mounted) return;
    mostrarAvisoTopo(
      context,
      titulo: 'Este chamado não está mais disponível',
      texto: 'Outro profissional aceitou ou o tempo acabou.',
    );
  }

  /// RN-305: o aviso "escolheu outro" some no próximo chamado.
  void _abrirChamado(Widget tela) {
    if (esperaCliente.escolheuOutroDe != null) esperaCliente.fecharAviso();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => tela));
  }

  void _chegou(Recado r) {
    if (r['tipo'] != 'chamado' || !mounted) return;
    // RN-302: esperando o cliente escolher, não chegam outros chamados.
    if (esperaCliente.aguardando) return;
    final distancia = r['distancia'] == true;
    // Só chega a quem está online naquela profissão e modo (RN-11, RN-93).
    if (!profissional.recebeChamadoDe(
      r['servico'] as String,
      distancia: distancia,
    )) {
      return;
    }
    if (ModalRoute.of(context)?.isCurrent != true) return;
    final id = r['id'] as String;
    if (!_vistos.add(id)) return;
    // RN-310: descrição inteira, anexos e dados da cliente do pedido.
    _abrirChamado(
      NovoChamadoPage(
        idRemoto: id,
        chamado: ChamadoNovo.deRecado(r),
        // RN-18: abriu depois (pelo aviso): o relógio segue o do servidor.
        restante: (r['restante'] as num?)?.toInt(),
      ),
    );
  }

  /// Quanto do mapa o painel cobre.
  double _folha = 0;

  /// Ao ficar online, um chamado chega depois de alguns segundos
  /// (uma vez por período online).
  void _mudou() {
    // #217: a análise terminou: "Cadastro aprovado!" ou V9, uma vez.
    if (profissional.analiseTerminou case final v?) {
      profissional.analiseTerminou = null;
      Future.microtask(() {
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => v == Verificacao.aprovada
                ? const AprovadoPage()
                : const ReprovadoPage(),
          ),
        );
      });
    }
    if (profissional.online == _online) return;
    _online = profissional.online;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _pulsar();
    });
    _chamado?.cancel();
    // Fase real: nenhum chamado inventado (só da outra janela ou, na
    // fase 3, do servidor).
    if (!_online || ponte != null || !Exemplos.ligados) return;
    _chamado = Timer(widget.chamadoEm, () {
      if (!mounted || !profissional.online) return;
      if (esperaCliente.aguardando) return; // RN-302
      if (ModalRoute.of(context)?.isCurrent != true) return;
      // RN-93: chega um chamado à distância só se ele recebe à distância
      // e não está recebendo chamados no local.
      final distancia =
          profissional.recebeDistancia && !profissional.recebeNoLocal;
      // Protótipo: o 1º chamado é normal; ficando online de novo, o
      // próximo vem de "Pedir de novo" (RN-178), e assim por diante.
      final deNovo = !distancia && (_chamadosNaDemo++).isOdd;
      _abrirChamado(
        NovoChamadoPage(
          chamado: distancia
              ? chamadoDistanciaExemplo
              : deNovo
              ? chamadoPediuDeNovo
              : chamadoExemplo,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        profissional,
        esperaCliente,
        filaAcoes,
        conexao,
        guardados,
        atendimentoProfissional,
      ]),
      builder: (context, _) {
        final p = profissional;
        final dica = !p.dicaVista;
        final esperando = esperaCliente.aguardando;
        return Scaffold(
          bottomNavigationBar: const AbasDoProfissional(
            ativa: AbaCliente.inicio,
          ),
          body: Stack(
            children: [
              // RN-302: na espera, a rota até o bairro do cliente.
              Positioned.fill(
                child: ValueListenableBuilder(
                  valueListenable: ultimaPosicao,
                  builder: (_, eu, _) => MapaRuas(
                    base: _folha,
                    area: p.online && !esperando,
                    pulso: _respira,
                    zoomMaximo: 17.2,
                    voltar: true,
                    cliente: eu,
                    fotoCliente: AvatarUsuario(
                      nome: p.nome,
                      tamanho: TatuMedidas.marcadorMapa,
                    ),
                    desenho: Stack(
                      fit: StackFit.expand,
                      children: [
                        CustomPaint(
                          painter: const MapaFalso(),
                          foregroundPainter: esperando
                              ? const RotaAteBairro()
                              : null,
                        ),
                        if (!esperando) Center(child: _Ponto(online: p.online)),
                      ],
                    ),
                  ),
                ),
              ),
              if (p.online)
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 72),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ListenableBuilder(
                        listenable: seguranca,
                        builder: (_, _) => seguranca.soMulheres
                            ? const SeloPreferencia('Só clientes mulheres')
                            : seguranca.soVerificados
                            ? const SeloPreferencia('Só clientes verificados')
                            : const SizedBox.shrink(),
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
                  child: PointerInterceptor(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            // Issue #153: foto à direita, como no cliente.
                            _Situacao(
                              online: p.online,
                              verificacao: p.verificacao,
                            ),
                            const Spacer(),
                            _Avatar(
                              nome: p.nome,
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const PerfilProfissionalPage(),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (p.pausada) ...[
                          const SizedBox(height: TatuMedidas.entreItens + 4),
                          // RN-244: não const: o "Entendi" redesenha.
                          // ignore: prefer_const_constructors
                          _ContaPausada(),
                          // RN-198: a pausa por faltas é automática.
                          if (p.pausadaPorFaltas && !p.comDivida)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Center(
                                child: PedirRevisao(
                                  decisao: DecisaoAutomatica.pausaPorFaltas,
                                  quem: p.nome,
                                  decididoEm: p.faltasRetorno.last,
                                  texto: 'Não foi isso? Pedir revisão',
                                ),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: PointerInterceptor(
                  child: MedirAltura(
                    aoMudar: (h) => setState(() => _folha = h),
                    child: _Painel(dica: dica),
                  ),
                ),
              ),
              if (dica) ...[
                Positioned.fill(
                  child: GestureDetector(
                    onTap: p.verDica,
                    child: const ColoredBox(color: TatuColors.scrim),
                  ),
                ),
                const Align(alignment: Alignment.bottomCenter, child: _Dica()),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Ponto extends StatelessWidget {
  const _Ponto({required this.online});

  final bool online;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: online ? 120 : 34,
      height: online ? 120 : 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: online ? TatuColors.radar : TatuColors.fillStrong,
      ),
      child: Container(
        width: 18,
        height: 18,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: online ? TatuColors.action : TatuColors.textSecondary,
          border: Border.all(color: TatuColors.bg, width: 3),
        ),
      ),
    );
  }
}

/// Aviso vermelho: conta pausada por muitas visitas sem serviço (RN-63)
/// ou por abandonos (RN-79).
class _ContaPausada extends StatelessWidget {
  const _ContaPausada();

  @override
  Widget build(BuildContext context) {
    final p = profissional;
    final pausa = p.pausa;
    // RN-192: a dívida bloqueia chamados até quitar.
    if (p.comDivida || pausa == null) {
      return AvisoContaPausada(
        motivo:
            'Você tem uma dívida ligada à sua conta no Tatu: '
            '${reais(p.divida)} de retorno. Fale com o suporte para quitar.',
        onSuporte: () => abrirSuporte(context, conteudoProfissional),
      );
    }
    // RN-244: o motivo, quando volta e "Entendi" (sem "fale com o
    // suporte"; da 3ª pausa em diante, o suporte analisa).
    return AvisoContaPausada.pausa(pausa, onEntendi: p.entenderPausa);
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.nome, required this.onTap});

  final String nome;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Perfil',
      child: Material(
        color: TatuColors.bg,
        shape: const CircleBorder(),
        elevation: 2,
        shadowColor: TatuColors.sombra,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: AvatarUsuario(nome: nome, tamanho: 40),
          ),
        ),
      ),
    );
  }
}

class _Situacao extends StatelessWidget {
  const _Situacao({required this.online, required this.verificacao});

  final bool online;
  final Verificacao verificacao;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: TatuColors.bg,
      shape: const StadiumBorder(),
      elevation: 2,
      shadowColor: TatuColors.sombra,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                // #217: laranja enquanto o cadastro não libera chamados.
                color: cadastroEsperando(verificacao)
                    ? TatuColors.warning
                    : online
                    ? TatuColors.online
                    : TatuColors.textSecondary,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              switch (verificacao) {
                Verificacao.emAnalise => 'Em análise',
                Verificacao.refazer => 'Falta um passo',
                _ => online ? 'Online' : 'Offline',
              },
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

/// Painel de baixo: situação, lembrete do Pix e botão online/offline.
class _Painel extends StatelessWidget {
  const _Painel({required this.dica});

  final bool dica;

  @override
  Widget build(BuildContext context) {
    final p = profissional;
    return Container(
      constraints: const BoxConstraints(maxWidth: TatuMedidas.larguraMax),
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
              const SizedBox(height: 18),
              if (esperaCliente.chamado case final c?)
                PainelEspera(chamado: c)
              else ...[
                // RN-305: o cliente escolheu outro; não conta contra ele.
                if (esperaCliente.escolheuOutroDe case final c?) ...[
                  AvisoEscolheuOutro(chamado: c),
                  const SizedBox(height: TatuMedidas.entreItens + 4),
                ],
                if (esperaCliente.semInternetDe case final c?) ...[
                  AvisoAceiteSemInternet(chamado: c),
                  const SizedBox(height: TatuMedidas.entreItens + 4),
                ],
                // Issue #164 (RN-355): 1ª vez, sem nada guardado, o servidor
                // ainda não disse se está online: esqueleto com brilho.
                if (!guardados.pronto('profissional'))
                  const _EsqueletoOnline()
                // Atendimento em curso: o Início mostra o cliente e a
                // etapa (antes dizia "Buscando chamados" no meio dele).
                else if (atendimentoProfissional.ativo) ...[
                  const Text(
                    'Atendimento em andamento',
                    style: TatuTexto.tituloFolha,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${atendimentoProfissional.servico?.cliente ?? atendimentoProfissional.chamado?.cliente ?? ''}'
                    ' · ${atendimentoProfissional.selo}',
                    style: TatuTexto.detalhe,
                  ),
                  const SizedBox(height: TatuMedidas.entreItens + 4),
                  FilledButton(
                    onPressed: () => abrirAtendimento(context),
                    child: const Text('Ver atendimento'),
                  ),
                ]
                // #217 (H1/H2): a situação do cadastro, no próprio Início.
                else if (cadastroEsperando(p.verificacao)) ...[
                  Text(
                    textosSituacao(p.verificacao).$1,
                    style: TatuTexto.tituloFolha,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    textosSituacao(p.verificacao).$2,
                    style: TatuTexto.detalhe,
                  ),
                  const SizedBox(height: TatuMedidas.entreItens + 4),
                  AcompanhamentoCadastro(verificacao: p.verificacao),
                ] else ...[
                  Text(
                    p.online ? 'Você está online' : 'Você está offline',
                    style: TatuTexto.tituloFolha,
                  ),
                  const SizedBox(height: 4),
                  // RN-11: com mais de uma profissão, a linha de baixo diz de
                  // quais recebe; o texto não repete as profissões.
                  // RN-10/RN-336: continua online com o app fechado.
                  Text(
                    p.online && conexao.semInternet
                        ? 'Sem internet. Os chamados chegam quando ela voltar.'
                        : p.online
                        ? 'Buscando chamados… Pode fechar o app.'
                        // Issue #169: o servidor ainda não sabe.
                        : filaAcoes.esperando(FilaAcoes.online)
                        ? 'Sem internet. Você sai da busca de chamados assim '
                              'que ela voltar.'
                        : conexao.semInternet
                        ? 'Para ficar online, conecte-se à internet.'
                        : p.profissoes.length > 1
                        ? 'Fique online para receber chamados.'
                        : 'Fique online para receber chamados perto de você.',
                    style: TatuTexto.detalhe,
                  ),
                ],
                if (p.online) const _AvisoSemLocalizacao(),
                // RN-337: sem "Permitir sempre", os chamados usam a última
                // localização enviada.
                if (p.online && !p.localizacaoSempre)
                  if (p.ultimaPosicaoEm case final em?) ...[
                    const SizedBox(height: TatuMedidas.entreItens),
                    NotaIcone(
                      icone: TablerIcons.map_pin_off,
                      texto:
                          'Sem localização com o app fechado. Os chamados '
                          'usam onde você estava às ${horaDe(em)}.',
                    ),
                  ],
                // P20b/P21c · RN-11: offline e online; toque abre P21d.
                if (p.profissoes.length > 1 &&
                    !cadastroEsperando(p.verificacao)) ...[
                  const SizedBox(height: TatuMedidas.entreItens + 4),
                  const LinhaProfissoes(),
                ],
                if (!p.temPix &&
                    !p.soGuardado &&
                    !cadastroEsperando(p.verificacao)) ...[
                  const SizedBox(height: TatuMedidas.entreItens + 4),
                  const _LembretePix(),
                ],
                // 20c · RN-326: offline, até o primeiro serviço.
                if (!p.online && ganhos.antesDoPrimeiroServico) ...[
                  const SizedBox(height: TatuMedidas.entreItens + 4),
                  CartaoDica(
                    titulo: 'Primeiros dias no Tatu?',
                    detalhe: 'Como receber mais chamados',
                    cinza: true,
                    onTap: () => abrirSecaoDicas(
                      context,
                      RegrasDicas.secaoPrimeirosDias,
                      doCliente: false,
                    ),
                  ),
                ],
                const SizedBox(height: TatuMedidas.entreItens + 4),
                // Na dica, o botão aparece por cima do escuro.
                Opacity(
                  opacity: dica ? 0 : 1,
                  child: BotaoOnline(online: p.online),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Título e frase da folha, em cinza, enquanto o servidor não respondeu.
class _EsqueletoOnline extends StatelessWidget {
  const _EsqueletoOnline();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Carregando',
    child: const Brilho(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FractionallySizedBox(widthFactor: 0.5, child: BlocoEsqueleto()),
          SizedBox(height: TatuMedidas.entreLinhas),
          FractionallySizedBox(widthFactor: 0.8, child: BlocoEsqueleto()),
        ],
      ),
    ),
  );
}

/// Botão "Ficar online" / "Ficar offline".
class BotaoOnline extends StatelessWidget {
  const BotaoOnline({super.key, required this.online, this.aro = false});

  final bool online;

  /// Aro branco em volta (na dica da primeira vez).
  final bool aro;

  @override
  Widget build(BuildContext context) {
    // #217 (H2): falta uma nova selfie: o botão leva direto a resolver.
    if (profissional.verificacao == Verificacao.refazer) {
      return FilledButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const CameraVerificacaoPage(
              etapa: EtapaFoto.selfie,
              refazendo: true,
            ),
          ),
        ),
        child: const Text('Tirar selfie de novo'),
      );
    }
    // #217 (H1): em análise, apagado e com cadeado; não faz nada.
    if (profissional.verificacao == Verificacao.emAnalise) {
      return FilledButton.icon(
        onPressed: null,
        icon: const Icon(TablerIcons.lock, size: 20),
        label: const Text('Ficar online'),
      );
    }
    final botao = online
        ? FilledButton(
            style: tatuBotaoSecundario(),
            // RN-355 (2): o botão espera o servidor confirmar.
            onPressed: profissional.onlineConfirmado
                ? () => profissional.ficarOnline(false)
                : null,
            child: const Text('Ficar offline'),
          )
        : FilledButton.icon(
            onPressed:
                profissional.pausada ||
                    !profissional.onlineConfirmado ||
                    (conexao.semInternet &&
                        profissional.verificacao != Verificacao.naoEnviada)
                ? null
                : () async {
                    // Veio de "Quero trabalhar" sem cadastro: o cadastro
                    // começa aqui, na hora de trabalhar (pedido do
                    // Gustavo, 07/12/2026).
                    if (profissional.verificacao == Verificacao.naoEnviada) {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const BoasVindasProfissionalPage(),
                        ),
                      );
                      return;
                    }
                    // RN-06/V9: recusado de vez não fica online.
                    if (profissional.verificacao == Verificacao.reprovada) {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const ReprovadoPage(),
                        ),
                      );
                      return;
                    }
                    profissional.verDica();
                    // RN-337: na 1ª vez, explica e pede "Permitir sempre".
                    await explicarLocalizacaoSempre(context);
                    if (!context.mounted) return;
                    // RN-10: aparece online na hora; se o servidor não
                    // aceitar, volta e avisa. O aviso é pego antes: o
                    // botão pode sair da tela enquanto espera.
                    final avisos = ScaffoldMessenger.of(context);
                    final erro = await profissional.entrarOnline();
                    if (erro == null || !avisos.mounted) return;
                    avisos
                      ..hideCurrentSnackBar()
                      ..showSnackBar(SnackBar(content: Text(erro)));
                  },
            icon: const Icon(TablerIcons.power, size: 20),
            label: const Text('Ficar online'),
          );
    if (!aro) return botao;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: const ShapeDecoration(
        color: TatuColors.bg,
        shape: StadiumBorder(),
      ),
      child: botao,
    );
  }
}

class _LembretePix extends StatelessWidget {
  const _LembretePix();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(TatuMedidas.raioCampo),
        border: Border.all(color: TatuColors.textPrimary, width: 1.5),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cadastre onde receber',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                SizedBox(height: 2),
                Text('Para cobrar pelo app.', style: TatuTexto.nota),
              ],
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, TatuMedidas.alturaChip),
              padding: const EdgeInsets.symmetric(horizontal: 18),
              textStyle: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const PixPage(doPerfil: true)),
            ),
            child: const Text('Cadastrar'),
          ),
        ],
      ),
    );
  }
}

/// Dica da primeira vez: balão sobre o botão "Ficar online".
class _Dica extends StatelessWidget {
  const _Dica();

  @override
  Widget build(BuildContext context) {
    final p = profissional;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: TatuMedidas.larguraMax),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            TatuMedidas.margem,
            0,
            TatuMedidas.margem,
            TatuMedidas.base,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 6),
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
                decoration: BoxDecoration(
                  color: TatuColors.bg,
                  borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.feminino
                          ? 'Pronta para começar?'
                          : 'Pronto para começar?',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Toque aqui quando quiser receber chamados. '
                      'Só quem está online recebe.',
                      style: TextStyle(fontSize: 15, height: 1.35),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: p.verDica,
                        style: TextButton.styleFrom(
                          foregroundColor: TatuColors.verified,
                          textStyle: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: const Text('Entendi'),
                      ),
                    ),
                  ],
                ),
              ),
              CustomPaint(size: const Size(22, 10), painter: _Bico()),
              const SizedBox(height: 8),
              // A dica é fixa na tela: o botão acompanha o servidor sozinho.
              ListenableBuilder(
                listenable: p,
                builder: (_, _) => BotaoOnline(online: p.online, aro: true),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bico extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.width / 2;
    final path = Path()
      ..moveTo(c - 11, 0)
      ..lineTo(c + 11, 0)
      ..lineTo(c, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = TatuColors.bg);
  }

  @override
  bool shouldRepaint(_Bico oldDelegate) => false;
}

/// "Trocar para modo cliente": se estiver online, pergunta antes (P21b).
Future<bool> podeTrocarParaCliente(BuildContext context) async {
  if (!profissional.online) return true;
  final trocar = await confirmar(
    context,
    icone: TablerIcons.alert_triangle,
    titulo: 'Ficar offline e trocar?',
    texto:
        'Você está online. Ao trocar para cliente, deixa de receber chamados.',
    confirmar: 'Trocar para cliente',
    cancelar: 'Continuar online',
  );
  if (trocar) profissional.ficarOnline(false);
  return trocar;
}

/// #275 · RN-337: online com a localização do celular desligada (ou sem
/// permissão): diz o que acontece e abre onde ativar.
class _AvisoSemLocalizacao extends StatelessWidget {
  const _AvisoSemLocalizacao();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: semLocalizacao,
    builder: (context, sem, _) => !sem
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: TatuMedidas.entreItens),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () async {
                await liberarLocalizacao();
                await conhecerPosicao();
              },
              child: const NotaIcone(
                icone: TablerIcons.map_pin_off,
                escura: true,
                texto:
                    'Localização desligada. Os chamados usam o último lugar '
                    'em que você estava. Toque para ativar.',
              ),
            ),
          ),
  );
}
