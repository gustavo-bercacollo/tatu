import 'trabalho_distancia.dart';

import 'dart:async';

import '../core/localizacao.dart';
import 'pedidos.dart' show pedidos;

import 'aviso_chamado.dart';
import 'anexo_chat.dart';
import 'anexos.dart';
import 'ao_vivo.dart';
import 'arquivos_seguros.dart';
import 'arquivos_servidor.dart';
import 'aviso_limite_chat.dart';
import 'guardado/fila_acoes.dart';
import 'guardado/fila_mensagens.dart';
import 'avisos_push.dart';
import 'atendimento_profissional.dart';
import 'codigo_porta.dart';
import 'conversas.dart' show conversas;
import 'conversas_servidor.dart' show avisarRecebidas, mensagemGravada;
import 'duas_telas/ponte.dart';
import 'encontrados.dart';
import 'enderecos.dart';
import 'escolha_cliente.dart';
import 'espera_cliente.dart';
import 'foto_perfil.dart';
import 'avaliacoes_servidor.dart' show carregarServicos;
import 'fim_atendimento.dart';
import 'limites_servidor.dart';
import 'login.dart';
import 'novo_valor.dart';
import 'profissional.dart';
import 'servico_profissional.dart';
import 'mapas.dart';
import 'plano_fixo.dart' show diaMes;
import 'rota.dart';
import '../core/localizacao_fundo.dart';

import 'package:clock/clock.dart';

/// Fase 3b: o pedido pelo servidor (Supabase), no lugar da outra janela
/// do modo duas telas. As telas continuam mandando e ouvindo os mesmos
/// recados; aqui eles viram chamadas às funções do banco.
///
/// Sem Realtime por enquanto: o cliente consulta o pedido a cada
/// [intervaloCliente] e o profissional online consulta os chamados a
/// cada [intervaloProfissional]. Essas consultas também distribuem o
/// pedido no raio de agora (RN-18, RN-19) e liberam quem passou dos 3
/// minutos (RN-21).
///
/// Cliente → servidor: 'chamado' (cria o pedido; repetido, reaproveita),
/// 'escolheu' (RN-304), 'escolheu_outro' (RN-305), 'cancelou',
/// 'tempo_acabou' (RN-308) e 'viu' (abriu "Encontramos…", RN-343).
/// Servidor → cliente: 'aceito', 'desistiu', 'erro'.
/// Profissional → servidor: 'aceito' (RN-20: só o 1º vale), 'desistiu'
/// (RN-302). Servidor → profissional: 'chamado', 'escolheu',
/// 'escolheu_outro' e 'sem_internet' (o aceite não chegou, issue #169).
/// Fase 4, chat do pedido escolhido (os dois lados): 'msg'; o
/// profissional manda 'valor' e 'aceitou_proposta'; o cliente,
/// 'confirmado', 'contraproposta' e 'recusado' (RN-26, RN-27). O que o
/// outro lado fez chega com os mesmos nomes.
/// Andamento no local (valor confirmado em diante): o profissional manda
/// 'a_caminho' (RN-76), 'cheguei' (RN-80) e 'concluiu' (RN-31); o código
/// da porta é conferido no servidor ([codigoNoServidor], RN-39/RN-167).
/// O cliente recebe 'codigo_porta', 'a_caminho', 'cheguei',
/// 'codigo_certo', 'concluiu' e 'confirmou_sozinho' (RN-31: o servidor
/// confirmou no fim das 2 horas), e manda 'conclusao_confirmada', que
/// chega ao profissional. O cliente manda 'cancelou_atendimento' (RN-320,
/// até o código da porta); o profissional recebe o mesmo recado com o
/// deslocamento calculado no servidor (RN-321), sem o motivo.
/// O profissional manda 'profissional_cancelou' (RN-44); o cliente recebe
/// o mesmo recado.
/// #335: 'encerrado' (com 'fim', 'cobrado' e 'km') chega ao cliente quando
/// o profissional encerra sem concluir ([encerrarNoServidor]).
/// Negociação parada há 30 min: os dois recebem 'encerrada_sem_resposta'
/// (RN-325; o servidor encerra sozinho).
class PonteServidor implements Ponte {
  PonteServidor({bool ouvirProfissional = true}) {
    codigoNoServidor = _conferirCodigo;
    encerrarNoServidor = _encerrarNoServidor;
    confirmarNovoValor = _confirmarNovoValor;
    enviarNovoValorNoServidor = _enviarNovoValor;
    responderNovoValorNoServidor = _responderNovoValor;
    reabrirConversaProfissional = (p, {desde}) {
      // Sempre de novo, mesmo já ouvindo este pedido: a tela nova do chat
      // precisa receber outra vez o valor e a etapa (#118: na 2ª vez que
      // abria a mesma conversa, o valor sumia).
      _abrirConversa(p, cliente: false, desde: desde, reaberta: true);
    };
    retomarPosicaoACaminho = _mandarPosicaoACaminho;
    reabrirConversaCliente = (p, {desde}) =>
        _abrirConversa(p, cliente: true, desde: desde, reaberta: true);
    if (ouvirProfissional) {
      profissional.addListener(_conferirOnline);
      _conferirOnline();
    }
  }

  static Duration intervaloCliente = const Duration(seconds: 3);
  static Duration intervaloProfissional = const Duration(seconds: 4);

  final _saida = StreamController<Recado>.broadcast();

  @override
  Stream<Recado> get recados => _saida.stream;

  void _emitir(Recado r) {
    if (!_saida.isClosed) _saida.add(r);
  }

  @override
  void enviar(Recado r) {
    final id = r['id'] as String?;
    switch (r['tipo']) {
      case 'chamado':
        _chamado(r).ignore();
      case 'escolheu':
        _escolheu().ignore();
      case 'escolheu_outro':
        _verOutro().ignore();
      case 'cancelou':
        _cancelar().ignore();
      case 'tempo_acabou':
        // RN-308: o relógio da tela acabou; o servidor pausa o pedido (a
        // próxima consulta traz 'pausado').
        _consultar();
      case 'viu':
        _viu().ignore();
      case 'aceito' when id != null:
        _aceitar(id).ignore();
      case 'desistiu' when id != null:
        _desistir(id).ignore();
      case 'recusou' when id != null:
        _recusar(id).ignore();
      case 'msg':
        // Issue #95: conversa reaberta do servidor: vai pelo pedido dela.
        _noChat('enviar_mensagem', {
          'p_texto': r['texto'],
          'p_chave': novaChave(),
        }, pedido: r['pedido'] as String?);
      case 'valor' when r['novo'] != null:
        // RN-181: novo valor na conversa de um serviço concluído.
        _noChat('enviar_novo_valor', {
          'p_descricao': r['novo'],
          'p_visita_centavos': _centavos(r['visita']),
          'p_servico_centavos': _centavos(r['servico']),
          'p_chave': novaChave(),
        }, pedido: r['pedido'] as String?);
      case 'valor':
        _noChat('enviar_valor', {
          'p_visita_centavos': _centavos(r['visita']),
          'p_servico_centavos': _centavos(r['servico']),
          // RN-102: só à distância.
          if (r['sinal'] case final num s when s > 0)
            'p_sinal_centavos': _centavos(s),
          'p_chave': novaChave(),
        });
      case 'contraproposta':
        _noChat('pedir_outro_valor', {
          'p_total_centavos': _centavos(r['total']),
        });
      case 'confirmado' || 'aceitou_proposta':
        // #451: o cliente diz se foi Pix, para saber ao reabrir o app.
        _noChat('confirmar_valor', {'p_pix': ?r['pix']});
      case 'recusado':
        _noChat('recusar_valor', {});
      case 'a_caminho':
        _noChat('estou_a_caminho', {});
        _mandarPosicaoACaminho();
      case 'cheguei':
        _pararPosicao();
        _noChat('cheguei', {});
      case 'concluiu':
        _noChat('concluir_servico', {});
      case 'conclusao_confirmada':
        _noChat('confirmar_conclusao', {});
      case 'cancelou_atendimento':
        // RN-320: o servidor calcula o deslocamento e guarda o motivo
        // (só o Tatu vê).
        _noChat('cancelar_atendimento', {'p_motivo': r['motivo']});
      case 'profissional_cancelou':
        // RN-44: o profissional cancelou; nada é cobrado do cliente.
        _noChat('cancelar_atendimento_profissional', {});
    }
  }

