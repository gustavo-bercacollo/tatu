import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/conversas_profissional.dart';
import 'package:tatu/data/conversas_servidor.dart';
import 'package:tatu/data/exemplos.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/modo_app.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/data/suporte_servidor.dart';
import 'package:tatu/features/cliente/ajuda/chat_suporte_page.dart';
import 'package:tatu/features/cliente/atividade/pedido_andamento_page.dart';
import 'package:tatu/features/cliente/home_page.dart';
import 'package:tatu/features/cliente/mensagens/chat_page.dart';
import 'package:tatu/features/entrada/abrir_aviso.dart';
import 'package:tatu/features/profissional/chamado/chat_profissional_page.dart';
import 'package:tatu/features/profissional/chamado/toque_chamado.dart';
import 'package:tatu/features/profissional/home/home_profissional_page.dart';
import 'package:tatu/shared/widgets/borda_animada.dart';

Future<void> _app(WidgetTester t, Widget inicio) async {
  t.view.physicalSize = const Size(1179, 2556);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(theme: tatuTheme(), navigatorKey: chaveNavegacao, home: inicio),
  );
  await t.pumpAndSettle();
}

/// Uma conversa de `minhas_conversas`, do lado do cliente.
Map<String, dynamic> _conversa(String situacao, {int n = 1}) => {
  'id': 'v$n',
  'sou_cliente': true,
  'cliente': 'Ana',
  'cliente_genero': 'mulher',
  'profissional': n == 1 ? 'Koko Silva' : 'Bia Souza',
  'profissional_genero': n == 1 ? 'homem' : 'mulher',
  'pedido': {
    'id': 'p$n',
    'profissao': 'Eletricista',
    'descricao': 'Tomada',
    'modo': 'local',
    'bairro': 'Centro',
    'situacao': situacao,
    'criado_em': '2026-12-24T10:00:00Z',
    'visita_centavos': 4000,
    'servico_centavos': 6000,
  },
  'mensagens': [],
  'nao_lidas': 0,
};

/// Suporte de mentira: falha [falhas] vezes (o app ainda entrando na conta).
class _Suporte implements CanalSuporte {
  int falhas = 0;
  final modos = <String>[];

