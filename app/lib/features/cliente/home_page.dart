import 'plano_fixo/plano_fixo.dart' show PlanoFixoPage;
import 'chamar/cadastro_chamar_sheet.dart';
import '../profissional/cadastro/servicos_page.dart';
import '../entrada/celular_page.dart';
import '../../shared/widgets/elastico.dart';
import '../../shared/widgets/esqueleto.dart';
import '../../shared/widgets/perto_de_voce.dart';
import '../../data/avisos_chegada.dart';
import '../../shared/widgets/aviso_topo.dart';
import '../../data/modo_app.dart';
import '../../data/regiao.dart';
import '../../data/a_distancia.dart';
import '../../shared/widgets/selo_plano_fixo.dart';
import '../../data/plano_fixo.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import '../../core/theme/tatu_theme.dart';
import '../../data/anexos.dart';
import '../../data/arquivos_seguros.dart';
import '../../data/ditado.dart';
import '../../data/guardado/guardados.dart';
import '../../data/limite_descricao.dart';
import '../../data/duvidas.dart';
import '../../data/filtro_palavras.dart';
import '../../shared/widgets/miniatura_anexo.dart';
import '../../shared/widgets/ditado.dart';

import 'dart:typed_data';

import '../entrada/conta_suspensa_page.dart';
import '../../data/apresentacao_tatu.dart';
import '../../data/conta.dart';
import '../../data/enderecos.dart';
import '../../data/onde_estou.dart';
import '../../data/perfil.dart';
import '../../data/servicos.dart';
import '../../data/catalogo_servicos.dart';
import '../../data/sugestao_servico.dart';
import '../../data/ia_servidor.dart';
import '../../data/leitura_catalogo.dart';
import '../../shared/widgets/abas_cliente.dart';
import '../../shared/widgets/chips_duas_linhas.dart';
import '../../shared/widgets/conta_pausada.dart';
import '../../shared/widgets/segmento.dart';
import '../../shared/widgets/avatar_usuario.dart';
import '../../shared/widgets/folha.dart';
import '../../shared/widgets/tatu_chip.dart';
import '../../shared/widgets/identificar_profissao.dart';
import '../../shared/widgets/opcao_selecionavel.dart';
import '../entrada/seguranca.dart' show ligar;
import '../../shared/widgets/borda_animada.dart';
import '../../data/pedidos.dart';
import 'abas.dart';
import 'oi_na_caixa.dart';
import 'atividade/acompanhar.dart';
import 'atividade/pedido_andamento_page.dart';
import 'chamar/chamar.dart';
import 'chamar/conferir_antes.dart';
import 'chamar/tempo_acabou_page.dart' show FaixaEscolha;
import 'foto/camera_desativada_page.dart';
import 'outros/outros_servicos_sheet.dart';
import 'endereco/onde_sheet.dart';
import 'perfil_page.dart';
import '../../data/aceites.dart';
import '../entrada/documentos_legais_page.dart';
import '../../data/pagamentos.dart';
import 'pagamento/pagamento_page.dart';
import '../../shared/campo_texto.dart';

/// Home do cliente: descreve o problema, escolhe (ou a IA marca) o serviço e chama.
class HomeClientePage extends StatefulWidget {
  const HomeClientePage({
    super.key,
    this.ia = const SugestaoServicoMock(),
    this.distancia = false,
  });

  final SugestaoServico ia;

  /// Abre já no modo "À distância" (testes).
  final bool distancia;

  @override
  State<HomeClientePage> createState() => _HomeClientePageState();
}

class _HomeClientePageState extends State<HomeClientePage> {
  final _descricao = TextEditingController();
  final _focoDescricao = FocusNode();

  /// RN-139: fotos e arquivos do pedido (até [RegrasAnexo.maxPorPedido]).
  final _anexos = AnexosPedido();

  /// RN-137: ditado na descrição. [_gravando]: ouvindo agora;
  /// [_transcrito]: o texto veio do ditado e a pessoa ainda não mexeu.
  bool _gravando = false;
  bool _transcrito = false;
  String _parcial = '';
  int _segundos = 0;
  Timer? _relogio;
  StreamSubscription<String>? _ouvindo;
  Timer? _espera;

  /// RN-228: "[Profissão] é só à distância." depois de trocar o modo pela
  /// busca (some ao mexer no serviço ou no modo).
  String? _avisoModo;

  /// RN-228: a chave do modo fica destacada por 1 segundo.
  bool _destacarModo = false;
  Timer? _timerDestaque;

  /// Escolha da pessoa; nunca é trocada pela IA.
  String? _manual;

  /// O que a IA entendeu da descrição (RN-256).
  /// Nulo: nada a perguntar (sem descrição ou sugestão dispensada).
  Analise? _analise;

  /// RN-257: opção marcada em "Qual destes resolve?".
  String? _escolhido;

  /// RN-258: resposta e foto da pergunta única. [_perguntou]: ela já foi
  /// usada neste pedido. [_nenhum]: tocou em "Nenhum destes".
  String? _resposta;
  Uint8List? _fotoProblema;
  bool _perguntou = false;
  bool _nenhum = false;

  /// RN-261: o pedido passou pela pergunta ou pela lista.
  bool _passouDuvida = false;

  /// RN-92: pedido "No local" (padrão) ou "À distância".
  late bool _distancia = widget.distancia;

  /// Chips da Home no modo atual.
  List<String> get _chips => _distancia ? servicosDistanciaHome : servicosHome;

  /// "Não sei qual serviço": a IA descobre pela descrição (RN-16).
  bool get _naoSei => _manual == naoSeiServico;
  String? get _fixo => _naoSei ? null : _manual;

  String? get _sugerido => _analise?.servico;
  String? get _servico =>
      _fixo ?? _sugerido ?? (_etapa == _Etapa.duvida ? _escolhido : null);
  bool get _pelaIa => _fixo == null && _sugerido != null;

