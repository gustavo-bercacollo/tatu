import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/localizacao.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/features/profissional/cadastro/dados_page.dart';
import 'package:tatu/features/profissional/home/home_profissional_page.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/profissional.dart';

/// Fase 2: cadastro do profissional no servidor (RN-06, RN-07, RN-08,
/// RN-10, RN-97), com um login falso (sem rede).
class _LoginFalso implements Login {
  final chamadas = <String, Map<String, Object?>>{};

  /// Resposta de `meu_cadastro_profissional`.
  Map<String, Object?>? cadastro;

  /// Erro que `ficar_online` devolve (código do banco).
  String? erroOnline;

  @override
  bool get ativo => true;

  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async {
    chamadas[nome] = dados;
    if (nome == 'ficar_online' && erroOnline != null) {
      throw ErroLogin(mensagensDoServidor[erroOnline]!);
    }
    if (nome == 'meu_cadastro_profissional') return cadastro;
    return null;
  }

  @override
  Future<Object?> chamarPublica(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async => chamarFuncao(nome, dados);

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

void main() {
  late _LoginFalso falso;
  late Login original;

  setUp(() {
    original = login;
    falso = _LoginFalso();
    login = falso;
    conta.limpar();
    conta.entrouPeloServidor(
      const PessoaServidor(
        id: 'p1',
        email: 'luiza@teste.invalid',
        nome: 'Luiza Vilela',
        cpf: '12345678909',
      ),
    );
    profissional.restaurar();
    pegarPosicao = () async => const Posicao(-23.55, -46.63);
  });

  tearDown(() {
    login = original;
    conta.restaurar();
    profissional.restaurar();
  });

  test('envia profissões, especialidades, modo e Pix', () async {
    profissional
      ..definirProfissoes(const [
        ProfissaoEscolhida('Encanador', ['Reparos', 'Esgoto']),
        ProfissaoEscolhida('Designer gráfico', [
          'Logos',
        ], ModoAtendimento.distancia),
      ])
      ..salvarPix(TipoPix.email, 'luiza@pix.invalid');
    await profissional.enviarAoServidor();
    final d = falso.chamadas['salvar_cadastro_profissional']!;
    expect(d['p_pix_tipo'], 'email');
    expect(d['p_pix_chave'], 'luiza@pix.invalid');
    final p = d['p_profissoes']! as List;
    expect(p, hasLength(2));
    expect((p.first as Map)['profissao'], 'Encanador');
    expect((p.first as Map)['especialidades'], ['Reparos', 'Esgoto']);
    expect((p.last as Map)['modo'], 'distancia');
  });

  test('modo de teste do servidor: aprovado ao enviar', () async {
    profissional.definirProfissoes(const [ProfissaoEscolhida('Encanador')]);
    falso.cadastro = {'verificacao': 'em_analise'};
    expect(await profissional.enviarAoServidor(), isFalse);
    falso.cadastro = {'verificacao': 'aprovada'};
    expect(await profissional.enviarAoServidor(), isTrue);
  });

  test('sem login de verdade, nada vai para o servidor', () async {
    conta.limpar();
    profissional.definirProfissoes(const [ProfissaoEscolhida('Encanador')]);
    await profissional.enviarAoServidor();
    expect(falso.chamadas, isEmpty);
  });

  test('volta com o cadastro do servidor, online como ficou', () async {
    falso.cadastro = {
      'verificacao': 'aprovada',
      'pix_tipo': 'cpf',
      'chave_pix': '12345678909',
      'sobre': null,
      'online': true,
      'profissoes': [
        {
          'profissao': 'Eletricista',
          'especialidades': ['Tomadas'],
          'modo': 'local',
          'registro_conselho': null,
        },
      ],
    };
    await profissional.carregarDoServidor();
    expect(profissional.verificacao, Verificacao.aprovada);
    expect(profissional.nome, 'Luiza Vilela');
    expect(profissional.cpf, '12345678909');
    expect(profissional.pixTipo, TipoPix.cpf);
    expect(profissional.profissoes.single.nome, 'Eletricista');
    expect(profissional.profissoes.single.especialidades, ['Tomadas']);
    expect(profissional.sobre, '');
    // RN-10: saiu online, abre online e manda a posição de novo.
    expect(profissional.online, isTrue);
    expect(falso.chamadas['mandar_posicao'], {
      'p_lat': -23.55,
      'p_lng': -46.63,
    });
    // #330: abrir o app não liga ninguém no servidor.
    expect(falso.chamadas['ficar_online'], isNull);
    profissional.ficarOnline(false);
  });

  test('quem ainda não é profissional continua sem cadastro', () async {
    await profissional.carregarDoServidor();
    expect(profissional.verificacao, Verificacao.naoEnviada);
    expect(profissional.profissoes, isEmpty);
  });

  test('situações da análise (RN-06)', () {
    for (final (servidor, app) in [
      ('em_analise', Verificacao.emAnalise),
      ('recusada_corrigivel', Verificacao.refazer),
      ('recusada_definitiva', Verificacao.reprovada),
    ]) {
      profissional.lerDoServidor({'verificacao': servidor, 'profissoes': []});
      expect(profissional.verificacao, app);
    }
  });

  test('RN-10: em análise, o servidor não deixa ficar online', () async {
    falso.erroOnline = 'cadastro_em_analise';
    final erro = await profissional.entrarOnline();
    expect(erro, contains('em análise'));
    expect(profissional.online, isFalse);

    falso.erroOnline = null;
    expect(await profissional.entrarOnline(), isNull);
    expect(profissional.online, isTrue);
    // Fase 3: online vai com a posição do aparelho.
    expect(falso.chamadas['ficar_online'], {
      'p_online': true,
      'p_lat': -23.55,
      'p_lng': -46.63,
    });
    profissional.ficarOnline(false);
    expect(falso.chamadas['ficar_online'], {'p_online': false});
  });

  test('#191: fica online na hora, antes do GPS responder', () async {
    final gps = Completer<Posicao?>();
    pegarPosicao = () => gps.future;
    final espera = profissional.entrarOnline();
    expect(profissional.online, isTrue);
    expect(falso.chamadas['ficar_online'], isNull);
    gps.complete(const Posicao(-23.55, -46.63));
    expect(await espera, isNull);
    expect(profissional.online, isTrue);
    expect(falso.chamadas['ficar_online']?['p_online'], isTrue);
    profissional.ficarOnline(false);
  });

  test('#191: o GPS falha depois: volta para offline com o aviso', () async {
    final gps = Completer<Posicao?>();
    pegarPosicao = () => gps.future;
    final espera = profissional.entrarOnline();
    expect(profissional.online, isTrue);
    gps.complete(null);
    expect(await espera, 'Permita a localização para ficar online.');
    expect(profissional.online, isFalse);
  });

  test(
    '#191: "Ficar offline" antes do GPS responder não manda online',
    () async {
      final gps = Completer<Posicao?>();
      pegarPosicao = () => gps.future;
      final espera = profissional.entrarOnline();
      await Future<void>.delayed(Duration.zero);
      profissional.ficarOnline(false);
      gps.complete(const Posicao(-23.55, -46.63));
      expect(await espera, isNull);
      expect(profissional.online, isFalse);
      expect(falso.chamadas['ficar_online']?['p_online'], isNot(true));
    },
  );

  test('Fase 3: sem permissão de localização, não fica online', () async {
    pegarPosicao = () async => null;
    final erro = await profissional.entrarOnline();
    expect(erro, 'Permita a localização para ficar online.');
    expect(profissional.online, isFalse);
    expect(falso.chamadas, isEmpty);
  });

  testWidgets('Seus dados: sem conta, entra pelo e-mail (provisório)', (
    t,
  ) async {
    conta.limpar();
    t.view.physicalSize = const Size(430, 932);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const DadosProfissionalPage()),
    );
    expect(find.text('E-mail'), findsOneWidget);
    expect(find.textContaining('código para o e-mail'), findsOneWidget);
  });