  /// RN-181: o cliente confirmou o novo valor; devolve o pedido que nasceu.
  Future<String?> _confirmarNovoValor(String valor) async =>
      await login.chamarFuncao('confirmar_novo_valor', {'p_valor': valor})
          as String?;

  /// RN-32: novo valor no meio do serviço. O card aparece quando o servidor
  /// guardou (pela conversa do pedido).
  Future<void> _enviarNovoValor(double servico) async {
    await login.chamarFuncao('enviar_valor_no_servico', {
      'p_pedido': pedidoEmConversa,
      'p_servico_centavos': _centavos(servico),
      'p_chave': novaChave(),
    });
    await _lerConversa();
  }

  Future<void> _responderNovoValor(String id, {required bool aceito}) async {
    await login.chamarFuncao('responder_valor_no_servico', {
      'p_valor': id,
      'p_aceito': aceito,
    });
  }

  static int _centavos(Object? v) => ((v as num? ?? 0) * 100).round();

  // ------------------------------------------------------------------
  // Cliente

  /// O pedido em busca (ou esperando a escolha) deste aparelho.
  String? pedido;

  /// Id do recado da tela de busca aberta agora ("aceito" vai com ele).
  String? _recado;

  /// Recado que já falhou ao criar o pedido (não tenta de novo a cada 2 s).
  String? _falhou;
  bool _criando = false;

  /// Aceite já avisado à tela (recado + profissional + hora do aceite).
  String? _avisado;
  String? _situacao;

  /// O cliente acabou de agir (ver outro/cancelar): a volta para "buscando"
  /// não é desistência do profissional.
  bool _soltou = false;

  /// Issue #169: quem a cliente já dispensou em "Ver outro" sem o servidor
  /// saber ainda (profissional + hora do aceite).
  String? _soltar;
  bool _soltando = false;
  Timer? _acompanha;

  /// RN-352: chave única de cada chamado (pelo id do recado).
  final _chaves = <String, String>{};

  Future<void> _chamado(Recado r) async {
    final id = r['id'] as String;
    if (id == _recado || id == _falhou || id == _cancelado) return;
    _recado = id;
    _avisado = null;
    if (pedido == null) {
      if (_criando) return;
      _criando = true;
      try {
        // Issue #169: o cancelamento do pedido anterior sai antes do novo.
        if (!filaAcoes.vazia && !await filaAcoes.tentar()) {
          throw const ErroSemConexao();
        }
        final a = enderecos.atual;
        final distancia = r['distancia'] == true;
        final novo = await login.chamarFuncao('criar_pedido', {
          'p_profissao': r['servico'],
          'p_descricao': r['descricao'] ?? '',
          'p_modo': distancia ? 'distancia' : 'local',
          'p_bairro': distancia ? '' : a?.bairro ?? '',
          // RN-28: o endereço exato fica guardado à parte; o profissional
          // só vê depois do valor confirmado.
          'p_rua': distancia ? '' : a?.rua ?? '',
          'p_complemento': distancia ? '' : a?.complemento ?? '',
          'p_lat': distancia ? null : a?.lat,
          'p_lng': distancia ? null : a?.lng,
          // RN-352: o mesmo chamado mandado de novo não cria outro pedido.
          'p_chave': _chaves[id] ??= novaChave(),
          // RN-177: "Pedir de novo": só para quem está nesta conversa.
          'p_conversa': ?r['conversa'],
        });
        pedido = novo as String;
        // #271: cancelou enquanto o pedido ainda estava sendo criado.
        if (id == _cancelado) {
          await _cancelar();
          _cancelado = id;
          return;
        }
        _situacao = 'buscando';
        // RN-139/RN-310: as fotos vão logo depois (sem atrasar a busca).
        _enviarAnexos(novo, r['anexos']).ignore();
        // RN-20: avisa quando alguém aceitar, mesmo com o app fechado
        // (issue #87; pede a permissão na 1ª vez).
        avisosPush.ativar(pedir: true).ignore();
      } on ErroLogin catch (e) {
        _falhou = id;
        _recado = null;
        _emitir({
          'tipo': 'erro',
          'id': id,
          'mensagem': e.mensagem,
          if (e is ErroLimite) 'codigo': e.codigo,
        });
        return;
      } finally {
        _criando = false;
      }
    } else if (_situacao == 'pausado') {
      // RN-308/RN-309: "Buscar de novo" tira o pedido da pausa (conta como
      // uma das 3 trocas, no servidor).
      try {
        await login.chamarFuncao('buscar_de_novo', {'p_pedido': pedido});
        _situacao = 'buscando';
      } on ErroLogin catch (e) {
        _falhou = id;
        _recado = null;
        _emitir({'tipo': 'erro', 'id': id, 'mensagem': e.mensagem});
        return;
      }
    }
    _acompanhar();
  }

  /// Fase 5: envia as fotos do pedido e avisa o servidor quais foram
  /// (também quando não há nenhuma: o profissional espera esse aviso, até
  /// 30 s). Foto que falhar fica de fora; o pedido segue.
  Future<void> _enviarAnexos(String p, Object? lista) async {
    final a = arquivos;
    if (a == null) return;
    final enviados = <Map<String, String>>[];
    var i = 0;
    for (final x in lista as List? ?? const []) {
      if (x is! Map) continue;
      final anexo = AnexoPedido.deRecado(Map<String, dynamic>.from(x));
      final bytes = anexo.imagem;
      if (bytes == null) continue;
      final caminho = '$p/${i++}-${nomeNovo(bytes)}';
      try {
        await a.enviar('pedidos', caminho, bytes, tipo: tipoDoArquivo(bytes));
        enviados.add({'nome': anexo.nome, 'caminho': caminho});
      } on ErroLogin {
        // segue sem esta foto
      }
    }
    try {
      await login.chamarFuncao('anexar_ao_pedido', {
        'p_pedido': p,
        'p_anexos': enviados,
      });
    } on ErroLogin {
      // O profissional espera no máximo 30 s e vê o chamado sem fotos.
    }
  }

  void _acompanhar() {
    _acompanha ??= Timer.periodic(intervaloCliente, (_) => _consultar());
    _consultar();
  }

  void _pararDeAcompanhar() {
    _acompanha?.cancel();
    _acompanha = null;
  }

  bool _consultando = false;

  Future<void> _consultar() async {
    final p = pedido;
    if (p == null || _consultando) return;
    _consultando = true;
    try {
      final j = await login.chamarFuncao('acompanhar_pedido', {'p_pedido': p});
      if (pedido != p || j is! Map) return;
      _mudou(j);
    } on ErroLogin {
      // Sem internet: tenta de novo na próxima consulta.
    } finally {
      _consultando = false;
    }
  }

