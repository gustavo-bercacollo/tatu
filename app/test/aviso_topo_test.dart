import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_medidas.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/core/vibracao.dart';
import 'package:tatu/data/aviso_mensagem.dart';
import 'package:tatu/data/conexao.dart';
import 'package:tatu/shared/widgets/avatar_iniciais.dart';
import 'package:tatu/shared/widgets/aviso_mensagem.dart';
import 'package:tatu/shared/widgets/aviso_topo.dart';
import 'package:tatu/shared/widgets/faixa_conexao.dart';

/// RN-374 (#365): a pílula do aviso no topo.
late BuildContext _tela;
MensagemChegou? _aberta;
var _tocouNaTela = 0;

Future<void> _app(
  WidgetTester t, {
  double largura = 393,
  double letra = 1,
  bool reduzir = false,
  bool leitor = false,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = Size(largura, 852);
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: Size(largura, 852),
        textScaler: TextScaler.linear(letra),
        disableAnimations: reduzir,
        accessibleNavigation: leitor,
      ),
      child: MaterialApp(
        theme: tatuTheme(),
        builder: (_, child) => ComFaixaConexao(
          child: ComAvisoMensagem(aoAbrir: (m) => _aberta = m, child: child!),
        ),
        home: Scaffold(
          body: Builder(
            builder: (c) {
              _tela = c;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _tocouNaTela++,
                child: const SizedBox.expand(),
              );
            },
          ),
        ),
      ),
    ),
  );
}

void _avisar(
  TipoAvisoTopo tipo,
  String titulo, {
  String texto = '',
  bool seguranca = false,
  Duration? duracao,
}) => mostrarAvisoTopo(
  _tela,
  tipo: tipo,
  titulo: titulo,
  texto: texto,
  seguranca: seguranca,
  duracao: duracao,
);

MensagemChegou _msg(String texto, {bool Function()? jaNaTela}) =>
    MensagemChegou(
      nome: 'Luiza',
      texto: texto,
      pedido: 'p1',
      doProfissional: false,
      jaNaTela: jaNaTela,
    );

final _pilula = find.byKey(AreaAvisos.chavePilula);
Rect _caixa(WidgetTester t) => t.getRect(_pilula);

const _s = Duration(seconds: 1);