  /// O que aparece abaixo da caixa. Escolha manual nunca é trocada.
  _Etapa get _etapa {
    final a = _analise;
    // RN-260: risco com profissão própria já decide o serviço.
    if (_fixo != null || a == null || a.risco?.servico != null) {
      return _Etapa.chips;
    }
    // Texto curto demais ainda não é uma descrição.
    if (_descricao.text.trim().length < 8) return _Etapa.chips;
    return switch (a.certeza) {
      Certeza.certeza => _Etapa.chips,
      Certeza.duvida when !_nenhum => _Etapa.duvida,
      _ when !_perguntou => _Etapa.pergunta,
      _ => _Etapa.incerto,
    };
  }

  Analise _analisar() => widget.ia.analisar(
    _descricao.text,
    distancia: _distancia,
    resposta: _resposta,
    foto: _fotoProblema,
  );

  /// Reanalisa depois de digitar ou ditar.
  void _reanalisar() {
    if (_descricao.text.trim().isEmpty) return _novoPedido();
    String lista() => [...?_analise?.palpites.map((p) => p.servico)].join();
    final antes = lista();
    final tagAntes = _servico;
    _analise = _analisar();
    _mostrarTag(tagAntes);
    if (lista() != antes) {
      _escolhido = null;
      _nenhum = false;
    }
    _perguntarServidor();
  }

  /// #235: a IA do celular não sabe e o texto faz sentido: pergunta ao
  /// servidor (Haiku). Texto vazio ou sem sentido nunca vai (custa).
  Future<void> _perguntarServidor() async {
    final perguntar = perguntarIaServidor;
    final texto = _descricao.text.trim();
    if (perguntar == null ||
        _analise?.certeza != Certeza.semPalpite ||
        _resposta != null ||
        semSentido(texto)) {
      return;
    }
    final distancia = _distancia;
    final achou = await perguntar(
      texto,
      distancia: distancia,
      opcoes: [
        for (final p in catalogoServicos.todas)
          if (distancia ? p.remoto : p.local) p.nome,
      ],
    );
    // Só vale se nada mudou enquanto esperava (texto, modo, escolha).
    if (!mounted ||
        achou.isEmpty ||
        _descricao.text.trim() != texto ||
        _distancia != distancia ||
        _analise?.certeza != Certeza.semPalpite ||
        _escolhido != null) {
      return;
    }
    final tagAntes = _servico;
    setState(() {
      _analise = Analise([
        for (final s in achou.take(3)) Palpite(s),
      ], _analise?.risco);
    });
    _mostrarTag(tagAntes);
  }

  final _chaveTag = GlobalKey();

  /// #283: a IA escolheu outra tag: a tela sobe até ela, que com o teclado
  /// aberto ficava escondida atrás do anúncio.
  void _mostrarTag(String? antes) {
    if (!_pelaIa || _servico == antes) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final tag = _chaveTag.currentContext?.findRenderObject();
      if (tag is! RenderBox || !tag.hasSize) return;
      tag.showOnScreen(
        rect: (Offset.zero & tag.size).inflate(TatuMedidas.entreItens),
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  /// Apagou a descrição: é outro pedido.
  void _novoPedido() {
    _analise = null;
    _escolhido = _resposta = null;
    _fotoProblema = null;
    _perguntou = _nenhum = _passouDuvida = false;
  }

  /// RN-258: a resposta volta para a IA; ainda sem palpite, RN-259.
  Future<void> _responder({String? resposta, Uint8List? foto}) async {
    // "Outro" não diz nada novo: vai à lista com os prováveis de antes.
    if (resposta == respostaOutro) {
      setState(() {
        _perguntou = _passouDuvida = _nenhum = true;
        _escolhido = null;
      });
      return _escolherNaLista();
    }
    setState(() {
      _perguntou = _passouDuvida = true;
      _resposta = resposta;
      _fotoProblema = foto;
      _nenhum = false;
      _escolhido = null;
      _analise = _analisar();
    });
    if (_etapa == _Etapa.incerto) await _escolherNaLista();
  }

  /// RN-257: "Nenhum destes" leva à pergunta (ou à lista, se já usada).
  Future<void> _nenhumDestes() async {
    setState(() {
      _nenhum = true;
      _escolhido = null;
    });
    if (_etapa == _Etapa.incerto) await _escolherNaLista();
  }

  /// RN-259: "Escolha o serviço", com os mais prováveis no topo.
  Future<void> _escolherNaLista() {
    _passouDuvida = true;
    _focoDescricao.unfocus();
    return _outros(provaveis: _analise?.palpites ?? const []);
  }

  /// #286: 2 segundos depois de dar para chamar, o botão brilha uma vez: é
  /// ali que chama.
  Widget _brilhaQuandoDer(String? servico, Widget botao) =>
      servico == null || conta.pausadaPorAusencias
      ? botao
      : Brilho(
          key: ValueKey('chamar-$servico'),
          vezes: 1,
          forca: 0.4,
          espera: const Duration(seconds: 2),
          child: botao,
        );

  /// Chip de uma profissão; RN-227: com o ícone dela (✦ quando a IA
  /// marcou).
  Widget _chipServico(String s) {
    final chip = TatuChip(
      label: nomeNaHome(s),
      selecionado: s == (_servico ?? (_naoSei ? naoSeiServico : null)),
      icone: _pelaIa ? TablerIcons.sparkles : null,
      profissao: s,
      onTap: () => _tocouServico(s),
    );
    // #283/#286: um brilho passa uma vez na tag que a IA acabou de escolher.
    return _pelaIa && s == _servico
        ? KeyedSubtree(
            key: _chaveTag,
            child: Brilho(
              key: ValueKey('ia-$s'),
              vezes: 1,
              forca: 0.4,
              child: chip,
            ),
          )
        : chip;
  }

  @override
  void initState() {
    super.initState();
    // Reabre neste modo na próxima vez.
    lembrarModo(ModoApp.cliente);
    _focoDescricao.addListener(
      () => setState(() {
        if (_focoDescricao.hasFocus) {
          _oi = null;
          _procurarLugar();
        }
      }),
    );
    for (final f in _faixas) {
      f.addListener(_faixaMudou);
    }
    // RN-355: a descrição do pedido não enviado volta como estava.
    _descricao.text = guardados.rascunho('pedido');
    // #283: e a tag da IA volta junto.
    if (_descricao.text.trim().isNotEmpty) _analise = _analisar();
    _descricao.addListener(
      () => guardados.definirRascunho('pedido', _descricao.text),
    );
    conta.addListener(_contaMudou);
    guardados.addListener(_contaMudou);
    // RN-314/RN-317: o botão vira "Avisar quando chegar" pelos números.
    regiao.addListener(_contaMudou);
    aDistancia.addListener(_contaMudou);
    pedidos.addListener(_pedidoComecou);
    // RN-151: versão nova dos documentos bloqueia até aceitar.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) verificarDocumentos(context, tipo: TipoAceite.cliente);
    });
  }

