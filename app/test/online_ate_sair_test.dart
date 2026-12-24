import 'dart:async';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/localizacao.dart';
import 'package:tatu/core/localizacao_fundo.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/features/profissional/home/home_profissional_page.dart';
import 'package:tatu/features/profissional/home/localizacao_sempre_page.dart';

/// Regras v75 (09/12/2026): o profissional fica online até tocar em
/// "Ficar offline" (RN-10) e recebe chamados com o app fechado, pela
/// localização em segundo plano ou pela última conhecida (RN-337).
class _Servidor implements Login {
  final chamadas = <(String, Map<String, Object?>)>[];
  Map<String, Object?>? cadastro;

  /// O que `mandar_posicao` responde (#330: falso = está offline).
  bool aceitaPosicao = true;

  @override
  bool get ativo => true;

  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async {
    chamadas.add((nome, dados));
    if (nome == 'meu_cadastro_profissional') return cadastro;
    if (nome == 'mandar_posicao') return aceitaPosicao;
    return null;
  }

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

  List<Map<String, Object?>> get posicoes => [
    for (final c in chamadas)
      if (c.$1 == 'mandar_posicao') c.$2,
  ];

  List<Map<String, Object?>> get online => [
    for (final c in chamadas)
      if (c.$1 == 'ficar_online') c.$2,
  ];
}

class _Fundo implements LocalizacaoFundo {
  bool sempre = false;
  bool explicou = false;
  bool pediu = false;
  void Function(Posicao p)? ligado;

  @override
  bool get possivel => true;

  @override
  Future<bool> temSempre() async => sempre;

  @override
  Future<bool> pedirSempre() async {
    pediu = true;
    return sempre = true;
  }

  @override
  Future<bool> jaExplicou() async => explicou;

  @override
  Future<void> marcarExplicado() async => explicou = true;

  @override
  void ligar(void Function(Posicao p) aoMudar) => ligado = aoMudar;

  @override
  void desligar() => ligado = null;
  @override
  void ligarCaminho(void Function(Posicao p) aoMudar, {bool noLocal = false}) {}
  @override
  void desligarCaminho() {}
}