  void _mudou(Map j) {
    final antes = _situacao;
    final agora = j['situacao'] as String?;
    _situacao = agora;
    switch (agora) {
      case 'aguardando_cliente':
        final f = j['profissional'];
        if (f is! Map) return;
        final quem = '${f['id']}|${j['aceito_em']}';
        // "Ver outro" não tinha chegado (sem internet): vai agora, e a
        // mesma pessoa não aparece de novo.
        if (quem == _soltar) {
          _mandarVerOutro().ignore();
          return;
        }
        final chave = '$_recado|$quem';
        final recado = _recado;
        if (recado == null || chave == _avisado) return;
        _avisado = chave;
        _soltou = false;
        ladoClienteEncontrado = profissionalDoServidor(f);
        escolhaRestanteServidor = _segundos(j['restante_escolha']);
        _emitir({'tipo': 'aceito', 'id': recado});
      case 'pausado':
        // RN-308: o tempo para escolher acabou; o pedido espera "Buscar de
        // novo" ou "Cancelar pedido" (fica guardado aqui para os dois).
        _pararDeAcompanhar();
        if (antes != 'pausado' && escolhaCliente.escolhendo) {
          escolhaCliente.acabou();
        }
      case 'buscando':
        // RN-302/RN-21: o profissional desistiu ou o tempo acabou.
        if (antes == 'aguardando_cliente' && !_soltou) {
          final recado = _recado;
          _avisado = null;
          if (recado != null) _emitir({'tipo': 'desistiu', 'id': recado});
        }
      default:
        // Negociando em diante, cancelado ou concluído: a busca acabou.
        _encerrarBusca();
    }
  }

  void _encerrarBusca() {
    _pararDeAcompanhar();
    pedido = null;
    _recado = null;
    _avisado = null;
    _soltar = null;
    _situacao = null;
  }

  Future<void> _escolheu() async {
    final p = pedido;
    if (p == null) return;
    _pararDeAcompanhar();
    try {
      await login.chamarFuncao('escolher_profissional', {'p_pedido': p});
      _encerrarBusca();
      _abrirConversa(p, cliente: true);
    } on ErroLogin catch (e) {
      _emitir({'tipo': 'erro', 'mensagem': e.mensagem});
      _acompanhar();
    }
  }

  /// RN-343: a cliente abriu "Encontramos…" (o aviso de 1 minuto não sai).
  Future<void> _viu() async {
    final p = pedido;
    if (p == null) return;
    try {
      await login.chamarFuncao('vi_quem_aceitou', {'p_pedido': p});
    } on ErroLogin {
      // Sem internet: no pior caso, chega o aviso de 1 minuto.
    }
  }

  static Duration? _segundos(Object? v) =>
      v is num ? Duration(seconds: v.toInt()) : null;

  /// RN-343: o pedido aberto da cliente no servidor (buscando, esperando a
  /// escolha ou pausado), ao abrir o app ou tocar num aviso. Volta a
  /// acompanhar daqui; nulo = nenhum (ou sem conexão).
  Future<PedidoAberto?> retomar() async {
    // Issue #169: um cancelamento que ainda não chegou vale: o pedido não
    // volta para a tela.
    if (!await filaAcoes.tentar()) return null;
    final Object? j;
    try {
      j = await login.chamarFuncao('meu_pedido_buscando', {});
    } on ErroLogin {
      return null;
    }
    if (j is! Map) return null;
    final situacao = switch (j['situacao']) {
      'buscando' => SituacaoAberto.buscando,
      'aguardando_cliente' => SituacaoAberto.escolhendo,
      'pausado' => SituacaoAberto.pausado,
      _ => null,
    };
    final id = j['pedido'] as String?;
    if (situacao == null || id == null) return null;
    final f = j['profissional'];
    final encontrado = f is Map ? profissionalDoServidor(f) : null;
    if (situacao == SituacaoAberto.escolhendo && encontrado == null) {
      return null;
    }
    _pararDeAcompanhar();
    pedido = id;
    _situacao = j['situacao'] as String;
    _soltou = false;
    _falhou = null;
    // Um recado próprio: "desistiu" e "escolheu" passam por ele.
    _recado = 'retomado-$id';
    _avisado = f is Map ? '$_recado|${f['id']}|${j['aceito_em']}' : null;
    if (situacao != SituacaoAberto.pausado) _acompanhar();
    final l = j['liberado'];
    final distancia = j['modo'] == 'distancia';
    final rua = j['rua'] as String? ?? '';
    return PedidoAberto(
      id: id,
      recado: _recado!,
      situacao: situacao,
      servico: j['profissao'] as String? ?? '',
      descricao: j['descricao'] as String? ?? '',
      endereco: distancia
          ? 'À distância'
          : rua.isNotEmpty
          ? rua
          : j['bairro'] as String? ?? '',
      distancia: distancia,
      trocas: (j['trocas'] as num?)?.toInt() ?? 0,
      restante: _segundos(j['restante_escolha']),
      encontrado: encontrado,
      liberado: l is Map ? l['nome'] as String? ?? '' : '',
      liberadoFeminino: l is Map && l['genero'] == 'mulher',
    );
  }

  Future<void> _verOutro() async {
    final p = pedido;
    if (p == null) return;
    _soltou = true;
    // `recado|profissional|hora`: sem o recado.
    _soltar = _avisado?.split('|').skip(1).join('|');
    _avisado = null;
    _recado = null;
    await _mandarVerOutro();
  }

  Future<void> _mandarVerOutro() async {
    final p = pedido;
    if (p == null || _soltando) return;
    _soltando = true;
    try {
      // [_soltar] fica: só vale para aquele aceite, e uma consulta atrasada
      // não traz a pessoa de volta.
      await login.chamarFuncao('ver_outro', {'p_pedido': p});
    } on ErroSemConexao {
      // Vai de novo na próxima consulta que responder ([_mudou]).
    } on ErroLogin {
      // A próxima consulta mostra como ficou.
      _soltar = null;
    } finally {
      _soltando = false;
    }
  }

  /// #271: o chamado que o cliente cancelou; repetido, não vira outro.
  String? _cancelado;

  Future<void> _cancelar() async {
    final p = pedido;
    _cancelado = _recado;
    _encerrarBusca();
    if (p == null) return;
    // Issue #169: sem internet, o pedido é cancelado assim que ela voltar.
    filaAcoes.enviar(FilaAcoes.cancelar(p), 'cancelar_pedido', {'p_pedido': p});
  }

  // ------------------------------------------------------------------
  // Profissional

  Timer? _chamados;
  final _esperas = <String, Timer>{};
  bool _buscandoChamados = false;

  void _conferirOnline() {
    // #330: o online guardado no celular ainda não vale: espera o servidor.
    if (profissional.online && profissional.onlineConfirmado) {
      _chamados ??= Timer.periodic(
        intervaloProfissional,
        (_) => _lerChamados(),
      );
      _lerChamados();
    } else {
      _chamados?.cancel();
      _chamados = null;
    }
  }

  Future<void> _lerChamados() async {
    // RN-302: esperando a escolha de um cliente, não chegam outros.
    if (_buscandoChamados || esperaCliente.aguardando) return;
    _buscandoChamados = true;
    try {
      final lista = await login.chamarFuncao('meus_chamados');
      if (lista is! List || !profissional.online) return;
      // RN-340: abriu por "Ver chamado" e o chamado já saiu?
      conferirChamadoDoAviso([
        for (final c in lista)
          if (c is Map) '${c['pedido']}',
      ]);
      // RN-340: o chamado que estava na tela saiu da lista (o cliente
      // cancelou, outro aceitou ou o tempo acabou): a tela fecha.
      final agora = {
        for (final c in lista)
          if (c is Map) '${c['pedido']}',
      };
      for (final id in _naLista.difference(agora)) {
        _emitir({'tipo': 'chamado_saiu', 'id': id});
      }
      _naLista
        ..clear()
        ..addAll(agora);
      for (final c in lista) {
        if (c is Map) _chamadoRecebido(c);
      }
    } on ErroLogin {
      // Sem internet: tenta de novo na próxima.
    } finally {
      _buscandoChamados = false;
    }
  }

