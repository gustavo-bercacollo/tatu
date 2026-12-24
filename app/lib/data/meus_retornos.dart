import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import '../core/localizacao.dart';
import '../core/localizacao_fundo.dart';
import '../core/som/som_mensagem.dart';
import 'arquivos_servidor.dart';
import 'avaliacoes_servidor.dart' show carregarFase6;
import 'aviso_mensagem.dart';
import 'conta.dart';
import 'guardado/guardados.dart';
import 'login.dart';
import 'retorno.dart' show FotoProva, OpcaoHorario;
import 'retorno_v98.dart';

/// RN-265: uma foto de agora a caminho do servidor.
class FotoIndo {
  FotoIndo(this.imagem, this.caminho);

  final Uint8List imagem;

  /// Escolhido uma vez só: tentar de novo manda o mesmo arquivo, e o
  /// servidor não grava a mesma foto duas vezes.
  final String caminho;
  bool falhou = false;
}

/// Os retornos da conta, como cliente e como profissional (v98, #296).
///
/// RN-368: o servidor manda. Aqui só fica o que ele respondeu em
/// `ver_retornos`; toda ação vai com a versão que a pessoa estava vendo e
/// a resposta troca o retorno na tela. Sem Realtime por enquanto: consulta
/// a cada [intervalo].
class MeusRetornos extends ChangeNotifier {
  static Duration intervalo = const Duration(seconds: 6);

  List<Retorno> todos = const [];

  /// O relógio do servidor menos o do aparelho: os prazos aparecem certos
  /// mesmo com a hora do celular errada.
  Duration _diferenca = Duration.zero;
  DateTime get agora => clock.now().add(_diferenca);

  Timer? _consulta;

  /// Com o servidor (fora dos testes e do modo duas telas).
  bool get ligado => _consulta != null;

  /// App de verdade: consulta de tempos em tempos.
  void ligar() {
    _consulta?.cancel();
    _consulta = Timer.periodic(intervalo, (_) => carregar().ignore());
  }

  // ------------------------------------------------------------- procurar

  /// O retorno do pedido [id]: sempre pelo número, nunca pelo nome.
  Retorno? doPedido(String? id) =>
      id == null ? null : todos.where((r) => r.pedidoId == id).firstOrNull;

  /// RN-207: os cards de "Em andamento". O que terminou fica até a pessoa
  /// abrir ou por 24 horas.
  List<Retorno> emAndamento({required bool cliente}) => [
    for (final r in todos)
      if (r.souCliente == cliente &&
          (!r.estado.terminou ||
              (!_vistos.contains(r.id) &&
                  r.terminadoEm != null &&
                  agora.difference(r.terminadoEm!) <
                      const Duration(hours: 24))))
        r,
  ];

  /// RN-185: retornos do profissional ainda sem fim.
  List<Retorno> get abertosDoProfissional => [
    for (final r in todos)
      if (!r.souCliente && !r.estado.terminou) r,
  ];

  /// RN-367: ponto vermelho na aba Atividade.
  bool minhaVez({required bool cliente}) => todos.any(
    (r) =>
        r.souCliente == cliente &&
        !r.estado.terminou &&
        frasesDoRetorno(r, agora).minhaVez,
  );

  // ---------------------------------------------------------------- vistos

  final _vistos = <String>{};

  /// A pessoa abriu a página de um retorno que terminou. O card sai de "Em
  /// andamento" ao voltar para a lista.
  void viu(Retorno r) {
    if (!r.estado.terminou || !_vistos.add(r.id)) return;
    guardados.cofre?.guardar('retornos_vistos', [..._vistos]).ignore();
    notifyListeners();
  }

  void lerVistos(Object? v) {
    if (v is List) _vistos.addAll(v.whereType<String>());
  }

  // --------------------------------------------------------------- servidor

  bool get _noServidor => login.ativo && conta.pessoaId != null;

  /// Ações feitas: uma consulta que saiu antes delas não vale mais.
  int _acoes = 0;

  Future<void> carregar() async {
    if (!_noServidor) return;
    final antes = _acoes;
    final quem = conta.pessoaId;
    try {
      final j = await login.chamarFuncao('ver_retornos');
      if (antes != _acoes || quem != conta.pessoaId || j is! List) return;
      aplicar(j, avisar: _jaLeu);
      _jaLeu = true;
      guardados.chegou('retornos', j);
    } on ErroLogin {
      // Sem internet: fica o que já está na tela.
    }
  }