  void _contaMudou() {
    // A conta chegou (ou saiu) no meio do oi: ele era de outra pessoa.
    if (!_podeOi || conta.logada != _oiComConta) _oi = null;
    if (mounted) setState(() {});
    _procurarLugar();
  }

  /// RN-370: o texto do oi, enquanto ele está na caixa.
  String? _oi;
  bool _oiComConta = false;
  bool _decidiuOi = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // #407: também ao fechar o que estava por cima da Home.
    _naFrente = ModalRoute.isCurrentOf(context) ?? true;
    _procurarLugar();
    if (_decidiuOi) return;
    _decidiuOi = true;
    if (conta.logada) apresentacaoTatu.marcar();
    if (OiNaCaixa.jaMostrou) return;
    // Uma vez por abertura do app, mesmo quando não deu para mostrar: o
    // nome que chega depois não traz o oi de volta.
    OiNaCaixa.jaMostrou = true;
    if (OiNaCaixa.animar &&
        _podeOi &&
        !MediaQuery.disableAnimationsOf(context)) {
      _oiComConta = conta.logada;
      if (_oiComConta) {
        _oi = 'Oi, ${conta.nome}';
      } else {
        _oi = apresentacaoTatu.texto;
        apresentacaoTatu.marcar();
      }
    }
  }

  bool get _podeOi =>
      (conta.logada ? conta.nome.isNotEmpty : _semContaMesmo) &&
      _descricao.text.isEmpty &&
      !conta.pausadaPorAusencias &&
      !_temFaixa;

  /// Com sessão guardada, a pessoa tem conta e o servidor ainda não disse
  /// quem é: só a pergunta.
  bool get _semContaMesmo =>
      !apresentacaoTatu.temSessao &&
      !guardados.esperandoConta &&
      conta.pessoaId == null;

  void _encerrarOi() {
    if (_oi != null && mounted) setState(() => _oi = null);
    _procurarLugar();
  }

  bool _naFrente = true;

  /// RN-271 (#407): sem endereço, a Home procura a pessoa depois do oi, na
  /// aba "No local" e sem nada por cima.
  void _procurarLugar() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_naFrente || _distancia || _oi != null) return;
      if (enderecos.atual != null) return;
      if (guardados.pronto('enderecos')) {
        ondeEstou.procurar().ignore();
      } else {
        ondeEstou.esperar();
      }
    });
  }

  /// O que põe uma faixa no topo da Home (RN-165, RN-204, RN-226).
  static final _faixas = <Listenable>[pedidos, planosFixos, pagamentos];

  void _faixaMudou() {
    if (!_podeOi) _encerrarOi();
  }

  bool get _temFaixa =>
      pagamentos.temPendencia ||
      FaixaACaminho.pendente(pedidos.andamentos) != null ||
      FaixaACaminho.mostra(pedidos.andamentos) ||
      _visitaDeHoje != null;

  /// RN-204: o plano fixo com visita hoje.
  PlanoFixo? get _visitaDeHoje => [
    for (final p in planosFixos.planos)
      if (p.cliente == conta.nomeCompleto && p.visitaDeHoje() != null) p,
  ].firstOrNull;

  /// RN-370: o respiro entre os blocos (menor sem conta e em tela baixa).
  double get _vao =>
      !conta.logada ||
          MediaQuery.sizeOf(context).height < TatuMedidas.homeTelaBaixa
      ? TatuMedidas.homeVaoMenor
      : TatuMedidas.homeVao;

  /// Pedidos em andamento quando tocou em "Chamar" (nulo = não chamou).
  int? _antesDeChamar;

  /// #268: alguém aceitou: a caixa esvazia para o próximo pedido. Quem
  /// desiste na busca encontra o texto como estava.
  void _pedidoComecou() {
    final antes = _antesDeChamar;
    if (antes == null || pedidos.andamentos.length <= antes) return;
    _antesDeChamar = null;
    _descricao.clear();
    _anexos.limpar();
    if (!mounted) return;
    setState(() {
      _novoPedido();
      _manual = null;
    });
  }

  @override
  void dispose() {
    _relogio?.cancel();
    _timerDestaque?.cancel();
    _ouvindo?.cancel();
    if (_gravando) ditado.parar();
    _anexos.dispose();
    _espera?.cancel();
    conta.removeListener(_contaMudou);
    for (final f in _faixas) {
      f.removeListener(_faixaMudou);
    }
    guardados.removeListener(_contaMudou);
    regiao.removeListener(_contaMudou);
    aDistancia.removeListener(_contaMudou);
    pedidos.removeListener(_pedidoComecou);
    _descricao.dispose();
    _focoDescricao.dispose();
    super.dispose();
  }

  void _descreveu(String texto) {
    // RN-137: mexeu no texto, já conferiu.
    if (_transcrito) setState(() => _transcrito = false);
    // "Não sei": o botão depende de ter descrição.
    if (_naoSei) setState(() {});
    // Apagou tudo: volta aos botões na hora.
    if (texto.trim().isEmpty) setState(_novoPedido);
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 500), () {
      if (mounted) {
        setState(_reanalisar);
      }
    });
  }

  /// RN-92: troca No local / À distância; a escolha manual não vale para
  /// o outro modo e a IA sugere de novo entre os serviços dele.
  void _mudarModo(bool distancia) => setState(() {
    if (_distancia == distancia) return;
    _distancia = distancia;
    _manual = null;
    // RN-228: desfeita a troca pela busca, a linha some.
    _avisoModo = null;
    _escolhido = _resposta = null;
    _nenhum = false;
    _analise = _analisar();
    _procurarLugar();
  });

  /// RN-124: a descrição do pedido passa pelo filtro de palavras.
  /// RN-314 (2): ninguém do [servico] na região (no local); RN-317:
  /// ninguém do [servico] no Tatu (à distância).
  bool _semCobertura(String servico) => _distancia
      ? !aDistancia.esperando &&
            aDistancia.online(servico) == 0 &&
            aDistancia.atendem(servico) == 0
      : ondeEstou.lugar == Lugar.conhecido &&
            regiao.ativos(servico) == 0 &&
            regiao.atendem(servico) == 0;

  /// Um toque por vez enquanto confere a internet (issue #167).
  bool _conferindo = false;

  Future<void> _chamar(String servico) async {
    if (FiltroPalavras.barrada(_descricao.text) != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text(FiltroPalavras.aviso)));
      return;
    }
    if (_conferindo) return;
    _conferindo = true;
    final pode = await conferirAntesDeChamar(context);
    _conferindo = false;
    if (!pode || !mounted) return;
    // RN-274: sem conta, cadastro em 2 passos e o pedido segue na hora.
    final novo = !conta.logada;
    if (novo && !await cadastrarParaChamar(context, servico)) return;
    if (!mounted) return;
    // Conta que entrou sem passar pelo cadastro: falta o CPF.
    if (!novo && !await completarCadastroParaChamar(context, servico)) return;
    if (!mounted) return;
    // RN-261: só a descrição e a profissão escolhida.
    if (_passouDuvida) duvidas.guardar(_descricao.text, servico);
    // RN-355: o pedido foi; o rascunho sai.
    guardados.definirRascunho('pedido', '');
    _antesDeChamar = pedidos.andamentos.length;
    chamarProfissional(
      context,
      servico,
      distancia: _distancia,
      // RN-310: a descrição e os anexos vão inteiros para o profissional.
      descricao: _descricao.text.trim(),
      anexos: [..._anexos.itens],
    );
  }

  /// C24 · RN-228: troca o modo e já seleciona a profissão (o chip da
  /// Home equivalente, se houver). A descrição fica. Sem aviso flutuante:
  /// a chave desliza e fica destacada por 1 segundo, e a linha cinza
  /// explica. Para desfazer, basta tocar no outro modo.
  void _trocarModoPara(bool distancia, ProfissaoCatalogo c) {
    setState(() {
      _distancia = distancia;
      _manual = c.nome;
      _analise = null;
      _avisoModo = '${c.nome} é só ${distancia ? 'à distância' : 'no local'}.';
      _destacarModo = true;
    });
    _procurarLugar();
    _timerDestaque?.cancel();
    _timerDestaque = Timer(RegrasHome.destaqueModo, () {
      if (mounted) setState(() => _destacarModo = false);
    });
  }

  void _tocouServico(String s) => setState(() {
    _oi = null;
    _avisoModo = null;
    _manual = _servico == s && !_pelaIa ? null : s;
    if (_manual == null && _sugerido == s) _analise = null;
  });

  Future<void> _outros({List<Palpite>? provaveis}) async {
    _encerrarOi();
    final escolha = await escolherOutroServico(
      context,
      distancia: _distancia,
      provaveis: provaveis,
      semFazTudo: _analise?.risco?.servico != null,
    );
    if (escolha == null || !mounted) return;
    // C24 · RN-228: profissão só do outro modo: troca o modo.
    final c = catalogoServicos.encontrar(escolha);
    if (c != null && !(_distancia ? c.remoto : c.local)) {
      return _trocarModoPara(!_distancia, c);
    }
    setState(() {
      _manual = escolha;
      _avisoModo = null;
      // RN-16: "Não sei" pede a IA de novo, mesmo que a sugestão anterior
      // tenha sido desmarcada.
      if (escolha == naoSeiServico) _reanalisar();
    });
    if (escolha == naoSeiServico && _descricao.text.trim().isEmpty) {
      _focoDescricao.requestFocus();
    }
  }

  /// RN-139: anexa e mostra o motivo quando não dá.
  Future<void> _anexar(ArquivoEnviado a, {Uint8List? imagem}) async {
    final r = await _anexos.adicionar(a, imagem: imagem);
    if (!mounted) return;
    final aviso = switch (r) {
      ResultadoAnexo.anexado => null,
      ResultadoAnexo.limite =>
        'Até ${RegrasAnexo.maxPorPedido} anexos por pedido.',
      ResultadoAnexo.tipoNaoPermitido => 'Vão só fotos e PDF.',
      ResultadoAnexo.grandeDemais =>
        'Arquivo grande demais (até ${RegrasAnexo.limiteMb} MB).',
      ResultadoAnexo.barrado => 'Este arquivo foi bloqueado.',
      ResultadoAnexo.contaSuspensa => null,
    };
    if (r == ResultadoAnexo.contaSuspensa) return mostrarContaSuspensa(context);
    if (aviso == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(aviso)));
  }

  void _cheio() => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('Até ${RegrasAnexo.maxPorPedido} anexos por pedido.'),
      ),
    );

  /// Câmera: tira a foto do problema.
  Future<void> _foto(OrigemFoto origem, {bool paraIa = false}) async {
    _encerrarOi();
    if (_anexos.cheio) return _cheio();
    try {
      final imagem = await perfil.pedirImagem(origem);
      if (imagem == null || !mounted) return;
      final antes = _anexos.itens.length;
      await _anexar(const ArquivoEnviado('foto.jpg', mb: 2), imagem: imagem);
      // RN-258: só a foto aceita vai para a IA.
      if (paraIa && mounted && _anexos.itens.length > antes) {
        await _responder(foto: imagem);
      }
    } on CameraNegada {
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const CameraDesativadaPage(semAvatar: true),
        ),
      );
    }
  }

  /// C89 · RN-139: clipe → "Escolher da galeria" ou "Arquivo".
  Future<void> _clipe() async {
    _encerrarOi();
    if (_anexos.cheio) return _cheio();
    final escolha = await mostrarFolha<int>(
      context,
      builder: (ctx) => FolhaAnexar(onEscolha: (i) => Navigator.of(ctx).pop(i)),
    );
    if (escolha == null || !mounted) return;
    if (escolha == 0) return _foto(OrigemFoto.galeria);
    final a = await seletorArquivo.escolher();
    if (a == null || !mounted) return;
    await _anexar(a);
  }

  // ---------- Ditado (RN-137) ----------

  Future<void> _ditar() async {
    _encerrarOi();
    // Permissão do microfone só no primeiro toque.
    if (!await ditado.permitir()) {
      if (mounted) avisarSemDitado(context);
      return;
    }
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _gravando = true;
      _parcial = '';
      _segundos = 0;
    });
    _relogio = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() => _segundos++),
    );
    _ouvindo = ditado.ouvir().listen(
      (t) {
        setState(() => _parcial = RegrasDescricao.cortar(t));
        // RN-342: chegou a 500, o microfone para e usa o que cabe.
        if (t.length >= RegrasDescricao.maximo) {
          _pararDitado(usar: true);
          _avisar(RegrasDescricao.textoDitadoParou);
        }
      },
      onError: (Object e) {
        // Negou o microfone ou falhou no meio: para sem usar nada.
        _pararDitado(usar: false);
        if (mounted) avisarSemDitado(context, e);
      },
    );
  }

  void _avisar(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(texto)));
  }

  /// RN-342: colou texto maior que o limite.
  late final _limite = LimiteDescricao(
    aoCortar: () => _avisar(RegrasDescricao.textoColadoCortado),
  );

  /// ✓: o texto vai para a descrição (editável) e a IA sugere o serviço.
  Future<void> _pararDitado({required bool usar}) async {
    if (!_gravando) return;
    _relogio?.cancel();
    unawaited(_ouvindo?.cancel());
    await ditado.parar();
    if (!mounted) return;
    final texto = _parcial.trim();
    setState(() {
      _gravando = false;
      if (usar && texto.isNotEmpty) {
        _descricao.text = texto;
        _transcrito = true;
      }
    });
    if (usar && texto.isNotEmpty) {
      _transcrito = true;
      _espera?.cancel();
      setState(_reanalisar);
    }
  }

  @override
  Widget build(BuildContext context) {
    final servico = _servico;
    final etapa = _etapa;
    final aviso = _analise?.risco;
    // RN-260: só o risco com profissão própria trava o serviço; os outros
    // (192, 190…) mostram o aviso e o pedido segue normal.
    final risco = aviso?.servico != null ? aviso : null;
    return Scaffold(
      bottomNavigationBar: const AbasDoCliente(ativa: AbaCliente.inicio),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: TatuMedidas.larguraMax),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  // #433: arrastar sempre tem uma reação.
                  child: Elastico(
                    padding: const EdgeInsets.fromLTRB(
                      TatuMedidas.margem,
                      14,
                      TatuMedidas.margem,
                      12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Endereço e foto ficam sempre no mesmo lugar; as
                        // faixas da busca vêm logo abaixo deles.
                        _cabecalho(),
                        // RN-307/RN-308: escolha pendente do profissional.
                        const FaixaEscolha(),
                        // RN-82: ausências demais pausam a conta.
                        ListenableBuilder(
                          listenable: conta,
                          builder: (_, _) => conta.pausadaPorAusencias
                              ? Padding(
                                  padding: const EdgeInsets.only(
                                    top: TatuMedidas.entreSecoes,
                                  ),
                                  // RN-244: motivo, quando volta e
                                  // "Entendi".
                                  child: AvisoContaPausada.pausa(
                                    conta.pausa!,
                                    onEntendi: conta.entenderPausa,
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                        // RN-165: profissional a caminho: a faixa
                        // "[nome] chega em X min" vem antes da caixa.
                        ListenableBuilder(
                          listenable: Listenable.merge([
                            pedidos,
                            conta,
                            planosFixos,
                            pagamentos,
                          ]),
                          builder: (context, _) {
                            // C112 · RN-226: pagamento pendente; sem
                            // resolver, não pede de novo.
                            if (pagamentos.temPendencia) {
                              return Padding(
                                padding: const EdgeInsets.only(
                                  top: 16,
                                  bottom: TatuMedidas.entreSecoes + 4,
                                ),
                                child: FaixaPagamentoPendente(
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => const PagamentoPage(),
                                    ),
                                  ),
                                ),
                              );
                            }
                            final ps = pedidos.andamentos;
                            final pendente = FaixaACaminho.pendente(ps);
                            if (pendente != null || FaixaACaminho.mostra(ps)) {
                              return Padding(
                                padding: const EdgeInsets.only(
                                  top: 16,
                                  bottom: TatuMedidas.entreSecoes + 4,
                                ),
                                child: FaixaACaminho(
                                  pedidos: ps,
                                  onTap: () {
                                    // RN-172: a conclusão pendente abre a
                                    // tela de confirmar.
                                    if (pendente != null) {
                                      pedidos.abrir(pendente);
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const PedidoAndamentoPage(),
                                        ),
                                      );
                                      return;
                                    }
                                    // RN-170: com 2 ou mais, a Atividade.
                                    if (ps.length > 1) {
                                      return irParaAba(
                                        context,
                                        AbaCliente.atividade,
                                      );
                                    }
                                    pedidos.abrir(ps.single);
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const PedidoAndamentoPage(),
                                      ),
                                    );
                                  },
                                ),
                              );
                            }
                            // RN-204: dia da visita do plano fixo.
                            final hoje = _visitaDeHoje;
                            if (hoje != null) {
                              return Padding(
                                padding: const EdgeInsets.only(
                                  top: 16,
                                  bottom: TatuMedidas.entreSecoes + 4,
                                ),
                                child: FaixaVisitaPlano(
                                  plano: hoje,
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          PlanoFixoPage(plano: hoje),
                                    ),
                                  ),
                                ),
                              );
                            }
                            // RN-370: sem título; o oi vem dentro da caixa.
                            return SizedBox(
                              height: conta.pausadaPorAusencias
                                  ? TatuMedidas.entreSecoes + 4
                                  : _vao,
                            );
                          },
                        ),
                        _caixaDescricao(),
                        if (aviso != null) ...[
                          const SizedBox(height: TatuMedidas.margem),
                          AvisoPerigo(
                            risco: aviso,
                            onLigar: () => ligar(aviso.numero),
                          ),
                        ],
                        SizedBox(
                          height:
                              etapa == _Etapa.duvida || etapa == _Etapa.pergunta
                              ? 22
                              : _vao,
                        ),
                        if (etapa == _Etapa.duvida)
                          ..._duvida()
                        else if (etapa == _Etapa.pergunta)
                          ..._pergunta()
                        else ...[
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Serviço',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: TatuColors.textSecondary,
                                  ),
                                ),
                              ),
                              // RN-92: o cliente escolhe o tipo de pedido.
                              if (risco == null)
                                SizedBox(
                                  width: TatuMedidas.larguraSegmentoPequeno,
                                  child: Segmento(
                                    pequeno: true,
                                    opcoes: const ['No local', 'À distância'],
                                    selecionada: _distancia ? 1 : 0,
                                    // RN-228: destaque de 1 s ao trocar pela
                                    // busca.
                                    destacar: _destacarModo,
                                    onMudar: (i) => _mudarModo(i == 1),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: TatuMedidas.homeServicoChips),
                          // RN-318: sempre 2 linhas, "Outros" no fim da 2ª.
                          // Com risco, só o serviço marcado.
                          if (risco != null)
                            Wrap(
                              children: [
                                if (servico != null) _chipServico(servico),
                              ],
                            )
                          else
                            ChipsDuasLinhas(
                              prioridade: _chips,
                              // Escolhido em "Outros" (ou sugerido fora
                              // dos chips): entra antes do "Outros"; tocar
                              // de novo desmarca.
                              escolhido:
                                  _servico ?? (_naoSei ? naoSeiServico : null),
                              chip: _chipServico,
                              // RN-161: mesmo padrão do cadastro: "Outros"
                              // é seletor (seta) e nunca fica selecionado.
                              outros: TatuChip(
                                label: 'Outros',
                                seletor: true,
                                iconeOutros: true,
                                onTap: () => _outros(),
                              ),
                            ),
                          // C24 · RN-228: "Designer gráfico é só à
                          // distância." no lugar da dica da IA.
                          if (_avisoModo case final aviso?) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(
                                  TablerIcons.arrows_exchange,
                                  size: 14,
                                  color: TatuColors.textSecondary,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    aviso,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      letterSpacing: -0.1,
                                      color: TatuColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ] else if (_pelaIa ||
                              (_naoSei && _descricao.text.trim().isEmpty)) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(
                                  TablerIcons.sparkles,
                                  size: 14,
                                  color: TatuColors.textSecondary,
                                ),
                                const SizedBox(width: 6),
                                // Uma linha só, como no desenho; encolhe em telas estreitas.
                                Expanded(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      _pelaIa
                                          ? risco != null
                                                ? 'Sugerido pela descrição.'
                                                : 'Sugerido pela descrição. Toque em outro para trocar.'
                                          : 'Descreva o problema para acharmos quem resolve.',
                                      maxLines: 1,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        letterSpacing: -0.1,
                                        color: TatuColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                        // RN-272/RN-273/RN-275: o que há agora na região.
                        if (risco == null &&
                            etapa != _Etapa.duvida &&
                            etapa != _Etapa.pergunta) ...[
                          SizedBox(height: _vao),
                          if (servico != null)
                            QuemAtende(servico: servico, distancia: _distancia)
                          else if (_distancia)
                            // RN-316: online de todo o Brasil.
                            const CartaoOnlineDistancia()
                          else
                            const CartaoAgoraPerto(),
                        ],
                        // RN-271: quem quer trabalhar escolhe os serviços (RN-276).
                        if (!conta.logada) ...[
                          const SizedBox(height: TatuMedidas.entreItens),
                          Center(
                            child: LinkAzul(
                              'Quer trabalhar no Tatu?',
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const ServicosProfissionalPage(),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    TatuMedidas.margem,
                    TatuMedidas.entreItens,
                    TatuMedidas.margem,
                    17,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (servico != null && _semCobertura(servico))
                        _BotaoAvisar(servico: servico, distancia: _distancia)
                      else
                        _brilhaQuandoDer(
                          servico,
                          FilledButton(
                            // RN-82: conta pausada não chama ninguém.
                            onPressed: conta.pausadaPorAusencias
                                ? null
                                : servico != null
                                ? () => _chamar(servico)
                                : etapa == _Etapa.incerto
                                ? () => _escolherNaLista()
                                : null,
                            child: Text(
                              // RN-16: o botão nunca diz "Chamar profissional".
                              // RN-273/RN-314: sempre "Chamar [profissão]".
                              servico != null
                                  ? 'Chamar ${servico.toLowerCase()}'
                                  : _naoSei && _descricao.text.trim().isEmpty
                                  ? 'Descreva o problema'
                                  : 'Escolha um serviço',
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// RN-257 (telas 1 e 2).
  List<Widget> _duvida() => [
    const PerguntaIa(
      titulo: 'Qual destes resolve?',
      texto: 'Pelo que você contou, pode ser um destes.',
    ),
    const SizedBox(height: TatuMedidas.entreItens),
    ListaPalpites(
      palpites: _analise!.palpites,
      escolhida: _escolhido,
      onTap: (s) => setState(() => _escolhido = s),
    ),
    const SizedBox(height: TatuMedidas.entreItens),
    Center(child: LinkAzul('Nenhum destes', onTap: _nenhumDestes)),
  ];

  /// RN-258 (telas 3 e 4).
  List<Widget> _pergunta() => [
    PerguntaIa(
      titulo: 'Me conta um pouco mais',
      texto: _distancia ? 'Sobre o que é?' : 'Onde é o problema?',
    ),
    const SizedBox(height: TatuMedidas.entreItens),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final r in _distancia ? respostasDistancia : respostasLocal)
          TatuChip(
            label: r,
            onTap: () => _responder(resposta: r),
          ),
      ],
    ),
    if (!_distancia) ...[
      const SizedBox(height: TatuMedidas.entreItens + 4),
      CartaoOpcaoIa(
        icone: const CircleAvatar(
          radius: 20,
          backgroundColor: TatuColors.bg,
          child: Icon(
            TablerIcons.camera,
            size: 20,
            color: TatuColors.textPrimary,
          ),
        ),
        titulo: 'Ou mande uma foto do problema',
        texto: 'A gente vê o que é pela foto',
        onTap: () => _foto(OrigemFoto.camera, paraIa: true),
      ),
    ],
  ];

  Widget _cabecalho() {
    return Row(
      children: [
        // RN-93: à distância, o endereço não conta.
        if (_distancia)
          const Expanded(
            child: Text(
              'À distância · de qualquer lugar',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 15, color: TatuColors.textSecondary),
            ),
          )
        else
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => abrirOndeServico(context),
              child: Row(
                children: [
                  const Icon(TablerIcons.map_pin, size: 18),
                  const SizedBox(width: 6),
                  Flexible(
                    child: ListenableBuilder(
                      listenable: Listenable.merge([enderecos, ondeEstou]),
                      builder: (context, _) =>
                          // RN-355: 1ª vez, ainda sem a conta: em cinza.
                          // #407: ou procurando onde a pessoa está.
                          enderecos.atual == null &&
                              (guardados.esperandoConta ||
                                  ondeEstou.lugar == Lugar.procurando)
                          ? const FractionallySizedBox(
                              alignment: Alignment.centerLeft,
                              widthFactor: 0.7,
                              child: BlocoEsqueleto(),
                            )
                          : Text(
                              // RN-274: sem rua (o GPS não achou), pede para escolher.
                              // #407: localização aproximada: só o bairro.
                              [
                                    enderecos.atual?.rua ?? '',
                                    enderecos.atual?.bairro ?? '',
                                  ].where((x) => x.isNotEmpty).firstOrNull ??
                                  'Escolha o endereço',
                              overflow: TextOverflow.ellipsis,
                              style: TatuTexto.endereco,
                            ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    TablerIcons.chevron_down,
                    size: 14,
                    color: TatuColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        // Endereço longo não encosta na foto.
        const SizedBox(width: TatuMedidas.margem),
        // RN-271: sem conta, "Entrar" no lugar da foto.
        if (guardados.esperandoConta && !conta.logada)
          const BlocoEsqueleto(altura: TatuMedidas.avatarTopo, redondo: true)
        else if (!conta.logada)
          FilledButton(
            style: tatuBotaoSecundario().copyWith(
              minimumSize: const WidgetStatePropertyAll(
                Size(0, TatuMedidas.alturaChip),
              ),
            ),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const CelularPage.entrar()),
            ),
            child: const Text('Entrar'),
          )
        else
          Semantics(
            button: true,
            identifier: 'perfil-cliente',
            label: 'Perfil',
            child: GestureDetector(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PerfilClientePage()),
              ),
              child: const AvatarUsuario(),
            ),
          ),
      ],
    );
  }

  /// Borda animada da caixa: gira vazia e sem foco; toda preta ao
  /// digitar; parada com texto; gravando, só a borda vermelha.
  ModoBorda get _modoBorda => _gravando
      ? ModoBorda.nenhuma
      : _focoDescricao.hasFocus
      ? ModoBorda.solida
      : _descricao.text.isEmpty
      ? ModoBorda.girando
      : ModoBorda.parada;

  static const _bordaCaixa = 1.5;
  static const _perguntaCaixa = 'O que está acontecendo?';

  Widget _caixaDescricao() {
    final gravando = _gravando;
    return ListenableBuilder(
      listenable: _anexos,
      builder: (context, _) => BordaAnimada(
        modo: _modoBorda,
        raio: TatuMedidas.raioCartao,
        child: Container(
          height: TatuMedidas.homeAlturaCaixa,
          decoration: BoxDecoration(
            color: TatuColors.fill,
            borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
            border: Border.all(
              color: gravando ? TatuColors.danger : Colors.transparent,
              width: _bordaCaixa,
            ),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    TatuMedidas.homeTextoCaixa - _bordaCaixa,
                    TatuMedidas.homeTextoCaixa - _bordaCaixa,
                    TatuMedidas.homeTextoCaixa - _bordaCaixa,
                    56,
                  ),
                  child: gravando ? _ouvindoAgora() : _campoDescricao(),
                ),
              ),
              Positioned(
                left: TatuMedidas.homeBotoesCaixa - _bordaCaixa,
                right: TatuMedidas.homeBotoesCaixa - _bordaCaixa,
                bottom: TatuMedidas.homeBotoesCaixa - _bordaCaixa,
                child: gravando ? _barraGravando() : _barraAnexos(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _comOi(Widget campo) => Stack(
    clipBehavior: Clip.none,
    children: [
      campo,
      if (_oi case final oi?)
        Positioned.fill(
          child: OiNaCaixa(
            oi: oi,
            pergunta: _perguntaCaixa,
            onFim: _encerrarOi,
          ),
        ),
    ],
  );

  /// RN-258: a dica cinza vem logo depois do texto.
  Widget _campoDescricao() => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: _focoDescricao.requestFocus,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: _comOi(
            TextField(
              controller: _descricao,
              // RN-354: texto livre, com corretor.
              spellCheckConfiguration: CampoTexto.livre.correcao,
              autocorrect: CampoTexto.livre.autocorrige,
              enableSuggestions: CampoTexto.livre.sugestoes,
              focusNode: _focoDescricao,
              onChanged: _descreveu,
              inputFormatters: [_limite],
              maxLines: null,
              textCapitalization: TextCapitalization.sentences,
              cursorColor: TatuColors.textPrimary,
              style: const TextStyle(fontSize: 17, height: 24 / 17),
              decoration: InputDecoration.collapsed(
                hintText: _perguntaCaixa,
                // RN-370: durante o oi, quem desenha a pergunta é a troca.
                hintStyle: _oi == null
                    ? TatuTexto.perguntaCaixa
                    : TatuTexto.perguntaCaixa.copyWith(
                        color: Colors.transparent,
                      ),
              ),
            ),
          ),
        ),
        if (_etapa == _Etapa.pergunta) ...[
          const SizedBox(height: 4),
          Text(
            _distancia
                ? '+ o que é, para quando e o que você já tem'
                : '+ o que quebrou, onde fica e o que acontece',
            maxLines: 2,
            style: TatuTexto.detalhe.copyWith(color: TatuColors.textoTerciario),
          ),
        ],
      ],
    ),
  );

  /// C15 · "Gravando · 0:07" e o texto aparecendo enquanto a pessoa fala.
  Widget _ouvindoAgora() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      RotuloOuvindo('Gravando · ${tempoDitado(_segundos)}'),
      const SizedBox(height: 8),
      Expanded(
        child: Text(
          _parcial.isEmpty ? 'Pode falar…' : '$_parcial…',
          overflow: TextOverflow.fade,
          style: const TextStyle(
            fontSize: 17,
            height: 24 / 17,
            color: TatuColors.textSecondary,
          ),
        ),
      ),
    ],
  );

  Widget _barraGravando() => Row(
    children: [
      _BotaoCaixa(
        icone: TablerIcons.trash,
        rotulo: 'Descartar ditado',
        fundo: TatuColors.bg,
        cor: TatuColors.danger,
        onTap: () => _pararDitado(usar: false),
      ),
      const SizedBox(width: 16),
      const Expanded(child: OndaDitado()),
      const SizedBox(width: 16),
      _BotaoCaixa(
        icone: TablerIcons.check,
        rotulo: 'Usar o texto',
        fundo: TatuColors.action,
        cor: TatuColors.onAction,
        tamanho: 40,
        onTap: () => _pararDitado(usar: true),
      ),
    ],
  );

  Widget _barraAnexos() {
    final itens = _anexos.itens;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _BotaoCaixa(
          icone: TablerIcons.camera,
          rotulo: 'Tirar foto',
          onTap: () => _foto(OrigemFoto.camera),
        ),
        const SizedBox(width: TatuMedidas.entreItens),
        _BotaoCaixa(
          icone: TablerIcons.paperclip,
          rotulo: 'Anexar',
          onTap: _clipe,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, a) in itens.indexed) ...[
                  MiniaturaAnexo(anexo: a, onRemover: () => _anexos.remover(i)),
                  const SizedBox(width: 12),
                ],
                // RN-137: o texto veio do ditado; a pessoa confere.
                if (_transcrito)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Text(
                      'Transcrito do áudio · confira',
                      style: TatuTexto.legenda,
                    ),
                  ),
              ],
            ),
          ),
        ),
        // RN-342: "100 restantes" a partir de 400 caracteres.
        ListenableBuilder(
          listenable: _descricao,
          builder: (context, _) {
            final c = RegrasDescricao.contador(_descricao.text.length);
            if (c == null) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(left: 8, bottom: 10),
              child: Text(c, style: TatuTexto.legenda),
            );
          },
        ),
        const SizedBox(width: 8),
        // RN-137: microfone à direita; nome "Ditar" no leitor de tela.
        _BotaoCaixa(
          icone: TablerIcons.microphone,
          rotulo: 'Ditar',
          onTap: _ditar,
        ),
      ],
    );
  }
}

