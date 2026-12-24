import '../../../data/anexos.dart';
import '../../../data/avaliacoes.dart';
import '../../../data/conta.dart';
import '../../../data/enderecos.dart';
import '../../../data/escolha_cliente.dart';
import '../../../data/pedido_servidor.dart' show ladoClienteEncontrado;
import '../../../data/duas_telas/lado_cliente.dart';
import '../../../data/duas_telas/ponte.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../data/encontrados.dart' show filaPara, inicioDaFila;
import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../core/theme/tatu_theme.dart';
import '../../../data/conversas.dart';
import '../../../data/guardado/guardados.dart';
import '../../../data/pedidos.dart';
import '../../../data/raio_busca.dart';
import '../../../data/seguranca.dart';
import '../../../shared/widgets/avatar_iniciais.dart';
import '../../../shared/widgets/abas_cliente.dart';
import '../../../shared/widgets/aviso_topo.dart';
import '../../../shared/widgets/espaco_anuncio.dart';
import '../../../shared/widgets/folha.dart';
import '../../../shared/widgets/mapa_falso.dart';
import '../../entrada/seguranca.dart';
import '../abas.dart';
import '../mensagens/chat_page.dart';
import 'encontrado_page.dart';
import 'ninguem_ativo_page.dart';
import '../../../data/exemplos.dart';
import '../../../shared/widgets/mapa_ruas.dart';
import '../../../shared/widgets/avatar_usuario.dart';

import 'package:pointer_interceptor/pointer_interceptor.dart';

/// Fase da busca mostrada na tela.
enum FaseBusca { inicio, expandindo }

/// Por que a busca recomeçou com [ProcurandoPage.anterior].
enum TrocaProfissional {
  /// O profissional cancelou (RN-44).
  cancelou,

  /// Não confirmou que vinha: voltou sozinho à busca (RN-77).
  naoConfirmou,

  /// O cliente trocou por atraso, sem custo (RN-78).
  atrasou,
}

/// Procurando um profissional: o pedido vai ao mesmo tempo para todos os
/// ativos por perto (radar no mapa). O raio expande sozinho a cada etapa
/// (RN-19: 2, 5, 10 e 20 km, 30 s cada, da configuração do servidor) e,
/// depois da última sem ninguém, a busca segue em segundo plano
/// ("Ninguém ativo").
/// Fechar (x) também deixa a busca em segundo plano.
///
/// Com [anterior], é a busca depois que esse profissional cancelou
/// ("Chamando outro profissional").
/// RN-311/RN-343: abre a tela da busca em segundo plano (Atividade e
/// faixa do Início). Ao sair dela, a busca volta para o segundo plano.
void abrirBuscaSegundoPlano(BuildContext context, BuscaSegundoPlano busca) {
  pedidos.cancelarBusca(busca);
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ProcurandoPage(
        servico: busca.servico,
        endereco: busca.endereco,
        descricao: busca.descricao,
        anexos: busca.anexos,
        distancia: busca.distancia,
      ),
    ),
  );
}

class ProcurandoPage extends StatefulWidget {
  const ProcurandoPage({
    super.key,
    required this.servico,
    required this.endereco,
    this.anterior,
    this.animar = true,
    this.fase = FaseBusca.inicio,
    this.direto,
    this.diretoFeminino = true,
    this.simularAceite = true,
    this.troca = TrocaProfissional.cancelou,
    this.distancia = false,
    this.descricao = '',
    this.anexos = const [],
    this.deNovo,
    this.trocas = 0,
    this.depoisDe,
  });

  /// RN-239/RN-309: trocas já usadas neste pedido ("Buscar de novo"
  /// conta uma).
  final int trocas;

  /// RN-309: buscar de novo começa depois de quem foi liberado.
  final int? depoisDe;

  /// O que a pessoa escreveu (RN-176: no "Pedir de novo", a descrição do
  /// pedido anterior).
  final String descricao;

  /// RN-139/RN-310: fotos e arquivos do pedido (vão para o profissional).
  final List<AnexoPedido> anexos;

