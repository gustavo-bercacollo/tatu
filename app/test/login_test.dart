import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/features/cliente/chamar/cadastro_chamar_sheet.dart';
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

  /// CPF que a pessoa já tem no servidor.
  String? cpf;

  /// Erro que as funções do banco devolvem (ex.: 'cpf_em_uso').
  String? erroFuncao;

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
    // #199: a consulta do CPF na Receita (sandbox: sempre bate).
    if (caminho.endsWith('/functions/v1/verificar-identidade')) {
      return http.Response(
        jsonEncode({'situacao': 'aprovado', 'nome': 'Ana Martins'}),
        200,
      );
    }
    if (caminho.contains('/rpc/')) {
      if (erroFuncao != null) {
        return http.Response(jsonEncode({'message': erroFuncao}), 400);
      }
      return http.Response('', 204);
    }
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
            'cpf': cpf,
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

  // A fonte do app (a dos testes é mais larga e estoura os campos).
  setUpAll(() async {
    final f = FontLoader('Inter');
    for (final p in ['400', '500', '600', '700']) {
      f.addFont(rootBundle.load('assets/fonts/Inter-$p.ttf'));
    }
    await f.load();
  });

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

  test('função do banco: erro vira mensagem em português', () async {
    await real.confirmar('ana@teste.invalid', '123456');
    await real.chamarFuncao('excluir_minha_conta');
    expect(
      servidor.pedidos.last.url.path,
      endsWith('/rpc/excluir_minha_conta'),
    );
    servidor.erroFuncao = 'cpf_em_uso';
    await expectLater(
      real.chamarFuncao('salvar_meus_dados', {'p_cpf': '52998224725'}),
      throwsA(
        isA<ErroLogin>().having(
          (e) => e.mensagem,
          'mensagem',
          'Este CPF já tem uma conta. Entre com o e-mail dela.',
        ),
      ),
    );
  });

  test('sem sessão, a função do banco pede para entrar', () async {
    await expectLater(
      real.chamarFuncao('excluir_minha_conta'),
      throwsA(isA<ErroLogin>()),
    );
    expect(servidor.pedidos, isEmpty);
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
      t.view.physicalSize = const Size(430, 932);
      t.view.devicePixelRatio = 1;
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

    Future<bool?> chamar(WidgetTester t) async {
      bool? criou;
      await abrir(
        t,
        Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () async =>
                  criou = await cadastrarParaChamar(c, 'Encanador'),
              child: const Text('Chamar'),
            ),
          ),
        ),
      );
      await t.tap(find.text('Chamar'));
      await t.pumpAndSettle();
      // RN-274, Fase 1: e-mail no lugar do celular.
      expect(find.text('Seu e-mail'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'ana@teste.invalid');
      await t.pump();
      await t.tap(find.text('Enviar código por e-mail'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), '123456');
      await t.pump();
      await t.tap(find.text('Confirmar'));
      await t.pumpAndSettle();
      return criou;
    }

    testWidgets('1º Chamar: e-mail, código e CPF no servidor', (t) async {
      await chamar(t);
      expect(conta.pessoaId, 'p1');
      expect(find.text('Quase lá'), findsOneWidget);
      final campos = find.byType(TextField);
      await t.enterText(campos.at(0), '52998224725');
      await t.enterText(campos.at(1), '14031992');
      await t.pump();
      await t.tap(find.text('Chamar encanador'));
      await t.pumpAndSettle();
      final funcao = servidor.pedidos.last;
      expect(funcao.url.path, endsWith('/rpc/salvar_meus_dados'));
      expect(jsonDecode(funcao.body), {
        'p_nome': 'Ana Martins', // #199: o nome vem da Receita.
        'p_cpf': '52998224725',
        'p_nascimento': '1992-03-14',
      });
      expect(conta.cpf, '52998224725');
      expect(find.text('Quase lá'), findsNothing);
    });

    testWidgets('1º Chamar: CPF de outra conta mostra o aviso', (t) async {
      servidor.erroFuncao = 'cpf_em_uso';
      await chamar(t);
      final campos = find.byType(TextField);
      await t.enterText(campos.at(0), '52998224725');
      await t.enterText(campos.at(1), '14031992');
      await t.pump();
      await t.tap(find.text('Chamar encanador'));
      await t.pumpAndSettle();
      expect(
        find.text('Este CPF já tem uma conta. Entre com o e-mail dela.'),
        findsOneWidget,
      );
      expect(find.text('Quase lá'), findsOneWidget);
    });

    testWidgets('1º Chamar: quem já tem CPF só entra', (t) async {
      servidor.cpf = '52998224725';
      final criou = await chamar(t);
      expect(criou, isTrue);
      expect(find.text('Quase lá'), findsNothing);
    });

    // Conta nova que entrou pelo "Entrar": já logada, mas sem CPF (o
    // servidor recusaria o pedido). O Chamar pede só o "Quase lá".
    Future<bool?> completar(WidgetTester t) async {
      bool? ok;
      await abrir(
        t,
        Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () async =>
                  ok = await completarCadastroParaChamar(c, 'Encanador'),
              child: const Text('Chamar'),
            ),
          ),
        ),
      );
      await t.tap(find.text('Chamar'));
      await t.pumpAndSettle();
      return ok;
    }

    testWidgets('logada sem CPF: o Chamar pede o CPF', (t) async {
      // Entrou pelo "Entrar" (sessão de verdade), sem passar pelos dados.
      await t.runAsync(() => login.confirmar('ana@teste.invalid', '123456'));
      conta.entrouPeloServidor(const PessoaServidor(id: 'p1'));
      await completar(t);
      expect(find.text('Seu e-mail'), findsNothing);
      expect(find.text('Quase lá'), findsOneWidget);
      final campos = find.byType(TextField);
      await t.enterText(campos.at(0), '52998224725');
      await t.enterText(campos.at(1), '14031992');
      await t.pump();
      await t.tap(find.text('Chamar encanador'));
      await t.pumpAndSettle();
      final caminhos = servidor.pedidos.map((p) => p.url.path).toList();
      // #199: confere na Receita antes de guardar.
      expect(
        caminhos.indexWhere((p) => p.endsWith('/verificar-identidade')),
        lessThan(
          caminhos.lastIndexWhere((p) => p.endsWith('/rpc/salvar_meus_dados')),
        ),
      );
      expect(caminhos.last, endsWith('/rpc/salvar_meus_dados'));
      expect(conta.cpf, '52998224725');
      expect(find.text('Quase lá'), findsNothing);
    });

    testWidgets('logada com CPF: o Chamar segue direto', (t) async {
      conta.entrouPeloServidor(
        const PessoaServidor(id: 'p1', cpf: '52998224725'),
      );
      final ok = await completar(t);
      expect(ok, isTrue);
      expect(find.text('Quase lá'), findsNothing);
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
