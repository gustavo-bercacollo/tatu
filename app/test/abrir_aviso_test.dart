import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/conversas_profissional.dart';
import 'package:tatu/data/modo_app.dart';
import 'package:tatu/data/profissional.dart';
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

  // O chamado não passa por aqui (o app abre online, RN-336).
  testWidgets('aviso de chamado não abre conversa', (t) async {
    guardaModo = GuardaModoMemoria()..modo = ModoApp.cliente;
    await _app(t, const HomeClientePage());
    await t.runAsync(() => abrirAviso({'tela': 'chamado', 'pedido': 'p1'}));
    await t.pumpAndSettle();
    expect(find.byType(ChatPage), findsNothing);
  });
}