void main() {
  late _Servidor servidor;
  late _Fundo fundo;
  late Login original;

  setUpAll(() async {
    final inter = FontLoader('Inter');
    for (final w in [400, 500, 600, 700]) {
      inter.addFont(rootBundle.load('assets/fonts/Inter-$w.ttf'));
    }
    await inter.load();
  });

  setUp(() {
    original = login;
    servidor = _Servidor();
    login = servidor;
    fundo = _Fundo();
    localizacaoFundo = fundo;
    conta.limpar();
    conta.entrouPeloServidor(
      const PessoaServidor(id: 'p1', email: 'luiza@teste.invalid'),
    );
    profissional.restaurar();
    profissional.definirProfissoes(const [ProfissaoEscolhida('Encanador')]);
    profissional.definirVerificacao(Verificacao.aprovada);
    pegarPosicao = () async => const Posicao(-23.55, -46.63);
  });

  tearDown(() {
    profissional.restaurar();
    login = original;
    localizacaoFundo = SemLocalizacaoFundo();
    conta.restaurar();
  });

  group('RN-10: online até tocar em "Ficar offline"', () {
    test('saiu online: o app abre online e manda a posição de novo', () async {
      servidor.cadastro = {
        'verificacao': 'aprovada',
        'online': true,
        'profissoes': [
          {'profissao': 'Encanador', 'especialidades': [], 'modo': 'local'},
        ],
      };
      await profissional.carregarDoServidor();
      expect(profissional.online, isTrue);
      expect(servidor.posicoes, hasLength(1));
      // Nada muda o online sozinho.
      expect(servidor.online, isEmpty);
    });

    test('saiu offline: abre offline', () async {
      servidor.cadastro = {
        'verificacao': 'aprovada',
        'online': false,
        'profissoes': [],
      };
      await profissional.carregarDoServidor();
      expect(profissional.online, isFalse);
      expect(servidor.online, isEmpty);
    });

    test('sem a posição agora, continua online (última conhecida)', () async {
      pegarPosicao = () async => null;
      await profissional.retomarOnline();
      expect(profissional.online, isTrue);
    });

    test('conta pausada não volta online', () async {
      // RN-79: três abandonos pausam a conta.
      for (var i = 0; i < 3; i++) {
        profissional.registrarAbandono();
      }
      expect(profissional.pausada, isTrue);
      await profissional.retomarOnline();
      expect(profissional.online, isFalse);
    });

    test('#330: "Ficar offline" com o GPS ainda buscando não religa', () async {
      final gps = Completer<Posicao?>();
      pegarPosicao = () => gps.future;
      final abrindo = profissional.retomarOnline();
      profissional.ficarOnline(false);
      gps.complete(const Posicao(-23.55, -46.63));
      await abrindo;
      expect(profissional.online, isFalse);
      expect(servidor.online, [
        {'p_online': false},
      ]);
      expect(servidor.posicoes, isEmpty);
      expect(fundo.ligado, isNull);
    });

    test('#330: ficou offline em outro aparelho: este também mostra', () async {
      fundo.sempre = true;
      await profissional.entrarOnline();
      final mandar = fundo.ligado!;
      servidor.aceitaPosicao = false;
      mandar(const Posicao(-23.6, -46.7));
      await pumpEventQueue();
      expect(profissional.online, isFalse);
      expect(fundo.ligado, isNull);
      // Sem religar e sem repetir o offline.
      expect(servidor.online, hasLength(1));
    });

    test('"Ficar offline" avisa o servidor e para a localização', () async {
      fundo.sempre = true;
      expect(await profissional.entrarOnline(), isNull);
      expect(fundo.ligado, isNotNull);
      profissional.ficarOnline(false);
      expect(profissional.online, isFalse);
      expect(fundo.ligado, isNull);
      expect(servidor.online.last, {'p_online': false});
    });
  });

  group('RN-337: localização com o app fechado', () {
    testWidgets('#275: localização desligada avisa no Início', (t) async {
      addTearDown(() => semLocalizacao.value = false);
      await t.runAsync(profissional.entrarOnline);
      await t.pumpWidget(
        MaterialApp(
          theme: tatuTheme(),
          home: const HomeProfissionalPage(chamadoEm: Duration(hours: 1)),
        ),
      );
      await t.pump();
      expect(find.textContaining('Localização desligada'), findsNothing);
      semLocalizacao.value = true;
      await t.pump();
      expect(find.textContaining('Localização desligada'), findsOneWidget);
      profissional.ficarOnline(false);
      await t.pump();
    });

    test('com "Permitir sempre", cada posição em segundo plano vai ao '
        'servidor', () async {
      fundo.sempre = true;
      await profissional.entrarOnline();
      expect(profissional.localizacaoSempre, isTrue);
      fundo.ligado!(const Posicao(-23.6, -46.7));
      await Future<void>.delayed(Duration.zero);
      expect(servidor.posicoes.last, {'p_lat': -23.6, 'p_lng': -46.7});
      expect(servidor.online, hasLength(1));
    });

    test(
      'sem "sempre": vai a posição de agora e nada em segundo plano',
      () async {
        await profissional.entrarOnline();
        expect(servidor.online.last['p_online'], isTrue);
        expect(profissional.localizacaoSempre, isFalse);
        expect(fundo.ligado, isNull);
      },
    );

    test('os dois avisos fixos do Android usam o ícone do Tatu (#322)', () {
      for (final aCaminho in [true, false]) {
        final icone = LocalizacaoFundoAparelho.avisoFixo(aCaminho: aCaminho)
            .notificationIcon;
        expect(icone.name, 'ic_aviso');
        expect(icone.defType, 'drawable');
      }
      // O APK de produção não pode apagar o desenho.
      expect(
        File('android/app/src/main/res/raw/keep.xml').readAsStringSync(),
        contains('@drawable/ic_aviso'),
      );
    });

    testWidgets('painel online sem "sempre" não avisa nada (#322)', (t) async {
      t.view.physicalSize = const Size(1179, 2556);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.runAsync(
        () => withClock(Clock.fixed(DateTime(2026, 12, 9, 14, 5)), () async {
          await profissional.entrarOnline();
        }),
      );
      await t.pumpWidget(
        MaterialApp(
          theme: tatuTheme(),
          home: const HomeProfissionalPage(chamadoEm: Duration(hours: 1)),
        ),
      );
      await t.pump();
      expect(
        find.text('Buscando chamados… Pode fechar o app.'),
        findsOneWidget,
      );
      expect(find.textContaining('Sem localização'), findsNothing);
      profissional.ficarOnline(false);
      await t.pump();
    });

    testWidgets('1ª vez online: explica e pede "Permitir sempre"; depois '
        'não pergunta mais', (t) async {
      await t.pumpWidget(
        MaterialApp(
          theme: tatuTheme(),
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () => explicarLocalizacaoSempre(c),
              child: const Text('online'),
            ),
          ),
        ),
      );
      await t.tap(find.text('online'));
      await t.pumpAndSettle();
      expect(
        find.text('Para receber chamados com o app fechado'),
        findsOneWidget,
      );
      await t.tap(find.text('Permitir sempre'));
      await t.pumpAndSettle();
      expect(fundo.pediu, isTrue);
      expect(find.byType(LocalizacaoSemprePage), findsNothing);
      // Já tem "sempre" (e já explicou): não aparece de novo.
      await t.tap(find.text('online'));
      await t.pumpAndSettle();
      expect(find.byType(LocalizacaoSemprePage), findsNothing);
    });
  });
}
