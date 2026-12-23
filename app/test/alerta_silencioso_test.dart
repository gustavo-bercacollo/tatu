import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/localizacao.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/alerta_servidor.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/guardado/fila_acoes.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/seguranca.dart';
import 'package:tatu/features/entrada/seguranca.dart';

/// Issue #333 (RN-51/RN-52): o app só diz que avisou o Tatu quando o
/// servidor confirma.
class _Servidor implements Login {
  bool rede = true;
  Object? vale = true;
  List<Object?> abertos = const [];
  final chegou = <(String, Map<String, Object?>)>[];

  @override
  bool get ativo => true;

  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async {
    if (!rede) throw const ErroSemConexao();
    chegou.add((nome, dados));
    return switch (nome) {
      'acionar_alerta' => 'a1',
      'posicao_do_alerta' => vale,
      'meus_alertas' => abertos,
      _ => null,
    };
  }

  int vezes(String nome) => chegou.where((c) => c.$1 == nome).length;

  @override
  Future<Object?> chamarPublica(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async => null;
  @override
  Future<void> confirmar(String destino, String codigo) async {}
  @override
  Future<void> enviarCodigo(String destino) async {}
  @override
  Future<PessoaServidor?> minhaPessoa() async => null;
  @override
  Future<bool> retomar() async => true;
  @override
  Future<void> sair() async {}
}

const _atendimento = Atendimento(
  doCliente: true,
  outro: 'Luiza Souza',
  outroFeminino: true,
  rua: 'Rua A, 10',
  idServidor: 'p9',
);

Future<void> _passar([int ms = 40]) =>
    Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  late Login original;
  late _Servidor servidor;
  final posicaoAntes = pegarPosicao;
  final liberadaAntes = localizacaoLiberada;
  final intervaloFila = FilaAcoes.intervalo;

  setUp(() {
    original = login;
    login = servidor = _Servidor();
    conta.limpar();
    conta.entrouPeloServidor(
      const PessoaServidor(id: 'p1', email: 'ana@teste.invalid'),
    );
    seguranca.restaurar();
    AlertaServidor.ligar();
    AlertaServidor.intervaloPosicao = const Duration(milliseconds: 10);
    SegurancaRepo.tentarDeNovo = const Duration(milliseconds: 10);
    FilaAcoes.intervalo = const Duration(milliseconds: 10);
    localizacaoLiberada = () async => true;
    pegarPosicao = () async => const Posicao(-23.5, -46.6);
  });

  tearDown(() async {
    seguranca.restaurar();
    await _passar(20); // os relógios da posição param sozinhos
    filaAcoes.esquecer();
    SegurancaRepo.aoAlertar = null;
    SegurancaRepo.aoAlertaSair = null;
    SegurancaRepo.aoEncerrarAlerta = null;
    AlertaServidor.intervaloPosicao = const Duration(seconds: 15);
    SegurancaRepo.tentarDeNovo = const Duration(seconds: 5);
    FilaAcoes.intervalo = intervaloFila;
    localizacaoLiberada = liberadaAntes;
    pegarPosicao = posicaoAntes;
    login = original;
    conta.limpar();
  });

  test('chega ao servidor com o pedido, manda a posição e encerra', () async {
    expect(await seguranca.acionarAlerta(cliente: true, pedido: 'p9'), isTrue);
    expect(servidor.chegou.first.$2, {'p_modo': 'cliente', 'p_pedido': 'p9'});
    await _passar();
    final p = servidor.chegou.firstWhere((c) => c.$1 == 'posicao_do_alerta');
    expect(p.$2, {'p_id': 'a1', 'p_lat': -23.5, 'p_lng': -46.6});
    seguranca.encerrarAlerta(cliente: true);
    await _passar();
    expect(servidor.vezes('encerrar_alerta'), 1);
    final antes = servidor.vezes('posicao_do_alerta');
    await _passar();
    expect(servidor.vezes('posicao_do_alerta'), antes);
  });

  test('sem internet: não diz que saiu, tenta sozinho e sai', () async {
    servidor.rede = false;
    expect(await seguranca.acionarAlerta(cliente: false), isFalse);
    expect(seguranca.estadoAlerta(cliente: false), EstadoAlerta.naoSaiu);
    servidor.rede = true;
    await _passar();
    expect(seguranca.estadoAlerta(cliente: false), EstadoAlerta.enviado);
    expect(servidor.vezes('acionar_alerta'), 1);
  });