  testWidgets('Seus dados: já logado, sem e-mail nem código', (t) async {
    t.view.physicalSize = const Size(430, 932);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const DadosProfissionalPage()),
    );
    expect(find.text('E-mail'), findsNothing);
    expect(find.textContaining('SMS'), findsNothing);
  });

  testWidgets('RN-276: conta que já é de profissional não muda', (t) async {
    t.view.physicalSize = const Size(430, 932);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    falso.cadastro = {
      'verificacao': 'aprovada',
      'profissoes': [
        {'profissao': 'Pintor', 'especialidades': <String>[], 'modo': 'local'},
      ],
    };
    // Escolheu outra coisa antes de entrar.
    profissional.definirProfissoes(const [ProfissaoEscolhida('Encanador')]);
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const DadosProfissionalPage()),
    );
    await t.ensureVisible(find.text('Continuar'));
    await t.tap(find.text('Continuar'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(HomeProfissionalPage), findsOneWidget);
    expect(profissional.profissoes.single.nome, 'Pintor');
    expect(falso.chamadas.keys, isNot(contains('salvar_meus_dados')));
    expect(
      falso.chamadas.keys,
      isNot(contains('salvar_cadastro_profissional')),
    );
  });

  testWidgets('RN-277: conta nova grava os dados e segue para a selfie', (
    t,
  ) async {
    t.view.physicalSize = const Size(430, 932);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    profissional.definirProfissoes(const [ProfissaoEscolhida('Encanador')]);
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const DadosProfissionalPage()),
    );
    await t.ensureVisible(find.text('Continuar'));
    await t.tap(find.text('Continuar'));
    await t.pumpAndSettle();
    expect(falso.chamadas.keys, contains('salvar_meus_dados'));
    expect(find.text('Agora uma selfie'), findsOneWidget);
    expect(profissional.profissoes.single.nome, 'Encanador');
  });
}
