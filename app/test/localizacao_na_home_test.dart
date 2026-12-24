import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/localizacao.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conexao.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/enderecos.dart';
import 'package:tatu/data/exemplos.dart';
import 'package:tatu/data/mapas.dart';
import 'package:tatu/data/onde_estou.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/regiao.dart';
import 'package:tatu/features/cliente/home_page.dart';
import 'package:tatu/features/cliente/oi_na_caixa.dart';
import 'package:tatu/shared/widgets/borda_animada.dart';

const _semNinguem = 'O Tatu ainda não chegou aqui';
const _onde = 'Onde você está?';

class _Mapas extends MapasExemplo {
  int ruas = 0;
  ResultadoEndereco? rua = const ResultadoEndereco(
    'Rua Bruno Lobo, 29',
    'Centro',
    'São Paulo',
  );

  @override
  Future<ResultadoEndereco?> enderecoDe(double lat, double lng) async {
    ruas++;
    return rua;
  }
}

/// #407 · RN-271, RN-313, RN-314: a Home de quem chega sem endereço.
void main() {
  late _Mapas mapa;
  late EstadoLocalizacao estado;
  late int perguntas;
  late bool permite;
  late Future<Posicao?> Function() ler;
  final antes = (mapas, pegarPosicao, estadoLocalizacao, perguntarLocalizacao);

  setUp(() {
    Exemplos.ligados = false;
    conta.limpar();
    enderecos.limpar();
    pedidos.limpar();
    regiao.restaurar();
    conexao.definir(false);
    ondeEstou.restaurar();
    ondeEstou.ligado = true;
    mapas = mapa = _Mapas();
    estado = EstadoLocalizacao.podePerguntar;
    perguntas = 0;
    permite = true;
    ler = () async => const Posicao(-23.5, -46.6, precisao: 10);
    pegarPosicao = () => ler();
    estadoLocalizacao = () async => estado;
    perguntarLocalizacao = () async {
      perguntas++;
      if (permite) estado = EstadoLocalizacao.liberada;
      return permite;
    };
    OiNaCaixa.animar = false;
    OiNaCaixa.jaMostrou = false;
    BordaAnimada.girar = false;
  });

  tearDown(() {
    mapas = antes.$1;
    pegarPosicao = antes.$2;
    estadoLocalizacao = antes.$3;
    perguntarLocalizacao = antes.$4;
    ondeEstou.restaurar();
    regiao.restaurar();
    enderecos.restaurar();
    pedidos.restaurar();
    conta.restaurar();
    OiNaCaixa.animar = true;
    Exemplos.ligados = true;
  });

  Future<void> abrir(WidgetTester t, {bool distancia = false}) async {
    t.view.physicalSize = const Size(393 * 2, 852 * 2);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: HomeClientePage(key: UniqueKey(), distancia: distancia),
      ),
    );
    await t.pump();
    await t.pump();
  }

  testWidgets('pergunta quando o oi termina, nunca antes', (t) async {
    OiNaCaixa.animar = true;
    await abrir(t);
    await t.pump(const Duration(milliseconds: 1000));
    expect(perguntas, 0);
    expect(find.text(_onde), findsNothing);
    expect(find.text(_semNinguem), findsNothing);
    await t.pump(const Duration(milliseconds: 1200));
    await t.pump();
    await t.pump();
    expect(perguntas, 1);
  });

  testWidgets('permitiu: a rua entra no topo e só o servidor diz que não há '
      'ninguém', (t) async {
    await abrir(t);
    expect(perguntas, 1);
    expect(find.text('Rua Bruno Lobo, 29'), findsOneWidget);
    // O servidor ainda não respondeu.
    expect(find.text(_onde), findsNothing);
    expect(find.text(_semNinguem), findsNothing);
    regiao.ativosForcados = regiao.atendemForcados = 0;
    await abrir(t);
    expect(find.text(_semNinguem), findsOneWidget);
    // Uma pergunta e uma busca de rua por abertura do app.
    expect((perguntas, mapa.ruas), (1, 1));
    // Ninguém escolheu: não fica guardado como endereço em uso.
    expect(enderecos.escolhido, isNull);
  });

  testWidgets('não permitiu: pergunta onde está, o cartão abre a folha e o '
      'aviso não volta', (t) async {
    permite = false;
    await abrir(t);
    expect(find.text(_onde), findsOneWidget);
    expect(find.text('Escolha o endereço'), findsOneWidget);
    await t.tap(find.text(_onde));
    await t.pumpAndSettle();
    expect(find.text('Onde vai ser o serviço?'), findsOneWidget);
    expect(perguntas, 1);
    await t.tapAt(const Offset(200, 20));
    await t.pumpAndSettle();
    // Abriu o app de novo, no mesmo aparelho.
    final guarda = ondeEstou.guarda;
    ondeEstou.restaurar();
    ondeEstou
      ..ligado = true
      ..guarda = guarda;
    await abrir(t);
    expect(find.text(_onde), findsOneWidget);
    expect(perguntas, 1);
  });

  testWidgets('com um serviço escolhido, sem lugar, também pergunta', (
    t,
  ) async {
    permite = false;
    await abrir(t);
    await t.tap(find.text('Encanador'));
    await t.pumpAndSettle();
    expect(find.text(_onde), findsOneWidget);
    expect(find.textContaining('Ainda sem'), findsNothing);
    expect(find.text('Avisar quando chegar'), findsNothing);
  });

  testWidgets('localização desligada: pergunta sem gastar o aviso', (t) async {
    estado = EstadoLocalizacao.desligada;
    await abrir(t);
    expect(find.text(_onde), findsOneWidget);
    expect(perguntas, 0);
    expect(await ondeEstou.guarda.feita(), isFalse);
    // Ligou nos Ajustes, com a permissão, e voltou.
    estado = EstadoLocalizacao.liberada;
    await ondeEstou.voltou();
    await t.pump();
    expect(find.text('Rua Bruno Lobo, 29'), findsOneWidget);
    expect(perguntas, 0);
  });

  testWidgets('sem resposta em 10 segundos pergunta; chegou depois, '
      'atualiza', (t) async {
    final gps = Completer<Posicao?>();
    ler = () => gps.future;
    await abrir(t);
    await t.pump(const Duration(seconds: 9));
    expect(find.text(_onde), findsNothing);
    await t.pump(const Duration(seconds: 1));
    expect(find.text(_onde), findsOneWidget);
    gps.complete(const Posicao(-23.5, -46.6));
    await t.pump();
    await t.pump();
    expect(find.text(_onde), findsNothing);
    expect(find.text('Rua Bruno Lobo, 29'), findsOneWidget);
  });

  testWidgets('o tempo com o aviso aberto não conta', (t) async {
    final resposta = Completer<bool>();
    perguntarLocalizacao = () => resposta.future;
    await abrir(t);
    await t.pump(const Duration(seconds: 30));
    expect(find.text(_onde), findsNothing);
    resposta.complete(false);
    await t.pump();
    await t.pump();
    expect(find.text(_onde), findsOneWidget);
  });

  testWidgets('localização aproximada: só o bairro, nunca a rua', (t) async {
    ler = () async => const Posicao(-23.5, -46.6, precisao: 2000);
    await abrir(t);
    expect(find.text('Centro'), findsOneWidget);
    expect(find.text('Rua Bruno Lobo, 29'), findsNothing);
    expect(enderecos.pontoAtual, isNotNull);
    expect(enderecos.atual!.rua, isEmpty);
  });

  testWidgets('com endereço em uso, não pergunta', (t) async {
    enderecos.usarResultado(
      const ResultadoEndereco('Rua A, 1', 'B', 'C', lat: -1, lng: -2),
    );
    await abrir(t);
    expect((perguntas, mapa.ruas), (0, 0));
  });

  testWidgets('à distância não pergunta; ao trocar para No local, sim', (
    t,
  ) async {
    await abrir(t, distancia: true);
    await t.pump(const Duration(seconds: 1));
    expect(perguntas, 0);
    await t.tap(find.text('No local'));
    await t.pump(const Duration(seconds: 1));
    await t.pump();
    expect(perguntas, 1);
  });

  test('os endereços da conta valem mais que o lugar lido sozinho', () async {
    await ondeEstou.procurar();
    expect(enderecos.atual?.id, 'aqui');
    const casa = Endereco(
      id: 'casa',
      nome: 'Casa',
      tipo: TipoEndereco.casa,
      rua: 'Rua A, 1',
      bairro: 'B',
    );
    enderecos.doServidor([casa], null);
    expect(enderecos.atual?.id, 'casa');
    expect(enderecos.escolhido?.id, 'casa');
  });
}