  test('encerrar antes de sair para de tentar', () async {
    servidor.rede = false;
    await seguranca.acionarAlerta(cliente: true);
    seguranca.encerrarAlerta(cliente: true);
    servidor.rede = true;
    await _passar();
    expect(servidor.vezes('acionar_alerta'), 0);
  });

  test('encerrado enquanto saía: o servidor também fica sabendo', () async {
    final f = seguranca.acionarAlerta(cliente: true);
    seguranca.encerrarAlerta(cliente: true);
    expect(await f, isFalse);
    await _passar();
    expect(servidor.vezes('encerrar_alerta'), 1);
    expect(seguranca.alertaCliente, isFalse);
  });

  test('sem permissão de localização: o alerta sai, sem pedir nada', () async {
    localizacaoLiberada = () async => false;
    var leu = false;
    pegarPosicao = () async {
      leu = true;
      return null;
    };
    expect(await seguranca.acionarAlerta(cliente: true), isTrue);
    await _passar();
    expect(leu, isFalse);
  });

  test('o time tratou: o alerta sai da tela', () async {
    servidor.vale = false;
    await seguranca.acionarAlerta(cliente: true);
    await _passar();
    expect(seguranca.alertaCliente, isFalse);
  });

  test('reabrir o app traz o alerta de volta', () async {
    servidor.abertos = [
      {'id': 'a7', 'modo': 'profissional'},
    ];
    await AlertaServidor.carregar();
    expect(seguranca.estadoAlerta(cliente: false), EstadoAlerta.enviado);
    expect(seguranca.alertaVale('a7'), isTrue);
  });

  test('reabrir a tela do mesmo atendimento não apaga o alerta', () async {
    await seguranca.acionarAlerta(cliente: false, outro: 'Ana Julia');
    seguranca.atendimentoNovo(outro: 'Ana Julia');
    expect(seguranca.alertaProfissional, isTrue);
    seguranca.atendimentoNovo(outro: 'Beto Lima');
    expect(seguranca.alertaProfissional, isFalse);
  });

  group('telas', () {
    // Sem os relógios do servidor: só a resposta importa aqui.
    late String? resposta;
    setUp(() {
      resposta = 'a1';
      SegurancaRepo.aoAlertar = (_, _) async => resposta;
      SegurancaRepo.aoAlertaSair = null;
      SegurancaRepo.aoEncerrarAlerta = null;
      SegurancaRepo.tentarDeNovo = const Duration(seconds: 5);
      seguranca.verDicaEscudo(cliente: true);
    });

    Future<void> disparar(WidgetTester t) async {
      t.view.physicalSize = const Size(430, 932);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: tatuTheme(),
          home: Scaffold(
            body: Column(children: [const BotaoEscudo(servico: _atendimento)]),
          ),
        ),
      );
      await t.tap(find.bySemanticsLabel('Segurança'));
      await t.pumpAndSettle();
      expect(find.text('Avisa o Tatu'), findsOneWidget);
      await t.tap(find.text('Alerta silencioso'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
    }

    testWidgets('enviado: fala do Tatu e do 190, nunca dos contatos', (
      t,
    ) async {
      await disparar(t);
      expect(find.text('Alerta enviado'), findsOneWidget);
      expect(
        find.text('O Tatu foi avisado. Em perigo, ligue 190.'),
        findsOneWidget,
      );
      expect(find.textContaining('contatos'), findsNothing);
      await t.pump(const Duration(seconds: 4));
      await t.pumpAndSettle();
    });

    testWidgets('não saiu: diz que não saiu e manda ligar 190', (t) async {
      resposta = null;
      await disparar(t);
      expect(find.text('Alerta enviado'), findsNothing);
      expect(find.text('O alerta ainda não saiu'), findsOneWidget);
      await t.pumpWidget(
        MaterialApp(
          theme: tatuTheme(),
          home: const Ligar190Page(servico: _atendimento),
        ),
      );
      expect(
        find.text('Ninguém foi avisado ainda. Ligue agora.'),
        findsOneWidget,
      );
      resposta = 'a1';
      await t.pump(const Duration(seconds: 5));
      await t.pump();
      expect(find.text('O Tatu já foi avisado.'), findsOneWidget);
      seguranca.restaurar();
      await t.pumpAndSettle();
    });

    testWidgets('Contatos: diz que ainda não recebem, sem compartilhar', (
      t,
    ) async {
      await t.pumpWidget(
        MaterialApp(theme: tatuTheme(), home: const ContatosConfiancaPage()),
      );
      expect(find.textContaining('ainda não recebem'), findsOneWidget);
      expect(find.byType(CupertinoSwitch), findsNothing);
    });
  });
}