  /// O JSON de `ver_retornos` (do servidor ou guardado no celular).
  void aplicar(List j, {bool guardado = false, bool avisar = false}) {
    // O guardado traz uma hora velha: só vale a do servidor.
    if (!guardado && j.firstOrNull is Map) _acertarRelogio(j.first as Map);
    final antes = {for (final r in todos) r.id: r.aviso?.$2};
    _trocar([for (final m in j) ?Retorno.de(m)]);
    if (avisar) _avisarNoTopo(antes);
  }

  /// Já leu do servidor desde que o app abriu: o que chegou com ele fechado
  /// não vira aviso no topo.
  bool _jaLeu = false;

  /// As telas abertas que já mostram o retorno (card ou página).
  final naTela = <bool Function(String pedido)>{};

  /// RN-360/RN-367: novidade do retorno com o app aberto em outra tela.
  void _avisarNoTopo(Map<String, DateTime?> antes) {
    for (final r in todos) {
      final aviso = r.aviso;
      if (aviso == null) continue;
      final (texto, em) = aviso;
      if (em == antes[r.id] ||
          agora.difference(em) > avisoMensagemRecente ||
          naTela.any((f) => f(r.pedidoId))) {
        continue;
      }
      SomMensagem.tocar();
      avisoMensagem.chegou(
        MensagemChegou(
          nome: r.outroNome,
          texto: texto,
          foto: r.outroFoto,
          pedido: r.pedidoId,
          doProfissional: !r.souCliente,
          abreRetorno: true,
          jaNaTela: () => naTela.any((f) => f(r.pedidoId)),
        ),
      );
    }
  }

  void _acertarRelogio(Map m) {
    final s = DateTime.tryParse('${m['agora']}');
    if (s == null) return;
    final d = s.difference(clock.now());
    _diferenca = d.abs() < const Duration(seconds: 5) ? Duration.zero : d;
  }

  void _trocar(List<Retorno> novos) {
    final terminou = novos.any(
      (r) =>
          r.estado.terminou && doPedido(r.pedidoId)?.estado.terminou == false,
    );
    todos = novos;
    _errados.removeWhere(
      (id) =>
          !novos.any((r) => r.id == id && r.estado == EstadoRetorno.noLocal),
    );
    _indo.removeWhere(
      (id, _) =>
          !novos.any((r) => r.id == id && r.estado == EstadoRetorno.tatuDecide),
    );
    _conferirPosicao();
    notifyListeners();
    // O serviço que esperava confirmação vai para Concluídos (RN-207).
    if (terminou) carregarFase6().ignore();
  }

  void _recebeu(Object? j) {
    if (j is Map) _acertarRelogio(j);
    final r = Retorno.de(j);
    if (r == null) return;
    _trocar([
      for (final x in todos)
        if (x.id != r.id) x,
      r,
    ]);
  }

  static List<Map<String, String>> _emJson(List<OpcaoHorario> l) => [
    for (final o in l)
      {
        'dia':
            '${o.dia.year}-${'${o.dia.month}'.padLeft(2, '0')}-'
            '${'${o.dia.day}'.padLeft(2, '0')}',
        'periodo': o.periodo.name,
      },
  ];

  /// As fotos vão para a pasta do pedido, que só os dois lados abrem.
  /// O servidor recebe só os caminhos: a hora é a dele (RN-184).
  Future<List<String>> _enviarFotos(
    String pedido,
    List<FotoProva> fotos,
  ) async => [
    for (final f in fotos)
      if (f.imagem case final Uint8List bytes) await _enviarFoto(pedido, bytes),
  ];

  /// O que já subiu não sobe de novo quando a pessoa tenta outra vez.
  final _enviadas = Expando<String>();

  Future<String> _enviarFoto(String pedido, Uint8List bytes) async {
    if (_enviadas[bytes] case final pronta?) return pronta;
    final caminho = '$pedido/${nomeNovo(bytes)}';
    await arquivos?.enviar(
      'retornos',
      caminho,
      bytes,
      tipo: tipoDaImagem(bytes),
    );
    return _enviadas[bytes] = caminho;
  }

