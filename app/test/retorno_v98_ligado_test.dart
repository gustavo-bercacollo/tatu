import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/som/som_mensagem.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/arquivos_servidor.dart';
import 'package:tatu/data/aviso_mensagem.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/meus_retornos.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/retorno.dart' show FotoProva;
import 'package:tatu/data/retorno_v98.dart';
import 'package:tatu/features/cliente/atividade/atividade_page.dart';
import 'package:tatu/features/cliente/retorno/o_que_deu_errado_page.dart';
import 'package:tatu/features/entrada/retorno_ligado.dart';
import 'package:tatu/features/profissional/atividade/atividade_profissional_page.dart';
import 'package:tatu/shared/widgets/cartao_retorno.dart';
import 'package:tatu/shared/widgets/chat.dart';

import 'retorno_v98_exemplos.dart';

/// #296: o card e a página ligados ao servidor (RN-207, RN-362 a RN-368).
class _Servidor implements Login {
  final acoes = <Map<String, Object?>>[];
  List<Object?> retornos = [];

  /// Resposta de `agir_no_retorno` e `pedir_retorno`.
  Object? Function(String nome, Map<String, Object?> dados)? responder;

  @override
  bool get ativo => true;
  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async {
    if (nome == 'ver_retornos') return retornos;
    if (nome == 'agir_no_retorno' || nome == 'pedir_retorno') {
      acoes.add(dados);
      return responder?.call(nome, dados);
    }
    return null;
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
  Future<bool> retomar() async => true;
  @override
  Future<void> sair() async {}
}

class _Arquivos implements Arquivos {
  final enviados = <String>[];
  @override
  Future<void> enviar(
    String bucket,
    String caminho,
    Uint8List bytes, {
    required String tipo,
  }) async => enviados.add(caminho);
  @override
  Future<Uint8List> baixar(String bucket, String caminho) async => Uint8List(0);
}

late _Servidor _s;

/// O exemplo [tela], com a hora do servidor junto.
Map<String, Object?> _json(String tela, [Map<String, Object?> j = const {}]) {
  final ex = exemplos[tela]!;
  return {...ex.json, 'agora': ex.agora.toUtc().toIso8601String(), ...j};
}

Future<void> _abrir(WidgetTester t, Widget w) async {
  t.view.physicalSize = const Size(393, 852);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: tatuTheme(),
      home: Scaffold(body: w),
    ),
  );
  await t.pump();
}

/// O card na tela, com o retorno [j].
Future<void> _card(WidgetTester t, Map<String, Object?> j) async {
  _s.retornos = [j];
  meusRetornos.aplicar([j]);
  await _abrir(
    t,
    SingleChildScrollView(
      child: CartaoRetornoLigado(pedido: j['pedido_id']! as String),
    ),
  );
}

Future<void> _tocar(WidgetTester t, String texto) async {
  await t.tap(find.text(texto).last);
  await t.pump();
  await t.pump(const Duration(milliseconds: 600));
}

/// Tira a árvore da tela: o relógio do card para.
Future<void> _fechar(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 10));
}

