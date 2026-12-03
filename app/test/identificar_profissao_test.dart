import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/duvidas.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/sugestao_servico.dart';
import 'package:tatu/features/cliente/home_page.dart';

/// Quando a IA não tem certeza da profissão (RN-256 a RN-261).

const _umidade =
    'a parede do banheiro está com uma mancha de umidade que só aumenta';
const _vago = 'deu um problema aqui em casa';

Future<void> _abrir(WidgetTester t, {bool distancia = false}) async {
  t.view.physicalSize = const Size(1179, 2556); // 393×852
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: tatuTheme(),
      home: HomeClientePage(distancia: distancia),
    ),
  );
}

Future<void> _descrever(WidgetTester t, String texto) async {
  await t.enterText(find.byType(TextField).first, texto);
  await t.pump(const Duration(milliseconds: 600));
  FocusManager.instance.primaryFocus?.unfocus();
  await t.pump();
}

Future<void> _tocar(WidgetTester t, String texto) async {
  await t.ensureVisible(find.text(texto));
  await t.pump();
  await t.tap(find.text(texto));
  await t.pumpAndSettle();
}

FilledButton _botao(WidgetTester t, String texto) =>
    t.widget<FilledButton>(find.widgetWithText(FilledButton, texto));

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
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
    duvidas.restaurar();
  });

  test('RN-256/RN-260: níveis e riscos', () {
    const ia = SugestaoServicoMock();
    expect(ia.analisar('o cano da pia vazando').certeza, Certeza.certeza);
    expect(ia.analisar(_umidade).certeza, Certeza.duvida);
    expect(ia.analisar(_vago).certeza, Certeza.semPalpite);
    final gas = ia.analisar('tá com um cheiro forte de gás na cozinha');
    expect(gas.risco, Risco.gas);
    expect(gas.servico, 'Instalador de gás');
    expect(ia.analisar('o chuveiro soltou faísca').risco, Risco.faisca);
    expect(ia.analisar('tem um fio solto na sala').risco, Risco.fio);
    expect(ia.analisar('a torneira dá choque').risco, Risco.choque);
    expect(ia.analisar('saindo fumaça da tomada').risco, Risco.fumaca);
  });

  testWidgets('RN-257: dúvida, escolher e "Nenhum destes"', (t) async {
    await _abrir(t);
    await _descrever(t, _umidade);
    expect(find.text('Qual destes resolve?'), findsOneWidget);
    expect(find.text('Infiltração vindo de fora ou do piso'), findsOneWidget);
    expect(find.text('Outros'), findsNothing);
    expect(_botao(t, 'Escolha um serviço').onPressed, isNull);
    await _tocar(t, 'Encanador');
    expect(_botao(t, 'Chamar encanador').onPressed, isNotNull);
    await _tocar(t, 'Nenhum destes');
    expect(find.text('Me conta um pouco mais'), findsOneWidget);
  });

  testWidgets('RN-258/RN-259: uma pergunta só, depois a lista', (t) async {
    await _abrir(t);
    await _descrever(t, _vago);
    expect(find.text('Onde é o problema?'), findsOneWidget);
    expect(find.text('Ou mande uma foto do problema'), findsOneWidget);
    expect(
      find.text('+ o que quebrou, onde fica e o que acontece'),
      findsOneWidget,
    );
    await _tocar(t, 'Outro');
    expect(find.text('Escolha o serviço'), findsOneWidget);
    expect(find.text('MAIS PROVÁVEIS PARA O SEU PROBLEMA'), findsNothing);
    expect(find.text('Não sei qual serviço'), findsNothing);
    await t.scrollUntilVisible(
      find.text('Não achei · Chamar um faz-tudo'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await _tocar(t, 'Não achei · Chamar um faz-tudo');
    expect(find.text('Chamar faz-tudo'), findsOneWidget);
    expect(find.text('Me conta um pouco mais'), findsNothing);
  });

  testWidgets('RN-258/RN-261: a resposta resolve e a dúvida é guardada', (
    t,
  ) async {
    await _abrir(t);
    await _descrever(t, _vago);
    await _tocar(t, 'Água ou cano');
    expect(find.text('Chamar encanador'), findsOneWidget);
    expect(duvidas.todas, isEmpty);
    await t.tap(find.text('Chamar encanador'));
    await t.pump();
    expect(duvidas.todas.single.descricao, _vago);
    expect(duvidas.todas.single.profissao, 'Encanador');
    await t.pumpWidget(const SizedBox());
    pedidos.restaurar();
  });

  testWidgets('RN-259: prováveis no topo, depois da dúvida', (t) async {
    await _abrir(t);
    await _descrever(t, _umidade);
    await _tocar(t, 'Nenhum destes');
    await _tocar(t, 'Porta ou fechadura');
    await _tocar(t, 'Nenhum destes');
    expect(find.text('MAIS PROVÁVEIS PARA O SEU PROBLEMA'), findsOneWidget);
    expect(find.text('Serralheiro'), findsWidgets);
  });

  testWidgets('RN-259: "Outro" depois de "Nenhum destes"', (t) async {
    await _abrir(t);
    await _descrever(t, _umidade);
    await _tocar(t, 'Nenhum destes');
    await _tocar(t, 'Outro');
    expect(find.text('Escolha o serviço'), findsOneWidget);
    expect(find.text('Impermeabilizador'), findsOneWidget);
  });

  testWidgets('RN-258: à distância, outra pergunta e sem foto', (t) async {
    await _abrir(t, distancia: true);
    await _descrever(t, 'preciso de ajuda com um projeto');
    expect(find.text('Sobre o que é?'), findsOneWidget);
    expect(find.text('Ou mande uma foto do problema'), findsNothing);
    await _tocar(t, 'Outro');
    expect(find.text('Escolha o serviço'), findsOneWidget);
    expect(find.text('Não achei · Chamar um faz-tudo'), findsNothing);
  });

  testWidgets('RN-260: aviso de perigo e serviço certo', (t) async {
    await _abrir(t);
    await _descrever(t, 'tá com um cheiro forte de gás na cozinha');
    expect(find.text('Cheiro de gás? Primeiro, segurança.'), findsOneWidget);
    expect(find.text('Ligar 193'), findsOneWidget);
    expect(find.text('Chamar instalador de gás'), findsOneWidget);
    expect(find.text('Outros'), findsNothing);
  });
}