  /// Chamados da última leitura (para saber quais saíram, RN-340).
  final _naLista = <String>{};

  /// Fase 5: fotos do pedido já baixadas, por pedido.
  final _anexos = <String, List<Map<String, Object?>>>{};
  final _baixando = <String>{};

  /// RN-310: o chamado aparece já com as fotos do pedido.
  void _chamadoRecebido(Map c) {
    final id = c['pedido'] as String;
    if (arquivos == null) return _emitir(chamadoDoServidor(c));
    final prontos = _anexos[id];
    if (prontos != null) return _emitir(chamadoDoServidor(c, anexos: prontos));
    if (_baixando.add(id)) _baixarAnexos(id).ignore();
  }

  Future<void> _baixarAnexos(String id) async {
    try {
      final j = await login.chamarFuncao('anexos_do_pedido', {'p_pedido': id});
      // O cliente ainda está enviando: tenta na próxima consulta.
      if (j is Map && j['pronto'] == false) return;
      final lista = <Map<String, Object?>>[];
      for (final a in (j is Map ? j['anexos'] as List? : null) ?? const []) {
        if (a is! Map) continue;
        final nome = a['nome'] as String? ?? 'foto.jpg';
        // #288: documento não é baixado; abre por um link ao tocar.
        if (tipoDe(nome) == TipoArquivo.documento) {
          lista.add(
            AnexoPedido(nome, caminho: a['caminho'] as String?).paraRecado(),
          );
          continue;
        }
        try {
          final bytes = await arquivos!.baixar(
            'pedidos',
            a['caminho'] as String,
          );
          lista.add(AnexoPedido(nome, imagem: bytes).paraRecado());
        } on ErroLogin {
          // segue sem esta foto
        }
      }
      _anexos[id] = lista;
    } on ErroLogin {
      // Melhor o chamado sem fotos do que chamado nenhum.
      _anexos[id] = const [];
    } finally {
      _baixando.remove(id);
    }
    // Mostra já, sem esperar a próxima consulta.
    _lerChamados().ignore();
  }

  /// RN-177: recusado, o "Pedir de novo" vai logo para os outros. Sem
  /// internet, o tempo do chamado acaba sozinho no servidor.
  Future<void> _recusar(String id) async {
    try {
      await login.chamarFuncao('recusar_chamado', {'p_pedido': id});
    } on ErroLogin {
      // O servidor passa para os outros no fim do tempo.
    }
  }

  Future<void> _aceitar(String id) async {
    try {
      // Uma desistência guardada deste chamado soltaria o aceite de agora.
      if (filaAcoes.tem(FilaAcoes.desistir(id)) && !await filaAcoes.tentar()) {
        throw const ErroSemConexao();
      }
      await login.chamarFuncao('aceitar_chamado', {'p_pedido': id});
    } on ErroSemConexao {
      // Issue #169: não é "escolheu outro". Se o aceite chegou e só a
      // resposta se perdeu, desistir (sem penalidade, RN-302) libera o
      // pedido para outro profissional.
      filaAcoes.enviar(FilaAcoes.desistir(id), 'desistir_chamado', {
        'p_pedido': id,
      });
      _emitir({'tipo': 'sem_internet', 'id': id});
      return;
    } on ErroLogin {
      // RN-20: outro aceitou antes ou o pedido acabou.
      _emitir({'tipo': 'escolheu_outro', 'id': id});
      return;
    }
    _esperas[id]?.cancel();
    _esperas[id] = Timer.periodic(intervaloCliente, (_) => _lerAceite(id));
  }

  Future<void> _lerAceite(String id) async {
    try {
      final r = await login.chamarFuncao('meu_aceite', {'p_pedido': id});
      if (r == 'esperando' || !_esperas.containsKey(id)) return;
      _esperas.remove(id)?.cancel();
      if (r == 'escolheu') _abrirConversa(id, cliente: false);
      _emitir({
        'tipo': r == 'escolheu' ? 'escolheu' : 'escolheu_outro',
        'id': id,
      });
    } on ErroLogin {
      // Tenta de novo na próxima.
    }
  }

  Future<void> _desistir(String id) async {
    _esperas.remove(id)?.cancel();
    // Sem internet, sai quando ela voltar (ou o servidor libera sozinho
    // depois dos 3 minutos, RN-21).
    filaAcoes.enviar(FilaAcoes.desistir(id), 'desistir_chamado', {
      'p_pedido': id,
    });
  }

  // ------------------------------------------------------------------
  // Chat do pedido (Fase 4)

  bool _souCliente = true;
  String? _desde;
  final _mensagensVistas = <String>{};
  final _propostasVistas = <String, String>{};
  bool _semAcordoAvisado = false;
  bool _cancelamentoAvisado = false;
  bool _codigoAvisado = false;
  int _etapa = -1;
  Timer? _conversa;
  bool _lendoConversa = false;
  bool _lerDeNovo = false;

  /// Reaberta: a 1ª leitura traz o que já tinha acontecido ('antigo'); as
  /// telas se acertam, mas isso não vira aviso no topo (#285).
  bool _antiga = false;
  void _dizer(Recado r) => _emitir(_antiga ? {...r, 'antigo': true} : r);

  void _abrirConversa(
    String p, {
    required bool cliente,
    String? desde,
    bool reaberta = false,
  }) {
    _antiga = reaberta;
    pedidoEmConversa = p;
    pedidoAcompanhado = p;
    enderecoLiberado = null;
    _souCliente = cliente;
    _desde = desde;
    _mensagensVistas.clear();
    _propostasVistas.clear();
    _semAcordoAvisado = false;
    _cancelamentoAvisado = false;
    _codigoAvisado = false;
    _etapa = -1;
    _conversa?.cancel();
    lerPedidoAgora = _lerConversa;
    _conversa = Timer.periodic(intervaloCliente, (_) => _lerConversa());
    _lerConversa();
  }

  void _fecharConversa() {
    _conversa?.cancel();
    _conversa = null;
    pedidoAcompanhado = null;
    _pararPosicao();
  }

  // ---------- #238: posição de verdade a caminho ----------

  Timer? _posicao;
  static Duration intervaloPosicao = Duration(seconds: 15);

  void _pararPosicao() {
    _posicao?.cancel();
    _posicao = null;
    localizacaoFundo.desligarCaminho();
    _cuidaRota.recomecar();
    _versaoRota = 0;
  }

  /// Profissional a caminho: manda onde está a cada 15 s até chegar.
  void _mandarPosicaoACaminho([String? pedido]) =>
      _mandarPosicao(pedido: pedido);

