// RN-343: a cliente reabre o app (ou toca num aviso) com um pedido aberto:
// esperando a escolha, buscando ou pausado (RN-308).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/duas_telas/lado_cliente.dart';
import 'package:tatu/data/duas_telas/ponte.dart';
import 'package:tatu/data/encontrados.dart';
import 'package:tatu/data/escolha_cliente.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/modo_app.dart';
import 'package:tatu/data/pedido_servidor.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/features/cliente/chamar/encontrado_page.dart';
import 'package:tatu/features/cliente/chamar/procurando_page.dart';
import 'package:tatu/features/cliente/chamar/retomar_pedido.dart';
import 'package:tatu/features/cliente/chamar/som_encontrado.dart';
import 'package:tatu/features/cliente/chamar/tempo_acabou_page.dart';
import 'package:tatu/features/entrada/abrir_aviso.dart';
import 'package:tatu/shared/widgets/ponto_buscando.dart';

/// Servidor falso: responde só o pedido aberto.
class _Servidor implements Login {
  Object? aberto;
  final nomes = <String>[];

  @override
  bool get ativo => true;

  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async {
    nomes.add(nome);
    return switch (nome) {
      'meu_pedido_buscando' => aberto,
      'acompanhar_pedido' => aberto,
      _ => null,
    };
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

/// Um "Início" de mentira com a faixa do topo.
class _Inicio extends StatelessWidget {
  const _Inicio();

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: SafeArea(child: Column(children: [FaixaEscolha(), Text('Início')])),
  );
}

const _carla = {
  'id': 'p1',
  'nome': 'Carla Souza',
  'genero': 'mulher',
  'sobre': '',
  'especialidades': <String>[],
  'distancia_km': 2.5,
  'servicos': 0,
  'nota': null,
};

PedidoAberto _aberto(
  SituacaoAberto s, {
  Duration? restante,
  int trocas = 0,
  String id = 'ped1',
}) => PedidoAberto(
  id: id,
  recado: 'retomado-$id',
  situacao: s,
  servico: 'Eletricista',
  descricao: 'Tomada da sala soltando faísca',
  endereco: 'Rua A, 10',
  distancia: false,
  trocas: trocas,
  restante: restante,
  encontrado: s == SituacaoAberto.escolhendo
      ? profissionalDoServidor(_carla)
      : null,
  liberado: s == SituacaoAberto.pausado ? 'Luiza Lima' : '',
  liberadoFeminino: true,
);

void main() {
  SomEncontrado.ativo = false;
  PontoBuscando.pulsar = false;

  setUp(() {
    pedidos.restaurar();
    pedidos.buscas.clear();
    reiniciarFila();
    escolhaCliente.limpar();
    ladoCliente.restaurar();
    ProcurandoPage.aceitaEm = null;
  });

  tearDown(() {
    escolhaCliente.limpar();
    ladoClienteEncontrado = null;
    escolhaRestanteServidor = null;
    ponte = null;
    ProcurandoPage.aceitaEm = const Duration(seconds: 8);
  });

  Future<NavigatorState> app(WidgetTester t) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        navigatorKey: chaveNavegacao,
        home: const _Inicio(),
      ),
    );
    return chaveNavegacao.currentState!;
  }

  testWidgets('esperando a escolha: "Encontramos" com o relógio do servidor', (
    t,
  ) async {
    final nav = await app(t);
    mostrarPedidoAberto(
      nav,
      _aberto(SituacaoAberto.escolhendo, restante: const Duration(seconds: 95)),
    );
    await t.pumpAndSettle();
    expect(find.byType(EncontradoPage), findsOneWidget);
    expect(find.text('Encontramos uma eletricista'), findsOneWidget);
    expect(find.text('Carla Souza'), findsWidgets);
    // O relógio segue de onde estava no servidor (1:35), sem recomeçar.
    expect(find.text('1:35'), findsOneWidget);
    expect(ladoCliente.idChamado, 'retomado-ped1');
    // O X volta ao Início com a faixa preta (RN-307).
    await t.tap(find.bySemanticsLabel('Fechar'));
    await t.pumpAndSettle();
    expect(find.text('Encontramos a Carla'), findsOneWidget);
    expect(find.textContaining('Escolha em 1:3'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('buscando: fica no Início com a faixa "Procurando" (C13e)', (
    t,
  ) async {
    final nav = await app(t);
    mostrarPedidoAberto(nav, _aberto(SituacaoAberto.buscando));
    await t.pumpAndSettle();
    expect(find.text('Início'), findsOneWidget);
    expect(find.text('Procurando eletricista'), findsOneWidget);
    expect(find.text('Avisamos quando alguém aceitar'), findsOneWidget);
    expect(find.text('Ver'), findsOneWidget);
    // "Ver" abre a tela da busca (RN-311).
    await t.tap(find.text('Ver'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(ProcurandoPage), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('pausado: "O tempo para escolher acabou" (C13c, RN-308)', (
    t,
  ) async {
    final nav = await app(t);
    mostrarPedidoAberto(nav, _aberto(SituacaoAberto.pausado, trocas: 1));
    await t.pumpAndSettle();
    expect(find.text('O tempo para escolher acabou'), findsOneWidget);
    expect(
      find.text(
        'A Luiza foi liberada para outros chamados.\n'
        'Seu pedido está pausado.',
      ),
      findsOneWidget,
    );
    expect(find.text('Pausado'), findsOneWidget);
    expect(find.text('Buscar de novo'), findsOneWidget);
    expect(find.text('Cancelar pedido'), findsOneWidget);
    // Voltar: a faixa laranja do Início (C13d).
    await t.tap(find.bySemanticsLabel('Voltar'));
    await t.pumpAndSettle();
    expect(find.text('Pedido pausado'), findsOneWidget);
    expect(
      find.text('Eletricista · o tempo para escolher acabou'),
      findsOneWidget,
    );
  });

  testWidgets('o mesmo pedido não abre duas vezes seguidas', (t) async {
    final nav = await app(t);
    final a = _aberto(SituacaoAberto.pausado, id: 'ped2');
    mostrarPedidoAberto(nav, a);
    mostrarPedidoAberto(nav, a);
    await t.pumpAndSettle();
    expect(find.byType(TempoAcabouPage), findsOneWidget);
  });

  // RN-343: tocar em "[nome] aceitou seu pedido" abre "Encontramos…".
  testWidgets('aviso do pedido sem conversa abre a tela da busca', (t) async {
    final original = login;
    final servidor = _Servidor()
      ..aberto = {
        'situacao': 'aguardando_cliente',
        'pedido': 'ped7',
        'profissao': 'Encanador',
        'descricao': 'Pia vazando',
        'modo': 'local',
        'rua': 'Rua B, 2',
        'trocas': 0,
        'aceito_em': '2026-12-09T10:00:00Z',
        'restante_escolha': 120,
        'profissional': _carla,
      };
    login = servidor;
    PonteServidor.intervaloCliente = const Duration(hours: 1);
    final p = PonteServidor(ouvirProfissional: false);
    ponte = p;
    guardaModo = GuardaModoMemoria()..modo = ModoApp.cliente;
    tentativasAviso = 1;
    intervaloAviso = Duration.zero;
    addTearDown(() {
      p.fechar();
      login = original;
      guardaModo = GuardaModoMemoria();
    });
    await app(t);
    await t.runAsync(
      () => abrirAviso({'tela': 'pedido', 'pedido': 'ped7', 'modo': 'cliente'}),
    );
    await t.pumpAndSettle();
    expect(find.byType(EncontradoPage), findsOneWidget);
    expect(find.text('2:00'), findsOneWidget);
    expect(servidor.nomes, contains('meu_pedido_buscando'));
    // Tocar de novo com a tela na frente não abre outra.
    await t.runAsync(
      () => abrirAviso({'tela': 'pedido', 'pedido': 'ped7', 'modo': 'cliente'}),
    );
    await t.pumpAndSettle();
    expect(find.byType(EncontradoPage), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