  /// RN-262/RN-366: pede o retorno (com [horarios]) ou o dinheiro de volta.
  /// Lança [ErroLogin] se não deu.
  Future<void> pedir({
    required String pedido,
    required String motivo,
    required String descricao,
    required List<FotoProva> fotos,
    List<OpcaoHorario> horarios = const [],
    bool dinheiro = false,
  }) async {
    if (!_noServidor) throw const ErroSemConexao();
    try {
      final j = await login.chamarFuncao('pedir_retorno', {
        'p_pedido': pedido,
        'p_motivo': motivo,
        'p_descricao': descricao,
        'p_fotos': await _enviarFotos(pedido, fotos),
        'p_horarios': _emJson(horarios),
        'p_dinheiro': dinheiro,
      });
      _acoes++;
      _recebeu(j);
    } on ErroLogin {
      // A resposta pode ter se perdido no caminho: se o pedido já está lá,
      // deu certo.
      await carregar();
      if (doPedido(pedido) == null) rethrow;
    }
  }

  // ----------------------------------------------------------------- ações

  final _enviando = <String>{};

  /// Uma ação deste retorno está indo para o servidor.
  bool enviando(Retorno r) => _enviando.contains(r.id);

  final _errados = <String>{};

  /// RN-39: o último código digitado estava errado.
  bool codigoErrado(Retorno r) => _errados.contains(r.id);

  /// Faz [acao] (`agir_no_retorno`). Nulo = foi; senão, o texto para
  /// mostrar. Recusou: a tela já fica com o que vale agora (RN-368).
  Future<String?> agir(
    Retorno r,
    String acao, {
    List<OpcaoHorario>? horarios,
    DateTime? quando,
    String? texto,
    String? codigo,
    List<FotoProva>? fotos,
  }) async {
    if (!_noServidor) return const ErroSemConexao().mensagem;
    if (!_enviando.add(r.id)) return null;
    notifyListeners();
    try {
      final enviadas = fotos == null
          ? null
          : await _enviarFotos(r.pedidoId, fotos);
      final j = await login.chamarFuncao('agir_no_retorno', {
        'p_retorno': r.id,
        'p_acao': acao,
        'p_versao': r.versao,
        'p_dados': {
          if (horarios != null) 'horarios': _emJson(horarios),
          'quando': ?quando?.toUtc().toIso8601String(),
          'texto': ?texto,
          'codigo': ?codigo,
          'fotos': ?enviadas,
        },
      });
      _acoes++;
      _enviando.remove(r.id);
      if (j is Map && j['codigo_errado'] == true) _errados.add(r.id);
      _recebeu(j);
      return null;
    } on ErroLogin catch (e) {
      _enviando.remove(r.id);
      notifyListeners();
      if (e is! ErroSemConexao) await carregar();
      return e.mensagem;
    }
  }

  // --------------------------------------------- fotos de agora (RN-265)

  /// Pelo número do retorno. Ficam aqui, e não na página: a foto continua
  /// indo se a pessoa sair e voltar.
  final _indo = <String, List<FotoIndo>>{};

  /// As que saíram deste aparelho, para não baixar de novo.
  final _minhas = <String, Uint8List>{};
  Uint8List? imagemMinha(String caminho) => _minhas[caminho];

  /// As que ainda não chegaram (indo ou que falharam).
  List<FotoIndo> fotosIndo(Retorno r) => [
    for (final f in _indo[r.id] ?? const <FotoIndo>[])
      if (!r.fotosAgora.any((x) => x.caminho == f.caminho)) f,
  ];

  /// Aparece na hora e vai para o servidor.
  Future<void> mandarFotoDeAgora(Retorno r, Uint8List imagem) {
    final f = FotoIndo(imagem, '${r.pedidoId}/${nomeNovo(imagem)}');
    (_indo[r.id] ??= []).add(f);
    _minhas[f.caminho] = imagem;
    return _mandarFoto(r, f);
  }

  Future<void> tentarFotoDeNovo(Retorno r, FotoIndo f) async {
    if (f.falhou) await _mandarFoto(r, f, deNovo: true);
  }

