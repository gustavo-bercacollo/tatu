import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/a_distancia.dart';
import 'package:tatu/data/avisos_chegada.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/exemplos.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/regiao.dart';
import 'package:tatu/features/cliente/home_page.dart';
import 'package:tatu/shared/widgets/perto_de_voce.dart';

/// RN-316 e RN-317 (telas 30 a 33): a aba "À distância" da Home, com os
/// números do servidor (`a_distancia_agora`).

Future<void> _abrir(WidgetTester t, Widget tela) async {
  t.view.physicalSize = const Size(430, 932);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: tela));
  await t.pump();
}

Future<void> _pedirLogo(WidgetTester t) async {
  await t.enterText(
    find.byType(TextField).first,
    'preciso de um logo para minha confeitaria',
  );
  await t.pump(const Duration(milliseconds: 600));
}

/// Resposta do servidor sem ninguém online (tela 31/33).
Map<String, dynamic> _ninguem({int atendem = 210, int designers = 43}) => {
  'total_online': 0,
  'total_atendem': atendem,
  'minutos': null,
  'fotos': const [],
  'profissoes': {
    if (designers > 0) 'Designer gráfico': {'online': 0, 'atendem': designers},
  },
};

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
    aDistancia.restaurar();
    avisosChegada.restaurar();
  });

  tearDown(() {
    Exemplos.ligados = true;
    conta.restaurar();
    regiao.restaurar();
    aDistancia.restaurar();
    avisosChegada.restaurar();
  });

  testWidgets('RN-316 (tela 30): online agora, de todo o Brasil', (t) async {
    await _abrir(t, const HomeClientePage(distancia: true));
    expect(find.text('Online agora · de todo o Brasil'), findsOneWidget);
    expect(find.text('54 profissionais online'), findsOneWidget);
    expect(find.text('respondem em ~10 min'), findsOneWidget);
    expect(
      find.text('Designer 18 · Professor 12 · Programador 9 · +15'),
      findsOneWidget,
    );
    for (final i in ['CM', 'DR', 'BT', 'FA', 'GL']) {
      expect(find.text(i), findsOneWidget);
    }
    // O card do No local não aparece à distância.
    expect(find.text('Agora perto de você'), findsNothing);
  });

  testWidgets('RN-316 (tela 31): ninguém online', (t) async {
    aDistancia.receber(_ninguem());
    await _abrir(t, const HomeClientePage(distancia: true));
    expect(find.text('Ninguém online neste momento'), findsOneWidget);
    expect(find.text('210 profissionais atendem à distância.'), findsOneWidget);
    expect(
      find.text('Peça mesmo assim: avisamos quem ficar online.'),
      findsOneWidget,
    );
    expect(find.textContaining(RegExp(r'\b0 profissionais')), findsNothing);
  });

  testWidgets('RN-316: sem ninguém cadastrado, nunca "não chegou aqui"', (
    t,
  ) async {
    aDistancia.receber(_ninguem(atendem: 0, designers: 0));
    await _abrir(t, const HomeClientePage(distancia: true));
    expect(find.text('Ninguém online neste momento'), findsOneWidget);
    expect(find.textContaining('atendem à distância'), findsNothing);
    expect(find.text('O Tatu ainda não chegou aqui'), findsNothing);
  });

  testWidgets('app de verdade sem resposta do servidor: nada inventado', (
    t,
  ) async {
    Exemplos.ligados = false;
    await _abrir(t, const HomeClientePage(distancia: true));
    expect(find.text('Ninguém online neste momento'), findsOneWidget);
    expect(find.textContaining('profissionais'), findsNothing);
    expect(find.textContaining('respondem'), findsNothing);
  });

  testWidgets('sem medida do tempo de resposta, não mostra "respondem"', (
    t,
  ) async {
    aDistancia.receber({
      'total_online': 2,
      'total_atendem': 5,
      'minutos': null,
      'fotos': [
        {'nome': 'Ana', 'iniciais': 'AS'},
      ],
      'profissoes': {
        'Designer gráfico': {'online': 2, 'atendem': 5},
      },
    });
    await _abrir(t, const HomeClientePage(distancia: true));
    expect(find.text('2 profissionais online'), findsOneWidget);
    expect(find.text('AS'), findsOneWidget);
    expect(find.textContaining('respondem'), findsNothing);
    expect(find.text('Designer 2'), findsOneWidget);
  });

  testWidgets('RN-317 (tela 32): profissão escolhida, nota e serviços', (
    t,
  ) async {
    await _abrir(t, const HomeClientePage(distancia: true));
    await _pedirLogo(t);
    expect(
      find.text('18 designers gráficos online · respondem em ~10 min'),
      findsOneWidget,
    );
    expect(find.text('Camila'), findsOneWidget);
    expect(find.text('4,9 · 86 serviços'), findsOneWidget);
    expect(find.text('4,8 · 140 serviços'), findsOneWidget);
    expect(find.text('5,0 · 37 serviços'), findsOneWidget);
    expect(find.textContaining('km'), findsNothing);
    expect(find.text('Chamar designer gráfico'), findsOneWidget);
  });

  testWidgets('RN-317 (tela 33): nenhum online, "Chamar" continua', (t) async {
    aDistancia.receber(_ninguem(), profissao: 'Designer gráfico');
    aDistancia.receber({
      ..._ninguem(),
      'escolhida': {
        'minutos': null,
        'destaques': const [],
        'nomes': const [
          {'nome': 'Camila', 'iniciais': 'CM'},
          {'nome': 'Diego', 'iniciais': 'DR'},
          {'nome': 'Bruna', 'iniciais': 'BT'},
        ],
      },
    }, profissao: 'Designer gráfico');
    await _abrir(t, const HomeClientePage(distancia: true));
    await _pedirLogo(t);
    expect(find.text('Nenhum designer gráfico online agora'), findsOneWidget);
    expect(
      find.text('43 designers gráficos atendem à distância.'),
      findsOneWidget,
    );
    expect(find.text('+40'), findsOneWidget);
    expect(find.text('CM'), findsOneWidget);
    expect(find.text('Chamar designer gráfico'), findsOneWidget);
  });

  testWidgets('RN-317 e RN-315: nenhum designer no Tatu', (t) async {
    aDistancia.receber(_ninguem(designers: 0));
    await _abrir(t, const HomeClientePage(distancia: true));
    await _pedirLogo(t);
    expect(find.text('Ainda sem designer gráfico no Tatu'), findsOneWidget);
    expect(find.text('Chamar designer gráfico'), findsNothing);
    await t.tap(find.text('Avisar quando chegar'));
    await t.pump();
    expect(
      avisosChegada.pediu(
        regiao: regiaoDistancia,
        profissao: 'Designer gráfico',
      ),
      isTrue,
    );
    expect(find.text('Vamos te avisar'), findsWidgets);
    await t.pump(const Duration(seconds: 4)); // o aviso do topo some
  });

  test('servidor: lê o profissional e o "+N" do resumo', () {
    final p = ProfissionalOnline.doServidor({
      'nome': 'Camila',
      'iniciais': 'CM',
      'nota': 4.9,
      'servicos': 86,
    });
    expect((p.nome, p.iniciais, p.nota, p.servicos), ('Camila', 'CM', 4.9, 86));
    final novo = ProfissionalOnline.doServidor({'nome': 'Ana'});
    expect((novo.nota, novo.servicos), (null, 0));
    expect(aDistancia.outros, 15); // 6 + 5 + 4 online das outras
  });

  test('plural das profissões', () {
    expect(plural('Designer', 2), 'designers');
    expect(plural('Encanador', 2), 'encanadores');
    expect(plural('Editor de vídeo', 2), 'editores de vídeo');
    expect(plural('Eletricista', 2), 'eletricistas');
    expect(plural('Designer', 1), 'designer');
  });
}
