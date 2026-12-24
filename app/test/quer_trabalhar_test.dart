import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/catalogo_servicos.dart';
import 'package:tatu/data/conexao.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/data/regiao.dart';
import 'package:tatu/features/cliente/home_page.dart';
import 'package:tatu/features/profissional/cadastro/pix_page.dart';
import 'package:tatu/features/profissional/cadastro/regiao_cadastro_page.dart';
import 'package:tatu/features/profissional/cadastro/selfie_page.dart';
import 'package:tatu/features/profissional/cadastro/servicos_page.dart';
import 'package:tatu/features/profissional/home/home_profissional_page.dart';
import 'package:tatu/features/profissional/servico/frase_pix.dart';
import 'package:tatu/shared/widgets/barrinhas_cadastro.dart';

/// #406 · RN-276 e RN-277: "Quer trabalhar no Tatu?" e as 3 barrinhas.

Future<void> _abrir(
  WidgetTester t,
  Widget tela, {
  Size tamanho = const Size(393, 852),
  double letra = 1,
}) async {
  t.view.physicalSize = tamanho;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: tatuTheme(),
      home: MediaQuery(
        data: MediaQueryData(
          size: tamanho,
          textScaler: TextScaler.linear(letra),
        ),
        child: tela,
      ),
    ),
  );
  await t.pumpAndSettle();
}

/// Abre a tela da região; [ninguem] são as profissões que o servidor
/// confirmou sem ninguém.
Future<void> _regiao(
  WidgetTester t,
  List<String> profissoes, {
  int? atendem,
}) async {
  regiao.atendemForcados = atendem;
  profissional.definirProfissoes([
    for (final p in profissoes) ProfissaoEscolhida(p),
  ]);
  await _abrir(t, const RegiaoCadastroPage());
}

