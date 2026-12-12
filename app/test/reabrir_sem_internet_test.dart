import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tatu/app_real.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/conversas_profissional.dart';
import 'package:tatu/data/conversas_servidor.dart';
import 'package:tatu/data/exemplos.dart';
import 'package:tatu/data/guardado/cofre.dart';
import 'package:tatu/data/guardado/fila_mensagens.dart';
import 'package:tatu/data/guardado/guardados.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/pedido_servidor.dart';

/// RN-355 (5), issue #119: fechar o app de vez e abrir sem internet, do jeito
/// que acontece no celular (login, cofre, fila e conversas de verdade; só a
/// rede é de mentira).
class _Rede {
  bool ligada = true;

  /// Resposta da renovação da sessão (nulo = renova normalmente).
  http.Response? renovacao;

  /// (pedido, texto, chave) que chegaram ao servidor.
  final enviadas = <(String, String, String)>[];

  late final cliente = MockClient((r) async {
    if (!ligada) throw http.ClientException('sem rede');
    final caminho = r.url.path;
    if (caminho.endsWith('/token')) {
      return renovacao ??
          _json({'access_token': 'acesso', 'refresh_token': 'renova-2'});
    }
    if (caminho.endsWith('/pessoas')) {
      return _json([
        {'id': 'p1', 'email': 'ana@teste.invalid', 'nome': 'Ana Teste'},
      ]);
    }
    if (caminho.endsWith('/minhas_conversas')) {
      return _json([
        _conversa('c1', 'ped1', souCliente: true),
        _conversa('c2', 'ped2', souCliente: false),
      ]);
    }
    if (caminho.endsWith('/enviar_mensagem')) {
      final j = jsonDecode(r.body) as Map;
      enviadas.add((
        j['p_pedido'] as String,
        j['p_texto'] as String,
        j['p_chave'] as String,
      ));
    }
    return http.Response('', 204);
  });