  @override
  Future<CasoSuporte?> meuCaso(String modo) async {
    modos.add(modo);
    if (falhas-- > 0) throw ErroSemConexao();
    return const CasoSuporte(
      id: 'c1',
      encerrado: false,
      mensagens: [
        MensagemSuporte(id: 1, de: 'time', texto: 'Já resolvi', autor: 'Lia'),
      ],
    );
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  BordaAnimada.girar = false;
  ToqueChamado.ativo = false;
  setUp(() {
    tentativasAviso = 1;
    intervaloAviso = Duration.zero;
    conversas.restaurar();
    conversasProfissional.restaurar();
  });
  tearDown(() => guardaModo = GuardaModoMemoria());

  // #87: aviso de mensagem (cliente) abre a conversa do pedido.
  testWidgets('aviso do cliente abre a conversa', (t) async {
    guardaModo = GuardaModoMemoria()..modo = ModoApp.cliente;
    conversas.conversas.first.idPedido = 'p1';
    await _app(t, const HomeClientePage());
    await t.runAsync(
      () => abrirAviso({'tela': 'chat', 'pedido': 'p1', 'modo': 'cliente'}),
    );
    await t.pumpAndSettle();
    expect(find.byType(ChatPage), findsOneWidget);
    // Tocar de novo com o chat na frente não abre outro.
    await t.runAsync(
      () => abrirAviso({'tela': 'chat', 'pedido': 'p1', 'modo': 'cliente'}),
    );
    await t.pumpAndSettle();
    expect(find.byType(ChatPage), findsOneWidget);
  });

  // Aviso de um pedido que não está nas conversas: fica onde está.
  testWidgets('pedido sem conversa não abre nada', (t) async {
    guardaModo = GuardaModoMemoria()..modo = ModoApp.cliente;
    await _app(t, const HomeClientePage());
    await t.runAsync(
      () => abrirAviso({'tela': 'pedido', 'pedido': 'nada', 'modo': 'cliente'}),
    );
    await t.pumpAndSettle();
    expect(find.byType(ChatPage), findsNothing);
    expect(find.byType(HomeClientePage), findsOneWidget);
  });

  // Aviso do profissional com o app no modo cliente: troca de modo e abre
  // o chat dele.
  testWidgets('aviso do outro modo troca de modo', (t) async {
    profissional.demo();
    guardaModo = GuardaModoMemoria()..modo = ModoApp.cliente;
    conversasProfissional.conversas.first.idPedido = 'p2';
    await _app(t, const HomeClientePage());
    await t.runAsync(
      () =>
          abrirAviso({'tela': 'chat', 'pedido': 'p2', 'modo': 'profissional'}),
    );
    await t.pumpAndSettle();
    expect(find.byType(ChatProfissionalPage), findsOneWidget);
    expect(await guardaModo.ler(), ModoApp.profissional);
    // Embaixo do chat fica a Home do profissional.
    Navigator.of(t.element(find.byType(ChatProfissionalPage))).pop();
    await t.pumpAndSettle();
    expect(find.byType(HomeProfissionalPage), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('RN-305: não foi escolhido: abre o Início do profissional', (
    t,
  ) async {
    profissional.demo();
    guardaModo = GuardaModoMemoria()..modo = ModoApp.cliente;
    await _app(t, const HomeClientePage());
    await t.runAsync(
      () => abrirAviso({
        'tela': 'inicio',
        'pedido': 'p1',
        'modo': 'profissional',
      }),
    );
    await t.pumpAndSettle();
    expect(find.byType(HomeProfissionalPage), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  // O chamado não passa por aqui (o app abre online, RN-336).
  testWidgets('aviso de chamado não abre conversa', (t) async {
    guardaModo = GuardaModoMemoria()..modo = ModoApp.cliente;
    await _app(t, const HomeClientePage());
    await t.runAsync(() => abrirAviso({'tela': 'chamado', 'pedido': 'p1'}));
    await t.pumpAndSettle();
    expect(find.byType(ChatPage), findsNothing);
  });

  group('#116: cada aviso na tela dele', () {
    setUp(() {
      Exemplos.ligados = false;
      pedidos.limpar();
      conversas.limpar();
      guardaModo = GuardaModoMemoria()..modo = ModoApp.cliente;
    });
    tearDown(() {
      Exemplos.ligados = true;
      canalSuporte = null;
      pedidos.restaurar();
      conversas.restaurar();
    });

    Future<void> tocar(WidgetTester t, Map<String, String> d) async {
      await t.runAsync(() => abrirAviso(d));
      // O acompanhamento tem relógio e animação: não assenta nunca.
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    for (final situacao in ['a_caminho', 'chegou', 'aguardando_confirmacao']) {
      testWidgets('RN-165/RN-172: $situacao abre o acompanhamento', (t) async {
        await _app(t, const SizedBox());
        aplicarConversas([_conversa(situacao)]);
        final aviso = {'tela': 'pedido', 'pedido': 'p1', 'modo': 'cliente'};
        await tocar(t, aviso);
        expect(find.byType(PedidoAndamentoPage), findsOneWidget);
        expect(find.byType(ChatPage), findsNothing);
        await tocar(t, aviso);
        expect(
          find.byType(PedidoAndamentoPage, skipOffstage: false),
          findsOneWidget,
          reason: 'tocar de novo não abre outra por cima',
        );
        await t.pumpWidget(const SizedBox());
      });
    }

    testWidgets('com dois pedidos, abre o do aviso', (t) async {
      await _app(t, const SizedBox());
      aplicarConversas([_conversa('a_caminho'), _conversa('em_servico', n: 2)]);
      for (final p in ['p1', 'p2', 'p1']) {
        await tocar(t, {'tela': 'pedido', 'pedido': p, 'modo': 'cliente'});
        expect(conversas.numeroDoPedido(pedidos.andamento!), p);
      }
      expect(
        find.byType(PedidoAndamentoPage, skipOffstage: false),
        findsOneWidget,
      );
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('mensagem de outra pessoa abre com um chat na frente', (
      t,
    ) async {
      await _app(t, const SizedBox());
      aplicarConversas([
        _conversa('negociando'),
        _conversa('negociando', n: 2),
      ]);
      await tocar(t, {'tela': 'chat', 'pedido': 'p1', 'modo': 'cliente'});
      expect(conversas.vendo?.idPedido, 'p1');
      await tocar(t, {'tela': 'chat', 'pedido': 'p2', 'modo': 'cliente'});
      expect(conversas.vendo?.idPedido, 'p2');
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('#225: resposta do suporte abre o chat do suporte', (t) async {
      tentativasAviso = 2;
      final s = _Suporte()..falhas = 1;
      canalSuporte = s;
      await _app(t, const SizedBox());
      await tocar(t, {'tela': 'suporte', 'caso': 'c1', 'modo': 'cliente'});
      expect(find.byType(ChatSuportePage), findsOneWidget);
      expect(find.text('Já resolvi'), findsOneWidget);
      expect(s.modos.toSet(), {'cliente'});
      await tocar(t, {'tela': 'suporte', 'caso': 'c1', 'modo': 'cliente'});
      expect(find.byType(ChatSuportePage, skipOffstage: false), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });
  });
}