void main() {
  setUpAll(() async {
    final f = FontLoader('Inter');
    for (final p in ['400', '500', '600', '700']) {
      f.addFont(rootBundle.load('assets/fonts/Inter-$p.ttf'));
    }
    await f.load();
    catalogoServicos.segmentos = lerCatalogo(
      File('../docs/catalogo-de-servicos.md').readAsStringSync(),
    );
  });
  setUp(() {
    profissional.restaurar();
    regiao.restaurar();
    pedidos
      ..restaurar()
      ..cancelarAndamento();
  });
  tearDown(() {
    profissional.restaurar();
    regiao.restaurar();
    conta.restaurar();
    conexao.definir(false);
  });

  testWidgets('o link da Home abre os serviços, sem nada marcado', (t) async {
    conta.semConta();
    await _abrir(t, const HomeClientePage());
    await t.ensureVisible(find.text('Quer trabalhar no Tatu?'));
    await t.tap(find.text('Quer trabalhar no Tatu?'));
    await t.pumpAndSettle();
    expect(find.byType(ServicosProfissionalPage), findsOneWidget);
    expect(
      t.widget<FilledButton>(find.byType(FilledButton).last).onPressed,
      isNull,
    );
  });

  testWidgets('T2: ninguém atende a região', (t) async {
    await _regiao(t, ['Encanador'], atendem: 0);
    expect(find.text('Chegue primeiro\nna sua região'), findsOneWidget);
    expect(find.text('Ainda não tem encanador por aqui.'), findsOneWidget);
    expect(find.text('Concorrência zero'), findsOneWidget);
    expect(find.text('Você recebe no Pix'), findsOneWidget);
    expect(find.text('Cadastrar'), findsOneWidget);
    expect(find.textContaining(r'R$'), findsNothing);
  });

  testWidgets('T3: já tem alguém na região', (t) async {
    await _regiao(t, ['Encanador'], atendem: 1);
    expect(find.text('Trabalhe\nperto de casa'), findsOneWidget);
    expect(find.text('Chamados de encanador na sua região.'), findsOneWidget);
    expect(find.text('Você escolhe até onde vai'), findsOneWidget);
    expect(find.text('Concorrência zero'), findsNothing);
  });

  testWidgets('sem internet, nunca "Concorrência zero"', (t) async {
    conexao.definir(true);
    await _regiao(t, ['Encanador'], atendem: 0);
    expect(find.text('Concorrência zero'), findsNothing);
    expect(find.text('Trabalhe\nperto de casa'), findsOneWidget);
  });

  testWidgets('T5 e T6: no mesmo caso, um cartão só', (t) async {
    const tres = ['Encanador', 'Pintor', 'Diarista'];
    await _regiao(t, tres, atendem: 0);
    expect(find.text('Nas 3 profissões que você escolheu.'), findsOneWidget);
    expect(find.text('Encanador, pintor e diarista'), findsOneWidget);
    expect(find.text('Concorrência zero'), findsOneWidget);
    await _regiao(t, tres, atendem: 9);
    expect(find.text('Você escolhe até onde vai'), findsOneWidget);
    expect(find.text('Encanador, pintor e diarista'), findsOneWidget);
  });

  testWidgets('T8: 2 iguais e 1 diferente, um cartão por caso', (t) async {
    await _regiao(t, ['Social media', 'Pintor', 'Diarista'], atendem: 0);
    // O título é o do primeiro caso da ordem.
    expect(find.text('Chegue primeiro\nna sua região'), findsOneWidget);
    expect(find.text('Pintor e diarista'), findsOneWidget);
    expect(find.text('Concorrência zero'), findsOneWidget);
    expect(find.text('Social media'), findsOneWidget);
    expect(find.text('Clientes do Brasil todo'), findsOneWidget);
    // Sem as 3 linhas de baixo.
    expect(find.text('Você recebe no Pix'), findsNothing);
  });

  testWidgets('T11: só à distância', (t) async {
    await _regiao(t, ['Social media'], atendem: 0);
    expect(find.text('Trabalhe\nde onde quiser'), findsOneWidget);
    expect(find.text('Social media, à distância.'), findsOneWidget);
    expect(find.text('Clientes do Brasil todo'), findsOneWidget);
  });

  testWidgets('360 × 640 e letra maior: nada corta', (t) async {
    for (final (nomes, atendem) in [
      (['Lavador de carros a domicílio'], 0),
      (['Limpeza de estofados', 'Garçom / garçonete', 'Diarista'], 0),
      (['Social media', 'Instalador de antenas e câmeras', 'Diarista'], 0),
    ]) {
      regiao.atendemForcados = atendem;
      profissional.definirProfissoes([
        for (final p in nomes) ProfissaoEscolhida(p),
      ]);
      for (final tela in const [
        ServicosProfissionalPage(),
        RegiaoCadastroPage(),
        AntesDaSelfiePage(),
      ]) {
        await _abrir(t, tela, tamanho: const Size(360, 640), letra: 1.3);
        expect(t.takeException(), isNull, reason: '$tela $nomes');
      }
    }
  });

  testWidgets('a barrinha recua ao voltar', (t) async {
    double cheia() => t
        .widget<FractionallySizedBox>(
          find
              .descendant(
                of: find.byType(BarrinhasCadastro),
                matching: find.byType(FractionallySizedBox),
              )
              .first,
        )
        .widthFactor!;
    await _abrir(t, const ServicosProfissionalPage());
    expect(cheia(), closeTo(1 / 3, 0.01));
    await t.tap(find.text('Encanador'));
    await t.pump();
    await t.tap(find.text('Continuar'));
    await t.pumpAndSettle();
    expect(cheia(), closeTo(2 / 3, 0.01));
    await t.tap(find.bySemanticsLabel('Voltar'));
    await t.pumpAndSettle();
    expect(cheia(), closeTo(1 / 3, 0.01));
  });

  testWidgets('sem Pix: o Início lembra e o CPF salva sem digitar', (t) async {
    profissional.demo(comPix: false);
    await _abrir(t, const HomeProfissionalPage());
    expect(find.text('Cadastre onde receber'), findsOneWidget);
    expect(find.text('Pode ser o seu CPF, sem digitar nada.'), findsOneWidget);
    await t.tap(find.text('Cadastrar'));
    await t.pumpAndSettle();
    expect(find.byType(PixPage), findsOneWidget);
    await t.tap(find.text('Salvar e continuar'));
    await t.pump(const Duration(milliseconds: 1600));
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(profissional.pixTipo, TipoPix.cpf);
    expect(find.text('Cadastre onde receber'), findsNothing);
  });

  testWidgets('serviço concluído sem Pix: o dinheiro espera', (t) async {
    profissional.demo(comPix: false);
    await _abrir(t, const Scaffold(body: FrasePix(90, style: TextStyle())));
    expect(find.textContaining('no seu Pix em'), findsNothing);
    await t.tap(find.textContaining('esperando por você. Cadastre onde'));
    await t.pumpAndSettle();
    expect(find.byType(PixPage), findsOneWidget);
    profissional.demo();
    await _abrir(t, const Scaffold(body: FrasePix(90, style: TextStyle())));
    expect(find.textContaining('no seu Pix em 24 horas'), findsOneWidget);
  });
}