  Future<void> _mandarFoto(Retorno r, FotoIndo f, {bool deNovo = false}) async {
    f.falhou = false;
    notifyListeners();
    final quem = conta.pessoaId;
    try {
      if (!_noServidor) throw const ErroSemConexao();
      try {
        await arquivos?.enviar(
          'retornos',
          f.caminho,
          f.imagem,
          tipo: tipoDaImagem(f.imagem),
        );
      } on ErroSemConexao {
        rethrow;
      } on ErroLogin {
        // Já tinha subido e só a resposta se perdeu: segue e registra. Se
        // não subiu, o servidor recusa logo abaixo.
        if (!deNovo) rethrow;
      }
      final j = await login.chamarFuncao('agir_no_retorno', {
        'p_retorno': r.id,
        'p_acao': 'foto_agora',
        'p_versao': (doPedido(r.pedidoId) ?? r).versao,
        'p_dados': {
          'fotos': [f.caminho],
        },
      });
      if (quem != conta.pessoaId) return;
      _acoes++;
      _indo[r.id]?.remove(f);
      _recebeu(j);
    } on Object catch (e) {
      if (quem != conta.pessoaId) return;
      f.falhou = true;
      notifyListeners();
      // Recusou: a tela fica com o que vale agora (RN-368).
      if (e is! ErroSemConexao) await carregar();
    }
  }

  // --------------------------------------------------- posição, a caminho

  static Duration intervaloPosicao = const Duration(seconds: 15);

  Timer? _posicao;
  String? _seguindo;
  int? _minutos;
  double? _metros;

  /// Cliente: em quantos minutos o profissional chega (nulo = não sabemos).
  int? minutosDe(Retorno r) => r.pedidoId == _seguindo ? _minutos : null;

  /// RN-363: quanto do caminho já foi, pelo tempo desde que saiu.
  double? caminhoDe(Retorno r) {
    final faltam = minutosDe(r);
    final saiu = r.eventos.where((e) => e.tipo == 'saiu').lastOrNull?.em;
    if (faltam == null || saiu == null) return null;
    final foram = agora.difference(saiu).inSeconds / 60;
    return foram <= 0 ? 0 : foram / (foram + faltam);
  }

  /// Profissional: metros até o endereço (nulo = não sabemos).
  double? metrosDe(Retorno r) => r.pedidoId == _seguindo ? _metros : null;

  /// Só há um "a caminho" por vez: o cliente lê onde o profissional está e
  /// o profissional manda a posição dele.
  void _conferirPosicao() {
    final r = todos
        .where((r) => r.estado == EstadoRetorno.aCaminho)
        .firstOrNull;
    if (r?.pedidoId == _seguindo) return;
    _pararPosicao();
    if (r == null || !_noServidor) return;
    _seguindo = r.pedidoId;
    Future<void> passo() => r.souCliente ? _ler(r) : _mandar(r);
    passo().ignore();
    _posicao = Timer.periodic(intervaloPosicao, (_) => passo().ignore());
    if (!r.souCliente) {
      // Também com a tela do celular apagada.
      localizacaoFundo.ligarCaminho((g) => _enviarPosicao(r, g).ignore());
      _mandando = true;
    }
  }

  bool _mandando = false;

  void _pararPosicao() {
    _posicao?.cancel();
    _posicao = null;
    _seguindo = null;
    _minutos = null;
    _metros = null;
    if (_mandando) localizacaoFundo.desligarCaminho();
    _mandando = false;
  }

  Future<void> _ler(Retorno r) async {
    try {
      final j = await login.chamarFuncao('onde_esta_profissional', {
        'p_pedido': r.pedidoId,
      });
      if (_seguindo != r.pedidoId) return;
      final m = j is Map ? (j['minutos'] as num?)?.toInt() : null;
      if (m == _minutos) return;
      _minutos = m;
      notifyListeners();
    } on ErroLogin {
      // Tenta de novo no próximo.
    }
  }

  Future<void> _mandar(Retorno r) async {
    final g = await pegarPosicao();
    if (g != null) await _enviarPosicao(r, g);
  }

  Future<void> _enviarPosicao(Retorno r, Posicao g) async {
    if (_seguindo != r.pedidoId) return;
    try {
      final m = await login.chamarFuncao('enviar_posicao_atendimento', {
        'p_pedido': r.pedidoId,
        'p_lat': g.lat,
        'p_lng': g.lng,
      });
      if (_seguindo == r.pedidoId && m is num) _metros = m.toDouble();
    } on ErroLogin {
      // Sem internet agora: vai na próxima.
    }
  }

  // ------------------------------------------------------------------ sair

  /// Os retornos são da conta: saem ao sair dela.
  void limpar() {
    _acoes++;
    _pararPosicao();
    _enviando.clear();
    _indo.clear();
    _minhas.clear();
    _errados.clear();
    _vistos.clear();
    _jaLeu = false;
    _diferenca = Duration.zero;
    todos = const [];
    notifyListeners();
  }
}

final meusRetornos = MeusRetornos();
