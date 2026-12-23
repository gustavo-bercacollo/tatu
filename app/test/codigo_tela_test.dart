import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/limites_uso.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/features/entrada/codigo_page.dart';
import 'package:tatu/shared/widgets/caixas_codigo.dart';
import 'package:tatu/shared/widgets/esqueleto.dart' show Brilho;

class _Servidor extends LoginEmailSupabase {
  _Servidor() : super(guarda: GuardaMemoria(), ativo: true);

  int conferidos = 0;
  int enviados = 0;

  /// Nasce no primeiro uso, já dentro do relógio do teste.
  late Completer<void> resposta = Completer<void>();

  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async => null;
  @override
  Future<Object?> chamarPublica(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async => null;

  @override
  Future<void> confirmar(String email, String codigo) {
    conferidos++;
    return resposta.future;
  }

  @override
  Future<void> enviarCodigo(String email) async => enviados++;

  @override
  Future<PessoaServidor?> minhaPessoa() async =>
      const PessoaServidor(id: 'p1', email: 'ana@email.com');
}

/// RN-371 (#318): a tela "Digite o código" envia sozinha.
void main() {
  late Login antes;
  late _Servidor servidor;
  late int entrou;

  setUp(() {
    antes = login;
    login = servidor = _Servidor();
    entrou = 0;
  });
  tearDown(() {
    login = antes;
    Brilho.animar = false;
  });

  void copiado(WidgetTester t, String? texto, {List<String>? chamadas}) {
    final m = t.binding.defaultBinaryMessenger;
    m.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      chamadas?.add(c.method);
      return switch (c.method) {
        'Clipboard.hasStrings' => {'value': texto != null},
        'Clipboard.getData' when texto != null => {'text': texto},
        _ => null,
      };
    });
    addTearDown(
      () => m.setMockMethodCallHandler(SystemChannels.platform, null),
    );
  }

  Future<void> abrir(
    WidgetTester t, {
    bool sms = false,
    double largura = 393,
    double letra = 1,
    String email = 'ana@email.com',
  }) async {
    t.view.physicalSize = Size(largura, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        builder: (c, filho) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(letra)),
          child: filho!,
        ),
        home: sms
            ? CodigoPage(
                destino: '(11) 98888-7777',
                onConfirmado: (_) => entrou++,
              )
            : CodigoPage.email(
                destino: email,
                entrarNoServidor: true,
                onConfirmado: (_) => entrou++,
              ),
      ),
    );
    await t.pump();
  }

  CaixasCodigo caixas(WidgetTester t) => t.widget(find.byType(CaixasCodigo));
  final campo = find.byType(TextField);

  testWidgets('o 6º número envia sozinho, uma vez só', (t) async {
    await abrir(t);
    await t.enterText(campo, '48213');
    await t.pump();
    expect(servidor.conferidos, 0);
    await t.enterText(campo, '482135');
    await t.pump();
    expect(servidor.conferidos, 1);
    // Conferindo: o que for digitado não entra.
    await t.enterText(campo, '482');
    await t.enterText(campo, '482136');
    await t.pump();
    expect(caixas(t).texto, '482135');
    expect(servidor.conferidos, 1);
    servidor.resposta.complete();
    await t.pumpAndSettle();
    expect(entrou, 1);
  });

  testWidgets('certo: brilho na hora, sem mudar de cor, e entra em 640 ms', (
    t,
  ) async {
    Brilho.animar = true;
    await abrir(t);
    await t.enterText(campo, '482135');
    await t.pump(const Duration(milliseconds: 100));
    expect(caixas(t).pulsar, isFalse); // resposta rápida não pulsa
    servidor.resposta.complete();
    await t.pump();
    await t.pump();
    expect(caixas(t).estado, EstadoCaixas.certo);
    expect(t.widget<Brilho>(find.byType(Brilho)).inicio, 0.26);
    await t.pump(const Duration(milliseconds: 600));
    expect(entrou, 0);
    await t.pump(const Duration(milliseconds: 60));
    await t.pump();
    expect(entrou, 1);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('servidor demorando: os números pulsam', (t) async {
    Brilho.animar = true;
    await abrir(t);
    await t.enterText(campo, '482135');
    await t.pump(const Duration(milliseconds: 340));
    expect(caixas(t).pulsar, isFalse);
    await t.pump(const Duration(milliseconds: 20));
    expect(caixas(t).pulsar, isTrue);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('errado: vermelho, limpa sozinho e dá para acertar', (t) async {
    Brilho.animar = true;
    await abrir(t);
    await t.enterText(campo, '482715');
    servidor.resposta.completeError(const ErroCodigo());
    await t.pump();
    await t.pump();
    expect(caixas(t).estado, EstadoCaixas.errado);
    expect(
      find.text('Código errado. Confira e tente de novo.'),
      findsOneWidget,
    );
    await t.pump(const Duration(milliseconds: 960));
    await t.pump(const Duration(milliseconds: 180));
    expect(caixas(t).texto, '');
    expect(caixas(t).comFoco, isTrue);
    // A mensagem fica até digitar de novo.
    expect(find.textContaining('Código errado.'), findsOneWidget);
    await t.enterText(campo, '4');
    await t.pump();
    expect(find.textContaining('Código errado.'), findsNothing);

    servidor.resposta = Completer()..complete();
    await t.enterText(campo, '482135');
    await t.pump();
    await t.pump(const Duration(milliseconds: 700));
    await t.pump();
    expect(entrou, 1);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('contagem e textos do fim: e-mail com spam, SMS sem', (t) async {
    await abrir(t);
    expect(find.text('Enviamos para'), findsOneWidget);
    await t.pump(const Duration(seconds: 18));
    expect(find.text('Reenviar em 0:42'), findsOneWidget);
    expect(find.textContaining('spam'), findsNothing);
    await t.pump(const Duration(seconds: 42));
    expect(
      find.text('Não chegou? Veja o spam ou reenvie o código'),
      findsOneWidget,
    );
    await t.tapOnText(find.textRange.ofSubstring('reenvie o código'));
    await t.pump();
    expect(servidor.enviados, 1);
    expect(find.text('Reenviar em 1:00'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);

    await t.pumpWidget(const SizedBox());
    await abrir(t, sms: true);
    expect(find.text('Enviamos um SMS para'), findsOneWidget);
    await t.pump(const Duration(seconds: 60));
    expect(find.text('Não chegou? Reenvie o código'), findsOneWidget);
  });

  testWidgets('errado depois da contagem oferece reenviar', (t) async {
    await abrir(t);
    await t.pump(const Duration(seconds: 60));
    await t.enterText(campo, '482715');
    servidor.resposta.completeError(const ErroCodigo());
    await t.pumpAndSettle();
    expect(
      find.text('Código errado ou vencido. Tente de novo ou reenvie o código'),
      findsOneWidget,
    );
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('passou do limite de códigos: cartão laranja (L1)', (t) async {
    await abrir(t);
    limitesUso
      ..enviarCodigo('ana@email.com')
      ..enviarCodigo('ana@email.com');
    await t.pump(const Duration(seconds: 60));
    await t.tapOnText(find.textRange.ofSubstring('reenvie o código'));
    await t.pump();
    expect(find.text('Muitos códigos pedidos'), findsOneWidget);
    expect(find.textContaining('ainda vale'), findsOneWidget);
    // O último código continua valendo.
    servidor.resposta.complete();
    await t.enterText(campo, '482135');
    await t.pumpAndSettle();
    expect(entrou, 1);
  });

  group('colar', () {
    testWidgets('segurar mostra "Colar"; tocar fora fecha', (t) async {
      copiado(t, 'Seu código: 482 135');
      await abrir(t);
      expect(find.textContaining('Colar'), findsNothing);
      await t.longPress(find.byType(CaixasCodigo));
      await t.pumpAndSettle();
      expect(find.text('Colar'), findsOneWidget);
      await t.tapAt(const Offset(200, 600));
      await t.pumpAndSettle();
      expect(find.text('Colar'), findsNothing);

      await t.longPress(find.byType(CaixasCodigo));
      await t.pumpAndSettle();
      servidor.resposta.complete();
      await t.tap(find.text('Colar'));
      await t.pumpAndSettle();
      expect(servidor.conferidos, 1);
      expect(entrou, 1);
    });

    testWidgets('sem nada copiado, segurar não mostra nada', (t) async {
      copiado(t, null);
      await abrir(t);
      await t.longPress(find.byType(CaixasCodigo));
      await t.pumpAndSettle();
      expect(find.text('Colar'), findsNothing);
    });

    testWidgets('copiado sem código avisa na linha', (t) async {
      copiado(t, 'oi, tudo bem?');
      await abrir(t);
      await t.longPress(find.byType(CaixasCodigo));
      await t.pumpAndSettle();
      await t.tap(find.text('Colar'));
      await t.pumpAndSettle();
      expect(
        find.text('Não achei um código no que você copiou.'),
        findsOneWidget,
      );
      expect(servidor.conferidos, 0);
    });

    Future<void> sairEVoltar(WidgetTester t) async {
      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        t.binding.handleAppLifecycleStateChanged(s);
      }
      await t.pump();
      await t.pump(const Duration(milliseconds: 350));
      await t.pumpAndSettle();
    }

    testWidgets('voltou com algo copiado: pílula, sem ler antes do toque', (
      t,
    ) async {
      final chamadas = <String>[];
      copiado(t, '482135', chamadas: chamadas);
      await abrir(t);
      expect(find.text('Colar código'), findsNothing);
      await sairEVoltar(t);
      expect(find.text('Colar código'), findsOneWidget);
      expect(chamadas, isNot(contains('Clipboard.getData')));
      await t.enterText(campo, '4');
      await t.pump();
      expect(find.text('Colar código'), findsNothing);

      await t.enterText(campo, '');
      await sairEVoltar(t);
      servidor.resposta.complete();
      await t.tap(find.text('Colar código'));
      await t.pumpAndSettle();
      expect(entrou, 1);
    });

    testWidgets('voltou sem nada copiado: sem pílula', (t) async {
      copiado(t, null);
      await abrir(t);
      await sairEVoltar(t);
      expect(find.text('Colar código'), findsNothing);
    });
  });

  testWidgets('tocar no e-mail volta para trocar', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () => Navigator.of(c).push(
              MaterialPageRoute(
                builder: (_) => const CodigoPage.email(destino: 'a@b.com'),
              ),
            ),
            child: const Text('Abrir'),
          ),
        ),
      ),
    );
    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();
    final trocar = find.bySemanticsLabel('Trocar e-mail');
    expect(t.getSize(trocar).height, greaterThanOrEqualTo(48));
    await t.tap(trocar);
    await t.pumpAndSettle();
    expect(find.byType(CodigoPage), findsNothing);
  });

  testWidgets('360 de largura, letra 130% e e-mail comprido: nada corta', (
    t,
  ) async {
    const email = 'maria.aparecida.dos.santos.oliveira@empresa.com.br';
    await abrir(t, largura: 360, letra: 1.3, email: email);
    expect(t.takeException(), isNull);
    await t.pump(const Duration(seconds: 60));
    expect(t.takeException(), isNull);
    for (var i = 0; i < 5; i++) {
      limitesUso.codigoErrado(email);
    }
    await t.pumpWidget(const SizedBox());
    await abrir(t, largura: 360, letra: 1.3, email: email);
    expect(find.text('Muitas tentativas erradas'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('o campo tem nome para o leitor de tela', (t) async {
    final sem = t.ensureSemantics();
    await abrir(t);
    expect(find.bySemanticsLabel('Código de 6 números'), findsOneWidget);
    sem.dispose();
  });
}
