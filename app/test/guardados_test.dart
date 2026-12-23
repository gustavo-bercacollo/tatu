import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/conversas_servidor.dart';
import 'package:tatu/data/guardado/cache_fotos.dart';
import 'package:tatu/data/guardado/cofre.dart';
import 'package:tatu/data/guardado/fila_mensagens.dart';
import 'package:tatu/data/guardado/guardados.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/arquivos_servidor.dart';
import 'package:tatu/data/perfil.dart';
import 'package:tatu/data/profissional.dart';

/// RN-355: dados guardados no celular (abrir na hora).
class _Servidor implements Login {
  final chamadas = <(String, Map<String, Object?>)>[];

  /// Resposta por função; [ErroLogin] = lança.
  final respostas = <String, Object?>{};

  @override
  bool get ativo => true;

  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async {
    chamadas.add((nome, dados));
    final r = respostas[nome];
    if (r is ErroLogin) throw r;
    return r;
  }

  @override
  Future<Object?> chamarPublica(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async => null;

  @override
  Future<void> confirmar(String destino, String codigo) async {}

  @override
  Future<void> enviarCodigo(String destino) async {}

  @override
  Future<PessoaServidor?> minhaPessoa() async => null;

  @override
  Future<bool> retomar() async => false;

  @override
  Future<void> sair() async {}
}

class _Arquivos implements Arquivos {
  int baixados = 0;

  @override
  Future<Uint8List> baixar(String bucket, String caminho) async {
    baixados++;
    return Uint8List.fromList([1, 2, 3]);
  }