  /// #335: [esperando] na porta: o servidor conta o tempo de espera e
  /// encerra se ele ficar longe (RN-253). Esta posição não é guardada nem
  /// vai para o cliente.
  Future<void> _enviarEspera(String p, Posicao g) async {
    try {
      final r = await login.chamarFuncao('esperar_no_endereco', {
        'p_pedido': p,
        'p_lat': g.lat,
        'p_lng': g.lng,
      });
      if (pedidoEmConversa != p) return;
      if (r case {'espera': final num espera}) {
        atendimentoProfissional.esperaDoServidor(
          contada: Duration(seconds: espera.toInt()),
          longeHa: switch (r['longe']) {
            final num s => Duration(seconds: s.toInt()),
            _ => null,
          },
        );
      } else {
        // Acabou (longe demais, código certo ou cancelado).
        _pararPosicao();
        _lerConversa();
      }
    } on ErroLogin {
      // Sem internet agora: vai na próxima.
    }
  }

  void _mandarPosicao({String? pedido, bool esperando = false}) {
    _pararPosicao();
    final p = pedido ?? pedidoEmConversa;
    if (p == null) return;
    DateTime? ultima;
    Future<void> enviar(Posicao g) async {
      ultima = clock.now();
      if (esperando) return _enviarEspera(p, g);
      atendimentoProfissional.noMapa(eu: g);
      _rotaAte(p, g).ignore();
      try {
        final m = await login.chamarFuncao('enviar_posicao_atendimento', {
          'p_pedido': p,
          'p_lat': g.lat,
          'p_lng': g.lng,
          // RN-165: o servidor avisa o cliente a menos de 2 minutos.
          'p_segundos': ?atendimentoProfissional.trecho?.segundos,
        });
        if (m is num) atendimentoProfissional.andou(m.toDouble());
      } on ErroLogin {
        // Sem internet agora: vai na próxima.
      }
    }

    Future<void> mandar() async {
      // #261: a escuta do aparelho já mandou agora há pouco.
      final u = ultima;
      if (u != null && clock.now().difference(u) < intervaloPosicao * .8) {
        return;
      }
      final g = await pegarPosicao();
      if (g != null) await enviar(g);
    }

    final relogio = _posicao = Timer.periodic(
      intervaloPosicao,
      (_) => mandar().ignore(),
    );
    mandar().whenComplete(() {
      // Depois da 1ª leitura (a permissão já foi resolvida).
      if (_posicao != relogio) return;
      localizacaoFundo.ligarCaminho(
        (g) => enviar(g).ignore(),
        noLocal: esperando,
      );
    }).ignore();
  }

  // ---------- #262: a rota pelas ruas ----------

  final _cuidaRota = CuidaRota();
  int _versaoRota = 0;
  bool _buscandoRota = false;

  Future<Rota?> _lerRota(String p) async {
    final r = await login.chamarFuncao('rota_do_pedido', {'p_pedido': p});
    if (r case {
      'linha': final String linha,
      'metros': final num metros,
      'segundos': final num segundos,
      'versao': final num versao,
    }) {
      _versaoRota = versao.toInt();
      return Rota(
        linha: linha,
        metros: metros.toInt(),
        segundos: segundos.toInt(),
      );
    }
    return null;
  }

  /// Profissional: pega a rota já guardada (reabriu o app) ou busca uma
  /// no Google, na saída e quando sai do caminho.
  Future<void> _rotaAte(String p, Posicao eu) async {
    final a = atendimentoProfissional;
    final lugar = a.lugar ?? _lugares[p];
    if (_buscandoRota || lugar == null) return;
    _buscandoRota = true;
    try {
      if (a.rota == null && _versaoRota == 0) {
        final guardada = await _lerRota(p);
        if (guardada != null) {
          _cuidaRota.jaTem(_versaoRota);
          if (a.ativo) a.comRota(guardada);
        }
      }
      if (!_cuidaRota.precisa(a.rota, eu, clock.now())) return;
      // Custo zero: o servidor segura no limite grátis do Google.
      final pode = await login.chamarFuncao('pode_buscar_rota', {
        'p_pedido': p,
      });
      if (pode != true) return;
      final nova = await mapas.rota(eu, lugar);
      if (nova == null || _posicao == null || !a.ativo) return;
      a.comRota(nova);
      final v = await login.chamarFuncao('guardar_rota', {
        'p_pedido': p,
        'p_linha': nova.linha,
        'p_metros': nova.metros,
        'p_segundos': nova.segundos,
      });
      if (v is num) _versaoRota = v.toInt();
    } on ErroLogin {
      // Sem internet: tenta na próxima posição.
    } finally {
      _buscandoRota = false;
    }
  }

  static Posicao? _ponto(Object? r) => switch (r) {
    {'lat': final num lat, 'lng': final num lng} => Posicao(
      lat.toDouble(),
      lng.toDouble(),
    ),
    _ => null,
  };

  /// O ponto do endereço de cada pedido (não muda: pergunta uma vez).
  final _lugares = <String, Posicao>{};
  bool _lendoLugar = false;

  Future<void> _porNoMapa(String? situacao) async {
    final p = pedidoEmConversa;
    if (p == null ||
        _lendoLugar ||
        !const {'valor_confirmado', 'a_caminho', 'chegou'}.contains(situacao)) {
      return;
    }
    final souCliente = _souCliente;
    final jaTem = souCliente
        ? pedidos.andamento == null || pedidos.andamento!.lugar != null
        : atendimentoProfissional.lugar != null;
    if (jaTem) return;
    var lugar = _lugares[p];
    if (lugar == null) {
      _lendoLugar = true;
      try {
        lugar = _ponto(
          await login.chamarFuncao('lugar_do_pedido', {'p_pedido': p}),
        );
      } on ErroLogin {
        return; // Tenta de novo na próxima leitura.
      } finally {
        _lendoLugar = false;
      }
    }
    if (lugar == null || pedidoEmConversa != p) return;
    _lugares[p] = lugar;
    souCliente
        ? pedidos.lugarDoPedido(lugar)
        : atendimentoProfissional.noMapa(lugar: lugar);
  }

  /// Cliente: enquanto o profissional vem, lê onde ele está e em quantos
  /// minutos chega (o servidor calcula pela distância).
  void _seguirPosicao() {
    _pararPosicao();
    Future<void> ler() async {
      final p = pedidoEmConversa;
      if (p == null) return;
      try {
        final r = await login.chamarFuncao('onde_esta_profissional', {
          'p_pedido': p,
        });
        if (r is Map) {
          // #262: a rota só é lida quando muda.
          final versao = (r['rota_versao'] as num?)?.toInt() ?? 0;
          final rota = versao > 0 && versao != _versaoRota
              ? await _lerRota(p)
              : null;
          if (pedidoEmConversa != p) return;
          pedidos.posicaoDoProfissional(
            rota: rota,
            minutos: (r['minutos'] as num).toInt(),
            km: (r['km'] as num).toDouble(),
            onde: _ponto(r),
          );
        }
      } on ErroLogin {
        // Tenta de novo no próximo.
      }
    }

    ler().ignore();
    _posicao = Timer.periodic(intervaloPosicao, (_) => ler().ignore());
  }

