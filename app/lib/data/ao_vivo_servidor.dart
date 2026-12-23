import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:realtime_client/realtime_client.dart';

import 'ao_vivo.dart';
import 'conta.dart';
import 'conversas.dart';
import 'conversas_profissional.dart';
import 'conversas_servidor.dart';
import 'login.dart';
import 'pedido_servidor.dart' show lerPedidoAgora, pedidoAcompanhado;

/// O plano grátis do Supabase tem 200 conexões e o app usa uma só, com no
/// máximo este tanto de conversas dentro dela.
const maximoDeCanais = 10;

/// RN-372: quais conversas ouvir: a aberta e as que estão "Em andamento",
/// com `true` onde eu sou o cliente.
Map<String, bool> conversasParaOuvir() {
  final r = <String, bool>{};
  void por(String? id, bool souCliente) {
    if (id != null && r.length < maximoDeCanais) r[id] = souCliente;
  }

  por(conversas.vendo?.canal, true);
  por(conversasProfissional.conversaNaTela?.call()?.canal, false);
  for (final c in conversas.emAndamento) {
    por(c.canal, true);
  }
  for (final c in conversasProfissional.emAndamento) {
    por(c.canal, false);
  }
  return r;
}

/// Liga o canal ao vivo (app de verdade): só com o app na tela e a pessoa
/// logada.
void ligarAoVivo(RedeAoVivo rede) {
  aoVivo.rede = rede;
  var marcado = false;
  void conferir() {
    // Várias mudanças no mesmo instante: uma conferência só.
    if (marcado) return;
    marcado = true;
    scheduleMicrotask(() {
      marcado = false;
      final pode =
          login.ativo && conta.pessoaId != null && !aoVivo.segundoPlano;
      rede.ouvir(pode ? conversasParaOuvir() : const {});
    });
  }

  aoVivo
    ..aoMudarTela = conferir
    ..addListener(conferir);
  conversas.addListener(conferir);
  conversasProfissional.addListener(conferir);
  conta.addListener(conferir);
  AppLifecycleListener(
    onStateChange: (e) {
      final fora =
          e == AppLifecycleState.hidden ||
          e == AppLifecycleState.paused ||
          e == AppLifecycleState.detached;
      final voltou = aoVivo.segundoPlano && !fora;
      aoVivo.segundoPlano = fora;
      if (voltou) buscarNovidades();
    },
  );
}

bool _buscando = false;
bool _deNovo = false;

/// "Tem novidade": busca agora, sem esperar a próxima consulta. Avisos em
/// sequência viram no máximo mais uma busca.
Future<void> buscarNovidades([String? conversa]) async {
  final p = pedidoAcompanhado;
  // O pedido acontecendo agora chega pelo chat do pedido.
  if (p != null && (conversa == null || aoVivo.conversaDo(p) == conversa)) {
    lerPedidoAgora?.call();
    if (conversa != null) return;
  }
  if (_buscando) {
    _deNovo = true;
    return;
  }
  _buscando = true;
  try {
    do {
      _deNovo = false;
      await carregarConversas();
    } while (_deNovo);
  } finally {
    _buscando = false;
  }
}

/// O canal `conversa:<id>` no Realtime do Supabase, sempre privado: o
/// servidor só deixa entrar quem é da conversa.
class RedeSupabase implements RedeAoVivo {
  RedeSupabase(this._login, {this.transporte});

  final LoginEmailSupabase _login;

  /// Trocado nos testes (nulo = a conexão de verdade).
  final WebSocketTransport? transporte;

  /// De quanto em quanto tempo confere se a sessão está para vencer.
  static const _confereSessao = Duration(minutes: 1);

  RealtimeClient? _cliente;
  Timer? _sessao;
  final _canais = <String, RealtimeChannel>{};
  final _prontos = <String>{};
  Map<String, bool> _quero = const {};

  RealtimeClient _novoCliente() => RealtimeClient(
    LoginEmailSupabase.enderecoAoVivo,
    params: {'apikey': LoginEmailSupabase.chavePublica},
    // O login é do Tatu: a sessão vai junto, renovada quando vence.
    customAccessToken: _token,
    transport: transporte,
  );

  Future<String?> _token() async {
    try {
      return await _login.tokenAoVivo();
    } on ErroLogin {
      return _login.token; // Sem internet: o cliente tenta de novo sozinho.
    }
  }

  @override
  void ouvir(Map<String, bool> conversas) {
    _quero = conversas;
    final cliente = _cliente;
    if (conversas.isEmpty) {
      // App fora da tela ou sem conversa: nenhuma conexão fica aberta. A
      // próxima começa do zero.
      _sessao?.cancel();
      _canais.clear();
      _prontos.clear();
      _cliente = null;
      cliente?.removeAllChannels().ignore();
      return;
    }
    for (final id in _canais.keys.toList()) {
      if (conversas.containsKey(id)) continue;
      _prontos.remove(id);
      cliente?.removeChannel(_canais.remove(id)!).ignore();
    }
    if (conversas.keys.any((id) => !_canais.containsKey(id))) {
      _entrar().ignore();
    }
  }

  Future<void> _entrar() async {
    final cliente = _cliente ??= _abrir();
    final token = await _token();
    // Enquanto esperava, o app saiu da tela ou a pessoa saiu da conta.
    if (token == null || !identical(cliente, _cliente)) return;
    await cliente.setAuth(token);
    if (!identical(cliente, _cliente)) return;
    for (final id in _quero.keys) {
      if (_canais.containsKey(id)) continue;
      final canal = cliente.channel(
        'conversa:$id',
        const RealtimeChannelConfig(private: true),
      );
      _canais[id] = canal;
      canal
          .onBroadcast(
            event: 'novidade',
            callback: (_) => buscarNovidades(id).ignore(),
          )
          .onBroadcast(event: 'digitando', callback: (p) => _sinal(id, p))
          .onBroadcast(event: 'parou', callback: (p) => _sinal(id, p))
          .subscribe((situacao, _) {
            if (_canais[id] != canal) return;
            if (situacao != RealtimeSubscribeStatus.subscribed) {
              _prontos.remove(id);
              return;
            }
            // Entrou (ou voltou a conexão): o que chegou no meio.
            _prontos.add(id);
            buscarNovidades(id).ignore();
          });
    }
  }

  RealtimeClient _abrir() {
    final cliente = _novoCliente();
    _sessao?.cancel();
    // A sessão vale cerca de 1 hora: a nova vai para os canais abertos.
    _sessao = Timer.periodic(_confereSessao, (_) async {
      final t = await _token();
      if (t != null && identical(cliente, _cliente)) await cliente.setAuth(t);
    });
    return cliente;
  }

  void _sinal(String id, Map<String, dynamic> p) {
    final dentro = p['payload'];
    final lado = dentro is Map ? dentro['lado'] : p['lado'];
    final evento = p['event'];
    // A mesma conta em outro aparelho: sou eu digitando.
    if (evento is! String || lado == _lado(_quero[id] ?? false)) return;
    aoVivo.sinal(id, evento);
  }

  static String _lado(bool cliente) => cliente ? 'cliente' : 'profissional';

  @override
  void mandar(String conversa, String evento, {required bool souCliente}) {
    // Fora do canal, o sinal não importa mais: não vai por outro caminho.
    if (!_prontos.contains(conversa)) return;
    _canais[conversa]
        ?.sendBroadcastMessage(
          event: evento,
          payload: {
            'payload': {'lado': _lado(souCliente)},
          },
        )
        .ignore();
  }
}