/// O que a Home mostra abaixo da caixa de descrição (RN-256).
enum _Etapa { chips, duvida, pergunta, incerto }

/// Botão redondo da caixa de descrição.
class _BotaoCaixa extends StatelessWidget {
  const _BotaoCaixa({
    required this.icone,
    required this.rotulo,
    required this.onTap,
    this.fundo = TatuColors.circle,
    this.cor = TatuColors.textPrimary,
    this.tamanho = 36,
  });

  final IconData icone;
  final String rotulo;
  final VoidCallback onTap;
  final Color fundo;
  final Color cor;
  final double tamanho;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: rotulo,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: tamanho,
        height: tamanho,
        decoration: BoxDecoration(color: fundo, shape: BoxShape.circle),
        child: Icon(icone, size: 20, color: cor),
      ),
    ),
  );
}

/// C112 · RN-226: "Pagamento pendente · Atualize o cartão para fazer
/// novos pedidos" (vermelho claro, abre Pagamento).
class FaixaPagamentoPendente extends StatelessWidget {
  const FaixaPagamentoPendente({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: TatuColors.dangerSoft,
      borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
      child: InkWell(
        borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
          child: Row(
            children: [
              const Icon(
                TablerIcons.alert_circle,
                size: 24,
                color: TatuColors.dangerTexto,
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pagamento pendente',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: TatuColors.dangerTexto,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Atualize o cartão para fazer novos pedidos',
                      style: TextStyle(
                        fontSize: 13,
                        color: TatuColors.dangerTexto,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                TablerIcons.chevron_right,
                size: 18,
                color: TatuColors.dangerTexto.withValues(alpha: 0.6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// RN-228: medidas de tempo da Home.
abstract final class RegrasHome {
  /// A chave No local / À distância fica destacada por 1 segundo.
  static const destaqueModo = Duration(seconds: 1);
}

/// RN-314/RN-315: sem [servico] na região, o botão vira "Avisar quando
/// chegar" (guarda a região e a profissão). À distância (RN-317), sem
/// cidade: vale para o Brasil todo.
class _BotaoAvisar extends StatelessWidget {
  const _BotaoAvisar({required this.servico, this.distancia = false});

  final String servico;
  final bool distancia;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: avisosChegada,
    builder: (context, _) {
      final r = distancia ? regiaoDistancia : regiaoDoAviso();
      final avisado = avisosChegada.pediu(regiao: r, profissao: servico);
      return FilledButton(
        style: tatuBotaoSecundario(),
        onPressed: avisado
            ? null
            : () {
                avisosChegada.pedir(regiao: r, profissao: servico);
                mostrarAvisoTopo(
                  context,
                  tipo: TipoAvisoTopo.certo,
                  titulo: 'Vamos te avisar',
                  texto:
                      'Quando o primeiro ${servico.toLowerCase()} começar a '
                      '${distancia ? 'atender à distância' : 'atender perto de você'}.',
                );
              },
        child: Text(avisado ? 'Vamos te avisar' : 'Avisar quando chegar'),
      );
    },
  );
}
