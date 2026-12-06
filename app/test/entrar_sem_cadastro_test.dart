import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/consulta_cpf.dart';
import 'package:tatu/data/limites_uso.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/regiao.dart';
import 'package:tatu/features/cliente/home_page.dart';
import 'package:tatu/features/profissional/cadastro/quanto_ganhar_page.dart';
import 'package:tatu/shared/widgets/perto_de_voce.dart';

/// Entrar sem cadastro (RN-271 a RN-278).

Future<void> _abrir(WidgetTester t, Widget tela) async {
  t.view.physicalSize = const Size(430, 932);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: tela));
  await t.pump();
}

Future<void> _escrever(WidgetTester t, String texto) async {
  await t.enterText(find.byType(TextField).first, texto);
  await t.pump(const Duration(milliseconds: 600));
}

void main() {
  setUpAll(() async {
    final f = FontLoader('Inter');
    for (final p in ['400', '500', '600', '700']) {
      f.addFont(rootBundle.load('assets/fonts/Inter-$p.ttf'));
    }
    await f.load();
  });
  setUp(() {
    pedidos
      ..restaurar()
      ..cancelarAndamento();
    conta.restaurar();
    conta.semConta();
    regiao.restaurar();
    consultaCpf = ConsultaCpfMock(demora: Duration.zero);
  });
  tearDown(conta.restaurar);

  testWidgets('RN-271/RN-272: Home sem conta com "Entrar" e a região', (
    t,
  ) async {
    await _abrir(t, const HomeClientePage());
    expect(find.text('Entrar'), findsOneWidget);
    expect(find.text('Agora perto de você'), findsOneWidget);
    expect(find.text('38 profissionais ativos'), findsOneWidget);
    expect(find.text('chegam em ~15 min'), findsOneWidget);
    expect(find.text('Quer trabalhar no Tatu?'), findsOneWidget);
  });

  testWidgets('RN-273: depois de descrever, quem atende', (t) async {
    await _abrir(t, const HomeClientePage());
    await _escrever(t, 'a torneira da cozinha não para de pingar');
    expect(find.text('Chamar encanador'), findsOneWidget);
    expect(
      find.text('8 encanadores ativos · chegam em ~12 min'),
      findsOneWidget,
    );
    expect(find.text('Luiza'), findsOneWidget);
    expect(find.text('Agora perto de você'), findsNothing);
  });

  testWidgets('RN-274: cadastro no primeiro "Chamar" e o pedido segue', (
    t,
  ) async {
    await _abrir(t, const HomeClientePage());
    await _escrever(t, 'a torneira da cozinha não para de pingar');
    await t.tap(find.text('Chamar encanador'));
    await t.pumpAndSettle();
    expect(find.text('Falta pouco'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, '21998765432');
    await t.pump();
    await t.tap(find.text('Enviar código por SMS'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, '123456');
    await t.pumpAndSettle();
    if (find.text('Confirmar').evaluate().isNotEmpty) {
      await t.tap(find.text('Confirmar'));
      await t.pumpAndSettle();
    }
    expect(find.text('Quase lá'), findsOneWidget);
    final campos = find.byType(TextField);
    await t.enterText(campos.at(campos.evaluate().length - 3), '12345678909');
    await t.enterText(campos.at(campos.evaluate().length - 2), '14031992');
    await t.pump();
    await t.ensureVisible(find.text('Chamar encanador').last);
    await t.tap(find.text('Chamar encanador').last);
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(conta.logada, isTrue);
    expect(conta.nomeCompleto, 'Ana Martins');
    expect(conta.email, isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 5));
  });

  test('RN-111: CPF e data que não batem; 3 erros bloqueiam', () async {
    final c = ConsultaCpfMock(demora: Duration.zero)
      ..fixos['12345678909'] = DateTime(1992, 3, 14);
    expect(await c.consultar('12345678909', DateTime(1990)), isNull);
    expect(
      (await c.consultar('12345678909', DateTime(1992, 3, 14)))!.maior,
      isTrue,
    );
    limitesUso.restaurar();
    for (var i = 0; i < 3; i++) {
      limitesUso.erroCpf();
    }
    expect(limitesUso.cpfBloqueado, isTrue);
  });

  // RN-273 (v70): 1 card largo, 2 lado a lado, 3 ou mais = os 3 mais
  // perto, todos da mesma altura; sem o card laranja da RN-275.
  testWidgets('RN-273: 1 ativo, card largo com o tempo', (t) async {
    await _abrir(
      t,
      const Scaffold(body: QuemAtende(servico: 'Impermeabilizador')),
    );
    expect(
      find.text('1 impermeabilizador ativo · chega em ~15 min'),
      findsOneWidget,
    );
    expect(find.text('Luiza'), findsOneWidget);
    expect(find.text('4,9 · 214 serviços · 1,2 km'), findsOneWidget);
    expect(find.text('~8 min'), findsOneWidget);
    expect(find.text('Ainda estamos chegando aqui'), findsNothing);
  });

  testWidgets('RN-273: 2 ativos lado a lado', (t) async {
    await _abrir(t, const Scaffold(body: QuemAtende(servico: 'Serralheiro')));
    expect(
      find.text('2 serralheiros ativos · chegam em ~15 min'),
      findsOneWidget,
    );
    expect(find.text('1,2 km de você'), findsOneWidget);
    expect(find.text('2 km de você'), findsOneWidget);
    expect(find.text('Ainda estamos chegando aqui'), findsNothing);
  });

  testWidgets('RN-273: 3 ou mais, nota e km numa linha só', (t) async {
    await _abrir(t, const Scaffold(body: QuemAtende(servico: 'Eletricista')));
    expect(
      find.text('12 eletricistas ativos · chegam em ~15 min'),
      findsOneWidget,
    );
    expect(find.text('4,9 · 1,2 km'), findsOneWidget);
    expect(find.text('4,8 · 2 km'), findsOneWidget);
    expect(find.text('5,0 · 2,4 km'), findsOneWidget);
    // Os três da mesma altura (o botão não pula).
    final alturas = {
      for (final n in ['Luiza', 'Rafael', 'Marcos'])
        t
            .getSize(
              find
                  .ancestor(of: find.text(n), matching: find.byType(Container))
                  .first,
            )
            .height,
    };
    expect(alturas, hasLength(1));
  });

  testWidgets('RN-276/RN-277: demanda e 3 passos', (t) async {
    await _abrir(t, const QuantoGanharPage());
    expect(find.text('Quanto você pode ganhar no Tatu?'), findsOneWidget);
    expect(find.text('34'), findsOneWidget);
    expect(find.text('R\$ 180'), findsOneWidget);
    expect(find.text('Vazamento na pia'), findsOneWidget);
    await t.tap(find.text('Quero atender esses pedidos'));
    await t.pumpAndSettle();
    expect(find.text('3 passos para receber pedidos'), findsOneWidget);
    expect(find.text('depois'), findsOneWidget);
  });
}