void main() {
  // A fonte de verdade: a de teste é bem mais larga.
  setUpAll(() async {
    final inter = FontLoader('Inter');
    for (final peso in [400, 600]) {
      final f = File('assets/fonts/Inter-$peso.ttf').readAsBytesSync();
      inter.addFont(Future.value(ByteData.sublistView(f)));
    }
    await inter.load();
  });

  setUp(() {
    _aberta = null;
    _tocouNaTela = 0;
    Vibracao.esquecer();
    avisoMensagem.fechar();
  });

  test('o tempo depende do tamanho do texto; erro, no mínimo 4 s', () {
    Duration t(TipoAvisoTopo tipo, int letras) =>
        tempoDoAviso(tipo, 'a' * letras, '');
    expect(t(TipoAvisoTopo.certo, 5), const Duration(milliseconds: 2500));
    expect(t(TipoAvisoTopo.certo, 60), const Duration(milliseconds: 4500));
    expect(t(TipoAvisoTopo.info, 300), const Duration(seconds: 7));
    expect(t(TipoAvisoTopo.erro, 5), const Duration(seconds: 4));
    expect(t(TipoAvisoTopo.erro, 80), const Duration(milliseconds: 5500));
  });

  testWidgets('cada tipo tem o seu ícone e some no tempo', (t) async {
    await _app(t);
    for (final tipo in TipoAvisoTopo.values) {
      _avisar(tipo, 'Aviso ${tipo.name}');
      await t.pump();
      expect(t.widget<IconeAviso>(find.byType(IconeAviso)).tipo, tipo);
      await t.pump(const Duration(milliseconds: 2400));
      expect(find.text('Aviso ${tipo.name}'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 1700));
      expect(find.byType(IconeAviso), findsNothing);
    }
  });

  testWidgets('dois seguidos: fica só o último', (t) async {
    await _app(t);
    _avisar(TipoAvisoTopo.certo, 'Primeiro');
    await t.pump();
    _avisar(TipoAvisoTopo.erro, 'Segundo');
    await t.pumpAndSettle();
    expect(find.text('Primeiro'), findsNothing);
    expect(find.text('Segundo'), findsOneWidget);
    expect(find.byType(IconeAviso), findsOneWidget);
    await t.pump(_s * 5);
  });

  testWidgets('a mensagem espera o aviso atual terminar', (t) async {
    await _app(t);
    _avisar(TipoAvisoTopo.certo, 'Região salva');
    await t.pump();
    avisoMensagem.chegou(_msg('Chego em 12 min.'));
    await t.pump();
    expect(find.text('Luiza'), findsNothing);
    await t.pump(_s * 3);
    expect(find.text('Região salva'), findsNothing);
    expect(find.text('Luiza'), findsOneWidget);
    expect(find.byType(AvatarIniciais), findsOneWidget);
    expect(find.byType(IconeAviso), findsNothing);
    await t.pump(const Duration(milliseconds: 4400));
    expect(find.text('Luiza'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('Luiza'), findsNothing);
    expect(avisoMensagem.atual, isNull);
  });

  testWidgets('RN-360: abriu a conversa enquanto esperava: não aparece', (
    t,
  ) async {
    await _app(t);
    var naConversa = false;
    _avisar(TipoAvisoTopo.certo, 'Região salva');
    avisoMensagem.chegou(_msg('Oi', jaNaTela: () => naConversa));
    await t.pump();
    naConversa = true;
    await t.pump(_s * 3);
    expect(find.text('Luiza'), findsNothing);
    expect(avisoMensagem.atual, isNull);
  });

  testWidgets('o aviso do alerta não é trocado antes do tempo', (t) async {
    await _app(t);
    _avisar(
      TipoAvisoTopo.erro,
      'O alerta ainda não saiu',
      seguranca: true,
      duracao: _s * 7,
    );
    await t.pump();
    _avisar(TipoAvisoTopo.certo, 'Foto atualizada');
    avisoMensagem.chegou(_msg('Oi'));
    await t.pump(const Duration(milliseconds: 6900));
    expect(find.text('O alerta ainda não saiu'), findsOneWidget);
    expect(find.text('Foto atualizada'), findsNothing);
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('Foto atualizada'), findsOneWidget);
    await t.pump(_s * 3);
    expect(find.text('Luiza'), findsOneWidget);
    await t.pump(_s * 6);
    expect(_pilula, findsNothing);
  });

  testWidgets('o alerta que espera não é jogado fora', (t) async {
    await _app(t);
    _avisar(TipoAvisoTopo.erro, 'Alerta 1', seguranca: true);
    _avisar(TipoAvisoTopo.certo, 'Alerta 2', seguranca: true);
    _avisar(TipoAvisoTopo.certo, 'Comum');
    await t.pump(const Duration(milliseconds: 4100));
    expect(find.text('Alerta 2'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 2600));
    expect(find.text('Comum'), findsOneWidget);
    await t.pump(_s * 3);
  });

  testWidgets('tocar e arrastar para cima fecham; o resto continua', (t) async {
    await _app(t);
    _avisar(TipoAvisoTopo.certo, 'Texto salvo');
    await t.pump();
    await t.tapAt(const Offset(10, 60)); // ao lado da pílula
    await t.tapAt(const Offset(200, 500));
    expect(_tocouNaTela, 2);
    await t.tap(find.text('Texto salvo'));
    await t.pump();
    expect(_pilula, findsNothing);

    _avisar(TipoAvisoTopo.certo, 'Texto salvo');
    await t.pump();
    await t.drag(find.text('Texto salvo'), const Offset(0, -40));
    await t.pump();
    expect(_pilula, findsNothing);
    expect(_tocouNaTela, 2);
  });

  testWidgets('tocar na mensagem abre a conversa; arrastar só fecha', (
    t,
  ) async {
    await _app(t);
    final m = _msg('Oi');
    avisoMensagem.chegou(m);
    await t.pump();
    await t.drag(find.text('Oi'), const Offset(0, -40));
    await t.pump();
    expect(_pilula, findsNothing);
    expect(_aberta, isNull);
    avisoMensagem.chegou(m);
    await t.pump();
    await t.tap(find.text('Oi'));
    await t.pump();
    expect(_aberta, m);
    expect(_pilula, findsNothing);
  });

  testWidgets('fica por cima do pop-up e continua na tela seguinte', (t) async {
    await _app(t);
    showDialog<void>(
      context: _tela,
      builder: (_) => const Dialog.fullscreen(child: Text('Pop-up')),
    ).ignore();
    await t.pumpAndSettle();
    _avisar(TipoAvisoTopo.certo, 'Texto salvo');
    await t.pump();
    expect(find.text('Texto salvo').hitTestable(), findsOneWidget);
    Navigator.of(_tela).pop();
    await t.pump();
    await t.pump(_s);
    expect(find.text('Pop-up'), findsNothing);
    expect(find.text('Texto salvo').hitTestable(), findsOneWidget);
    await t.pump(_s * 3);
  });

  testWidgets('com a faixa sem internet, a pílula fica embaixo dela', (
    t,
  ) async {
    addTearDown(() => conexao.definir(false));
    await _app(t);
    conexao.definir(true);
    await t.pumpAndSettle();
    final faixa = find.text('Sem internet. Verifique sua conexão.');
    expect(faixa, findsOneWidget);
    _avisar(TipoAvisoTopo.erro, 'Sem conexão');
    await t.pump();
    final fim = t.getRect(
      find.ancestor(of: faixa, matching: find.byType(Material)).first,
    );
    expect(_caixa(t).top, fim.bottom + TatuMedidas.topoPilula);
    await t.pump(_s * 5);
  });

  const longo =
      'Você ficou longe do endereço por mais de 5 min. Nada foi cobrado e '
      'conta 1 abandono.';
  for (final (largura, letra) in [(393.0, 1.0), (360.0, 1.0), (360.0, 1.3)]) {
    testWidgets('texto longo inteiro: largura $largura, letra $letra', (
      t,
    ) async {
      await _app(t, largura: largura, letra: letra);
      _avisar(TipoAvisoTopo.info, 'Atendimento encerrado', texto: longo);
      await t.pump();
      expect(t.takeException(), isNull);
      for (final s in ['Atendimento encerrado', longo]) {
        final p = t.renderObject<RenderParagraph>(find.text(s));
        expect(p.didExceedMaxLines, isFalse, reason: s);
      }
      final caixa = _caixa(t);
      expect(caixa.width, lessThanOrEqualTo(TatuMedidas.larguraPilula));
      expect(caixa.left, greaterThanOrEqualTo(TatuMedidas.margem));
      expect(caixa.center.dx, closeTo(largura / 2, 0.5));
      await t.pump(_s * 8);
    });
  }

  group('movimento', () {
    setUp(() => AreaAvisos.animar = true);
    tearDown(() => AreaAvisos.animar = false);

    testWidgets('desce em 420 ms, desenha o ícone e sobe em 240 ms', (t) async {
      await _app(t);
      _avisar(TipoAvisoTopo.certo, 'Texto salvo');
      await t.pump();
      await t.pump(const Duration(milliseconds: 60));
      expect(_caixa(t).top, lessThan(0));
      final icone = t.widget<IconeAviso>(find.byType(IconeAviso));
      await t.pump(const Duration(milliseconds: 360));
      expect(_caixa(t).top, closeTo(TatuMedidas.topoPilula, 0.1));
      expect(icone.desenho.value, lessThan(1));
      await t.pump(const Duration(milliseconds: 100));
      expect(icone.desenho.value, 1);
      await t.pump(const Duration(milliseconds: 1980)); // 2,5 s: sai
      await t.pump(const Duration(milliseconds: 230));
      expect(_pilula, findsOneWidget);
      await t.pump(const Duration(milliseconds: 20));
      await t.pump();
      expect(_pilula, findsNothing);
    });

    testWidgets('trocar não desce de novo; a largura acompanha', (t) async {
      await _app(t);
      _avisar(TipoAvisoTopo.certo, 'Oi');
      await t.pump();
      await t.pump(_s);
      final antes = _caixa(t);
      _avisar(TipoAvisoTopo.erro, 'Não deu para enviar', texto: 'Tente já.');
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(_caixa(t).top, antes.top);
      // O ícone não escapa da pílula enquanto ela cresce.
      for (final e in find.byType(IconeAviso).evaluate()) {
        final icone = t.getRect(find.byWidget(e.widget));
        expect(icone.left, greaterThan(_caixa(t).left));
      }
      expect(t.takeException(), isNull);
      await t.pump(const Duration(milliseconds: 150));
      await t.pump();
      expect(find.text('Oi'), findsNothing);
      expect(_caixa(t).width, greaterThan(antes.width));
      await t.pump(_s * 5);
      await t.pumpAndSettle();
    });

    testWidgets('mensagem que chega na saída entra depois', (t) async {
      await _app(t);
      _avisar(TipoAvisoTopo.certo, 'Texto salvo');
      await t.pump();
      await t.pump(const Duration(milliseconds: 2500));
      await t.pump(const Duration(milliseconds: 100));
      avisoMensagem.chegou(_msg('Oi'));
      await t.pump(const Duration(milliseconds: 200));
      await t.pump();
      expect(find.text('Oi'), findsOneWidget);
      await t.pump(_s * 6);
      await t.pumpAndSettle();
      expect(_pilula, findsNothing);
    });

    testWidgets('"Reduzir movimento": parada, com o ícone pronto', (t) async {
      await _app(t, reduzir: true);
      _avisar(TipoAvisoTopo.erro, 'Sem conexão');
      await t.pump();
      expect(_caixa(t).top, TatuMedidas.topoPilula);
      final icone = t.widget<IconeAviso>(find.byType(IconeAviso));
      expect(icone.desenho.value, 1);
      await t.pump(const Duration(milliseconds: 160));
      await t.pump(_s * 4);
      await t.pump(const Duration(milliseconds: 160));
      await t.pump();
      expect(_pilula, findsNothing);
    });
  });

  testWidgets('leitor de tela: lê uma vez e fica o dobro', (t) async {
    final h = t.ensureSemantics();
    await _app(t, leitor: true);
    _avisar(TipoAvisoTopo.erro, 'Sem conexão', texto: 'Tente de novo.');
    await t.pump();
    final lido = find.bySemanticsLabel('Erro. Sem conexão. Tente de novo.');
    expect(lido, findsOneWidget);
    expect(find.bySemanticsLabel('Sem conexão'), findsNothing);
    expect(
      t.getSemantics(lido),
      isSemantics(isLiveRegion: true, hasTapAction: true),
    );
    await t.pump(const Duration(milliseconds: 7900));
    expect(lido, findsOneWidget);
    await t.pump(const Duration(milliseconds: 200));
    expect(lido, findsNothing);
    h.dispose();
  });

  testWidgets('vibra no certo e no erro, sem repetir a da ação', (t) async {
    final vibrou = <Object?>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (c) async {
        if (c.method == 'HapticFeedback.vibrate') vibrou.add(c.arguments);
        return null;
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await _app(t);
    for (final tipo in TipoAvisoTopo.values) {
      _avisar(tipo, tipo.name);
      await t.pump(_s * 5);
    }
    expect(vibrou, [
      'HapticFeedbackType.lightImpact',
      'HapticFeedbackType.errorNotification',
    ]);
    vibrou.clear();
    Vibracao.leve(); // o código certo
    await t.pump(_s);
    _avisar(TipoAvisoTopo.certo, 'E-mail atualizado');
    await t.pump(_s * 4);
    expect(vibrou, hasLength(1));
  });

  // O tipo de cada aviso do app, conferido no próprio código.
  test('cada aviso tem o tipo da lista aprovada', () {
    const lista = {
      'certo': [
        'Avaliação enviada',
        'Recibo enviado',
        'PDF pronto',
        'Combinado',
        'Celular atualizado',
        'E-mail atualizado',
        'Foto atualizada',
        'Vamos te avisar',
        'Visita confirmada',
        'Sugestão enviada',
        'Identidade verificada',
        'Pedido de plano fixo enviado',
        r'${novo.primeiroNome} foi $adicionado',
        'Foto adicionada',
        'Região salva',
        'Texto salvo',
        'Aviso enviado',
        'Deslocamento recebido',
        'Visita cobrada',
        'Visita concluída',
        'Visita encerrada',
        'Endereço copiado',
      ],
      'erro': [
        'Não deu para enviar',
        'Não deu para chamar',
        'Não deu para encerrar',
        'Não deu para abrir',
        'O valor não foi enviado',
        'Sem conexão',
      ],
      'cancelado': ['Pedido cancelado', 'Plano cancelado'],
      'info': [
        'Denúncia já enviada',
        'Chamado indisponível',
        'Atendimento encerrado',
        'Ligação não disponível no momento',
      ],
      'saiu ? certo : erro': ['Alerta enviado'],
      'ligou ? certo : info': ['Avisos ativados'],
    };
    final chamadas = <String>[];
    for (final f in Directory('lib/features').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final s = f.readAsStringSync();
      for (final m in RegExp(r'mostrarAvisoTopo\(').allMatches(s)) {
        var fim = m.end, abertos = 1;
        while (abertos > 0) {
          if (s[fim] == '(') abertos++;
          if (s[fim] == ')') abertos--;
          fim++;
        }
        chamadas.add(s.substring(m.end, fim));
      }
    }
    expect(chamadas, hasLength(42));
    final achados = <String>{};
    for (final c in chamadas) {
      final certos = [
        for (final MapEntry(key: tipo, value: titulos) in lista.entries)
          for (final titulo in titulos)
            if (c.contains(titulo)) (tipo.trim(), titulo),
      ];
      expect(certos, hasLength(1), reason: c);
      final (tipo, titulo) = certos.single;
      final escrito = RegExp(r'tipo:\s*([^,]+),')
          .firstMatch(c)!
          .group(1)!
          .replaceAll('TipoAvisoTopo.', '');
      expect(escrito, tipo, reason: titulo);
      achados.add(titulo);
    }
    expect(achados, lista.values.expand((l) => l).toSet());
  });
}
