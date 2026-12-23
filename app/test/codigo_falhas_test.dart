import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/limites_uso.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/features/entrada/codigo_page.dart';

/// #319: o que não é código errado, os 5 erros (RN-02, RN-345, tela L2) e o
/// código que o servidor já aceitou.
void main() {
  const email = 'ana@teste.invalid';
  late Login antes;

  /// Resposta do `verify` (nulo = sem internet) e da leitura da conta.
  int? verify;
  late int pessoas;
  late int conferidos;
  late int confirmou;

  setUp(() {
    verify = 200;
    pessoas = 200;
    conferidos = 0;
    confirmou = 0;
    antes = login;
    conta.limpar();
    login = LoginEmailSupabase(
      guarda: GuardaMemoria(),
      ativo: true,
      cliente: MockClient((r) async {
        if (r.url.path.endsWith('/verify')) {
          conferidos++;
          if (verify == null) throw http.ClientException('sem internet');
          return http.Response(
            jsonEncode({'access_token': 'a', 'refresh_token': 'r'}),
            verify!,
          );
        }
        if (r.url.path.endsWith('/pessoas')) {
          return http.Response(
            jsonEncode([
              {'id': 'p1', 'email': email},
            ]),
            pessoas,
          );
        }
        return http.Response('{}', 404);
      }),
    );
  });

  tearDown(() {
    login = antes;
    conta.restaurar();
  });

  Future<void> abrir(WidgetTester t) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: CodigoPage.email(
          key: UniqueKey(),
          destino: email,
          entrarNoServidor: true,
          onConfirmado: (_) => confirmou++,
        ),
      ),
    );
    await t.pump();
  }

  Future<void> digitar(WidgetTester t, String codigo) async {
    await t.enterText(find.byType(TextField), codigo);
    await t.pumpAndSettle();
    // Errado: tremida e as caixas limpam sozinhas.
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(milliseconds: 200));
    await t.pumpAndSettle();
  }

  void numerosNaTela(String codigo) {
    for (final n in codigo.split('')) {
      expect(find.text(n), findsOneWidget);
    }
  }

  group('login: cada falha é uma coisa', () {
    for (final s in [500, 502, 503]) {
      test('$s é falha do servidor, não código errado', () async {
        verify = s;
        await expectLater(
          login.confirmar(email, '482135'),
          throwsA(isA<ErroServidor>()),
        );
      });
    }
    test('sem resposta é falta de internet', () async {
      verify = null;
      await expectLater(
        login.confirmar(email, '482135'),
        throwsA(isA<ErroSemConexao>()),
      );
    });
    test('4xx é código errado; 429 continua como limite', () async {
      verify = 403;
      await expectLater(
        login.confirmar(email, '482135'),
        throwsA(isA<ErroCodigo>()),
      );
      verify = 429;
      await expectLater(
        login.confirmar(email, '482135'),
        throwsA(isA<ErroLimite>()),
      );
    });
  });

  for (final (nome, resposta, texto) in [
    ('sem internet', null, 'Sem conexão.'),
    ('servidor fora do ar', 503, 'Não deu para entrar.'),
  ]) {
    testWidgets('$nome: números ficam, "Tentar de novo" e sem contar erro', (
      t,
    ) async {
      verify = resposta;
      await abrir(t);
      await digitar(t, '482135');
      // Mais de 5 vezes: não pode bloquear.
      for (var i = 0; i < 6; i++) {
        expect(find.textContaining(texto), findsOneWidget);
        expect(find.textContaining('Código errado'), findsNothing);
        numerosNaTela('482135');
        await t.tapOnText(find.textRange.ofSubstring('Tentar de novo'));
        await t.pumpAndSettle();
      }
      expect(find.text('Muitas tentativas erradas'), findsNothing);
      expect(limitesUso.codigoBloqueadoAte(email), isNull);

      verify = 200;
      await t.tapOnText(find.textRange.ofSubstring('Tentar de novo'));
      await t.pumpAndSettle();
      expect(confirmou, 1);
    });
  }

  testWidgets('código aceito e falha depois: não confere de novo', (t) async {
    pessoas = 500;
    await abrir(t);
    await digitar(t, '482135');
    expect(find.textContaining('Não deu para entrar.'), findsOneWidget);
    expect(conferidos, 1);
    expect(confirmou, 0);

    // O servidor recusaria o mesmo código na 2ª vez.
    verify = 403;
    await t.tapOnText(find.textRange.ofSubstring('Tentar de novo'));
    await t.pumpAndSettle();
    expect(find.textContaining('Não deu para entrar.'), findsOneWidget);

    pessoas = 200;
    await t.tapOnText(find.textRange.ofSubstring('Tentar de novo'));
    await t.pumpAndSettle();
    expect(confirmou, 1);
    expect(conferidos, 1);
  });

  testWidgets('5 códigos errados bloqueiam por 15 minutos', (t) async {
    verify = 403;
    await abrir(t);
    for (var i = 0; i < 4; i++) {
      await digitar(t, '482715');
      expect(find.text('Muitas tentativas erradas'), findsNothing);
    }
    await digitar(t, '482715');
    expect(find.text('Muitas tentativas erradas'), findsOneWidget);
    expect(
      find.textContaining(RegExp(r'tente de novo às \d\d:\d\d\. Pedir outro')),
      findsOneWidget,
    );
    expect(t.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    expect(find.text('Colar código'), findsNothing);
    expect(conferidos, 5);
    numerosNaTela('482715'); // apagados, na tela

    // Sair e abrir de novo não libera antes.
    await t.pump(const Duration(minutes: 14));
    await abrir(t);
    expect(find.text('Muitas tentativas erradas'), findsOneWidget);

    await t.pump(const Duration(minutes: 1, seconds: 1));
    await t.pump();
    expect(find.text('Muitas tentativas erradas'), findsNothing);
    verify = 200;
    await digitar(t, '482135');
    expect(confirmou, 1);
  });

  testWidgets('acertar antes do 5º erro zera a contagem', (t) async {
    verify = 403;
    await abrir(t);
    for (var i = 0; i < 4; i++) {
      await digitar(t, '482715');
    }
    verify = 200;
    await digitar(t, '482135');
    expect(confirmou, 1);

    verify = 403;
    await abrir(t);
    await digitar(t, '482715');
    expect(find.text('Muitas tentativas erradas'), findsNothing);
  });

  test('a contagem é por e-mail, sem diferença de maiúsculas', () {
    for (var i = 0; i < 5; i++) {
      limitesUso.codigoErrado(i.isEven ? email : ' ANA@teste.invalid ');
    }
    expect(limitesUso.codigoBloqueadoAte(email), isNotNull);
    expect(limitesUso.codigoBloqueadoAte('bia@teste.invalid'), isNull);
  });
}
