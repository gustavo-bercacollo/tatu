import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/ao_vivo.dart';
import 'package:tatu/data/ao_vivo_servidor.dart';
import 'package:tatu/data/aviso_mensagem.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/conversas_profissional.dart';
import 'package:tatu/data/conversas_servidor.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/pedido_servidor.dart';
import 'package:tatu/features/cliente/mensagens/chat_page.dart';
import 'package:tatu/features/cliente/mensagens/mensagens_page.dart';
import 'package:tatu/features/profissional/chamado/chat_profissional_page.dart';
import 'package:tatu/features/profissional/mensagens/mensagens_profissional_page.dart';
import 'package:tatu/shared/widgets/ao_vivo_chat.dart';
import 'package:tatu/shared/widgets/chat.dart';
import 'package:tatu/shared/widgets/esqueleto.dart';

/// RN-372: "digitando…", chegou e lida, nos dois lados.
class _Rede implements RedeAoVivo {
  final sinais = <(String, String, bool)>[];
  Map<String, bool> ouvindo = const {};

  @override
  void ouvir(Map<String, bool> conversas) => ouvindo = conversas;

  @override
  void mandar(String conversa, String evento, {required bool souCliente}) =>
      sinais.add((conversa, evento, souCliente));
}

class _Servidor implements Login {
  final chamadas = <(String, Map<String, Object?>)>[];
  final respostas = <String, Object?>{};
  Object? erro;

  @override
  bool get ativo => true;

  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async {
    chamadas.add((nome, dados));
    if (erro case final e?) throw e;
    return respostas[nome];
  }

  List<Map<String, Object?>> de(String nome) => [
    for (final (n, d) in chamadas)
      if (n == nome) d,
  ];

  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('$i');
}

String _h(String hora) =>
    DateTime.parse('2026-12-22T$hora:00').toUtc().toIso8601String();
DateTime _d(String hora) => DateTime.parse('2026-12-22T$hora:00');

Map<String, Object?> _linha({
  bool souCliente = true,
  String situacao = 'negociando',
  List<(String, bool, String)> mensagens = const [
    ('Oi! Vi as fotos do vazamento.', false, '14:30'),
    ('Consegue vir hoje?', true, '14:31'),
  ],
  String? recebida,
  String? lida,
  int naoLidas = 0,
}) => {
  'id': 'c1',
  'sou_cliente': souCliente,
  'cliente': 'Ana',
  'cliente_genero': 'mulher',
  'profissional': 'Luiza Souza',
  'profissional_genero': 'mulher',
  'pedido': {
    'id': 'p1',
    'profissao': 'Encanador',
    'descricao': 'Vazamento na pia',
    'modo': 'local',
    'bairro': 'Vila Mariana',
    'situacao': situacao,
  },
  'mensagens': [
    for (final (t, minha, em) in mensagens)
      {'texto': t, 'minha': minha, 'criada_em': _h(em)},
  ],
  'nao_lidas': naoLidas,
  if (recebida != null) 'outro_recebida_ate': _h(recebida),
  if (lida != null) 'outro_lida_ate': _h(lida),
};