  Future<void> _noChat(
    String funcao,
    Map<String, Object?> dados, {
    String? pedido,
  }) async {
    final p = pedido ?? pedidoEmConversa;
    if (p == null) return;
    // Há mensagem esperando a internet: esta vai atrás dela, na ordem.
    if (funcao == 'enviar_mensagem' && filaMensagens.pendentes(p).isNotEmpty) {
      filaMensagens
        ..esperar(
          pedido: p,
          texto: dados['p_texto'] as String? ?? '',
          chave: dados['p_chave'] as String,
        )
        ..tentar().ignore();
      return;
    }
    try {
      final r = await login.chamarFuncao(funcao, {'p_pedido': p, ...dados});
      if (funcao == 'enviar_mensagem') {
        avisoLimiteChat.limpar();
        // Escrita com a faixa de sem internet na tela, mas chegou.
        mensagemGravada(p, dados['p_texto'] as String? ?? '', r);
      }
    } on ErroSemConexao catch (e) {
      // RN-355 (5): sem internet, a mensagem fica "Enviando…" e sai
      // sozinha quando a internet volta, com a mesma chave.
      if (funcao == 'enviar_mensagem') {
        filaMensagens.esperar(
          pedido: p,
          texto: dados['p_texto'] as String? ?? '',
          chave: dados['p_chave'] as String,
        );
        return;
      }
      _valorNaoFoi(funcao, p, e);
      _emitir({'tipo': 'erro_chat', 'mensagem': e.mensagem});
    } on ErroLogin catch (e) {
      // RN-347/RN-352: a recusa aparece no chat (antes ficava escondida e
      // a mensagem parecia enviada).
      if (funcao == 'enviar_mensagem') {
        final texto = dados['p_texto'] as String? ?? '';
        if (e is ErroLimite) {
          // Issue #154: passou do limite: a mensagem não entra na conversa.
          conversas.removerRecusada(texto);
          avisoLimiteChat
            ..recusou(e.mensagem, e.liberaEm)
            ..devolver(texto);
        } else {
          conversas.marcarRecusada(texto);
        }
      }
      _valorNaoFoi(funcao, p, e);
      _emitir({'tipo': 'erro_chat', 'mensagem': e.mensagem});
    }
    // #276: terminado, quem traz as mensagens é a lista de conversas.
    if (pedidoAcompanhado != null) _lerConversa();
  }

  /// O valor não saiu (sem internet ou recusado): o profissional precisa
  /// saber, senão fica esperando uma resposta que nunca vem.
  void _valorNaoFoi(String funcao, String p, ErroLogin e) {
    if (funcao != 'enviar_valor' && funcao != 'enviar_novo_valor') return;
    _emitir({'tipo': 'valor_nao_foi', 'mensagem': e.mensagem, 'pedido': p});
  }

  Future<void> _lerConversa() async {
    final p = pedidoEmConversa;
    if (p == null) return;
    if (_lendoConversa) {
      _lerDeNovo = true;
      return;
    }
    _lendoConversa = true;
    try {
      final j = await login.chamarFuncao('conversa_do_pedido', {
        'p_pedido': p,
        'p_desde': _desde,
      });
      if (pedidoEmConversa == p && j is Map) _novidades(j);
    } on ErroLogin {
      // Sem internet: tenta de novo na próxima.
    } finally {
      _lendoConversa = false;
    }
    // Chegou novidade no meio da leitura: lê mais uma vez.
    if (_lerDeNovo) {
      _lerDeNovo = false;
      await _lerConversa();
    }
  }

  void _novidades(Map j) {
    // RN-372: até onde o outro lado recebeu e leu.
    final conversa = j['conversa'];
    DateTime? hora(Object? v) => v is String ? DateTime.tryParse(v) : null;
    if (conversa is String) {
      aoVivo.atualizar(
        conversa,
        pedido: pedidoEmConversa,
        recebida: hora(j['outro_recebida_ate'])?.toLocal(),
        lida: hora(j['outro_lida_ate'])?.toLocal(),
      );
    }
    // RN-99 a RN-105: o trabalho à distância.
    if (pedidoEmConversa case final p?) {
      trabalhosDistancia.receber(
        p,
        j['distancia'],
        souCliente: _souCliente,
        avisar: !_antiga,
      );
    }
    // RN-28: o endereço exato chega antes do aviso de valor confirmado.
    if (j['endereco'] case final Map e) {
      enderecoLiberado = (
        rua: e['rua'] as String? ?? '',
        complemento: e['complemento'] as String? ?? '',
        cidade: e['cidade'] as String? ?? '',
      );
    }
    for (final m in j['mensagens'] as List? ?? const []) {
      if (m is! Map || !_mensagensVistas.add(m['id'] as String)) continue;
      _desde = m['criada_em'] as String?;
      _emitir({
        'tipo': 'msg',
        'texto': AnexoChat.textoDe(m),
        'em': ?_desde,
        'pedido': ?pedidoEmConversa,
      });
    }
    if (conversa is String &&
        (j['mensagens'] as List? ?? const []).isNotEmpty) {
      if (hora(_desde)?.toLocal() case final em?) {
        avisarRecebidas({conversa: em}).ignore();
      }
    }
    final propostas = [
      for (final v in j['propostas'] as List? ?? const [])
        if (v is Map) v,
    ];
    // RN-32: com um novo valor confirmado no serviço, o combinado antes dele
    // fica "substituída"; ao reabrir o app, o profissional ainda precisa
    // dele para refazer a conversa.
    final trocado = propostas.any(
      (v) => v['tipo'] == 'novo_valor' && v['situacao'] == 'confirmada',
    );
    final combinada = !trocado || _souCliente
        ? null
        : propostas.where((v) => v['tipo'] != 'novo_valor').lastOrNull;
    for (final v in propostas) {
      _proposta(
        identical(v, combinada) && v['situacao'] == 'substituida'
            ? {...v, 'situacao': 'confirmada'}
            : v,
      );
    }
    final situacao = j['situacao'];
    // RN-39: o código da porta (só o cliente recebe).
    if (j['codigo'] case final String codigo when !_codigoAvisado) {
      _codigoAvisado = true;
      _emitir({'tipo': 'codigo_porta', 'codigo': codigo});
    }
    // RN-95: à distância não tem rota, porta nem código.
    if (j['distancia'] is! Map) {
      _andamento(
        situacao as String?,
        concluiuEm: j['profissional_concluiu_em'] as String?,
      );
    }
    _porNoMapa(situacao).ignore();
    // RN-27/RN-301: o cliente recusou: sem acordo.
    if (situacao == 'sem_acordo' && !_souCliente && !_semAcordoAvisado) {
      _semAcordoAvisado = true;
      _dizer({'tipo': 'recusado'});
    }
    // RN-321: o cliente cancelou; o profissional recebe o deslocamento.
    if (j['cancelamento'] case final Map x
        when !_souCliente && !_cancelamentoAvisado && x['por'] == 'cliente') {
      _cancelamentoAvisado = true;
      final distancia = j['distancia'];
      _dizer({
        'tipo': 'cancelou_atendimento',
        'distancia': distancia is Map,
        // RN-103: à distância, ele recebe o sinal quando o sinal fica.
        'cobrado': distancia is Map
            ? distancia['sinal_situacao'] == 'liberado'
                  ? ((distancia['sinal_centavos'] as num?) ?? 0) / 100
                  : 0
            : ((x['deslocamento_centavos'] as num?) ?? 0) / 100,
        'km': (x['km'] as num?)?.toDouble(),
        'a_caminho': x['a_caminho'] == true,
      });
    }
    // RN-44: o profissional cancelou; o cliente vê o imprevisto.
    if (j['cancelamento'] case final Map x
        when _souCliente &&
            !_cancelamentoAvisado &&
            x['por'] == 'profissional') {
      _cancelamentoAvisado = true;
      final fim = x['encerramento'];
      _dizer(
        fim == null
            ? {'tipo': 'profissional_cancelou'}
            // #335: encerrou sem concluir: o que foi cobrado vem do servidor.
            : {
                'tipo': 'encerrado',
                'fim': fim,
                'cobrado':
                    (((x['deslocamento_centavos'] as num?) ?? 0) +
                        ((x['visita_centavos'] as num?) ?? 0)) /
                    100,
                'km': (x['km'] as num?)?.toDouble(),
                'pedido': ?pedidoEmConversa,
              },
      );
    }
    // RN-253: o servidor encerrou porque ele ficou longe do endereço.
    if (j['cancelamento'] case final Map x
        when !_souCliente &&
            !_antiga &&
            !_cancelamentoAvisado &&
            x['encerramento'] == FimAtendimento.longe.nome) {
      _cancelamentoAvisado = true;
      atendimentoProfissional.encerradoPorDistancia();
    }
    // RN-325: negociação parada há 30 min, encerrada pelo Tatu (os dois).
    if (j['cancelamento'] case final Map x
        when !_cancelamentoAvisado && x['por'] == 'tatu') {
      _cancelamentoAvisado = true;
      _dizer({'tipo': 'encerrada_sem_resposta'});
    }
    _antiga = false;
    if (situacao == 'sem_acordo' ||
        situacao == 'cancelado' ||
        situacao == 'concluido') {
      _fecharConversa();
    }
  }

