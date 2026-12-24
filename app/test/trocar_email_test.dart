import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/limites_uso.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/features/cliente/conta/dados_conta_page.dart';

/// O Supabase com "Secure email change": um código para o e-mail atual e,
/// quando ele é conferido, outro para o novo; só com os dois o e-mail muda.
/// Pedir de novo troca os dois códigos e recomeça.
class _Supabase {
  String email = 'ana@email.com';
  String? novo;
  final codigos = <String, String>{};
  final logouts = <String>[];

  /// Para quem os e-mails saíram, na ordem.
  final caixa = <String>[];
  var vencida = false;
  var envios = 0;
  int? falha;
  String corpoFalha = '{}';

  late final cliente = MockClient((r) async {
    final caminho = r.url.path;
    if (caminho.endsWith('/token')) return _sessao('acesso-1', 'renova-1');
    if (caminho.endsWith('/logout')) {
      logouts.add('${r.headers['Authorization']} ${r.url.query}');
      return http.Response('', 204);
    }
    if (falha != null) return http.Response(corpoFalha, falha!);
    if (caminho.endsWith('/user')) {
      expectSync(r.method, 'PUT');
      expectSync(r.headers['Authorization'], 'Bearer acesso-1');
      novo = (jsonDecode(r.body) as Map)['email'] as String;
      envios++;
      codigos
        ..clear()
        ..[email] = '11111$envios'
        ..[novo!] = '22222$envios';
      caixa.add(email);
      return http.Response('{}', 200);
    }
    if (caminho.endsWith('/verify')) {
      final c = jsonDecode(r.body) as Map;
      expectSync(c['type'], 'email_change');
      if (codigos[c['email']] != c['token']) return http.Response('{}', 403);
      codigos.remove(c['email']);
      if (codigos.isNotEmpty) {
        caixa.add(novo!);
        return http.Response('{"code":200}', 200);
      }
      email = novo!;
      return _sessao('acesso-2', 'renova-2');
    }
    if (caminho.endsWith('/rpc/reenviar_codigo_da_troca')) {
      if (vencida) {
        return http.Response('{"code":"P0001","message":"troca_vencida"}', 400);
      }
      caixa.add(novo!);
      return http.Response('', 204);
    }
    return http.Response('{}', 404);
  });

  http.Response _sessao(String a, String r) =>
      http.Response(jsonEncode({'access_token': a, 'refresh_token': r}), 200);
}

void main() {
  late Login antes;
  late _Supabase supabase;
  late GuardaMemoria guarda;

  setUp(() {
    antes = login;
    supabase = _Supabase();
    guarda = GuardaMemoria()..valor = 'renova-0';
    login = LoginEmailSupabase(
      cliente: supabase.cliente,
      guarda: guarda,
      ativo: true,
    );
    limitesUso.restaurar();
    conta.restaurar();
  });
  tearDown(() {
    login = antes;
    conta.restaurar();
  });

  Future<void> abrir(WidgetTester t, [String novo = 'nova@email.com']) async {
    t.view.physicalSize = const Size(1179, 2556);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const DadosContaPage()),
    );
    await t.tap(find.text('ana@email.com'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), novo);
    await t.pump();
    await t.tap(find.text('Enviar código'));
    await t.pumpAndSettle();
  }

  Future<void> digitar(WidgetTester t, String codigo) async {
    await t.enterText(find.byType(TextField), codigo);
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
  }

  testWidgets('Pede o código do atual e o do novo; só aí muda', (t) async {
    await abrir(t);
    expect(find.text('ana@email.com'), findsOneWidget);
    expect(supabase.caixa, ['ana@email.com']); // o do novo ainda não saiu
    await digitar(t, '111111');
    expect(supabase.caixa, ['ana@email.com', 'nova@email.com']);
    expect(find.text('Digite o código'), findsOneWidget);
    expect(find.text('nova@email.com'), findsOneWidget);
    expect(conta.email, 'ana@email.com');
    expect(supabase.email, 'ana@email.com');

    await digitar(t, '222221');
    expect(find.text('Dados da conta'), findsOneWidget);
    expect(find.text('E-mail atualizado'), findsOneWidget);
    expect(conta.email, 'nova@email.com');
    expect(supabase.email, 'nova@email.com');
    // Fica com a sessão nova e encerra só a antiga deste aparelho.
    expect(guarda.valor, 'renova-2');
    expect(supabase.logouts, ['Bearer acesso-1 scope=local']);
    await t.pump(const Duration(seconds: 4));
    await t.pumpAndSettle();
  });

  testWidgets('Código qualquer não passa', (t) async {
    await abrir(t);
    await t.enterText(find.byType(TextField), '123456');
    await t.pump(const Duration(milliseconds: 100));
    expect(
      find.textContaining('Código errado', findRichText: true),
      findsOneWidget,
    );
    await t.pump(const Duration(seconds: 2));
    expect(find.text('ana@email.com'), findsOneWidget);
    expect(conta.email, 'ana@email.com');
  });

  testWidgets('Reenviar no 2º passo: manda de novo só o do novo', (t) async {
    await abrir(t);
    await digitar(t, '111111');
    await t.pump(const Duration(seconds: 61));
    await t.pump();
    await t.tap(find.textContaining('reenvie o código', findRichText: true));
    await t.pump();
    expect(supabase.envios, 1);
    expect(supabase.caixa.last, 'nova@email.com');
    expect(supabase.caixa.length, 3);
    await digitar(t, '222221');
    expect(conta.email, 'nova@email.com');
    await t.pump(const Duration(seconds: 4));
    await t.pumpAndSettle();
  });

  testWidgets('Venceu no 2º passo: avisa e recomeça do atual', (t) async {
    await abrir(t);
    await digitar(t, '111111');
    supabase.vencida = true;
    await t.pump(const Duration(seconds: 61));
    await t.pump();
    await t.tap(find.textContaining('reenvie o código', findRichText: true));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('O código venceu. Volte e peça outro.'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Voltar'));
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 5)); // a barra some
    await t.pumpAndSettle();
    await t.tap(find.text('Enviar código'));
    await t.pumpAndSettle();
    expect(supabase.envios, 2);
    expect(find.text('ana@email.com'), findsOneWidget);
  });

  testWidgets('Voltou no meio: continua de onde parou, sem outro envio', (
    t,
  ) async {
    await abrir(t);
    await digitar(t, '111111');
    await t.tap(find.bySemanticsLabel('Voltar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Enviar código'));
    await t.pumpAndSettle();
    expect(supabase.envios, 1);
    await digitar(t, '222221');
    expect(conta.email, 'nova@email.com');
    await t.pump(const Duration(seconds: 4));
    await t.pumpAndSettle();
  });

  testWidgets('E-mail de outra conta: avisa e não muda', (t) async {
    supabase
      ..falha = 422
      ..corpoFalha = '{"error_code":"email_exists"}';
    await abrir(t);
    expect(find.text('Este e-mail já é de outra conta.'), findsOneWidget);
    expect(find.text('Seu e-mail'), findsOneWidget);
    // Pode tentar de novo.
    supabase.falha = null;
    await t.pump(const Duration(seconds: 5)); // a barra some
    await t.pumpAndSettle();
    await t.tap(find.text('Enviar código'));
    await t.pumpAndSettle();
    expect(supabase.envios, 1);
    expect(find.text('Digite o código'), findsOneWidget);
  });

  testWidgets('O mesmo e-mail não envia código', (t) async {
    await abrir(t, 'ANA@email.com');
    expect(find.text('Seu e-mail'), findsOneWidget);
    expect(supabase.envios, 0);
  });
}
