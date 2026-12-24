import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/limites_uso.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/sugestao_email.dart';
import 'package:tatu/data/troca_email.dart';
import 'package:tatu/features/cliente/conta/dados_conta_page.dart';
import 'package:tatu/features/cliente/conta/trocar_email_sheet.dart';
import 'package:tatu/shared/widgets/cadastro_scaffold.dart';
import 'package:tatu/shared/widgets/caixas_codigo.dart';
import 'package:tatu/shared/widgets/esqueleto.dart' show Brilho;
import 'package:tatu/shared/widgets/tatu_field.dart';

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
    TrocaDeEmail.encerrar();
  });
  tearDown(() {
    login = antes;
    Brilho.animar = false;
    conta.restaurar();
  });

  final continuar = find.widgetWithText(FilledButton, 'Continuar');

  Future<void> tocarContinuar(WidgetTester t) async {
    await t.tap(continuar);
    await t.pumpAndSettle();
  }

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
    await tocarContinuar(t);
  }

  /// O e-mail para onde o código foi, no pop-up (atrás fica a linha da conta).
  Finder noPopUp(String texto) =>
      find.descendant(of: find.byType(BottomSheet), matching: find.text(texto));

  /// Fecha o aviso do topo.
  Future<void> avisoSome(WidgetTester t) async {
    await t.pump(const Duration(seconds: 4));
    await t.pumpAndSettle();
  }

  Future<void> digitar(WidgetTester t, String codigo) async {
    await t.enterText(find.byType(TextField), codigo);
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
  }

  testWidgets('Pede o código do atual e o do novo; só aí muda', (t) async {
    await abrir(t);
    expect(find.text('Confirme que é você'), findsOneWidget);
    expect(noPopUp('ana@email.com'), findsOneWidget);
    expect(supabase.caixa, ['ana@email.com']); // o do novo ainda não saiu
    await digitar(t, '111111');
    expect(supabase.caixa, ['ana@email.com', 'nova@email.com']);
    expect(find.text('Confirme o novo e-mail'), findsOneWidget);
    expect(noPopUp('nova@email.com'), findsOneWidget);
    expect(conta.email, 'ana@email.com');
    expect(supabase.email, 'ana@email.com');

    await digitar(t, '222221');
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('nova@email.com'), findsOneWidget);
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
    expect(noPopUp('ana@email.com'), findsOneWidget);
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
    await t.pumpAndSettle();
    expect(
      find.text('O código venceu. Toque em Continuar para receber outro.'),
      findsOneWidget,
    );
    expect(find.byType(SnackBar), findsNothing);
    expect(find.widgetWithText(TextField, 'nova@email.com'), findsOneWidget);
    await tocarContinuar(t);
    expect(supabase.envios, 2);
    expect(find.text('Confirme que é você'), findsOneWidget);
  });

  testWidgets('Voltou no meio: continua de onde parou, sem outro envio', (
    t,
  ) async {
    await abrir(t);
    await digitar(t, '111111');
    await t.binding.handlePopRoute(); // "voltar" do Android
    await t.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'nova@email.com'), findsOneWidget);
    await tocarContinuar(t);
    expect(supabase.envios, 1);
    // O lápis também volta.
    await t.tap(find.bySemanticsLabel('Trocar e-mail'));
    await t.pumpAndSettle();
    await tocarContinuar(t);
    expect(supabase.envios, 1);
    expect(find.text('Confirme o novo e-mail'), findsOneWidget);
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
    expect(find.widgetWithText(TextField, 'nova@email.com'), findsOneWidget);
    expect(t.widget<TatuField>(find.byType(TatuField)).comErro, isTrue);
    expect(find.byType(SnackBar), findsNothing);
    // Pode tentar de novo.
    supabase.falha = null;
    await tocarContinuar(t);
    expect(supabase.envios, 1);
    expect(find.text('Confirme que é você'), findsOneWidget);
  });

  testWidgets('4ª troca em 30 dias: diz quando dá, sem gastar códigos (#368)', (
    t,
  ) async {
    supabase
      ..falha = 429
      ..corpoFalha =
          '{"msg":"muitas_trocas_email 2027-01-22T15:00:00.123456+00:00"}';
    await abrir(t);
    // Mais vezes que o limite de códigos do aparelho.
    for (var i = 0; i < 4; i++) {
      await tocarContinuar(t);
      expect(find.text('Qual é o novo e-mail?'), findsOneWidget);
      expect(
        find.text(
          'Você já trocou de e-mail 3 vezes. Tente de novo em 22 de janeiro.',
        ),
        findsOneWidget,
      );
    }
    expect(t.widget<TatuField>(find.byType(TatuField)).comErro, isFalse);
    expect(limitesUso.codigoLiberadoEm('ana@email.com'), isNull);
    expect(supabase.caixa, isEmpty);
    expect(conta.email, 'ana@email.com');
  });

  testWidgets('O mesmo e-mail não envia código', (t) async {
    await abrir(t, 'ANA@email.com');
    expect(find.text('Este já é o seu e-mail.'), findsOneWidget);
    expect(supabase.envios, 0);
    // Some ao digitar.
    await t.enterText(find.byType(TextField), 'ana2@email.com');
    await t.pump();
    expect(find.text('Este já é o seu e-mail.'), findsNothing);
    await t.pump(const Duration(seconds: 1));
  });

  Future<void> soAbrir(WidgetTester t) async {
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const DadosContaPage()),
    );
    await t.tap(find.text('ana@email.com'));
    await t.pumpAndSettle();
  }

  testWidgets('Abre vazio, com foco; "Continuar" acende ao digitar', (t) async {
    await soAbrir(t);
    expect(find.text('Qual é o novo e-mail?'), findsOneWidget);
    expect(t.widget<TextField>(find.byType(TextField)).controller!.text, '');
    expect(t.testTextInput.isVisible, isTrue);
    expect(t.widget<FilledButton>(continuar).onPressed, isNull);
    await t.enterText(find.byType(TextField), 'a');
    await t.pump();
    expect(t.widget<FilledButton>(continuar).onPressed, isNotNull);
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('Incompleto: diz o quê, sem chamar o servidor', (t) async {
    await abrir(t, 'ana.martins');
    expect(
      find.text('Confira o e-mail. Exemplo: nome@email.com'),
      findsOneWidget,
    );
    expect(supabase.envios, 0);
    expect(t.testTextInput.isVisible, isTrue);
  });

  test('Sugestão: só domínio conhecido escrito errado', () {
    for (final (errado, certo) in [
      ('ana@gmailcom', 'ana@gmail.com'),
      ('ana@gmial.com', 'ana@gmail.com'),
      ('ana@gmail.con', 'ana@gmail.com'),
      ('ana@hotmial.com', 'ana@hotmail.com'),
      ('ana@yahoocom.br', 'ana@yahoo.com.br'),
      ('Ana.M@Gmai.com', 'Ana.M@gmail.com'),
    ]) {
      expect(sugestaoDeEmail(errado), certo, reason: errado);
    }
    for (final e in [
      'ana@gmail.com',
      'ana@yahoo.com.br',
      'ana@email.com',
      'ana@mail.com',
      'ana@empresa.com.br',
      'ana@sol.eng.br',
      'ana',
      'ana@',
      '@gmailcom',
      'a@b@gmailcom',
    ]) {
      expect(sugestaoDeEmail(e), isNull, reason: e);
    }
  });

  final sugestao = find.textContaining('Você quis dizer', findRichText: true);

  testWidgets('"gmailcom": sugere ao parar de digitar; tocar corrige', (
    t,
  ) async {
    await soAbrir(t);
    await t.enterText(find.byType(TextField), 'nova@gmailcom');
    await t.pump(const Duration(milliseconds: 700));
    expect(sugestao, findsNothing);
    await t.pump(const Duration(milliseconds: 200));
    expect(
      find.text('Você quis dizer nova@gmail.com?', findRichText: true),
      findsOneWidget,
    );
    // Sem o ponto não segue, nem tocando de novo.
    await tocarContinuar(t);
    await tocarContinuar(t);
    expect(supabase.envios, 0);
    await t.tap(sugestao);
    await t.pump();
    expect(sugestao, findsNothing);
    expect(find.widgetWithText(TextField, 'nova@gmail.com'), findsOneWidget);
    await tocarContinuar(t);
    expect(supabase.novo, 'nova@gmail.com');
  });

  testWidgets('"gmial.com": sugere ao tocar; tocar de novo segue', (t) async {
    await abrir(t, 'nova@gmial.com');
    expect(sugestao, findsOneWidget);
    expect(supabase.envios, 0);
    await tocarContinuar(t);
    expect(supabase.novo, 'nova@gmial.com');
  });

  testWidgets('O teclado não fecha do 1º ao 3º passo, com o movimento', (
    t,
  ) async {
    Brilho.animar = true;
    await soAbrir(t);
    await t.enterText(find.byType(TextField), 'nova@email.com');
    await t.pump(const Duration(milliseconds: 100));
    t.testTextInput.log.clear();
    await t.tap(continuar);
    Future<void> passa(int ms) async {
      for (var i = 0; i < ms; i += 40) {
        await t.pump(const Duration(milliseconds: 40));
        expect(t.testTextInput.isVisible, isTrue);
        expect(t.testTextInput.hasAnyClients, isTrue);
      }
    }

    await passa(400);
    expect(find.byType(TextField), findsOneWidget);
    await t.enterText(find.byType(TextField), '111111');
    await passa(1200);
    expect(find.text('Confirme o novo e-mail'), findsOneWidget);
    expect(find.text('Confirme que é você'), findsNothing);
    expect(
      t.testTextInput.log.where((c) => c.method == 'TextInput.hide'),
      isEmpty,
    );
    await t.enterText(find.byType(TextField), '222221');
    await t.pump();
    await t.pump(const Duration(milliseconds: 700));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(BottomSheet), findsNothing);
    expect(t.testTextInput.isVisible, isFalse);
    expect(conta.email, 'nova@email.com');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('Tocar fora fecha só no 1º passo; arrastar fecha sempre', (
    t,
  ) async {
    Future<void> fora() async {
      await t.tapAt(const Offset(200, 40));
      await t.pumpAndSettle();
    }

    await abrir(t);
    await fora();
    expect(find.text('Confirme que é você'), findsOneWidget);
    await digitar(t, '111111');
    await fora();
    expect(find.text('Confirme o novo e-mail'), findsOneWidget);
    await t.drag(
      find.bySemanticsLabel('Arrastar para fechar'),
      const Offset(0, 500),
      warnIfMissed: false, // a alça pega o toque numa área maior
    );
    await t.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);

    // Abriu de novo com a troca valendo: vem escrito e segue de onde parou.
    await t.tap(find.text('ana@email.com'));
    await t.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'nova@email.com'), findsOneWidget);
    await fora();
    expect(find.byType(BottomSheet), findsNothing);
    await t.tap(find.text('ana@email.com'));
    await t.pumpAndSettle();
    await tocarContinuar(t);
    expect(find.text('Confirme o novo e-mail'), findsOneWidget);
    expect(supabase.envios, 1);
    await digitar(t, '222221');
    expect(conta.email, 'nova@email.com');
    await avisoSome(t);
  });

  testWidgets('Outro e-mail depois de voltar: recomeça do atual', (t) async {
    await abrir(t);
    await digitar(t, '111111');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'outra@email.com');
    await tocarContinuar(t);
    expect(find.text('Confirme que é você'), findsOneWidget);
    expect(supabase.envios, 2);
    expect(supabase.novo, 'outra@email.com');
  });

  testWidgets('Foi ao app de e-mail e voltou: mesmo passo e pílula', (t) async {
    final m = t.binding.defaultBinaryMessenger;
    m.setMockMethodCallHandler(
      SystemChannels.platform,
      (c) async => switch (c.method) {
        'Clipboard.hasStrings' => {'value': true},
        'Clipboard.getData' => {'text': 'Seu código: 111111'},
        _ => null,
      },
    );
    addTearDown(
      () => m.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await abrir(t);
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await t.pumpAndSettle();
    expect(find.text('Confirme que é você'), findsOneWidget);
    await t.tap(find.text('Colar código'));
    await t.pumpAndSettle();
    expect(find.text('Confirme o novo e-mail'), findsOneWidget);
  });

  testWidgets('Reenvio com erro: a linha diz e tenta de novo', (t) async {
    await abrir(t);
    await t.pump(const Duration(seconds: 61));
    supabase.falha = 500;
    await t.tap(find.textContaining('reenvie o código', findRichText: true));
    await t.pumpAndSettle();
    expect(
      find.text(
        'Não deu para enviar o código. Tentar de novo',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('Quem trocou e saiu consegue pedir código para entrar', (
    t,
  ) async {
    await abrir(t);
    await digitar(t, '111111');
    // Voltar e seguir não conta outro envio.
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await tocarContinuar(t);
    await digitar(t, '222221');
    expect(limitesUso.enviarCodigo('nova@email.com'), isTrue);
    await avisoSome(t);
  });

  testWidgets('Conta sem e-mail: 2 traços, um código, devolve o e-mail', (
    t,
  ) async {
    conta.cadastrou(celular: '(11) 98888-7777');
    expect(conta.email, isNull);
    String? devolveu = 'nada';
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: Builder(
          builder: (c) => Scaffold(
            body: TextButton(
              onPressed: () async => devolveu = await pedirEmail(c),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();
    expect(find.text('Qual é o seu e-mail?'), findsOneWidget);
    expect(t.widget<BarraPassos>(find.byType(BarraPassos)).total, 2);
    await t.tapAt(const Offset(200, 40));
    await t.pumpAndSettle();
    expect(devolveu, isNull);

    supabase.email = 'sem@email.com';
    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'nova@email.com');
    await t.pump();
    await tocarContinuar(t);
    expect(find.text('Confirme o e-mail'), findsOneWidget);
    expect(find.text('Enviamos um código para'), findsOneWidget);
    supabase.codigos.remove('sem@email.com'); // não há atual para conferir
    await digitar(t, '222221');
    expect(devolveu, 'nova@email.com');
    expect(conta.email, 'nova@email.com');
  });

  testWidgets('360 × 640, letra 130% e teclado: nada corta', (t) async {
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: 24);
    t.view.viewInsets = const FakeViewPadding(bottom: 270);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        builder: (c, filho) => MediaQuery(
          data: MediaQuery.of(c)
              .copyWith(textScaler: const TextScaler.linear(1.3)),
          child: filho!,
        ),
        home: const DadosContaPage(),
      ),
    );
    await t.tap(find.text('ana@email.com'));
    await t.pumpAndSettle();
    void acimaDoTeclado(Finder f) {
      expect(t.getRect(f).bottom, lessThanOrEqualTo(370));
      expect(t.getRect(f).top, greaterThanOrEqualTo(24));
    }

    acimaDoTeclado(continuar);
    await t.enterText(
      find.byType(TextField),
      'maria.aparecida.dos.santos.oliveira@gmailcom',
    );
    await t.pump(const Duration(seconds: 1));
    expect(sugestao, findsOneWidget);
    acimaDoTeclado(continuar);
    await t.tap(sugestao);
    await t.pump();
    await tocarContinuar(t);
    acimaDoTeclado(find.byType(CaixasCodigo));
    await digitar(t, '111111');
    acimaDoTeclado(find.byType(CaixasCodigo));
    for (var i = 0; i < 5; i++) {
      limitesUso.codigoErrado('maria.aparecida.dos.santos.oliveira@gmail.com');
    }
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await tocarContinuar(t);
    expect(find.text('Muitas tentativas erradas'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
