import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stream_channel/stream_channel.dart';
import 'package:tatu/data/ao_vivo.dart';
import 'package:tatu/data/ao_vivo_servidor.dart';
import 'package:tatu/data/login.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// RN-372: o canal `conversa:<id>` com um servidor falso do outro lado.
class _Conexao extends StreamChannelMixin<dynamic> implements WebSocketChannel {
  final entrada = StreamController<dynamic>();
  final enviados = <List<dynamic>>[];
  bool fechada = false;
  bool aceita = true;

  late final _Saida _saida = _Saida(this);

  void _recebeu(Object? bruto) {
    final m = jsonDecode(bruto! as String) as List;
    enviados.add(m);
    if (m[3] == 'phx_join' || m[3] == 'phx_leave' || m[3] == 'heartbeat') {
      manda(m[2] as String, 'phx_reply', {
        'status': aceita ? 'ok' : 'error',
        'response': <String, Object?>{},
      }, ref: m[1] as String?);
    }
  }

  void manda(String topico, String evento, Object? dados, {String? ref}) {
    if (!fechada) entrada.add(jsonEncode([null, ref, topico, evento, dados]));
  }

  void broadcast(String conversa, String evento, Map<String, Object?> dados) =>
      manda('realtime:conversa:$conversa', 'broadcast', {
        'type': 'broadcast',
        'event': evento,
        'payload': dados,
      });

  List<List<dynamic>> de(String evento) => [
    for (final m in enviados)
      if (m[3] == evento) m,
  ];

  @override
  Future<void> get ready async {}
  @override
  Stream<dynamic> get stream => entrada.stream;
  @override
  WebSocketSink get sink => _saida;
  @override
  int? get closeCode => fechada ? 1000 : null;
  @override
  String? get closeReason => null;
  @override
  String? get protocol => null;
}

class _Saida implements WebSocketSink {
  _Saida(this.c);
  final _Conexao c;

  @override
  void add(dynamic dados) => c._recebeu(dados);
  @override
  void addError(Object erro, [StackTrace? s]) {}
  @override
  Future<void> addStream(Stream<dynamic> s) => s.forEach(add);
  @override
  Future<void> close([int? codigo, String? razao]) async {
    if (c.fechada) return;
    c.fechada = true;
    unawaited(c.entrada.close());
  }

  @override
  Future<void> get done async {}
}

String _token(Duration vale, [String quem = 'a']) {
  String p(Object o) =>
      base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  final exp = DateTime.now().add(vale).millisecondsSinceEpoch ~/ 1000;
  return '${p({'alg': 'x'})}.${p({'exp': exp, 'sub': quem})}.x';
}

void main() {
  late List<_Conexao> conexoes;
  late LoginEmailSupabase entrou;
  late RedeSupabase rede;
  var renovou = 0;
  late String novo;

  setUp(() {
    conexoes = [];
    renovou = 0;
    novo = _token(const Duration(hours: 1), 'novo');
    entrou = LoginEmailSupabase(
      ativo: true,
      guarda: GuardaMemoria()..gravar('r1'),
      cliente: MockClient((r) async {
        renovou++;
        return http.Response(
          jsonEncode({'access_token': novo, 'refresh_token': 'r2'}),
          200,
        );
      }),
    );
    entrou.token = _token(const Duration(hours: 1));
    rede = RedeSupabase(
      entrou,
      transporte: (_, _) {
        conexoes.add(_Conexao());
        return conexoes.last;
      },
    );
  });
  tearDown(() {
    rede.ouvir(const {});
    aoVivo.limpar();
  });

  test(
    'entra no canal privado com a sessão e fecha quando não precisa',
    () async {
      rede.ouvir({'c1': true, 'c2': false});
      await pumpEventQueue();
      final c = conexoes.single;
      final entradas = {
        for (final m in c.de('phx_join')) m[2]: m[4] as Map<String, dynamic>,
      };
      expect(entradas.keys, {'realtime:conversa:c1', 'realtime:conversa:c2'});
      for (final e in entradas.values) {
        expect((e['config'] as Map)['private'], isTrue);
        expect(e['access_token'], entrou.token);
      }
      rede.ouvir({'c1': true});
      await pumpEventQueue();
      expect(c.de('phx_leave').single[2], 'realtime:conversa:c2');
      expect(c.fechada, isFalse);
      rede.ouvir(const {});
      await pumpEventQueue();
      expect(c.fechada, isTrue);
      // Voltou para o app: conexão nova.
      rede.ouvir({'c1': true});
      await pumpEventQueue();
      expect(conexoes, hasLength(2));
      expect(conexoes.last.de('phx_join'), isNotEmpty);
    },
  );

  test('o sinal vai sem texto; o meu, de outro aparelho, não conta', () async {
    rede.ouvir({'c1': true});
    await pumpEventQueue();
    final c = conexoes.single;
    rede.mandar('c1', 'digitando', souCliente: true);
    await pumpEventQueue();
    final m = c.de('broadcast').single[4] as Map;
    expect(m['event'], 'digitando');
    expect(m['payload'], {'lado': 'cliente'});

    c.broadcast('c1', 'digitando', {'lado': 'cliente'});
    await pumpEventQueue();
    expect(aoVivo.digitando('c1'), isFalse);
    c.broadcast('c1', 'digitando', {'lado': 'profissional'});
    await pumpEventQueue();
    expect(aoVivo.digitando('c1'), isTrue);
    c.broadcast('c1', 'parou', {'lado': 'profissional'});
    await pumpEventQueue();
    expect(aoVivo.digitando('c1'), isFalse);
  });

  test('fora do canal, o sinal não sai por outro caminho', () async {
    rede.mandar('c1', 'digitando', souCliente: true);
    rede.ouvir({'c1': true});
    rede.mandar('c1', 'digitando', souCliente: true);
    expect(conexoes.expand((c) => c.de('broadcast')), isEmpty);
    await pumpEventQueue();
    expect(renovou, 0);
  });

  test('sessão para vencer: renova antes de entrar', () async {
    entrou.token = _token(const Duration(seconds: 30));
    rede.ouvir({'c1': true});
    await pumpEventQueue();
    expect(renovou, 1);
    final e = conexoes.single.de('phx_join').last[4] as Map;
    expect(e['access_token'], novo);
  });

  test('saiu da tela enquanto entrava: não sobra canal aberto', () async {
    rede.ouvir({'c1': true});
    rede.ouvir(const {});
    await pumpEventQueue();
    expect(conexoes.where((c) => !c.fechada), isEmpty);
  });
}
