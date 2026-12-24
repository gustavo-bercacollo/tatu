import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conexao.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/data/regiao.dart';
import 'package:tatu/features/profissional/home/home_profissional_page.dart';
import 'package:tatu/main.dart';
import 'package:tatu/shared/widgets/chat.dart';
import 'package:tatu/shared/widgets/faixa_conexao.dart';
import 'package:tatu/shared/widgets/perto_de_voce.dart';

const _topo = 'Sem internet. Verifique sua conexão.';

/// Issue #166: faixa no topo de todas as telas e Homes sem internet.
void main() {
  tearDown(() {
    Conexao.provar = null;
    Conexao.intervalo = const Duration(seconds: 5);
    conexao.definir(false);
  });

  test('uma falha só vira "sem internet" se o servidor não responde', () async {
    var responde = true;
    Conexao.provar = () async => responde;
    Conexao.intervalo = const Duration(milliseconds: 10);
    conexao.falhou();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(conexao.semInternet, isFalse);

    responde = false;
    conexao.falhou();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(conexao.semInternet, isTrue);

    // Voltou: descobre sozinho.
    var voltou = false;
    conexao.quandoVoltar().then((_) => voltou = true).ignore();
    responde = true;
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(conexao.semInternet, isFalse);
    expect(voltou, isTrue);
  });

  test('o login conta se o servidor respondeu', () async {
    var rede = false;
    var codigo = 200;
    final l = LoginEmailSupabase(
      cliente: MockClient((_) async {
        if (!rede) throw http.ClientException('sem rede');
        return http.Response('{}', codigo);
      }),
    );
    await expectLater(
      l.chamarPublica('perto_de_mim'),
      throwsA(isA<ErroLogin>()),
    );
    expect(conexao.semInternet, isTrue);
    expect(await l.responde(), isFalse);
    rede = true;
    codigo = 503;
    expect(await l.responde(), isFalse);
    expect(conexao.semInternet, isTrue);
    // Recusado também é resposta.
    codigo = 401;
    expect(await l.responde(), isTrue);
    expect(conexao.semInternet, isFalse);
  });

  Future<void> abrir(WidgetTester t, Widget tela) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: 40);
    addTearDown(t.view.reset);
    await t.pumpWidget(TatuApp(inicio: tela));
    await t.pump(const Duration(milliseconds: 300));
  }

  testWidgets('aparece em qualquer tela, fecha e volta só na próxima', (
    t,
  ) async {
    await abrir(
      t,
      Scaffold(
        body: SafeArea(
          child: Builder(
            builder: (c) => TextButton(
              onPressed: () => Navigator.of(c).push(
                MaterialPageRoute<void>(
                  builder: (_) => const Scaffold(body: Text('Outra')),
                ),
              ),
              child: const Text('Ir'),
            ),
          ),
        ),
      ),
    );
    expect(find.text(_topo), findsNothing);
    final antes = t.getTopLeft(find.text('Ir')).dy;

    conexao.definir(true);
    await t.pumpAndSettle();
    expect(find.text(_topo), findsOneWidget);
    // Empurra a tela, sem cobrir nem deixar um vão.
    final faixa = t.getSize(find.byType(AnimatedSize).first).height;
    expect(faixa, greaterThan(40));
    expect(t.getTopLeft(find.text('Ir')).dy, closeTo(antes - 40 + faixa, 1));

    await t.tap(find.text('Ir'));
    await t.pumpAndSettle();
    expect(find.text('Outra'), findsOneWidget);
    expect(find.text(_topo), findsOneWidget);

    await t.tap(find.byIcon(TablerIcons.x));
    await t.pumpAndSettle();
    expect(find.text(_topo), findsNothing);
    expect(conexao.semInternet, isTrue);

    conexao
      ..definir(false)
      ..definir(true);
    await t.pumpAndSettle();
    expect(find.text(_topo), findsOneWidget);
    Brightness? icones() => SystemChrome.latestStyle?.statusBarIconBrightness;
    expect(icones(), Brightness.light);
    conexao.definir(false);
    await t.pumpAndSettle();
    expect(find.text(_topo), findsNothing);
    // A hora do celular volta a ser preta no fundo branco.
    expect(icones(), Brightness.dark);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('na conversa fica só a faixa dela', (t) async {
    conexao.definir(true);
    final naConversa = ValueNotifier(true);
    await t.pumpWidget(
      MaterialApp(
        home: ComFaixaConexao(
          child: ValueListenableBuilder(
            valueListenable: naConversa,
            builder: (_, v, _) =>
                Scaffold(body: v ? const FaixaSemInternet() : const SizedBox()),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text(_topo), findsNothing);
    naConversa.value = false;
    await t.pumpAndSettle();
    expect(find.text(_topo), findsOneWidget);
  });

  testWidgets('Home do cliente não mostra quem estava perto', (t) async {
    regiao.ativosForcados = 3;
    addTearDown(regiao.restaurar);
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                CartaoAgoraPerto(),
                QuemAtende(servico: 'Encanador'),
                CartaoOnlineDistancia(),
                QuemAtende(servico: 'Designer gráfico', distancia: true),
              ],
            ),
          ),
        ),
      ),
    );
    final aviso = find.textContaining('aparecem aqui quando ela voltar');
    expect(aviso, findsNothing);
    conexao.definir(true);
    await t.pump();
    expect(aviso, findsNWidgets(4));
    expect(find.textContaining('3 profissionais'), findsNothing);
    conexao.definir(false);
    await t.pump();
    expect(aviso, findsNothing);
  });

  testWidgets('Home do profissional diz por que não fica online', (t) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    profissional.demo();
    addTearDown(profissional.restaurar);
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const HomeProfissionalPage()),
    );
    BotaoOnline botao() => t.widget(find.byType(BotaoOnline).first);
    bool ligado() => t
        .widget<FilledButton>(
          find.descendant(
            of: find.byWidget(botao()),
            matching: find.byWidgetPredicate((w) => w is FilledButton),
          ),
        )
        .enabled;
    expect(ligado(), isTrue);
    conexao.definir(true);
    await t.pump();
    expect(
      find.text('Para ficar online, conecte-se à internet.'),
      findsOneWidget,
    );
    expect(ligado(), isFalse);

    profissional.online = true;
    conexao
      ..definir(false)
      ..definir(true);
    await t.pump();
    expect(
      find.text('Sem internet. Os chamados chegam quando ela voltar.'),
      findsOneWidget,
    );
    expect(ligado(), isTrue, reason: 'ficar offline vai para a fila (#169)');
    profissional.online = false;
    await t.pumpWidget(const SizedBox());
  });
}
