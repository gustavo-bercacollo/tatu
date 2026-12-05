import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/features/entrada/celular_page.dart';
import 'package:tatu/features/entrada/codigo_page.dart';
import 'package:tatu/features/entrada/dados_cliente_page.dart';
import 'package:tatu/features/entrada/email_page.dart';

/// Servidor falso do Supabase: guarda o que foi pedido.
class _Servidor {
  final pedidos = <http.Request>[];

  /// Nome que a pessoa já tem no servidor (RN-111).
  String? nome;

  /// O token que o banco aceita; outro dá 401.
  String tokenValido = 'acesso-1';
  var renovacoes = 0;

  late final cliente = MockClient((r) async {
    pedidos.add(r);
    final caminho = r.url.path;
    if (caminho.endsWith('/otp')) return http.Response('{}', 200);
    if (caminho.endsWith('/verify')) {
      final corpo = jsonDecode(r.body) as Map;
      if (corpo['token'] != '123456') return http.Response('{}', 403);
      return _sessao('acesso-1', 'renova-1');
    }
    if (caminho.endsWith('/token')) {
      renovacoes++;
      final corpo = jsonDecode(r.body) as Map;
      if (corpo['refresh_token'] == 'vencido') return http.Response('{}', 400);
      tokenValido = 'acesso-2';
      return _sessao('acesso-2', 'renova-2');
    }
    if (caminho.endsWith('/logout')) return http.Response('', 204);
    if (caminho.endsWith('/pessoas')) {
      if (r.headers['Authorization'] != 'Bearer $tokenValido') {
        return http.Response('{}', 401);
      }
      return http.Response(
        jsonEncode([
          {
            'id': 'p1',
            'email': 'ana@teste.invalid',
            'celular': null,
            'nome': nome,
          },
        ]),
        200,
      );
    }
    return http.Response('{}', 404);
  });

  http.Response _sessao(String acesso, String renova) => http.Response(
    jsonEncode({'access_token': acesso, 'refresh_token': renova}),
    200,
  );
}

void main() {
  late _Servidor servidor;
  late GuardaMemoria guarda;
  late LoginEmailSupabase real;

  setUp(() {
    servidor = _Servidor();
    guarda = GuardaMemoria();
    real = LoginEmailSupabase(
      cliente: servidor.cliente,
      guarda: guarda,
      ativo: true,
    );
  });

  test('desligado por padrão: testes aceitam qualquer código', () {
    expect(login.ativo, isFalse);
  });

  test('código certo guarda a sessão no aparelho', () async {
    await real.confirmar('ana@teste.invalid', '123456');
    expect(real.token, 'acesso-1');
    expect(guarda.valor, 'renova-1');
  });

  test('código errado vira mensagem em português', () async {
    await expectLater(
      real.confirmar('ana@teste.invalid', '000000'),
      throwsA(
        isA<ErroLogin>().having(
          (e) => e.mensagem,
          'mensagem',
          'Código errado ou vencido.',
        ),
      ),
    );
    expect(guarda.valor, isNull);
  });

  test('ao abrir o app, volta a sessão guardada', () async {
    guarda.valor = 'renova-1';
    expect(await real.retomar(), isTrue);
    expect(real.token, 'acesso-2');
    expect(guarda.valor, 'renova-2');
    final p = await real.minhaPessoa();
    expect(p?.id, 'p1');
    expect(p?.email, 'ana@teste.invalid');
  });

  test('sem sessão guardada, ninguém logado', () async {
    expect(await real.retomar(), isFalse);
    expect(await real.minhaPessoa(), isNull);
    expect(servidor.pedidos, isEmpty);
  });

  test('sessão vencida é apagada', () async {
    guarda.valor = 'vencido';
    expect(await real.retomar(), isFalse);
    expect(guarda.valor, isNull);
  });

  test('token vencido é renovado uma vez ao ler a conta', () async {
    await real.confirmar('ana@teste.invalid', '123456');
    servidor.tokenValido = 'outro'; // o acesso-1 venceu
    final p = await real.minhaPessoa();
    expect(servidor.renovacoes, 1);
    expect(real.token, 'acesso-2');
    expect(p?.id, 'p1');
  });

  test('sair apaga a sessão e avisa o servidor', () async {
    await real.confirmar('ana@teste.invalid', '123456');
    await real.sair();
    expect(real.token, isNull);
    expect(guarda.valor, isNull);
    expect(servidor.pedidos.last.url.path, endsWith('/logout'));
  });

  test('a conta vem do servidor; o nome só depois do CPF', () {
    conta.limpar();
    addTearDown(conta.restaurar);
    conta.entrouPeloServidor(
      const PessoaServidor(id: 'p1', email: 'ana@teste.invalid'),
    );
    expect(conta.logada, isTrue);
    expect(conta.pessoaId, 'p1');
    expect(conta.nome, isEmpty);
    conta.entrouPeloServidor(
      const PessoaServidor(id: 'p1', nome: 'Ana Maria Martins'),
    );
    expect(conta.nome, 'Ana');
    expect(conta.sobrenome, 'Maria Martins');
    conta.semConta();
    expect(conta.pessoaId, isNull);
  });

  group('telas com o login de verdade', () {
    late Login antes;

    setUp(() {
      antes = login;
      login = real;
      conta.limpar();
    });

    tearDown(() {
      login = antes;
      conta.restaurar();
    });

    Future<void> abrir(WidgetTester t, Widget tela) async {
      t.view.physicalSize = const Size(1179, 2556);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: tela));
    }

    testWidgets('cadastro por e-mail: código real e conta do servidor', (
      t,
    ) async {
      await abrir(t, const EmailPage());
      await t.enterText(find.byType(TextField), 'ana@teste.invalid');
      await t.pump();
      await t.tap(find.text('Continuar'));
      await t.pumpAndSettle();
      expect(servidor.pedidos.single.url.path, endsWith('/otp'));
      expect(find.byType(CodigoPage), findsOneWidget);

      // Código errado: fica na tela, com o aviso.
      await t.enterText(find.byType(TextField), '000000');
      await t.pump();
      await t.tap(find.text('Continuar'));
      await t.pumpAndSettle();
      expect(find.text('Código errado ou vencido.'), findsOneWidget);
      expect(conta.logada, isFalse);
      await t.pump(const Duration(seconds: 5)); // o aviso some
      await t.pumpAndSettle();

      await t.enterText(find.byType(TextField), '123456');
      await t.pump();
      await t.tap(find.text('Continuar'));
      await t.pumpAndSettle();
      expect(conta.logada, isTrue);
      expect(conta.pessoaId, 'p1');
      expect(conta.email, 'ana@teste.invalid');
      // Sem nome ainda: segue para os dados (CPF, RN-111).
      expect(find.byType(DadosClientePage), findsOneWidget);
    });

    testWidgets('celular: sem SMS ainda, pede o e-mail', (t) async {
      await abrir(t, const CelularPage.entrar());
      await t.enterText(find.byType(TextField), '11988887777');
      await t.pump();
      await t.tap(find.text('Continuar'));
      await t.pump();
      expect(find.text('Por enquanto, entre pelo e-mail.'), findsOneWidget);
      expect(find.byType(CodigoPage), findsNothing);
      expect(servidor.pedidos, isEmpty);
    });
  });
}