void main() {
  late Login antes;
  setUp(() {
    antes = login;
    _s = _Servidor();
    login = _s;
    conta.entrouPeloServidor(const PessoaServidor(id: 'eu', nome: 'Ana Prado'));
    meusRetornos.limpar();
  });
  tearDown(() {
    meusRetornos.limpar();
    login = antes;
    conta.restaurar();
  });

  test('RN-368: nomes iguais, cada pedido abre o seu retorno', () {
    meusRetornos.aplicar([
      _json('01-atividade-pediram-retorno', {'id': 'a', 'pedido_id': 'p-a'}),
      _json('07-atividade-marcado', {'id': 'b', 'pedido_id': 'p-b'}),
    ]);
    expect(meusRetornos.doPedido('p-a')!.id, 'a');
    expect(meusRetornos.doPedido('p-b')!.id, 'b');
    expect(meusRetornos.doPedido('p-c'), isNull);
    expect(meusRetornos.doPedido(null), isNull);
    expect(meusRetornos.emAndamento(cliente: true), isEmpty);
    expect(meusRetornos.emAndamento(cliente: false), hasLength(2));
  });

  test('RN-368: serviço a confirmar: o número certo com nomes iguais', () {
    addTearDown(conversas.restaurar);
    addTearDown(pedidos.restaurar);
    pedidos.restaurar();
    final p = pedidos.andamento!;
    Conversa conversa(String id) => Conversa(
      nome: p.profissional,
      profissao: 'Encanadora',
      servico: 'Encanador',
      rua: '',
      descricao: '',
      quando: '',
      feminino: true,
      mensagens: [],
    )..idPedido = id;
    conversas.limpar();
    expect(conversas.numeroDoPedido(p), isNull);
    conversas.conversas.add(conversa('p-a'));
    expect(conversas.numeroDoPedido(p), 'p-a');
    // Duas pessoas com o mesmo nome: melhor não saber do que errar.
    conversas.conversas.add(conversa('p-b'));
    expect(conversas.numeroDoPedido(p), isNull);
  });

  test('RN-40: as fotos vão como o servidor espera (só o caminho)', () async {
    final a = _Arquivos();
    arquivos = a;
    addTearDown(() => arquivos = null);
    meusRetornos.aplicar([_json('01-atividade-pediram-retorno')]);
    final foto = FotoProva(
      tiradaEm: DateTime(2026, 12, 22),
      imagem: Uint8List.fromList([1, 2, 3]),
    );
    await meusRetornos.agir(
      meusRetornos.todos.single,
      'terminei',
      fotos: [foto],
    );
    expect(a.enviados, hasLength(1));
    expect((_s.acoes.single['p_dados']! as Map)['fotos'], a.enviados);
  });

  test('RN-207: o terminado fica até a pessoa abrir, no máximo 24 h', () {
    final ex = exemplos['45-pagina-ela-devolveu']!;
    final fim = DateTime.parse(ex.json['terminado_em']! as String);
    Map<String, Object?> em(Duration d) => _json('45-pagina-ela-devolveu', {
      'agora': fim.add(d).toIso8601String(),
    });
    meusRetornos.aplicar([em(const Duration(hours: 1))]);
    expect(meusRetornos.emAndamento(cliente: true), hasLength(1));
    meusRetornos.aplicar([em(const Duration(hours: 25))]);
    expect(meusRetornos.emAndamento(cliente: true), isEmpty);
    meusRetornos.aplicar([em(const Duration(hours: 1))]);
    meusRetornos.viu(meusRetornos.todos.single);
    expect(meusRetornos.emAndamento(cliente: true), isEmpty);
  });

  test('RN-367: ponto vermelho só para quem tem que fazer algo', () {
    meusRetornos.aplicar([_json('01-atividade-pediram-retorno')]);
    expect(meusRetornos.minhaVez(cliente: false), isTrue);
    expect(meusRetornos.minhaVez(cliente: true), isFalse);
    meusRetornos.aplicar([_json('10-atividade-avisamos')]);
    expect(meusRetornos.minhaVez(cliente: true), isFalse);
  });

  testWidgets('RN-368: "Isso mudou agora há pouco." e a tela se atualiza', (
    t,
  ) async {
    await _card(t, _json('22-atividade-ficou-bom'));
    _s
      ..retornos = [_json('45-pagina-ela-devolveu')]
      ..responder = (_, _) =>
          throw ErroLogin(mensagensDoServidor['retorno_mudou']!);
    await _tocar(t, _acao(AcaoRetorno.ficou, '22-atividade-ficou-bom'));
    expect(find.text('Isso mudou agora há pouco.'), findsOneWidget);
    expect(_s.acoes.single['p_versao'], 3);
    expect(meusRetornos.todos.single.estado, EstadoRetorno.devolvido);
    await _fechar(t);
  });

  testWidgets('RN-366: "Desfazer" aparece e vai com a versão nova', (t) async {
    await _card(t, _json('22-atividade-ficou-bom'));
    final agora = exemplos['22-atividade-ficou-bom']!.agora;
    _s.responder = (_, d) => d['p_acao'] == 'desfazer'
        ? _json('22-atividade-ficou-bom', {'versao': 5})
        : _json('34-pagina-resolvido', {
            'versao': 4,
            'agora': agora.toUtc().toIso8601String(),
            'desfazer_ate': agora
                .add(const Duration(seconds: 5))
                .toUtc()
                .toIso8601String(),
          });
    await _tocar(t, _acao(AcaoRetorno.ficou, '22-atividade-ficou-bom'));
    await _tocar(t, 'Desfazer');
    expect([for (final a in _s.acoes) a['p_acao']], ['ficou', 'desfazer']);
    expect(_s.acoes.last['p_versao'], 4);
    expect(meusRetornos.todos.single.estado, EstadoRetorno.conferindo);
    await _fechar(t);
  });

  testWidgets('RN-366: sem prazo do servidor, não há "Desfazer"', (t) async {
    await _card(t, _json('22-atividade-ficou-bom'));
    _s.responder = (_, _) => _json('34-pagina-resolvido', {'versao': 4});
    await _tocar(t, _acao(AcaoRetorno.ficou, '22-atividade-ficou-bom'));
    expect(find.text('Desfazer'), findsNothing);
    await _fechar(t);
  });

  testWidgets('RN-263: todos os horários passaram, abre "Quando você pode?"', (
    t,
  ) async {
    const tela = '01-atividade-pediram-retorno';
    await _card(
      t,
      _json(tela, {
        'horarios': [
          {'dia': '2026-11-09', 'periodo': 'manha'},
        ],
      }),
    );
    await _tocar(t, _acao(AcaoRetorno.marcarHorario, tela));
    expect(find.text('Quando você pode?'), findsOneWidget);
    expect(find.text('Quando você volta?'), findsNothing);
    await _fechar(t);
  });

  testWidgets('RN-263: "Qual é o caso?" e "O serviço está certo"', (t) async {
    const tela = '01-atividade-pediram-retorno';
    await _card(
      t,
      _json(tela, {
        'horarios': [
          {'dia': '2026-11-11', 'periodo': 'manha'},
        ],
      }),
    );
    _s.responder = (_, _) => _json('33-pagina-tatu-decide', {'versao': 4});
    await _tocar(t, _acao(AcaoRetorno.marcarHorario, tela));
    expect(find.text('Quando você volta?'), findsOneWidget);
    await _tocar(t, 'Não posso ou não concordo');
    expect(find.text('Qual é o caso?'), findsOneWidget);
    await _tocar(t, 'O serviço está certo');
    final enviar = find.widgetWithText(FilledButton, 'Enviar para o Tatu');
    expect(t.widget<FilledButton>(enviar).onPressed, isNull);
    await t.enterText(find.byType(TextField), 'Ficou firme.');
    await t.pump();
    await _tocar(t, 'Enviar para o Tatu');
    expect(_s.acoes.single['p_acao'], 'servico_certo');
    expect((_s.acoes.single['p_dados']! as Map)['texto'], 'Ficou firme.');
    await _fechar(t);
  });

  testWidgets('RN-39: o código nunca aparece para o profissional', (t) async {
    // Mesmo que ele viesse por engano do servidor.
    final j = _json('15-atividade-codigo', {'codigo': '4821'});
    await _card(t, j);
    expect(find.textContaining('4821'), findsNothing);
    await _abrir(t, RetornoLigadoPage(pedido: j['pedido_id']! as String));
    expect(find.textContaining('4821'), findsNothing);
    await _fechar(t);
  });

  group('O que deu errado?', () {
    const pagina = OQueDeuErradoPage(
      pedido: 'p1',
      nome: 'Luiza Souza',
      genero: 'mulher',
      valor: 150,
    );
    FilledButton botao(WidgetTester t, String s) =>
        t.widget(find.widgetWithText(FilledButton, s));

    testWidgets('RN-262: "Pedir retorno" só com um horário', (t) async {
      await _abrir(t, pagina);
      expect(botao(t, 'Pedir retorno').onPressed, isNull);
      await _fechar(t);
    });

    testWidgets('RN-262: cobrou diferente abre no dinheiro de volta', (
      t,
    ) async {
      _s.responder = (_, _) => throw const ErroLogin('Deu ruim.');
      await _abrir(t, pagina);
      await _tocar(t, 'Cobrou diferente do combinado');
      expect(find.text('Você quer os R\$ 150 de volta'), findsOneWidget);
      expect(find.text('Prefiro que ela volte e arrume'), findsOneWidget);
      await _tocar(t, 'Pedir dinheiro de volta');
      expect(_s.acoes.single['p_pedido'], 'p1');
      expect(_s.acoes.single['p_dinheiro'], true);
      // Recusou: continua na tela, com o que a pessoa escreveu.
      expect(find.text('Deu ruim.'), findsOneWidget);
      expect(find.text('O que deu errado?'), findsOneWidget);
      await _fechar(t);
    });
  });

  testWidgets('RN-207: Atividade do cliente: card, ponto vermelho e página', (
    t,
  ) async {
    pedidos.limpar();
    addTearDown(pedidos.restaurar);
    meusRetornos.aplicar([
      _json('22-atividade-ficou-bom'),
      _json('10-atividade-avisamos', {
        'id': 'r2',
        'pedido_id': 'p2',
        'outro_nome': 'Rafael Lima',
        'outro_genero': 'homem',
      }),
    ]);
    await _abrir(t, const AtividadePage(aba: 0));
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(CartaoDoRetorno), findsNWidgets(2));
    expect(
      find.bySemanticsLabel(RegExp('Atividade, esperando você')),
      findsOneWidget,
    );
    await t.tap(find.byType(CartaoDoRetorno).first);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    final pagina = t.widget<RetornoLigadoPage>(find.byType(RetornoLigadoPage));
    expect(pagina.pedido, 'p1');
    await _fechar(t);
  });

  testWidgets('RN-207: Atividade do profissional: um card por retorno', (
    t,
  ) async {
    meusRetornos.aplicar([_json('01-atividade-pediram-retorno')]);
    await _abrir(t, const AtividadeProfissionalPage());
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(CartaoDoRetorno), findsOneWidget);
    await _fechar(t);
  });

  group('RN-360: aviso no topo com o app aberto', () {
    const tela = '01-atividade-pediram-retorno';
    Map<String, Object?> com(String titulo, Duration atras) => _json(tela, {
      'aviso': {
        'titulo': titulo,
        'em': exemplos[tela]!.agora.toUtc().subtract(atras).toIso8601String(),
      },
    });
    final pedido = exemplos[tela]!.json['pedido_id']! as String;

    setUp(() {
      SomMensagem.tocar = () {};
      avisoMensagem.fechar();
    });
    tearDown(avisoMensagem.fechar);

    test('novidade avisa uma vez e abre a página do retorno', () async {
      // O que chegou com o app fechado não vira aviso.
      _s.retornos = [com('Ana pediu um retorno', const Duration(minutes: 1))];
      await meusRetornos.carregar();
      expect(avisoMensagem.atual, isNull);

      _s.retornos = [com('A Ana marcou', const Duration(seconds: 3))];
      await meusRetornos.carregar();
      final m = avisoMensagem.atual!;
      expect(m.texto, 'A Ana marcou');
      expect(m.pedido, pedido);
      expect(m.abreRetorno, isTrue);
      expect(m.doProfissional, isTrue);

      avisoMensagem.fechar();
      await meusRetornos.carregar();
      expect(avisoMensagem.atual, isNull);
    });

    test('retorno que acabou de ser pedido também avisa', () async {
      await meusRetornos.carregar();
      _s.retornos = [com('Ana pediu um retorno', const Duration(seconds: 3))];
      await meusRetornos.carregar();
      expect(avisoMensagem.atual?.texto, 'Ana pediu um retorno');
    });

    test('novidade velha não avisa', () async {
      await meusRetornos.carregar();
      _s.retornos = [com('A Ana marcou', const Duration(minutes: 5))];
      await meusRetornos.carregar();
      expect(avisoMensagem.atual, isNull);
    });

    testWidgets('com o card na tela, não avisa', (t) async {
      await _card(t, _json(tela));
      await meusRetornos.carregar();
      _s.retornos = [com('A Ana marcou', const Duration(seconds: 3))];
      await meusRetornos.carregar();
      expect(avisoMensagem.atual, isNull);
      await _fechar(t);
      // Fechou a tela: a próxima avisa.
      _s.retornos = [com('A Ana cancelou', const Duration(seconds: 1))];
      await meusRetornos.carregar();
      expect(avisoMensagem.atual?.texto, 'A Ana cancelou');
    });
  });

  testWidgets('RN-231: o chat só avisa, com "Ver"', (t) async {
    var abriu = 0;
    await _abrir(
      t,
      AvisoRetornoChat('Ana pediu um retorno', onVer: () => abriu++),
    );
    await t.tap(find.textContaining('Ver'));
    expect(abriu, 1);
  });
}

/// O texto do botão [acao] no card da tela [tela].
String _acao(AcaoRetorno acao, String tela) {
  final ex = exemplos[tela]!;
  final f = frasesDoRetorno(Retorno.de(ex.json)!, ex.agora);
  return [...f.botoes, ...f.naPagina].firstWhere((b) => b.acao == acao).texto;
}
