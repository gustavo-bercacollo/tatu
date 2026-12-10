// RN-306 a RN-309: o cliente fecha "Encontramos…" e o relógio continua.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/duas_telas/lado_cliente.dart';
import 'package:tatu/data/duas_telas/ponte.dart';
import 'package:tatu/data/encontrados.dart';
import 'package:tatu/data/escolha_cliente.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/prazos.dart';
import 'package:tatu/features/cliente/chamar/encontrado_page.dart';
import 'package:tatu/features/cliente/chamar/procurando_page.dart';
import 'package:tatu/features/cliente/chamar/som_encontrado.dart';
import 'package:tatu/features/cliente/chamar/tempo_acabou_page.dart';

/// Um "Início" de mentira: a faixa e um botão que abre "Encontramos…".
class _Inicio extends StatelessWidget {
  const _Inicio({this.trocas = 0});

  final int trocas;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          const FaixaEscolha(),
          TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => EncontradoPage(
                  servico: 'Encanador',
                  endereco: 'Rua A, 1',
                  descricao: 'Vazamento na pia',
                  trocas: trocas,
                ),
              ),
            ),
            child: const Text('abrir'),
          ),
        ],
      ),
    ),
  );
}

void main() {
  SomEncontrado.ativo = false;

  setUp(() {
    pedidos.restaurar();
    reiniciarFila();
    escolhaCliente.limpar();
    ladoCliente.restaurar();
    ProcurandoPage.aceitaEm = null;
  });

  tearDown(() {
    escolhaCliente.limpar();
    ponte = null;
    ProcurandoPage.aceitaEm = const Duration(seconds: 8);
  });

  Future<void> inicio(WidgetTester t, {int trocas = 0}) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: _Inicio(trocas: trocas),
      ),
    );
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    expect(find.text('Encontramos uma encanadora'), findsOneWidget);
  }

  testWidgets('RN-306/RN-307: o X só fecha; a faixa reabre no mesmo tempo', (
    t,
  ) async {
    await inicio(t);
    await t.pump(const Duration(seconds: 19));
    await t.tap(find.bySemanticsLabel('Fechar'));
    await t.pumpAndSettle();
    // Não cancelou nem trocou.
    expect(escolhaCliente.escolhendo, isTrue);
    expect(escolhaCliente.pedido!.nome, 'Luiza Souza');
    expect(find.text('Encontramos a Luiza'), findsOneWidget);
    expect(find.textContaining('Escolha em 2:4'), findsOneWidget);
    final antes = escolhaCliente.restante;
    await t.pump(const Duration(seconds: 1));
    expect(escolhaCliente.restante, lessThan(antes));

    await t.tap(find.bySemanticsLabel(RegExp('Encontramos a Luiza')));
    await t.pumpAndSettle();
    expect(find.text('Luiza Souza'), findsOneWidget);
    // O relógio seguiu de onde estava (não voltou para 3:00).
    expect(find.text('3:00'), findsNothing);
    expect(find.textContaining(RegExp(r'^2:[34]\d$')), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Fechar'));
    await t.pumpAndSettle();
  });

  testWidgets('RN-308: o tempo acaba com a tela fechada: faixa laranja', (
    t,
  ) async {
    final (daqui, _) = PonteMemoria.par();
    ponte = daqui;
    ladoCliente.idChamado = '4';
    await inicio(t);
    await t.tap(find.bySemanticsLabel('Fechar'));
    await t.pumpAndSettle();
    await t.pump(Prazos.escolhaCliente);
    await t.pump();
    expect(escolhaCliente.tempoAcabou, isTrue);
    // RN-305/RN-308: o profissional é liberado (sem contar troca).
    expect(daqui.enviados, [
      {'tipo': 'tempo_acabou', 'id': '4'},
    ]);
    expect(find.text('Pedido pausado'), findsOneWidget);
    expect(
      find.text('Encanador · o tempo para escolher acabou'),
      findsOneWidget,
    );

    await t.tap(find.bySemanticsLabel(RegExp('Pedido pausado')));
    await t.pumpAndSettle();
    expect(find.text('O tempo para escolher acabou'), findsOneWidget);
    expect(
      find.text(
        'A Luiza foi liberada para outros chamados.\n'
        'Seu pedido está pausado.',
      ),
      findsOneWidget,
    );
    expect(find.text('Vazamento na pia'), findsOneWidget);
    expect(find.text('Pausado'), findsOneWidget);
    expect(
      find.text('Buscar de novo conta como 1 das 3 trocas do pedido.'),
      findsOneWidget,
    );
    // Voltar mantém o pedido pausado (a faixa continua).
    await t.tap(find.bySemanticsLabel('Voltar'));
    await t.pumpAndSettle();
    expect(find.text('Pedido pausado'), findsOneWidget);
  });

  testWidgets('RN-309: "Buscar de novo" conta uma troca e chama outro', (
    t,
  ) async {
    ProcurandoPage.aceitaEm = const Duration(seconds: 2);
    await inicio(t, trocas: 1);
    await t.pump(Prazos.escolhaCliente);
    await t.pumpAndSettle();
    expect(find.text('O tempo para escolher acabou'), findsOneWidget);
    await t.tap(find.text('Buscar de novo'));
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    expect(find.text('Carlos Pereira'), findsOneWidget);
    expect(escolhaCliente.pedido!.trocas, 2);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('RN-309: sem trocas, só "Cancelar pedido" (grátis)', (t) async {
    await inicio(t, trocas: 3);
    await t.pump(Prazos.escolhaCliente);
    await t.pumpAndSettle();
    expect(find.text('Buscar de novo'), findsNothing);
    await t.tap(find.text('Cancelar pedido'));
    await t.pump();
    expect(find.text('Pedido cancelado'), findsOneWidget);
    expect(find.text('Nada foi cobrado.'), findsOneWidget);
    expect(escolhaCliente.pedido, isNull);
    expect(find.text('Pedido pausado'), findsNothing);
    await t.pump(const Duration(seconds: 4));
    await t.pumpAndSettle();
  });

  testWidgets('aceitar limpa a escolha (sem faixa depois)', (t) async {
    await inicio(t);
    await t.tap(find.text('Aceitar Luiza'));
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    expect(escolhaCliente.pedido, isNull);
  });
}