  @override
  Future<void> enviar(
    String bucket,
    String caminho,
    Uint8List bytes, {
    required String tipo,
  }) async {}
}

Map<String, Object?> _conversa(String id, String nome, List<String> textos) => {
  'id': id,
  'sou_cliente': true,
  'profissional': nome,
  'pedido': {
    'id': 'ped-$id',
    'profissao': 'Encanador',
    'situacao': 'concluido',
  },
  'mensagens': [
    for (final (i, t) in textos.indexed)
      {
        'texto': t,
        'minha': false,
        'criada_em': DateTime.utc(2026, 12, 10, 10, i).toIso8601String(),
      },
  ],
};

late ArmazemMemoria armazem;
late GuardaChaveMemoria chave;

/// O mesmo aparelho: o mesmo armazém e a mesma chave do cofre.
Cofre novoCofre() => Cofre(armazem: armazem, chave: chave);

void main() {
  late _Servidor servidor;

  setUp(() {
    armazem = ArmazemMemoria();
    chave = GuardaChaveMemoria();
    servidor = _Servidor();
    login = servidor;
    conta.limpar();
    perfil.restaurar();
    conversas.limpar();
    profissional.restaurar();
    guardados.desligar();
  });

  tearDown(() {
    guardados.desligar();
    filaMensagens.esquecer();
    conversas.definirSemInternet(false);
  });

  group('Cofre', () {
    test('criptografado: o texto não aparece no aparelho', () async {
      final c = Cofre(armazem: armazem, chave: chave);
      await c.abrir('p1');
      await c.guardar('conversas', {'texto': 'segredo da conversa'});
      expect(armazem.dados.values.any((v) => v.contains('segredo')), isFalse);
      expect((await c.ler('conversas'))?.valor, {
        'texto': 'segredo da conversa',
      });
    });

    test('duas contas não se misturam', () async {
      final c = Cofre(armazem: armazem, chave: chave);
      await c.abrir('p1');
      await c.guardar('conversas', ['de p1']);
      await c.abrir('p2');
      expect(await c.ler('conversas'), isNull);
      await c.abrir('p1');
      expect(await c.ler('conversas'), isNull);
    });

    test('versão nova descarta o formato antigo', () async {
      final c = Cofre(armazem: armazem, chave: chave);
      await c.abrir('p1');
      await c.guardar('conversas', ['antigo']);
      armazem.dados['tatu.cofre.versao'] = '0';
      expect(await c.ultimaConta(), isNull);
      await c.abrir('p1');
      expect(await c.ler('conversas'), isNull);
    });
  });

  test('abre com o guardado e troca quando o servidor responde', () async {
    // Da última vez: a conta e uma conversa.
    final antes = novoCofre();
    await antes.abrir('p1');
    await antes.guardar('perfil', {
      'pessoa': {'id': 'p1', 'nome': 'Ana Lima'},
      'avatar': avataresProntos[2],
    });
    await antes.guardar('conversas', [
      _conversa('c1', 'Carla', ['Oi']),
    ]);

    await guardados.abrir(novoCofre());
    expect(conta.pessoaId, 'p1');
    expect(conta.nome, 'Ana');
    expect(perfil.avatar, avataresProntos[2]);
    expect(conversas.conversas.single.nome, 'Carla');
    expect(conversas.conversas.single.mensagens.last.texto, 'Oi');
    expect(guardados.pronto('conversas'), isTrue);

    // O servidor responde com uma mensagem nova: só ela muda.
    servidor.respostas['minhas_conversas'] = [
      _conversa('c1', 'Carla', ['Oi', 'Chego em 10 min']),
    ];
    await carregarConversas();
    expect(conversas.conversas, hasLength(1));
    expect(conversas.conversas.single.mensagens.last.texto, 'Chego em 10 min');
    // E fica guardado para a próxima vez.
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final g = await guardados.cofre!.ler('conversas');
    expect(jsonEncode(g!.valor), contains('Chego em 10 min'));
  });

  test('guarda só as últimas 50 mensagens, sem repetir ao conferir', () async {
    conta.entrouPeloServidor(const PessoaServidor(id: 'p1', nome: 'Ana'));
    await guardados.abrir(novoCofre());
    await guardados.conferirConta('p1');
    final textos = [for (var i = 1; i <= 60; i++) 'm$i'];
    servidor.respostas['minhas_conversas'] = [_conversa('c1', 'Carla', textos)];
    await carregarConversas();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final g = await guardados.cofre!.ler('conversas');
    final guardada = (g!.valor as List).single as Map;
    expect(guardada['mensagens'], hasLength(50));
    expect(guardada['pulou'], 10);

    // Abre de novo com o guardado; o servidor manda as 60 e mais 1.
    conversas.limpar();
    guardados.desligar();
    await guardados.abrir(novoCofre());
    expect(
      conversas.conversas.single.mensagens.where(
        (m) => m.texto?.startsWith('m') ?? false,
      ),
      hasLength(50),
    );
    servidor.respostas['minhas_conversas'] = [
      _conversa('c1', 'Carla', [...textos, 'nova']),
    ];
    await carregarConversas();
    final ms = conversas.conversas.single.mensagens;
    expect(ms.where((m) => m.texto == 'm11'), hasLength(1));
    expect(ms.where((m) => m.texto == 'm1'), isEmpty);
    expect(ms.where((m) => m.texto == 'nova'), hasLength(1));
  });

  test('vencido: aparece, com o carregando discreto até o servidor', () async {
    final antes = novoCofre();
    await antes.abrir('p1');
    await antes.guardar('perfil', {
      'pessoa': {'id': 'p1', 'nome': 'Ana Lima'},
    });
    await antes.guardar('conversas', [
      _conversa('c1', 'Carla', ['Oi']),
    ]);
    final validade = ValidadeGuardado.conversas;
    ValidadeGuardado.conversas = Duration.zero;
    addTearDown(() => ValidadeGuardado.conversas = validade);

    await guardados.abrir(novoCofre());
    expect(conversas.conversas.single.nome, 'Carla');
    expect(guardados.conferindo, isTrue);
    servidor.respostas['minhas_conversas'] = [
      _conversa('c1', 'Carla', ['Oi']),
    ];
    await carregarConversas();
    expect(guardados.conferindo, isFalse);
  });

  test('primeira vez sem nada guardado: esqueleto até chegar', () async {
    await guardados.abrir(novoCofre());
    guardados.esperarConta(true);
    expect(guardados.pronto('conversas'), isFalse);
    conta.entrouPeloServidor(const PessoaServidor(id: 'p1'));
    guardados.esperarConta(false);
    await guardados.conferirConta('p1');
    expect(guardados.pronto('conversas'), isFalse);
    servidor.respostas['minhas_conversas'] = <Object?>[];
    await carregarConversas();
    expect(guardados.pronto('conversas'), isTrue);
  });

  test('ação nunca usa o guardado: online espera o servidor', () async {
    final antes = novoCofre();
    await antes.abrir('p1');
    await antes.guardar('perfil', {
      'pessoa': {'id': 'p1', 'nome': 'Rui Dias'},
    });
    await antes.guardar('profissional', {
      'verificacao': 'aprovada',
      'online': true,
      'profissoes': [
        {
          'profissao': 'Eletricista',
          'especialidades': ['Tomadas'],
          'modo': 'local',
        },
      ],
    });
    await guardados.abrir(novoCofre());
    expect(profissional.online, isTrue);
    expect(profissional.profissoes.single.nome, 'Eletricista');
    // O botão fica desativado até o servidor confirmar.
    expect(profissional.onlineConfirmado, isFalse);

    servidor.respostas['meu_cadastro_profissional'] = {
      'verificacao': 'aprovada',
      'online': false,
      'profissoes': <Object?>[],
    };
    await profissional.carregarDoServidor();
    expect(profissional.onlineConfirmado, isTrue);
    expect(profissional.online, isFalse);
  });

  test('#330: ficou offline e reabriu: aparece offline', () async {
    final cofre = novoCofre();
    await guardados.abrir(cofre);
    conta.entrouPeloServidor(const PessoaServidor(id: 'p1'));
    await guardados.conferirConta('p1');
    servidor.respostas['meu_cadastro_profissional'] = {
      'verificacao': 'aprovada',
      'online': true,
      'profissoes': <Object?>[],
    };
    await profissional.carregarDoServidor();
    expect(profissional.online, isTrue);
    profissional.ficarOnline(false);
    await pumpEventQueue();
    final g = await cofre.ler('profissional');
    expect((g!.valor as Map)['online'], isFalse);
  });

  test('nada da lista "nunca guardar" fica no aparelho', () async {
    await guardados.abrir(novoCofre());
    conta.entrouPeloServidor(
      const PessoaServidor(
        id: 'p1',
        nome: 'Ana Lima',
        cpf: '52998224725',
        email: 'ana@exemplo.com',
      ),
    );
    await guardados.conferirConta('p1');
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final p = await guardados.cofre!.ler('perfil');
    expect(p, isNotNull);
    expect(jsonEncode(p!.valor), isNot(contains('52998224725')));

    // Documento e selfie da verificação nunca entram no cache de fotos.
    final cache = CacheFotosMemoria();
    final servidorArquivos = _Arquivos();
    final a = ArquivosComCache(servidorArquivos, cache);
    await a.baixar('verificacao', 'p1/selfie.jpg');
    expect(await cache.ler('verificacao', 'p1/selfie.jpg'), isNull);
    // Foto de perfil: baixa uma vez só.
    await a.baixar('perfil', 'p2/foto.jpg');
    await a.baixar('perfil', 'p2/foto.jpg');
    expect(servidorArquivos.baixados, 2); // selfie + 1 da foto
  });

  test('cache de fotos: as mais antigas saem primeiro', () async {
    final cache = CacheFotosMemoria(teto: 5);
    await cache.gravar('perfil', 'a', Uint8List(3));
    await cache.gravar('perfil', 'b', Uint8List(2));
    await cache.ler('perfil', 'a'); // vista agora
    await cache.gravar('perfil', 'c', Uint8List(2));
    expect(await cache.ler('perfil', 'b'), isNull);
    expect(await cache.ler('perfil', 'a'), isNotNull);
  });

  test('sair apaga tudo: cofre, rascunhos, fila e fotos', () async {
    final antes = novoCofre();
    await antes.abrir('p1');
    await antes.guardar('perfil', {
      'pessoa': {'id': 'p1', 'nome': 'Ana Lima'},
    });
    await guardados.abrir(novoCofre());
    guardados.definirRascunho('pedido', 'Torneira pingando');
    final cache = CacheFotosMemoria();
    cacheFotos = cache;
    addTearDown(() => cacheFotos = null);
    await cache.gravar('perfil', 'x', Uint8List(1));

    await guardados.esquecer();
    expect(armazem.dados, isEmpty);
    expect(guardados.rascunho('pedido'), '');
    expect(await cache.ler('perfil', 'x'), isNull);
  });

  test('rascunho volta ao abrir de novo', () async {
    final antes = novoCofre();
    await antes.abrir('p1');
    await antes.guardar('perfil', {
      'pessoa': {'id': 'p1', 'nome': 'Ana Lima'},
    });
    await guardados.abrir(novoCofre());
    guardados.definirRascunho('conversa:c1', 'Pode ser às 15h?');
    await Future<void>.delayed(const Duration(milliseconds: 500));

    guardados.desligar();
    await guardados.abrir(novoCofre());
    expect(guardados.rascunho('conversa:c1'), 'Pode ser às 15h?');
  });

  test('mensagem sem internet sai uma vez só quando volta', () async {
    await guardados.abrir(novoCofre());
    final c = conversas.conversas.isEmpty ? null : conversas.conversas.first;
    expect(c, isNull);
    conversas.restaurar();
    final luiza = conversas.conversas.first;
    conversas.enviar(luiza, MensagemChat(texto: 'Já chego', minha: true));

    servidor.respostas['enviar_mensagem'] = const ErroSemConexao();
    filaMensagens.esperar(pedido: 'ped1', texto: 'Já chego', chave: 'k1');
    // A mesma chave não entra duas vezes.
    filaMensagens.esperar(pedido: 'ped1', texto: 'Já chego', chave: 'k1');
    expect(filaMensagens.tamanho, 1);
    expect(luiza.mensagens.last.envio, EnvioMensagem.enviando);
    expect(conversas.semInternet, isTrue);

    await filaMensagens.tentar(); // ainda sem internet
    expect(filaMensagens.tamanho, 1);

    servidor.respostas.remove('enviar_mensagem'); // a internet voltou
    await filaMensagens.tentar();
    await filaMensagens.tentar();
    final envios = [
      for (final (n, d) in servidor.chamadas)
        if (n == 'enviar_mensagem') d['p_chave'],
    ];
    // Duas tentativas sem internet e um envio de verdade, sempre k1.
    expect(envios, ['k1', 'k1']);
    expect(filaMensagens.tamanho, 0);
    expect(luiza.mensagens.last.envio, EnvioMensagem.enviada);
    expect(conversas.semInternet, isFalse);
  });
}
