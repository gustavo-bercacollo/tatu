import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/aviso_limite_chat.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/limite_chat.dart';
import 'package:tatu/data/limites.dart';
import 'package:tatu/data/perfil.dart';
import 'package:tatu/features/cliente/home_page.dart';

/// Issue #154 · RN-347: o app bloqueia ANTES de enviar.
void main() {
  setUp(() {
    avisoLimiteChat.limpar();
    limiteChat.restaurar();
  });
  tearDown(avisoLimiteChat.limpar);

  group('mensagens', () {
    test('a 21ª em 60 s é barrada, com o cartão e a hora de liberar', () {
      final inicio = DateTime(2026, 12, 11, 10);
      withClock(Clock.fixed(inicio), () {
        for (var i = 0; i < 20; i++) {
          expect(limiteChat.podeEnviarMensagem('p1'), isTrue);
        }
        expect(limiteChat.podeEnviarMensagem('p1'), isFalse);
        expect(
          avisoLimiteChat.texto,
          'Muitas mensagens seguidas. Espere alguns segundos para mandar a '
          'próxima.',
        );
        expect(avisoLimiteChat.travado, isTrue);
        expect(avisoLimiteChat.ate, inicio.add(const Duration(seconds: 60)));
      });
    });

    test('libera quando a mais antiga completa 60 s; conversas separadas', () {
      final inicio = DateTime(2026, 12, 11, 10);
      withClock(Clock.fixed(inicio), () {
        for (var i = 0; i < 20; i++) {
          limiteChat.podeEnviarMensagem('p1');
        }
        expect(limiteChat.podeEnviarMensagem('p1'), isFalse);
        // Outra conversa não é afetada.
        expect(limiteChat.podeEnviarMensagem('p2'), isTrue);
      });
      withClock(
        Clock.fixed(inicio.add(const Duration(seconds: 61))),
        () => expect(limiteChat.podeEnviarMensagem('p1'), isTrue),
      );
    });

    test('o número vem da configuração do servidor (RN-247)', () {
      Limites.aplicarDoServidor({'limite_mensagens_minuto': 3});
      expect(limiteChat.podeEnviarMensagem('p1'), isTrue);
      expect(limiteChat.podeEnviarMensagem('p1'), isTrue);
      expect(limiteChat.podeEnviarMensagem('p1'), isTrue);
      expect(limiteChat.podeEnviarMensagem('p1'), isFalse);
    });
  });

  group('arquivos', () {
    test('o 11º em 10 min não sobe e o texto continua livre', () {
      // 13:00 UTC = 10:00 em Brasília.
      final inicio = DateTime.utc(2026, 12, 11, 13);
      withClock(Clock.fixed(inicio), () {
        for (var i = 0; i < 10; i++) {
          expect(limiteChat.podeEnviarArquivo('p1'), isTrue);
        }
        expect(limiteChat.podeEnviarArquivo('p1'), isFalse);
        expect(
          avisoLimiteChat.texto,
          'Muitos arquivos seguidos. Tente de novo às 10:10.',
        );
        // O enviar de texto não trava.
        expect(avisoLimiteChat.travado, isFalse);
      });
    });

    test('o 101º do pedido não sobe', () {
      Limites.arquivosPor10Min = 1000;
      for (var i = 0; i < 100; i++) {
        expect(limiteChat.podeEnviarArquivo('p1'), isTrue);
      }
      expect(limiteChat.podeEnviarArquivo('p1'), isFalse);
      expect(
        avisoLimiteChat.texto,
        'Este chat chegou ao limite de 100 arquivos.',
      );
    });
  });

  testWidgets('Chat: a mensagem barrada não entra, o texto fica e libera '
      'sozinho', (t) async {
    conversas.restaurar();
    perfil.restaurar();
    Limites.mensagensPorMinuto = 2;
    t.view.physicalSize = const Size(1179, 2556);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const HomeClientePage()),
    );
    await t.tap(find.text('Mensagens'));
    await t.pumpAndSettle();
    await t.tap(find.text('Luiza Souza'));
    await t.pumpAndSettle();
    final c = conversas.conversas.firstWhere((c) => c.nome == 'Luiza Souza');

    Future<void> mandar(String s) async {
      await t.enterText(find.byType(TextField), s);
      await t.testTextInput.receiveAction(TextInputAction.send);
      await t.pump();
    }

    await mandar('Um');
    await mandar('Dois');
    final antes = c.mensagens.length;
    await mandar('Três');
    await t.pump();
    // Não entrou na conversa; o texto ficou no campo; cartão amarelo.
    expect(c.mensagens.length, antes);
    expect(c.mensagens.any((m) => m.texto == 'Três'), isFalse);
    expect(
      t.widget<TextField>(find.byType(TextField)).controller!.text,
      'Três',
    );
    expect(find.textContaining('Muitas mensagens seguidas'), findsOneWidget);
    expect(avisoLimiteChat.travado, isTrue);
    expect(find.text('Não enviada · Tentar de novo'), findsNothing);
    // Passaram 60 s: o cartão some e o botão volta sozinhos.
    await t.pump(const Duration(seconds: 61));
    await t.pump();
    expect(avisoLimiteChat.travado, isFalse);
    expect(find.textContaining('Muitas mensagens seguidas'), findsNothing);
    await mandar('Três');
    expect(c.mensagens.any((m) => m.texto == 'Três'), isTrue);
  });
}