  /// Etapas do atendimento no local, na ordem (situação do servidor).
  static const _etapas = [
    'valor_confirmado',
    'a_caminho',
    'chegou',
    'em_servico',
    'aguardando_confirmacao',
    'concluido',
  ];

  /// Avisa cada etapa nova, uma vez, na ordem (mesmo se uma consulta
  /// pulou alguma).
  void _andamento(String? situacao, {String? concluiuEm}) {
    final i = _etapas.indexOf(situacao ?? '');
    if (i <= _etapa) return;
    for (var k = _etapa + 1; k <= i; k++) {
      final tipo = _souCliente
          ? switch (_etapas[k]) {
              'a_caminho' => 'a_caminho',
              'chegou' => 'cheguei',
              'em_servico' => 'codigo_certo',
              'aguardando_confirmacao' => 'concluiu',
              // RN-31: o tempo acabou e o servidor confirmou.
              'concluido' => 'confirmou_sozinho',
              _ => null,
            }
          : switch (_etapas[k]) {
              'concluido' => 'conclusao_confirmada',
              // Issue #118: já saiu (ao reabrir, não manda "a caminho" de novo).
              'a_caminho' ||
              'chegou' ||
              'em_servico' ||
              'aguardando_confirmacao' => 'ja_saiu',
              _ => null,
            };
      if (tipo == null) continue;
      _dizer({
        'tipo': tipo,
        if (tipo == 'concluiu') 'em': ?concluiuEm,
        if (tipo == 'confirmou_sozinho') 'pedido': ?pedidoEmConversa,
      });
    }
    _etapa = i;
    // #238: a caminho, a posição de verdade (cliente lê; profissional
    // que reabriu o app volta a mandar).
    if (situacao == 'a_caminho' && _posicao == null) {
      _souCliente ? _seguirPosicao() : _mandarPosicaoACaminho();
    } else if (situacao == 'chegou' && !_souCliente) {
      // RN-253: a espera na porta só conta perto do endereço.
      _mandarPosicao(esperando: true);
    } else if (situacao != 'a_caminho' && situacao != 'valor_confirmado') {
      _pararPosicao();
    }
  }

  /// #335: "Encerrar e cobrar só a visita" e "Cliente não apareceu".
  Future<double?> _encerrarNoServidor(FimAtendimento fim) async {
    final p = pedidoEmConversa, funcao = fim.funcao;
    if (p == null || funcao == null) {
      throw ErroLogin(mensagensDoServidor['pedido_nao_encontrado']!);
    }
    try {
      final r = await login.chamarFuncao(funcao, {'p_pedido': p});
      _lerConversa();
      carregarServicos().catchError((Object _) {}).ignore();
      return ((r as Map)['centavos'] as num) / 100;
    } on ErroSemConexao {
      // Repetir não cobra duas vezes: vai sozinho quando a internet voltar.
      filaAcoes.enviar(FilaAcoes.encerrar(p), funcao, {'p_pedido': p});
      return null;
    }
  }

  /// RN-39/RN-167: o código digitado pelo profissional, conferido no
  /// servidor. Nulo = sem resposta (sem internet).
  Future<ResultadoCodigo?> _conferirCodigo(String digitado) async {
    final p = pedidoEmConversa;
    if (p == null) return null;
    try {
      final r = await login.chamarFuncao('conferir_codigo', {
        'p_pedido': p,
        'p_codigo': digitado,
      });
      _lerConversa();
      return switch (r) {
        'certo' => ResultadoCodigo.certo,
        'errado' => ResultadoCodigo.errado,
        _ => ResultadoCodigo.bloqueado,
      };
    } on ErroLogin {
      return null;
    }
  }

  void _proposta(Map v) {
    final id = v['id'] as String;
    final situacao = v['situacao'] as String;
    final antes = _propostasVistas[id];
    if (antes == situacao) return;
    _propostasVistas[id] = situacao;
    final minha = v['minha'] == true;
    final tipo = v['tipo'];
    final visita = ((v['visita_centavos'] as num?) ?? 0) / 100;
    final servico = ((v['servico_centavos'] as num?) ?? 0) / 100;
    // RN-102: só à distância.
    final sinal = ((v['sinal_centavos'] as num?) ?? 0) / 100;
    // RN-32/RN-240: novo valor no meio do serviço, nos dois lados.
    if (tipo == 'novo_valor') {
      return _dizer({
        'tipo': 'novo_valor',
        'id': id,
        'situacao': situacao,
        'visita': visita,
        'servico': servico,
        'vale_ate': v['vale_ate'],
        // Os dois lados ouvem a mesma ponte.
        'cliente': _souCliente,
        'pedido': ?pedidoEmConversa,
      });
    }
    if (_souCliente) {
      if (!minha && tipo == 'valor' && situacao == 'pendente') {
        _dizer({
          'tipo': 'valor',
          'visita': visita,
          'servico': servico,
          'sinal': sinal,
          'em': ?v['criada_em'],
        });
      } else if (minha &&
          tipo == 'contraproposta' &&
          situacao == 'confirmada') {
        _dizer({
          'tipo': 'aceitou_proposta',
          'total': servico,
          'sinal': sinal,
          'em': ?v['criada_em'],
        });
      }
    } else {
      if (!minha && tipo == 'contraproposta' && situacao == 'pendente') {
        _dizer({
          'tipo': 'contraproposta',
          'total': servico,
          'pedido': ?pedidoEmConversa,
        });
      } else if (minha && tipo == 'valor' && situacao == 'confirmada') {
        _dizer({
          'tipo': 'confirmado',
          'total': visita + servico,
          'visita': visita,
          'sinal': sinal,
          'pedido': ?pedidoEmConversa,
        });
      } else if (minha && situacao == 'pendente') {
        // Issue #118: o valor que ele mandou e ainda espera resposta
        // (ao reabrir o app, o chat volta a "aguardando").
        _emitir({
          'tipo': 'meu_valor',
          'rodada': v['rodada'] as int? ?? 1,
          'visita': visita,
          'servico': servico,
          'sinal': sinal,
        });
      }
    }
  }

  /// "Sair da conta": para de acompanhar o pedido, a conversa e os
  /// chamados desta conta. A busca continua no servidor (RN-343) e volta
  /// quando a pessoa entra de novo (`meu_pedido_buscando`).
  void esquecerConta() {
    _pararDeAcompanhar();
    _fecharConversa();
    _chamados?.cancel();
    _chamados = null;
    for (final t in _esperas.values) {
      t.cancel();
    }
    _esperas.clear();
    _anexos.clear();
    _chaves.clear();
    _lugares.clear();
    pedido = null;
    _recado = null;
    _falhou = null;
    _avisado = null;
    _situacao = null;
    _soltou = false;
  }