  /// RN-176/RN-177: "Pedir de novo" com a mesma pessoa: aceito, abre a
  /// mesma conversa com um atendimento novo (RN-179).
  final PedidoConcluido? deNovo;

  /// RN-94: busca à distância, sem mapa nem raio, em ondas: primeiro os
  /// mais bem avaliados online, depois todos os online.
  final bool distancia;

  /// Motivo da nova busca quando há [anterior].
  final TrocaProfissional troca;

  /// Protótipo: alguém aceita depois de [aceitaEm] (nulo nos testes que
  /// esperam o raio expandir). Desligado depois de passar pela fila toda.
  final bool simularAceite;
  static Duration? aceitaEm = const Duration(seconds: 8);

  /// "Pedir de novo" com o mesmo profissional: chama só ele por
  /// [esperaDireto]; se não aceitar, chama todos os outros por perto.
  final String? direto;
  final bool diretoFeminino;

  static const esperaDireto = Duration(minutes: 2);

  final String servico;
  final String endereco;
  final PedidoAndamento? anterior;

  /// Desligado nas capturas de tela (imagem parada na [fase]).
  final bool animar;
  final FaseBusca fase;

  /// À distância (RN-94): tempo até a 2ª onda e até desistir. No local, as
  /// etapas do raio ([RaioBusca]).
  static const expandeEm = Duration(seconds: 60);
  static const desisteEm = Duration(seconds: 90);

  @override
  State<ProcurandoPage> createState() => _ProcurandoPageState();
}