void main() {
  late _Rede rede;
  final lidas = <(String, DateTime?)>[];

  setUp(() {
    conversas.limpar();
    conversasProfissional.limpar();
    aoVivo.segundoPlano = false;
    rede = _Rede();
    aoVivo.rede = rede;
    lidas.clear();
    ConversasRepo.aoLer = (id, ate) => lidas.add((id, ate));
    ConversasProfissionalRepo.aoLer = (id, ate) => lidas.add((id, ate));
  });
  tearDown(() {
    aoVivo
      ..limpar()
      ..rede = null
      ..aoMudarTela = null
      ..segundoPlano = false;
    ConversasRepo.aoLer = null;
    ConversasProfissionalRepo.aoLer = null;
    avisoMensagem.fechar();
    conversas.limpar();
    conversasProfissional.limpar();
  });

  void aplicar(Map<String, Object?> linha) =>
      withClock(Clock.fixed(_d('14:32')), () => aplicarConversas([linha]));

  Future<void> tela(
    WidgetTester t,
    Widget pagina, {
    double largura = 393,
    double letra = 1,
    bool reduzir = false,
  }) async {
    t.view.physicalSize = Size(largura, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        builder: (c, f) => MediaQuery(
          data: MediaQuery.of(c).copyWith(
            textScaler: TextScaler.linear(letra),
            disableAnimations: reduzir,
          ),
          child: f!,
        ),
        home: pagina,
      ),
    );
    await t.pump();
    await t.pump();
  }

  Widget chat({required bool cliente}) {
    if (cliente) return ChatPage(conversa: conversas.conversas.single);
    final c = conversasProfissional.conversas.single;
    return ChatProfissionalPage(chamado: c.chamado, conversa: c);
  }

  final pontos = find.descendant(
    of: find.byType(BalaoDigitando),
    matching: find.byWidgetPredicate(
      (w) =>
          w is Container &&
          w.decoration is BoxDecoration &&
          (w.decoration! as BoxDecoration).shape == BoxShape.circle,
    ),
  );

  /// Quanto cada pontinho está acima do meio do balão.
  List<double> alturas(WidgetTester t) {
    final meio = t.getCenter(find.byType(BalaoDigitando)).dy;
    return [for (var i = 0; i < 3; i++) meio - t.getCenter(pontos.at(i)).dy];
  }

  List<double> opacidades(WidgetTester t) => [
    for (final p in t.widgetList<Container>(pontos))
      (p.decoration! as BoxDecoration).color!.a,
  ];

  Matcher perto(List<double> v) =>
      equals([for (final x in v) closeTo(x, 0.05)]);

  List<EstadoEnvio> riscos(WidgetTester t) => [
    for (final r in t.widgetList<Risquinho>(find.byType(Risquinho))) r.estado,
  ];

  for (final cliente in [true, false]) {
    final lado = cliente ? 'cliente' : 'profissional';
    final outro = cliente ? 'Luiza' : 'Ana';

    group('$lado:', () {
      testWidgets('digitando na lista, no topo e nos pontinhos; some em 5 s', (
        t,
      ) async {
        aplicar(_linha(souCliente: cliente));
        await tela(
          t,
          cliente ? const MensagensPage() : const MensagensProfissionalPage(),
        );
        expect(find.text('digitando…'), findsNothing);
        aoVivo.sinal('c1', 'digitando');
        await t.pump();
        expect(find.text('digitando…'), findsOneWidget);
        expect(find.text('Consegue vir hoje?'), findsNothing);

        await tela(t, chat(cliente: cliente));
        expect(find.text('digitando…'), findsOneWidget);
        expect(find.byType(BalaoDigitando), findsOneWidget);
        expect(find.bySemanticsLabel('$outro está digitando'), findsOneWidget);

        // Um sinal novo segura por mais 5 s.
        await t.pump(const Duration(seconds: 3));
        aoVivo.sinal('c1', 'digitando');
        await t.pump(const Duration(seconds: 4));
        expect(find.byType(BalaoDigitando), findsOneWidget);
        await t.pump(const Duration(seconds: 2));
        expect(find.byType(BalaoDigitando), findsNothing);
        expect(find.text('digitando…'), findsNothing);
      });

      testWidgets('os pontinhos pulam um depois do outro, sem parar', (
        t,
      ) async {
        Brilho.animar = true;
        addTearDown(() => Brilho.animar = false);
        aplicar(_linha(souCliente: cliente));
        await tela(t, chat(cliente: cliente));
        aoVivo.sinal('c1', 'digitando');
        await t.pump();
        await t.pump();
        // Cada um chega ao alto (6) no meio dos seus 520 ms, 160 ms depois
        // do anterior.
        await t.pump(const Duration(milliseconds: 260));
        expect(alturas(t)[0], closeTo(6, 0.05));
        await t.pump(const Duration(milliseconds: 160));
        expect(alturas(t)[1], closeTo(6, 0.05));
        await t.pump(const Duration(milliseconds: 160));
        expect(alturas(t)[2], closeTo(6, 0.05));
        expect(alturas(t)[0], closeTo(0, 0.05));
        await t.pump(const Duration(milliseconds: 320));
        expect(alturas(t), perto([0, 0, 0]));
        // 1.200 ms depois, de novo.
        await t.pump(const Duration(milliseconds: 560));
        expect(alturas(t)[0], closeTo(6, 0.05));
        aoVivo.sinal('c1', 'parou');
        await t.pump();
      });

      testWidgets('com "reduzir movimento", acendem em ordem sem pular', (
        t,
      ) async {
        Brilho.animar = true;
        addTearDown(() => Brilho.animar = false);
        aplicar(_linha(souCliente: cliente));
        await tela(t, chat(cliente: cliente), reduzir: true);
        aoVivo.sinal('c1', 'digitando');
        await t.pump();
        await t.pump();
        expect(opacidades(t), perto([0.35, 0.35, 0.35]));
        for (var i = 0; i < 3; i++) {
          await t.pump(Duration(milliseconds: i == 0 ? 260 : 160));
          expect(opacidades(t)[i], closeTo(1, 0.01));
          expect(alturas(t), perto([0, 0, 0]));
        }
        expect(opacidades(t)[0], closeTo(0.35, 0.01));
        await t.pump(const Duration(milliseconds: 880));
        expect(opacidades(t)[0], closeTo(1, 0.01));
        expect(alturas(t), perto([0, 0, 0]));
        aoVivo.sinal('c1', 'parou');
        await t.pump();
      });

      testWidgets('o movimento não recomeça quando a conversa atualiza', (
        t,
      ) async {
        Brilho.animar = true;
        addTearDown(() => Brilho.animar = false);
        aplicar(_linha(souCliente: cliente));
        await tela(t, chat(cliente: cliente));
        aoVivo.sinal('c1', 'digitando');
        await t.pump();
        await t.pump();
        await t.pump(const Duration(milliseconds: 420));
        final antes = alturas(t);
        expect(antes[1], closeTo(6, 0.05));
        final estado = t.state(find.byType(BalaoDigitando));
        // Um sinal novo e uma mensagem minha, que empurra o balão na lista;
        // depois a conversa volta do servidor.
        aoVivo.sinal('c1', 'digitando');
        await t.enterText(find.byType(TextField), 'Portão azul.');
        await t.pump();
        await t.tap(find.bySemanticsLabel('Enviar mensagem'));
        await t.pump();
        aplicar(
          _linha(
            souCliente: cliente,
            recebida: '14:31',
            mensagens: [
              ('Oi! Vi as fotos do vazamento.', false, '14:30'),
              ('Consegue vir hoje?', true, '14:31'),
              ('Portão azul.', true, '14:32'),
            ],
          ),
        );
        await t.pump();
        expect(find.text('Portão azul.'), findsOneWidget);
        expect(t.state(find.byType(BalaoDigitando)), same(estado));
        expect(alturas(t), perto(antes));
        aoVivo.sinal('c1', 'parou');
        await t.pump();
      });

      testWidgets('some com "parou" e quando a mensagem chega', (t) async {
        aplicar(_linha(souCliente: cliente));
        await tela(t, chat(cliente: cliente));
        aoVivo.sinal('c1', 'digitando');
        await t.pump();
        aoVivo.sinal('c1', 'parou');
        await t.pump();
        expect(find.byType(BalaoDigitando), findsNothing);

        aoVivo.sinal('c1', 'digitando');
        await t.pump();
        aplicar(
          _linha(
            souCliente: cliente,
            mensagens: [
              ('Oi! Vi as fotos do vazamento.', false, '14:30'),
              ('Consegue vir hoje?', true, '14:31'),
              ('Chego já', false, '14:32'),
            ],
          ),
        );
        await t.pump();
        expect(find.byType(BalaoDigitando), findsNothing);
        expect(find.text('Chego já'), findsOneWidget);
      });

      testWidgets('meu sinal: 1 a cada 3 s; "parou" ao apagar e ao sair', (
        t,
      ) async {
        aplicar(_linha(souCliente: cliente));
        await tela(t, chat(cliente: cliente));
        await withClock(Clock.fixed(_d('14:32')), () async {
          await t.enterText(find.byType(TextField), 'O');
          await t.enterText(find.byType(TextField), 'Oi');
          await t.enterText(find.byType(TextField), 'Oi!');
        });
        expect(rede.sinais, [('c1', 'digitando', cliente)]);
        await withClock(
          Clock.fixed(_d('14:32').add(const Duration(seconds: 3))),
          () => t.enterText(find.byType(TextField), 'Oi! T'),
        );
        expect(rede.sinais, hasLength(2));
        await t.enterText(find.byType(TextField), '');
        expect(rede.sinais.last, ('c1', 'parou', cliente));
        await t.enterText(find.byType(TextField), 'Tudo');
        await tela(t, const SizedBox());
        expect(rede.sinais.last, ('c1', 'parou', cliente));
        expect(rede.sinais, hasLength(5));
      });

      testWidgets('risquinhos: só a hora, enviada, chegou e lida', (t) async {
        aplicar(_linha(souCliente: cliente));
        await tela(t, chat(cliente: cliente));
        expect(riscos(t), [EstadoEnvio.enviada]);
        expect(
          find.bySemanticsLabel('Consegue vir hoje?, 14:31, enviada'),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel('Oi! Vi as fotos do vazamento., 14:30'),
          findsOneWidget,
        );
        aplicar(_linha(souCliente: cliente, recebida: '14:31'));
        await t.pump();
        expect(riscos(t), [EstadoEnvio.chegou]);
        aplicar(_linha(souCliente: cliente, recebida: '14:31', lida: '14:31'));
        await t.pump();
        expect(riscos(t), [EstadoEnvio.lida]);
        // Nunca volta para trás.
        aplicar(_linha(souCliente: cliente));
        await t.pump();
        expect(riscos(t), [EstadoEnvio.lida]);

        // A nova: só a hora até o servidor aceitar.
        await t.enterText(find.byType(TextField), 'Portão azul.');
        await t.pump();
        await t.tap(find.bySemanticsLabel('Enviar mensagem'));
        await t.pump();
        expect(find.text('Portão azul.'), findsOneWidget);
        expect(riscos(t), [EstadoEnvio.lida]);
        mensagemGravada('p1', 'Portão azul.', _h('14:33'));
        await t.pump();
        expect(riscos(t), [EstadoEnvio.lida, EstadoEnvio.enviada]);
        expect(rede.sinais.map((s) => s.$2), isNot(contains('parou')));
      });

      testWidgets('na lista, o risquinho só quando a última é minha', (
        t,
      ) async {
        aplicar(_linha(souCliente: cliente, lida: '14:31'));
        await tela(
          t,
          cliente ? const MensagensPage() : const MensagensProfissionalPage(),
        );
        expect(riscos(t), [EstadoEnvio.lida]);
        aplicar(
          _linha(
            souCliente: cliente,
            mensagens: [
              ('Consegue vir hoje?', true, '14:31'),
              ('Chego já', false, '14:32'),
            ],
          ),
        );
        conversas.limpar();
        conversasProfissional.limpar();
        aplicar(
          _linha(
            souCliente: cliente,
            mensagens: [
              ('Consegue vir hoje?', true, '14:31'),
              ('Chego já', false, '14:32'),
            ],
          ),
        );
        await t.pump();
        expect(riscos(t), isEmpty);
      });

      testWidgets('lida só com a conversa na tela e o app na frente', (
        t,
      ) async {
        aplicar(_linha(souCliente: cliente));
        expect(lidas, isEmpty);
        await tela(t, chat(cliente: cliente));
        expect(lidas.last, ('c1', _d('14:31')));

        List<(String, bool, String)> ate(int n) => [
          ('Oi! Vi as fotos do vazamento.', false, '14:30'),
          ('Consegue vir hoje?', true, '14:31'),
          for (var i = 0; i < n; i++) ('Nova $i', false, '14:3${2 + i}'),
        ];
        lidas.clear();
        aplicar(_linha(souCliente: cliente, mensagens: ate(1)));
        await t.pump();
        expect(lidas.last, ('c1', _d('14:32')));

        // App em segundo plano: chegou, mas não foi lida.
        lidas.clear();
        aoVivo.segundoPlano = true;
        aplicar(_linha(souCliente: cliente, mensagens: ate(2)));
        await t.pump();
        expect(lidas, isEmpty);
        aoVivo.segundoPlano = false;
        await t.pump();
        expect(lidas.last, ('c1', _d('14:33')));

        // Outra tela por cima: também não.
        lidas.clear();
        final nav = t.state<NavigatorState>(find.byType(Navigator).first);
        nav.push(MaterialPageRoute<void>(builder: (_) => const SizedBox()));
        await t.pumpAndSettle();
        aplicar(_linha(souCliente: cliente, mensagens: ate(3)));
        await t.pump();
        expect(lidas, isEmpty);
        nav.pop();
        await t.pumpAndSettle();
        expect(lidas.last, ('c1', _d('14:34')));
      });

      testWidgets('textos iguais: cada um com o seu risquinho', (t) async {
        aplicar(
          _linha(
            souCliente: cliente,
            mensagens: [('Oi', true, '14:30'), ('Oi', true, '14:31')],
            recebida: '14:31',
            lida: '14:30',
          ),
        );
        await tela(t, chat(cliente: cliente));
        expect(riscos(t), [EstadoEnvio.lida, EstadoEnvio.chegou]);
      });

      testWidgets('resposta do envio perdida: a lista traz a hora', (t) async {
        aplicar(_linha(souCliente: cliente));
        await tela(t, chat(cliente: cliente));
        await t.enterText(find.byType(TextField), 'Portão azul.');
        await t.pump();
        await t.tap(find.bySemanticsLabel('Enviar mensagem'));
        await t.pump();
        expect(riscos(t), [EstadoEnvio.enviada]);
        aplicar(
          _linha(
            souCliente: cliente,
            mensagens: [
              ('Oi! Vi as fotos do vazamento.', false, '14:30'),
              ('Consegue vir hoje?', true, '14:31'),
              ('Portão azul.', true, '14:32'),
            ],
            recebida: '14:32',
          ),
        );
        await t.pump();
        expect(find.text('Portão azul.'), findsOneWidget);
        expect(riscos(t), [EstadoEnvio.chegou, EstadoEnvio.chegou]);
      });

      testWidgets('quem está no fim continua no fim; quem subiu fica', (
        t,
      ) async {
        aplicar(
          _linha(
            souCliente: cliente,
            mensagens: [
              for (var i = 0; i < 30; i++)
                ('Mensagem $i', i.isEven, '14:${10 + i ~/ 2}'),
            ],
          ),
        );
        await tela(t, chat(cliente: cliente));
        await t.pumpAndSettle();
        final p = t
            .state<ScrollableState>(
              find
                  .descendant(
                    of: find.byType(TelaChat),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            )
            .position;
        p.jumpTo(p.maxScrollExtent);
        await t.pumpAndSettle();
        aoVivo.sinal('c1', 'digitando');
        await t.pumpAndSettle();
        expect(p.pixels, p.maxScrollExtent);
        expect(
          t.getRect(find.byType(BalaoDigitando)).bottom,
          lessThanOrEqualTo(t.getRect(find.byType(BarraMensagem)).top),
        );
        aoVivo.sinal('c1', 'parou');
        await t.pumpAndSettle();
        p.jumpTo(100);
        await t.pumpAndSettle();
        aoVivo.sinal('c1', 'digitando');
        await t.pumpAndSettle();
        expect(p.pixels, 100);
        aoVivo.sinal('c1', 'parou');
      });
    });
  }

  group('balão:', () {
    Future<void> balao(
      WidgetTester t,
      String texto, {
      double largura = 360,
      double letra = 1,
      bool minha = true,
    }) => tela(
      t,
      Scaffold(
        body: Column(
          children: [
            BalaoChat(
              texto: texto,
              minha: minha,
              hora: '14:31',
              estado: minha ? EstadoEnvio.lida : null,
            ),
          ],
        ),
      ),
      largura: largura,
      letra: letra,
    );

    for (final letra in [1.0, 1.3]) {
      testWidgets('curto, longo e emoji não estouram (letra $letra)', (
        t,
      ) async {
        for (final texto in [
          'Oi',
          '👍',
          'Consegue vir hoje?',
          'Estou em casa até 18h.',
          'A pia da cozinha está vazando desde ontem e molhou o armário todo.',
          'Palavramuitocompridasemespaçoquenãocabeemumalinhasódobalãodochat',
        ]) {
          for (final minha in [true, false]) {
            await balao(t, texto, letra: letra, minha: minha);
            expect(t.takeException(), isNull, reason: texto);
            final caixa = t.getRect(find.byType(TextoComHora));
            final hora = t.getRect(find.byType(HoraDaMensagem));
            expect(hora.right, closeTo(caixa.right, 0.5), reason: texto);
            expect(hora.left, greaterThanOrEqualTo(caixa.left));
          }
        }
      });
    }

    testWidgets('a hora fica na última linha, ou ganha a dela', (t) async {
      await balao(t, 'Oi');
      final curta = t.getSize(find.byType(TextoComHora)).height;
      expect(curta, closeTo(17 * 1.3, 1));
      // Largura exata em que o texto cabe, mas a hora não.
      await tela(
        t,
        Center(
          child: SizedBox(
            width: 17.0 * 6,
            child: Material(
              child: Align(
                child: TextoComHora(
                  texto: const Text('abcdef', style: TextStyle(fontSize: 17)),
                  hora: const HoraDaMensagem('14:31', cor: Colors.black),
                ),
              ),
            ),
          ),
        ),
      );
      final texto = t.getRect(find.text('abcdef'));
      final hora = t.getRect(find.byType(HoraDaMensagem));
      expect(hora.top, greaterThanOrEqualTo(texto.bottom));
    });

    testWidgets('sem hora continua como antes; o contato segue oculto', (
      t,
    ) async {
      final s = t.ensureSemantics();
      await tela(t, const Scaffold(body: BalaoChat(texto: 'Oi', minha: true)));
      expect(find.byType(TextoComHora), findsNothing);
      await balao(t, 'Me liga no 11 98888-7777', minha: false);
      expect(find.bySemanticsLabel(RegExp('98888')), findsNothing);
      expect(
        find.bySemanticsLabel(RegExp('contato oculto, 14:31')),
        findsOneWidget,
      );
      s.dispose();
    });

    testWidgets('foto e documento têm a hora e o risquinho', (t) async {
      await tela(
        t,
        const Scaffold(
          body: Column(
            children: [
              BalaoChat(
                foto: true,
                minha: true,
                hora: '14:31',
                estado: EstadoEnvio.chegou,
              ),
              BalaoArquivo(
                nome: 'orcamento.pdf',
                detalhe: 'PDF · Toque para abrir',
                minha: true,
                hora: '14:32',
                estado: EstadoEnvio.lida,
              ),
            ],
          ),
        ),
        largura: 360,
        letra: 1.3,
      );
      expect(t.takeException(), isNull);
      expect(riscos(t), [EstadoEnvio.chegou, EstadoEnvio.lida]);
      expect(find.bySemanticsLabel('14:31, chegou'), findsOneWidget);
    });
  });

  group('canais:', () {
    test('a aberta e as em andamento, no máximo 10', () {
      withClock(
        Clock.fixed(_d('14:32')),
        () => aplicarConversas([
          for (var i = 0; i < 14; i++)
            {
              ..._linha(situacao: i == 13 ? 'concluido' : 'negociando'),
              'id': 'c$i',
              'profissional': 'Pessoa $i',
              'pedido': {
                'id': 'p$i',
                'profissao': 'Encanador',
                'situacao': i == 13 ? 'concluido' : 'negociando',
              },
            },
        ]),
      );
      expect(conversasParaOuvir(), hasLength(maximoDeCanais));
      expect(conversasParaOuvir().keys, isNot(contains('c13')));
      final aberta = conversas.conversas.last;
      conversas.conversaNaTela = () => aberta;
      addTearDown(() => conversas.conversaNaTela = null);
      expect(conversasParaOuvir().keys.first, 'c13');
      expect(conversasParaOuvir()['c13'], isTrue);
    });

    test('app em segundo plano: paro de escrever', () {
      aoVivo.escrevi('c1', souCliente: true);
      aoVivo.segundoPlano = true;
      expect(rede.sinais.last, ('c1', 'parou', true));
      aoVivo.escrevi('c1', souCliente: true);
      expect(rede.sinais, hasLength(2));
    });
  });

  group('servidor:', () {
    late Login antes;
    late _Servidor servidor;
    setUp(() {
      antes = login;
      login = servidor = _Servidor();
      conta.pessoaId = 'eu${DateTime.now().microsecondsSinceEpoch}';
    });
    tearDown(() {
      login = antes;
      conta.pessoaId = null;
    });

    test('avisa que recebeu uma vez, e de novo se falhou', () async {
      servidor.erro = const ErroSemConexao();
      await avisarRecebidas({'c1': _d('14:31')});
      servidor.erro = null;
      await avisarRecebidas({'c1': _d('14:31')});
      await avisarRecebidas({'c1': _d('14:31')});
      await avisarRecebidas({'c1': _d('14:30')});
      expect(servidor.de('recebi_mensagens'), hasLength(2));
      expect(servidor.de('recebi_mensagens').last['p_ate'], {
        'c1': _h('14:31'),
      });
      await avisarRecebidas({'c1': _d('14:32')});
      expect(servidor.de('recebi_mensagens'), hasLength(3));
    });

    test('a lista avisa até a última do outro lado, sem marcar lida', () async {
      servidor.respostas['minhas_conversas'] = [_linha()];
      await carregarConversas();
      await pumpEventQueue();
      expect(servidor.de('recebi_mensagens').single['p_ate'], {
        'c1': _h('14:30'),
      });
      expect(lidas, isEmpty);
    });

    test(
      'durante o pedido: chegou e lida vêm pela conversa do pedido',
      () async {
        aplicarConversas([_linha()]);
        final p = PonteServidor();
        addTearDown(() {
          p.fechar();
          reabrirConversaCliente = null;
          reabrirConversaProfissional = null;
          pedidoAcompanhado = null;
          pedidoEmConversa = null;
        });
        servidor.respostas['conversa_do_pedido'] = {
          'situacao': 'negociando',
          'conversa': 'c1',
          'outro_recebida_ate': _h('14:31'),
          'outro_lida_ate': _h('14:31'),
          'mensagens': [
            {'id': 'm9', 'texto': 'Chego já', 'criada_em': _h('14:32')},
          ],
        };
        reabrirConversaCliente!('p1');
        await pumpEventQueue();
        final c = conversas.conversas.single;
        expect(c.estadoDaUltima, EstadoEnvio.lida);
        expect(servidor.de('recebi_mensagens').last['p_ate'], {
          'c1': _h('14:32'),
        });
        expect(aoVivo.conversaDo('p1'), 'c1');
      },
    );
  });

  // O buraco que existia: com a conversa aberta durante o pedido, a
  // mensagem que chegava não avisava que foi lida.
  testWidgets('cliente: conversa aberta durante o pedido marca lida', (
    t,
  ) async {
    aplicar(_linha());
    await tela(t, chat(cliente: true));
    lidas.clear();
    conversas.receberMensagem(
      conversas.conversas.single,
      'Chego já',
      em: _d('14:32'),
    );
    await t.pump();
    expect(lidas.last, ('c1', _d('14:32')));
    expect(conversas.conversas.single.naoLidas, 0);
  });

  test('profissional: a hora de cada mensagem, com marcas no meio', () {
    final r = [
      MensagemComHora('Oi', false, _d('14:30')),
      MensagemComHora('Oi', true, _d('14:31')),
      MensagemComHora('Tchau', false, _d('14:32')),
    ];
    final h = comHoras([
      ('Oi', false),
      ('\u0001nota:x', true),
      ('Oi', true),
      ('\u0001denunciada', false),
    ], r);
    expect([for (final m in h) m?.em], [_d('14:30'), null, _d('14:31'), null]);
  });
}