  void fechar() {
    if (codigoNoServidor == _conferirCodigo) codigoNoServidor = null;
    if (encerrarNoServidor == _encerrarNoServidor) encerrarNoServidor = null;
    if (confirmarNovoValor == _confirmarNovoValor) confirmarNovoValor = null;
    if (enviarNovoValorNoServidor == _enviarNovoValor) {
      enviarNovoValorNoServidor = null;
    }
    if (responderNovoValorNoServidor == _responderNovoValor) {
      responderNovoValorNoServidor = null;
    }
    _anexos.clear();
    profissional.removeListener(_conferirOnline);
    _fecharConversa();
    _pararDeAcompanhar();
    _chamados?.cancel();
    for (final t in _esperas.values) {
      t.cancel();
    }
    _esperas.clear();
    _saida.close();
  }
}

/// O profissional que aceitou o pedido, para a tela "Profissional
/// encontrado" (nulo = fila de exemplo dos testes e do modo duas telas).
ProfissionalEncontrado? ladoClienteEncontrado;

/// Fase 4: o pedido da conversa em andamento.
String? pedidoEmConversa;

/// #276: o pedido que o app está acompanhando agora (as mensagens chegam
/// por ele). Nulo quando o atendimento termina: daí em diante elas chegam
/// pela lista de conversas.
String? pedidoAcompanhado;

/// Issue #118: o profissional reabriu o app no meio do atendimento: o chat
/// volta a acompanhar o pedido. As propostas vêm todas de novo (o chat
/// refaz a negociação); as mensagens, só as depois de [desde]. Nulo nos
/// testes e no modo de duas telas.
void Function(String pedido, {String? desde})? reabrirConversaProfissional;

/// RN-181: o cliente confirma o novo valor [valor] do chat; devolve o
/// pedido novo. Nulo nos testes e no modo de duas telas.
Future<String?> Function(String valor)? confirmarNovoValor;

/// O mesmo do lado do cliente: reabriu o app com o pedido em andamento, o
/// card do valor e as etapas voltam (antes a conversa perdia o pedido de
/// hoje e não dava mais para confirmar nem pagar).
void Function(String pedido, {String? desde})? reabrirConversaCliente;

/// RN-372: lê agora o pedido que está acontecendo, sem esperar a próxima
/// consulta.
void Function()? lerPedidoAgora;

/// #238: o profissional reabriu o app a caminho: volta a mandar onde está,
/// mesmo sem abrir o chat.
void Function(String pedido)? retomarPosicaoACaminho;

/// RN-21/RN-343: quanto falta para escolher, contado no servidor (a tela
/// "Encontramos…" começa o relógio daqui; nulo = 3 minutos cheios).
Duration? escolhaRestanteServidor;

enum SituacaoAberto { buscando, escolhendo, pausado }

/// RN-343: o pedido aberto da cliente, como o servidor devolveu.
class PedidoAberto {
  const PedidoAberto({
    required this.id,
    required this.recado,
    required this.situacao,
    required this.servico,
    required this.descricao,
    required this.endereco,
    required this.distancia,
    required this.trocas,
    this.restante,
    this.encontrado,
    this.liberado = '',
    this.liberadoFeminino = false,
  });

  final String id;

  /// Id do recado que a ponte usa para este pedido ("aceito", "desistiu").
  final String recado;
  final SituacaoAberto situacao;
  final String servico;
  final String descricao;
  final String endereco;
  final bool distancia;

  /// RN-239: trocas já usadas.
  final int trocas;

  /// Esperando a escolha: quanto falta (contado no servidor).
  final Duration? restante;

  /// Esperando a escolha: quem aceitou.
  final ProfissionalEncontrado? encontrado;

  /// Pausado: quem foi liberado (nome completo) e se é mulher.
  final String liberado;
  final bool liberadoFeminino;
}

/// RN-28: endereço exato do pedido, só com o valor confirmado (ao
/// profissional). Nulo = ainda não liberado.
({String rua, String complemento, String cidade})? enderecoLiberado;

/// O chamado com o endereço liberado pelo servidor (sem ele, como veio).
ChamadoNovo comEnderecoLiberado(ChamadoNovo c) => switch (enderecoLiberado) {
  final e? => c.comEndereco(
    rua: e.rua,
    complemento: e.complemento,
    cidade: e.cidade,
  ),
  null => c,
};

/// Minutos até chegar: a mesma conta do servidor (25 km/h + 5 min).
int minutosAte(double km) => (km * 60 / 25).round() + 5;

String _km(double km) => '${km.toStringAsFixed(1).replaceAll('.', ',')} km';

/// RN-302: o que o cliente vê de quem aceitou (dados públicos).
ProfissionalEncontrado profissionalDoServidor(Map f) {
  final km = (f['distancia_km'] as num?)?.toDouble();
  final nota = (f['nota'] as num?)?.toDouble();
  return ProfissionalEncontrado(
    nome: f['nome'] as String? ?? '',
    // A tela troca pela profissão do serviço pedido.
    profissao: '',
    feminino: f['genero'] == 'mulher',
    // Sem avaliações ainda: "Novo" (nunca uma nota inventada).
    nota: nota == null ? 'Novo' : nota.toStringAsFixed(1).replaceAll('.', ','),
    servicos: (f['servicos'] as num?)?.toInt() ?? 0,
    chegaEm: km == null ? '–' : '${minutosAte(km)} min',
    distancia: km == null ? '' : _km(km),
    resposta: '–',
    especialidades: [
      for (final e in f['especialidades'] as List? ?? const []) '$e',
    ],
    sobre: f['sobre'] as String? ?? '',
    foto: FotoPerfil.de(f['foto']),
  );
}

/// RN-310: o chamado como o profissional vê (sem endereço exato, RN-28),
/// com as fotos do pedido já baixadas ([anexos], Fase 5).
Recado chamadoDoServidor(
  Map c, {
  List<Map<String, Object?>> anexos = const [],
}) {
  final km = (c['distancia_km'] as num?)?.toDouble();
  return {
    'tipo': 'chamado',
    'id': c['pedido'] as String,
    'cliente': c['cliente'] as String? ?? '',
    // "o Gustavo" / "a Ana": sem o gênero, o app tratava todo cliente
    // como mulher.
    'feminino': c['cliente_genero'] == 'mulher',
    if (FotoPerfil.de(c['cliente_foto']) case final f?) 'foto': f.json,
    'servico': c['profissao'] as String? ?? '',
    'descricao': c['descricao'] as String? ?? '',
    'endereco': '',
    'distancia': c['modo'] == 'distancia',
    'bairro': c['bairro'] as String? ?? '',
    'anexos': anexos,
    'nota': (c['cliente_nota'] as num?)?.toDouble() ?? 0,
    'pedidos': (c['cliente_pedidos'] as num?)?.toInt() ?? 0,
    'urgente': true,
    'km': km ?? 0,
    'minutos': km == null ? 0 : minutosAte(km),
    // Estimativa da plataforma ainda sem servidor: não aparece.
    'estimativa_min': 0,
    'estimativa_max': 0,
    // RN-18: tempo do chamado e quanto ainda falta (configuração única).
    if (c['segundos'] case final num s) 'segundos': s.toInt(),
    if (c['restante'] case final num r) 'restante': r.toInt(),
    // RN-178: "Pediu você de novo · atendeu o Gustavo em 18 dez".
    if (DateTime.tryParse('${c['de_novo_em']}') case final em?)
      'de_novo_em': diaMes(em.toLocal()),
  };
}
