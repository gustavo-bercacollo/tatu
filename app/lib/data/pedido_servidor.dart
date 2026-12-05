import 'dart:async';

import 'duas_telas/ponte.dart';
import 'encontrados.dart';
import 'enderecos.dart';
import 'espera_cliente.dart';
import 'login.dart';
import 'profissional.dart';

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
/// 'escolheu' (RN-304), 'escolheu_outro' (RN-305), 'cancelou'.
/// Servidor → cliente: 'aceito', 'desistiu', 'erro'.
/// Profissional → servidor: 'aceito' (RN-20: só o 1º vale), 'desistiu'
/// (RN-302). Servidor → profissional: 'chamado', 'escolheu',
/// 'escolheu_outro'.
/// O chat e o valor (Fase 4) ainda não passam por aqui.
class PonteServidor implements Ponte {
  PonteServidor({bool ouvirProfissional = true}) {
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
      case 'aceito' when id != null:
        _aceitar(id).ignore();
      case 'desistiu' when id != null:
        _desistir(id).ignore();
    }
  }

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
  Timer? _acompanha;

  Future<void> _chamado(Recado r) async {
    final id = r['id'] as String;
    if (id == _recado || id == _falhou) return;
    _recado = id;
    _avisado = null;
    if (pedido == null) {
      if (_criando) return;
      _criando = true;
      try {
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
        });
        pedido = novo as String;
        _situacao = 'buscando';
      } on ErroLogin catch (e) {
        _falhou = id;
        _recado = null;
        _emitir({'tipo': 'erro', 'id': id, 'mensagem': e.mensagem});
        return;
      } finally {
        _criando = false;
      }
    }
    _acompanhar();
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
        final chave = '$_recado|${f['id']}|${j['aceito_em']}';
        final recado = _recado;
        if (recado == null || chave == _avisado) return;
        _avisado = chave;
        _soltou = false;
        ladoClienteEncontrado = profissionalDoServidor(f);
        _emitir({'tipo': 'aceito', 'id': recado});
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
    _situacao = null;
  }

  Future<void> _escolheu() async {
    final p = pedido;
    if (p == null) return;
    _pararDeAcompanhar();
    try {
      await login.chamarFuncao('escolher_profissional', {'p_pedido': p});
      // Fase 4: o chat usa este pedido.
      pedidoEmConversa = p;
      _encerrarBusca();
    } on ErroLogin catch (e) {
      _emitir({'tipo': 'erro', 'mensagem': e.mensagem});
      _acompanhar();
    }
  }

  Future<void> _verOutro() async {
    final p = pedido;
    if (p == null) return;
    _soltou = true;
    _avisado = null;
    _recado = null;
    try {
      await login.chamarFuncao('ver_outro', {'p_pedido': p});
    } on ErroLogin {
      // A próxima consulta mostra como ficou.
    }
  }

  Future<void> _cancelar() async {
    final p = pedido;
    _encerrarBusca();
    if (p == null) return;
    try {
      await login.chamarFuncao('cancelar_pedido', {'p_pedido': p});
    } on ErroLogin {
      // Fica buscando no servidor até a validade do pedido.
    }
  }

  // ------------------------------------------------------------------
  // Profissional

  Timer? _chamados;
  final _esperas = <String, Timer>{};
  bool _buscandoChamados = false;

  void _conferirOnline() {
    if (profissional.online) {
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
      for (final c in lista) {
        if (c is Map) _emitir(chamadoDoServidor(c));
      }
    } on ErroLogin {
      // Sem internet: tenta de novo na próxima.
    } finally {
      _buscandoChamados = false;
    }
  }

  Future<void> _aceitar(String id) async {
    try {
      await login.chamarFuncao('aceitar_chamado', {'p_pedido': id});
    } on ErroLogin {
      // RN-20: outro aceitou antes ou o pedido acabou.
      _emitir({'tipo': 'escolheu_outro', 'id': id});
      return;
    }
    _esperas[id]?.cancel();
    _esperas[id] = Timer.periodic(
      intervaloCliente,
      (_) => _lerAceite(id),
    );
  }

  Future<void> _lerAceite(String id) async {
    try {
      final r = await login.chamarFuncao('meu_aceite', {'p_pedido': id});
      if (r == 'esperando' || !_esperas.containsKey(id)) return;
      _esperas.remove(id)?.cancel();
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
    try {
      await login.chamarFuncao('desistir_chamado', {'p_pedido': id});
    } on ErroLogin {
      // O servidor libera sozinho depois dos 3 minutos (RN-21).
    }
  }

  void fechar() {
    profissional.removeListener(_conferirOnline);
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
  );
}

/// RN-310: o chamado como o profissional vê (sem endereço exato, RN-28).
Recado chamadoDoServidor(Map c) {
  final km = (c['distancia_km'] as num?)?.toDouble();
  return {
    'tipo': 'chamado',
    'id': c['pedido'] as String,
    'cliente': c['cliente'] as String? ?? '',
    'servico': c['profissao'] as String? ?? '',
    'descricao': c['descricao'] as String? ?? '',
    'endereco': '',
    'distancia': c['modo'] == 'distancia',
    'bairro': c['bairro'] as String? ?? '',
    'anexos': const <Object>[],
    'nota': (c['cliente_nota'] as num?)?.toDouble() ?? 0,
    'pedidos': (c['cliente_pedidos'] as num?)?.toInt() ?? 0,
    'urgente': true,
    'km': km ?? 0,
    'minutos': km == null ? 0 : minutosAte(km),
    // Estimativa da plataforma ainda sem servidor: não aparece.
    'estimativa_min': 0,
    'estimativa_max': 0,
  };
}