  static http.Response _json(Object v) => http.Response.bytes(
    utf8.encode(jsonEncode(v)),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  static Map _conversa(
    String id,
    String pedido, {
    required bool souCliente,
  }) => {
    'id': id,
    'sou_cliente': souCliente,
    'profissional': 'Bruno Teste',
    'cliente': 'Carla Teste',
    'pedido': {'id': pedido, 'profissao': 'Encanador', 'situacao': 'aceito'},
    'mensagens': [
      {'texto': 'Oi', 'minha': false, 'criada_em': '2026-12-10T10:00:00Z'},
    ],
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Rede rede;
  late GuardaMemoria sessao;
  late ArmazemMemoria armazem;
  late GuardaChaveMemoria chave;

  Future<void> passar([int ms = 100]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  /// O app abrindo do zero no mesmo aparelho.
  Future<void> abrir() async {
    login = LoginEmailSupabase(
      cliente: rede.cliente,
      guarda: sessao,
      ativo: true,
    );
    await guardados.abrir(Cofre(armazem: armazem, chave: chave));
    retomarSessao().ignore();
    await passar();
  }

  /// Tirar o app dos abertos: a memória some, o que está gravado fica.
  Future<void> matar() async {
    await passar(700); // as gravações com espera terminam
    guardados.desligar();
    filaMensagens.esquecer();
    pedidoEmConversa = null;
    conta.limpar();
    conversas
      ..limpar()
      ..definirSemInternet(false);
    conversasProfissional.limpar();
  }

  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
    comecarSemExemplos();
  });

  setUp(() {
    rede = _Rede();
    sessao = GuardaMemoria()..valor = 'renova-1';
    armazem = ArmazemMemoria();
    chave = GuardaChaveMemoria();
    esperaRetomar = const Duration(milliseconds: 300);
    FilaMensagens.intervalo = const Duration(milliseconds: 200);
  });

  tearDown(() async {
    rede.ligada = true;
    await passar(700);
    await matar();
  });

  tearDownAll(() {
    Exemplos.ligados = true;
    ConversasRepo.filaLigada = false;
    login = LoginEmailSupabase();
    esperaRetomar = const Duration(seconds: 5);
    FilaMensagens.intervalo = const Duration(seconds: 5);
  });

  test('continua na conta e as mensagens continuam "Enviando…"', () async {
    await abrir();
    expect(conta.logada, isTrue);
    expect(conversas.conversas, hasLength(1));
    expect(conversasProfissional.conversas, hasLength(1));

    // Sem internet, uma mensagem de cada lado (e duas iguais).
    rede.ligada = false;
    final ponte = PonteServidor();
    final c = conversas.conversas.first;
    for (final t in ['Já chego', 'teste', 'teste']) {
      conversas.enviar(c, MensagemChat(texto: t, minha: true));
      ponte.enviar({'tipo': 'msg', 'texto': t, 'pedido': 'ped1'});
      await passar(20);
    }
    conversasProfissional.conversas.first.historico!.add(('Estou indo', true));
    ponte.enviar({'tipo': 'msg', 'texto': 'Estou indo', 'pedido': 'ped2'});
    await passar();
    expect(filaMensagens.tamanho, 4);

    await matar();
    expect(conta.logada, isFalse);
    await abrir();

    // Ainda sem internet: conta, conversas, fila e faixa.
    expect(conta.logada, isTrue);
    expect(conta.pessoaId, 'p1');
    expect(sessao.valor, isNotNull);
    expect(conversas.semInternet, isTrue);
    List<String?> minhas(EnvioMensagem e) => [
      for (final m in conversas.conversas.first.mensagens)
        if (m.minha && m.envio == e) m.texto,
    ];
    expect(minhas(EnvioMensagem.enviando), ['Já chego', 'teste', 'teste']);
    final h = conversasProfissional.conversas.first.historico!;
    expect(h, [('Oi', false), ('Estou indo', true)]);
    expect(enviandoNoFim(h, filaMensagens.pendentes('ped2')), {1});

    // Várias tentativas sem internet: nada se perde nem é recusado.
    await passar(700);
    expect(conta.logada, isTrue);
    expect(filaMensagens.tamanho, 4);

    // Voltou: sai tudo sozinho, na ordem, uma vez só.
    rede.ligada = true;
    await passar(1500);
    await carregarConversas();
    expect(
      [for (final e in rede.enviadas) (e.$1, e.$2)],
      [
        ('ped1', 'Já chego'),
        ('ped1', 'teste'),
        ('ped1', 'teste'),
        ('ped2', 'Estou indo'),
      ],
    );
    expect({for (final e in rede.enviadas) e.$3}, hasLength(4));
    expect(minhas(EnvioMensagem.enviando), isEmpty);
    expect(minhas(EnvioMensagem.enviada), ['Já chego', 'teste', 'teste']);
    expect(conversas.semInternet, isFalse);
    expect(h, hasLength(2));
  });

  test(
    'servidor fora do ar ou Wi-Fi com página de entrada não deslogam',
    () async {
      await abrir();
      for (final r in [
        http.Response('{}', 503),
        http.Response('{}', 429),
        http.Response('<html>Entre no Wi-Fi</html>', 200),
      ]) {
        await matar();
        rede.renovacao = r;
        await abrir();
        expect(conta.logada, isTrue, reason: '${r.statusCode}');
        expect(sessao.valor, isNotNull);
      }
      rede.renovacao = null;
    },
  );

  test(
    'sessão encerrada de verdade: sai da conta e apaga o guardado',
    () async {
      await abrir();
      await matar();
      rede.renovacao = http.Response('{}', 400);
      await abrir();
      expect(conta.logada, isFalse);
      expect(sessao.valor, isNull);
      expect(conversas.conversas, isEmpty);
      rede.renovacao = null;
    },
  );

  test(
    'aceites dos Termos só são conferidos com resposta do servidor',
    () async {
      await abrir();
      await matar();
      rede.ligada = false;
      login = LoginEmailSupabase(
        cliente: rede.cliente,
        guarda: sessao,
        ativo: true,
      );
      await guardados.abrir(Cofre(armazem: armazem, chave: chave));
      var terminou = false;
      retomarSessao().then((_) => terminou = true).ignore();
      await passar(500);
      expect(terminou, isFalse);
      rede.ligada = true;
      await passar(1000);
      expect(terminou, isTrue);
    },
  );
}
