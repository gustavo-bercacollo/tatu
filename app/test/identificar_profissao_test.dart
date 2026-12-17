import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/duvidas.dart';
import 'package:tatu/data/ia_servidor.dart';
import 'package:tatu/data/leitura_catalogo.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/sugestao_servico.dart';
import 'package:tatu/features/cliente/home_page.dart';
import 'package:tatu/features/profissional/servico/rota.dart' show abrirLink;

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

  test('#235: lê o catálogo inteiro', () {
    const ia = SugestaoServicoMock();
    for (final (texto, servico) in [
      ('quero colocar forro de gesso na sala', 'Gesseiro'),
      ('meu cachorro precisa de banho e tosa', 'Banho e tosa'),
      ('piscina verde precisa limpar', 'Piscineiro'),
      ('trocar o vidro da janela', 'Vidraceiro'),
      ('a máquina de lavar não centrifuga', 'Técnico de eletrodomésticos'),
      ('instalar câmera de segurança', 'Instalador de antenas e câmeras'),
      ('o portão eletrônico não abre', 'Serralheiro'),
    ]) {
      expect(ia.analisar(texto).servico, servico, reason: texto);
    }
    // Duas ou três perto: dúvida, nunca uma escolha errada.
    expect(
      ia.analisar('quero fazer uma festa de aniversário').certeza,
      Certeza.duvida,
    );
  });

  test('#235: texto sem sentido não vai ao servidor', () {
    for (final t in [
      '',
      '   ',
      'dkfsjofdsjf dsifjosdfj',
      'asdasd qweqwe zxczxc',
      'kkkkkkk aaaaaa hhhhh',
      '123 456 789',
      'oi',
    ]) {
      expect(semSentido(t), isTrue, reason: t);
    }
    for (final t in [
      'o cano da pia está vazando',
      'deu um problema aqui em casa',
      'preciso de alguém para arrumar o portão',
    ]) {
      expect(semSentido(t), isFalse, reason: t);
    }
  });

  testWidgets('#235: só pergunta ao servidor quando não sabe', (t) async {
    final perguntas = <String>[];
    perguntarIaServidor = (texto, {required distancia, required opcoes}) async {
      perguntas.add(texto);
      return ['Encanador', 'Inventada'];
    };
    addTearDown(() => perguntarIaServidor = null);
    await _abrir(t);
    // Sabe sozinho: não pergunta.
    await _descrever(t, 'o cano da pia vazando');
    // Sem sentido: não pergunta.
    await _descrever(t, 'dkfsjofdsjf dsifjosdfj');
    expect(perguntas, isEmpty);
    // Não sabe e o texto faz sentido: pergunta e usa a resposta.
    await _descrever(t, _vago);
    await t.pumpAndSettle();
    expect(perguntas, [_vago]);
    expect(find.text('Encanador'), findsWidgets);
  });

  test('RN-260: cada perigo com a autoridade e o número certos', () {
    const ia = SugestaoServicoMock();
    // (descrição, risco, número, profissão travada ou nula).
    const casos = [
      (
        'tá com um cheiro forte de gás na cozinha',
        Risco.gas,
        '193',
        'Instalador de gás',
      ),
      ('a cozinha pegou fogo', Risco.incendio, '193', null),
      ('a parede da sala está cedendo', Risco.riscoDesabar, '199', 'Pedreiro'),
      ('o muro vai cair na rua', Risco.riscoDesabar, '199', 'Pedreiro'),
      (
        'teve um deslizamento no barranco do quintal',
        Risco.riscoDesabar,
        '199',
        'Pedreiro',
      ),
      ('o teto do quarto desabou', Risco.desabamento, '193', 'Pedreiro'),
      ('a laje caiu em cima do carro', Risco.desabamento, '193', 'Pedreiro'),
      ('minha mãe ficou presa no elevador', Risco.pessoaPresa, '193', null),
      ('a criança ficou trancada no banheiro', Risco.pessoaPresa, '193', null),
      ('saindo fumaça da tomada', Risco.fumaca, '193', 'Eletricista'),
      ('o chuveiro soltou faísca', Risco.faisca, '193', 'Eletricista'),
      ('tem um fio solto na sala', Risco.fio, '193', 'Eletricista'),
      ('a torneira dá choque', Risco.choque, '193', 'Eletricista'),
      ('a enchente entrou em casa', Risco.alagamento, '193', null),
      (
        'a água da chuva está entrando pela porta',
        Risco.alagamento,
        '193',
        null,
      ),
      ('arrombaram a porta e levaram tudo', Risco.violencia, '190', null),
      ('tem um homem armado no quintal', Risco.violencia, '190', null),
      ('meu vizinho me ameaçou', Risco.violencia, '190', null),
      ('meu pai caiu da escada e está sangrando', Risco.ferido, '192', null),
      ('minha avó desmaiou na sala', Risco.ferido, '192', null),
    ];
    for (final (texto, risco, numero, servico) in casos) {
      final a = ia.analisar(texto);
      expect(a.risco, risco, reason: texto);
      expect(a.risco!.numero, numero, reason: texto);
      expect(a.risco!.titulo, endsWith('Primeiro, segurança.'));
      if (servico != null) expect(a.servico, servico, reason: texto);
    }
    // Todo risco tem um dos 4 números e diz qual ligar na orientação.
    for (final r in Risco.values) {
      expect(['190', '192', '193', '199'], contains(r.numero));
      expect(r.orientacao, contains(r.numero), reason: r.name);
    }
  });

  test('RN-260: sem perigo, sem aviso', () {
    const ia = SugestaoServicoMock();
    for (final texto in [
      'o cano estourou e o banheiro alagou',
      'a prateleira pode cair, está solta',
      'quero trocar a fechadura da porta',
      'o ladrilho da cozinha soltou',
      'o chuveiro queimou',
      'trancaram a porta e perdi a chave',
    ]) {
      expect(ia.analisar(texto).risco, isNull, reason: texto);
    }
    // À distância não há perigo no local.
    expect(ia.analisar('vídeo sobre incêndio', distancia: true).risco, isNull);
  });

  test('RN-260: perigo sem profissão própria não trava a leitura', () {
    const ia = SugestaoServicoMock();
    final a = ia.analisar('arrombaram a porta e a fechadura quebrou');
    expect(a.risco, Risco.violencia);
    expect(a.servico, 'Chaveiro');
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
    await _descrever(t, 'preciso de ajuda com uma coisa');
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

  testWidgets('RN-260: ferido mostra "Ligar 192" e liga para o SAMU', (
    t,
  ) async {
    final ligacoes = <Uri>[];
    final antes = abrirLink;
    abrirLink = (u) async {
      ligacoes.add(u);
      return true;
    };
    addTearDown(() => abrirLink = antes);
    await _abrir(t);
    await _descrever(t, 'meu pai caiu da escada e está sangrando');
    expect(
      find.text('Alguém ferido ou passando mal? Primeiro, segurança.'),
      findsOneWidget,
    );
    expect(find.text('Ligar 193'), findsNothing);
    await _tocar(t, 'Ligar 192');
    expect(ligacoes.single.toString(), 'tel:192');
  });

  testWidgets('RN-260: invasão mostra "Ligar 190" e o pedido segue', (t) async {
    await _abrir(t);
    await _descrever(t, 'arrombaram a porta e a fechadura quebrou');
    expect(find.text('Alguém em perigo? Primeiro, segurança.'), findsOneWidget);
    expect(find.text('Ligar 190'), findsOneWidget);
    // Sem profissão própria, o pedido continua como sempre.
    expect(find.text('Chamar chaveiro'), findsOneWidget);
    expect(find.text('Outros'), findsOneWidget);
  });

  testWidgets('RN-260: risco de desabar mostra "Ligar 199"', (t) async {
    await _abrir(t);
    await _descrever(t, 'a parede da sala está cedendo');
    expect(find.text('Risco de desabar? Primeiro, segurança.'), findsOneWidget);
    expect(find.text('Ligar 199'), findsOneWidget);
    expect(find.text('Chamar pedreiro'), findsOneWidget);
  });
}
