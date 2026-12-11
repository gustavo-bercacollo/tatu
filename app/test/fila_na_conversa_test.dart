import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/conversas_profissional.dart';
import 'package:tatu/data/guardado/fila_mensagens.dart';
import 'package:tatu/data/pedido_servidor.dart' show pedidoEmConversa;
import 'package:tatu/features/profissional/chamado/chat_profissional_page.dart';

/// Issue #119 (RN-355): a mensagem que ainda está na fila (sem internet)
/// mostra "Enviando…" nos dois lados e volta para a conversa ao reabrir.
void main() {
  setUp(() {
    FilaMensagens.intervalo = const Duration(days: 1);
    filaMensagens.esquecer();
    conversas.restaurar();
    conversasProfissional.restaurar();
  });
  tearDown(() {
    filaMensagens.esquecer();
    conversas.definirSemInternet(false);
    pedidoEmConversa = null;
    FilaMensagens.intervalo = const Duration(seconds: 5);
  });

  group('regras', () {
    test('o que falta na conversa', () {
      expect(faltamNaConversa(['a', 'b'], ['a']), ['b']);
      expect(faltamNaConversa(['a', 'a'], ['a']), ['a']);
      expect(faltamNaConversa(['a'], []), ['a']);
      expect(faltamNaConversa([], ['a']), isEmpty);
    });

    test('só as minhas do fim ficam "Enviando…"', () {
      final msgs = [
        ('ok', true),
        ('Oi', false),
        ('ok', true),
        ('já vou', true),
      ];
      expect(enviandoNoFim(msgs, ['ok', 'já vou']), {2, 3});
      // A minha "ok" antes da mensagem da outra pessoa já foi.
      expect(enviandoNoFim(msgs, ['ok']), {2});
      expect(enviandoNoFim(msgs, []), isEmpty);
    });
  });

  test('cliente: reabriu o app e a mensagem da fila volta à conversa', () {
    final luiza = conversas.conversas.first..idPedido = 'ped1';
    final antes = luiza.mensagens.length;
    // Estava na fila (guardada), mas a conversa veio nova do servidor.
    filaMensagens.esperar(pedido: 'ped1', texto: 'Já chego', chave: 'k1');
    conversas.mostrarFila();
    expect(luiza.mensagens.length, antes + 1);
    expect(luiza.mensagens.last.texto, 'Já chego');
    expect(luiza.mensagens.last.minha, isTrue);
    expect(luiza.mensagens.last.envio, EnvioMensagem.enviando);
    // Não repete.
    conversas.mostrarFila();
    expect(luiza.mensagens.length, antes + 1);
  });

  test('cliente: enviada neste aparelho não aparece duas vezes', () {
    final luiza = conversas.conversas.first..idPedido = 'ped1';
    conversas.enviar(luiza, MensagemChat(texto: 'Já chego', minha: true));
    final antes = luiza.mensagens.length;
    filaMensagens.esperar(pedido: 'ped1', texto: 'Já chego', chave: 'k1');
    conversas.mostrarFila();
    expect(luiza.mensagens.length, antes);
    expect(luiza.mensagens.last.envio, EnvioMensagem.enviando);
  });

  test('profissional: reabriu o app e a mensagem da fila volta', () {
    final c = conversasProfissional.conversas.firstWhere(
      (c) => c.aoVivo == null,
    );
    c
      ..idPedido = 'ped2'
      ..historico = [('Pode vir hoje?', false)];
    filaMensagens.esperar(pedido: 'ped2', texto: 'Chego às 15h', chave: 'k2');
    conversasProfissional.mostrarFila();
    expect(c.historico!.last, ('Chego às 15h', true));
    conversasProfissional.mostrarFila();
    expect(c.historico!.length, 2);
  });

  testWidgets('profissional: balão da fila mostra "Enviando…"', (t) async {
    t.view.physicalSize = const Size(1179, 2556);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    pedidoEmConversa = 'ped3';
    final c = conversasProfissional.conversas.first;
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: ChatProfissionalPage(
          chamado: c.chamado,
          mensagens: const [('Oi, tudo bem?', false), ('Chego às 15h', true)],
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Enviando…'), findsNothing);
    filaMensagens.esperar(pedido: 'ped3', texto: 'Chego às 15h', chave: 'k3');
    await t.pump();
    expect(find.text('Enviando…', skipOffstage: false), findsOneWidget);
    // Saiu da fila: o aviso some.
    filaMensagens.esquecer();
    await t.pump();
    expect(find.text('Enviando…', skipOffstage: false), findsNothing);
  });
}
