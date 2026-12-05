import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/escolha_cliente.dart';
import 'package:tatu/data/pedido_servidor.dart';
import 'package:tatu/data/servico_profissional.dart';
import 'package:tatu/features/cliente/chamar/encontrado_page.dart';
import 'package:tatu/features/cliente/chamar/procurando_page.dart';
import 'package:tatu/features/cliente/chamar/som_encontrado.dart';
import 'package:tatu/features/profissional/chamado/novo_chamado_page.dart';

/// Fase 3b nas telas: quem aceitou no servidor aparece no "Profissional
/// encontrado" e o chamado do servidor não mostra dado inventado.
Future<void> _abrir(WidgetTester t, Widget tela) async {
  t.view.physicalSize = const Size(1179, 2556); // 393×852
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: tela));
}

void main() {
  SomEncontrado.ativo = false;
  setUp(escolhaCliente.limpar);
  tearDown(() => ladoClienteEncontrado = null);

  testWidgets('mostra quem aceitou; "Ver outro" volta a buscar', (t) async {
    ladoClienteEncontrado = profissionalDoServidor(const {
      'id': 'p1',
      'nome': 'Carla Souza',
      'genero': 'mulher',
      'sobre': '',
      'especialidades': ['Vazamentos'],
      'distancia_km': 2.5,
      'servicos': 0,
      'nota': null,
    });
    await _abrir(
      t,
      const EncontradoPage(servico: 'Encanador', endereco: 'Rua A, 1'),
    );
    expect(find.text('Encontramos uma encanadora'), findsOneWidget);
    expect(find.text('Carla Souza'), findsOneWidget);
    expect(find.text('11 min'), findsOneWidget);
    expect(find.textContaining('Novo'), findsWidgets);

    await t.tap(find.text('Ver outro'));
    await t.pumpAndSettle();
    await t.tap(find.text('Ver outro profissional'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    // Sem fila pronta no servidor: volta a procurar.
    expect(find.byType(ProcurandoPage), findsOneWidget);
    expect(find.text('Carlos Pereira'), findsNothing);
    expect(ladoClienteEncontrado, isNull);
    // Sai da busca para não deixar relógios rodando.
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('chamado do servidor: sem estimativa nem endereço', (t) async {
    final c = ChamadoNovo.deRecado(
      chamadoDoServidor(const {
        'pedido': 'ped1',
        'profissao': 'Encanador',
        'descricao': 'Pia vazando',
        'modo': 'local',
        'bairro': 'Centro',
        'distancia_km': 1.0,
        'cliente': 'Ana',
        'cliente_pedidos': 0,
        'cliente_nota': null,
      }),
    );
    await _abrir(t, NovoChamadoPage(chamado: c, idRemoto: 'ped1'));
    expect(find.text('Endereço depois do valor'), findsOneWidget);
    expect(find.textContaining('Estimativa'), findsNothing);
    expect(find.textContaining('Vila Mariana'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });
}