class _ProcurandoPageState extends State<ProcurandoPage>
    with TickerProviderStateMixin {
  /// RN-19: no local, a busca dura as etapas do raio; à distância, as ondas.
  Duration get _total =>
      widget.distancia ? ProcurandoPage.desisteEm : RaioBusca.duracao;
  Duration get _expande =>
      widget.distancia ? ProcurandoPage.expandeEm : RaioBusca.porEtapa;
  int get _etapas => widget.distancia ? 3 : RaioBusca.etapas.length;

  late final _busca = AnimationController(
    vsync: this,
    duration: widget.direto == null ? _total : ProcurandoPage.esperaDireto,
    value: widget.animar
        ? 0
        : widget.direto != null
        ? 0.45
        : (widget.fase == FaseBusca.inicio ? 0.3 : 0.75),
    // Conta o tempo da busca: com as animações do aparelho desligadas, o
    // Flutter correria 20 vezes mais rápido (#420).
    animationBehavior: AnimationBehavior.preserve,
  );
  late final _pulso = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  );
  Timer? _fim;
  Timer? _aceite;

  // Modo duas telas: repete o chamado até a outra janela aceitar.
  Timer? _repete;
  StreamSubscription<Recado>? _recados;
  bool _saiu = false;

  double get _limiteExpandir => _expande.inMilliseconds / _total.inMilliseconds;

  @override
  void initState() {
    super.initState();
    if (widget.animar) {
      _busca.forward();
      _pulso.repeat();
      _fim = widget.direto == null
          ? Timer(_total, _ninguemAtivo)
          : Timer(ProcurandoPage.esperaDireto, _chamarOutros);
      final aceita = ProcurandoPage.aceitaEm;
      if (ponte case final p?) {
        _chamarOutraJanela(p);
      } else if (widget.simularAceite && aceita != null) {
        _aceite = Timer(aceita, _encontrou);
      }
    }
  }

  void _chamarOutraJanela(Ponte p) {
    final recado = <String, dynamic>{
      'tipo': 'chamado',
      'id': '${DateTime.now().microsecondsSinceEpoch}',
      'cliente': '${conta.nome} ${conta.sobrenome}',
      'servico': widget.servico,
      'descricao': widget.descricao,
      'endereco': widget.endereco,
      'distancia': widget.distancia,
      // RN-310: o que o profissional vê no Novo chamado (sem endereço
      // exato nem telefone; o endereço só vai depois do valor, RN-28).
      'bairro': widget.distancia ? '' : enderecos.atual?.bairro ?? '',
      'anexos': [for (final a in widget.anexos) a.paraRecado()],
      'nota': double.parse(avaliacoes.media.toStringAsFixed(1)),
      'pedidos': pedidos.concluidos.length,
      'urgente': true, // o Tatu é para ajuda na hora
      // RN-177: "Pedir de novo": só para a pessoa desta conversa.
      if (widget.deNovo case final p?)
        'conversa': ?conversas.conversas
            .where((c) => c.nome == p.profissional)
            .firstOrNull
            ?.idServidor,
    };
    _recados = p.recados.listen((r) {
      // Fase 3b: o servidor não aceitou o pedido (ex.: sem CPF).
      if (r['tipo'] == 'erro' && r['id'] == recado['id']) {
        if (r['codigo'] == 'pedidos_abertos') {
          _pedidosAbertos().ignore();
          return;
        }
        return _naoDeu(r['mensagem'] as String? ?? '');
      }
      if (r['tipo'] != 'aceito' || r['id'] != recado['id']) return;
      _recados?.cancel();
      ladoCliente.idChamado = r['id'] as String;
      _repete?.cancel();
      _encontrou();
    });
    p.enviar(recado);
    _repete = Timer.periodic(
      const Duration(seconds: 2),
      (_) => p.enviar(recado),
    );
  }

  /// RN-346 (tela L3): já tem 3 pedidos abertos.
  Future<void> _pedidosAbertos() async {
    if (!mounted) return;
    _saiu = true;
    _repete?.cancel();
    _recados?.cancel();
    final verPedidos = await perguntar(
      context,
      titulo: 'Você já tem 3 pedidos abertos',
      texto: 'Termine ou cancele um deles para fazer outro pedido.',
      confirmar: 'Ver pedidos',
      cancelar: 'Entendi',
    );
    if (!mounted) return;
    irParaAba(
      context,
      verPedidos == true ? AbaCliente.atividade : AbaCliente.inicio,
    );
  }

  void _naoDeu(String mensagem) {
    if (!mounted) return;
    _saiu = true;
    _repete?.cancel();
    _recados?.cancel();
    // Issue #167: o pedido não foi; a descrição volta a ficar guardada.
    if (guardados.rascunho('pedido').isEmpty) {
      guardados.definirRascunho('pedido', widget.descricao);
    }
    irParaAba(context, AbaCliente.inicio);
    mostrarAvisoTopo(
      context,
      tipo: TipoAvisoTopo.erro,
      titulo: 'Não deu para chamar',
      texto: mensagem,
    );
  }

  @override
  void dispose() {
    _repete?.cancel();
    _recados?.cancel();
    _fim?.cancel();
    _aceite?.cancel();
    _busca.dispose();
    _pulso.dispose();
    // Saiu pelo "x" ou voltar: a busca continua em segundo plano.
    if (!_saiu && widget.animar) {
      final busca = BuscaSegundoPlano(
        servico: widget.servico,
        endereco: widget.endereco,
        descricao: widget.descricao,
        anexos: widget.anexos,
        distancia: widget.distancia,
      );
      // Depois do quadro atual (a árvore está sendo desmontada).
      Future.microtask(() => pedidos.buscarEmSegundoPlano(busca));
    }
    super.dispose();
  }

  void _emSegundoPlano() => pedidos.buscarEmSegundoPlano(
    BuscaSegundoPlano(
      servico: widget.servico,
      endereco: widget.endereco,
      descricao: widget.descricao,
      anexos: widget.anexos,
      distancia: widget.distancia,
    ),
  );

  void _ninguemAtivo() {
    if (!mounted) return;
    _saiu = true;
    _emSegundoPlano();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => NinguemAtivoPage(servico: widget.servico),
      ),
    );
  }

  /// Alguém aceitou: "Profissional encontrado". Depois que um
  /// profissional cancelou, a fila começa no próximo.
  void _encontrou() {
    if (!mounted) return;
    _saiu = true;
    _fim?.cancel();
    // #270: ela recusou e quem aceitou foi outro: tela normal.
    final quem = ladoClienteEncontrado;
    if (widget.deNovo case final p?
        when quem == null || quem.nome == p.profissional) {
      return _aceitouDeNovo(p);
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => EncontradoPage(
          servico: widget.servico,
          endereco: widget.endereco,
          trocas: widget.trocas,
          // RN-90: cada chamada começa em outra pessoa.
          indice: widget.depoisDe != null
              ? widget.depoisDe! + 1
              : inicioDaFila(
                      fila: filaPara(
                        soMulheres: seguranca.preferirMulheres,
                        distancia: widget.distancia,
                      ),
                      ocupados: {
                        for (final p in pedidos.andamentos) p.profissional,
                        // RN-301: quem ficou sem acordo não volta.
                        ...pedidos.recusados,
                      },
                    ) +
                    (widget.anterior == null ? 0 : 1),
          distancia: widget.distancia,
          descricao: widget.descricao,
          anexos: widget.anexos,
        ),
      ),
    );
  }

  /// RN-177/RN-179: a mesma pessoa aceitou dentro dos 2 min. O cliente já
  /// escolheu quem chamar: vai direto para a mesma conversa, com o
  /// divisor "Novo pedido" e o valor (fluxo normal a partir daqui).
  void _aceitouDeNovo(PedidoConcluido p) {
    final descricao = widget.descricao.isEmpty ? p.descricao : widget.descricao;
    // #270: o servidor precisa saber da escolha, como no caminho normal;
    // senão o profissional fica em "Aguardando".
    escolhaCliente.limpar();
    ladoCliente.escolheu();
    final foto = ladoClienteEncontrado?.foto;
    ladoClienteEncontrado = null;
    pedidos.aceitar(
      PedidoAndamento(
        servico: widget.servico,
        profissao: p.profissao,
        profissional: p.profissional,
        mulher: p.mulher,
        nota: Exemplos.ligados ? '4,9' : '',
        endereco: widget.endereco,
        valor: '',
        pagamento: '',
        etapasFeitas: 1,
        chegaEm: p.chegaEm,
        descricao: descricao,
      ),
    );
    final c = conversas.comecar(
      nome: p.profissional,
      profissao: p.profissao,
      feminino: p.feminino,
      servico: widget.servico,
      rua: widget.endereco,
      descricao: descricao,
      foto: foto,
    );
    if (ponte != null) ladoCliente.comecou(c);
    final nav = Navigator.of(context);
    irParaAba(context, AbaCliente.mensagens);
    nav.push(MaterialPageRoute(builder: (_) => ChatPage(conversa: c)));
  }

  /// O profissional chamado direto não aceitou: busca normal.
  void _chamarOutros() {
    if (!mounted) return;
    _saiu = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ProcurandoPage(
          servico: widget.servico,
          endereco: widget.endereco,
          distancia: widget.distancia,
          descricao: widget.descricao,
          anexos: widget.anexos,
        ),
      ),
    );
  }

  bool get _expandindo =>
      widget.direto == null && _busca.value >= _limiteExpandir;

  void _cancelar() {
    _saiu = true;
    // #271: enquanto a tela fecha, o chamado não é repetido (nascia outro).
    _repete?.cancel();
    _recados?.cancel();
    ladoCliente.cancelou();
    if (widget.anterior != null) pedidos.cancelarAndamento();
    irParaAba(context, AbaCliente.inicio);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (widget.distancia)
                  // RN-94: sem mapa; os avatares são quem está online.
                  ColoredBox(
                    color: TatuColors.surfaceGrouped,
                    child: AnimatedBuilder(
                      animation: Listenable.merge([_pulso, _busca]),
                      builder: (_, _) => _RadarDistancia(
                        pulso: _pulso.value,
                        todos: _expandindo,
                      ),
                    ),
                  )
                else
                  // #247: as ruas de verdade em volta do endereço, sem
                  // profissionais inventados.
                  MapaRuas(
                    base: _folha,
                    area: widget.direto == null,
                    pulso: _pulso,
                    cliente: enderecos.pontoAtual,
                    fotoCliente: const AvatarUsuario(
                      tamanho: TatuMedidas.marcadorMapa,
                    ),
                    desenho: Stack(
                      fit: StackFit.expand,
                      children: [
                        const CustomPaint(painter: MapaFalso()),
                        AnimatedBuilder(
                          animation: Listenable.merge([_pulso, _busca]),
                          builder: (_, _) => CustomPaint(
                            painter: _Radar(
                              pulso: _pulso.value,
                              expandido: _expandindo,
                              circulos: widget.direto == null,
                              semProfissionais: !Exemplos.ligados,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      TatuMedidas.margem,
                      TatuMedidas.topo,
                      0,
                      0,
                    ),
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: PointerInterceptor(
                        child: Semantics(
                          button: true,
                          label: 'Fechar',
                          child: Material(
                            color: TatuColors.bg,
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => Navigator.of(context).maybePop(),
                              child: const SizedBox(
                                width: 36,
                                height: 36,
                                child: Icon(TablerIcons.x, size: 20),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Preferência de atendimento do cliente no topo do mapa.
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.only(top: TatuMedidas.topo + 6),
              child: Align(
                alignment: Alignment.topCenter,
                child: ListenableBuilder(
                  listenable: seguranca,
                  builder: (_, _) => seguranca.preferirMulheres
                      ? const SeloPreferencia('Só profissionais mulheres')
                      : const SizedBox.shrink(),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: PointerInterceptor(
              child: MedirAltura(
                aoMudar: (h) => setState(() => _folha = h),
                child: Container(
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
                      child: AnimatedBuilder(
                        animation: _busca,
                        builder: (_, _) => _painel(expandindo: _expandindo),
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

  double _folha = 0;

  Widget _painel({required bool expandindo}) {
    final a = widget.anterior;
    final String titulo;
    final String texto;
    if (widget.distancia) {
      // RN-94: ondas, sem raio.
      final s = widget.servico.toLowerCase();
      titulo = 'Procurando um $s';
      texto = expandindo
          ? 'Agora avisamos todos os profissionais\nque estão online.'
          : 'Avisamos primeiro os mais bem avaliados\nque estão online agora.';
    } else if (widget.direto != null) {
      final ela = widget.diretoFeminino;
      titulo = 'Chamando ${ela ? 'a' : 'o'} ${widget.direto}';
      texto =
          'Se ${ela ? 'ela' : 'ele'} não aceitar em 2 min,\nchamamos outro ${widget.servico.toLowerCase()} perto de você.';
    } else if (expandindo) {
      titulo = 'Procurando um profissional';
      texto = 'Ninguém aceitou ainda. Estamos chamando\nmais profissionais.';
    } else if (a != null) {
      final ela = a.profissao.endsWith('a');
      final quem = a.artigoNome;
      switch (widget.troca) {
        case TrocaProfissional.naoConfirmou:
          // RN-77: voltou à busca sozinho, sem cobrar nada.
          titulo = 'Chamando outro ${widget.servico.toLowerCase()}';
          texto = '$quem não confirmou que vinha.\nNada foi cobrado.';
        case TrocaProfissional.atrasou:
          // RN-78: troca por atraso, sem custo (nem a visita).
          titulo = 'Chamando outro ${widget.servico.toLowerCase()}';
          texto =
              '$quem está ${ela ? 'atrasada' : 'atrasado'}.\n'
              'Nada foi cobrado.';
        case TrocaProfissional.cancelou:
          titulo = 'Chamando outro profissional';
          texto = '$quem não está mais disponível.\nNada foi cobrado.';
      }
    } else {
      titulo = 'Procurando um profissional';
      texto = 'Avisamos quem está ativo perto de você.\nO primeiro que aceitar fala com você.';
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AlcaFolha(),
        const SizedBox(height: TatuMedidas.entreSecoes),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            titulo,
            maxLines: 1,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(texto, style: TatuTexto.corpo),
        const SizedBox(height: TatuMedidas.entreSecoes),
        if (expandindo && !widget.distancia) ...[
          const Row(
            children: [
              SizedBox(
                width: 10,
                height: 10,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: TatuColors.online,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Expandindo a busca para sua região…',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: TatuMedidas.entreItens + 4),
        ],
        // Etapas da busca (o raio cresce a cada uma).
        Row(
          children: [
            for (var i = 0; i < _etapas; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: (_busca.value * _etapas - i).clamp(0.0, 1.0),
                    minHeight: 6,
                    color: TatuColors.action,
                    backgroundColor: TatuColors.trilho,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: TatuMedidas.entreSecoes),
        const EspacoAnuncio(),
        const SizedBox(height: TatuMedidas.entreSecoes),
        FilledButton(
          style: tatuBotaoSecundario(),
          onPressed: _cancelar,
          child: const Text('Cancelar pedido'),
        ),
      ],
    );
  }
}

/// RN-94: busca à distância: círculos verdes e os avatares de quem está
/// online (sem mapa). Na 2ª onda ([todos]) os círculos crescem.
class _RadarDistancia extends StatelessWidget {
  const _RadarDistancia({required this.pulso, required this.todos});

  final double pulso;
  final bool todos;

  static const _online = [
    ('Marina Reis', Offset(-88, -92)),
    ('Tiago Santos', Offset(96, -66)),
    ('Carla Lima', Offset(-78, 76)),
    ('Julia Prado', Offset(66, 92)),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final centro = Offset(c.maxWidth / 2, c.maxHeight * 0.33);
        return Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _Radar(
                  pulso: pulso,
                  expandido: todos,
                  semPontos: true,
                ),
              ),
            ),
            for (final (nome, o) in _online)
              Positioned(
                left: centro.dx + o.dx - 18,
                top: centro.dy + o.dy - 18,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AvatarIniciais(nome: nome, tamanho: 36),
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: TatuColors.online,
                          shape: BoxShape.circle,
                          border: Border.all(color: TatuColors.bg, width: 2),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Círculos verdes em volta de quem pediu, profissionais por perto e o
/// ponto preto no centro. [expandido] aumenta o raio.
class _Radar extends CustomPainter {
  const _Radar({
    required this.pulso,
    required this.expandido,
    this.circulos = true,
    this.semPontos = false,
    this.semProfissionais = false,
  });

  /// App de verdade: nenhum profissional inventado no mapa.
  final bool semProfissionais;

  final double pulso;
  final bool expandido;

  /// Sem os pontos verdes (à distância, viram avatares).
  final bool semPontos;

  /// Sem círculos quando chama um profissional só.
  final bool circulos;

  static const _profissionais = [
    Offset(-86, -120),
    Offset(94, -80),
    Offset(34, 70),
    Offset(-46, 110),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final centro = Offset(
      size.width / 2,
      size.height * (semPontos ? 0.33 : 0.34),
    );
    final escala = expandido ? 1.25 : 1.0;
    final verde = Paint()..color = TatuColors.radar;
    for (final r in circulos ? [60.0, 115.0, 170.0] : const <double>[]) {
      canvas.drawCircle(centro, r * escala + 6 * pulso, verde);
    }
    final borda = Paint()..color = TatuColors.bg;
    final pro = Paint()..color = TatuColors.online;
    for (final o
        in semPontos || semProfissionais ? const <Offset>[] : _profissionais) {
      canvas.drawCircle(centro + o * escala, 10, borda);
      canvas.drawCircle(centro + o * escala, 7.5, pro);
    }
    canvas.drawCircle(centro, 13, borda);
    canvas.drawCircle(centro, 10, Paint()..color = TatuColors.action);
  }

  @override
  bool shouldRepaint(_Radar oldDelegate) =>
      oldDelegate.pulso != pulso || oldDelegate.expandido != expandido;
}
