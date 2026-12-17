import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/suporte_servidor.dart';
import 'package:tatu/features/cliente/ajuda/chat_suporte_page.dart';

/// Servidor de mentira: guarda o caso e deixa o "time" responder.
class _Falso implements CanalSuporte {
  CasoSuporte? caso;
  List<(String, String)> historico = const [];
  String? assunto;
  final enviadas = <String>[];

  void responder(String texto, {bool encerrar = false}) {
    final c = caso!;
    caso = CasoSuporte(
      id: c.id,
      encerrado: encerrar,
      mensagens: [
        ...c.mensagens,
        MensagemSuporte(
          id: c.mensagens.length + 1,
          de: 'time',
          texto: texto,
          autor: 'Gustavo',
        ),
      ],
    );
  }

  @override
  Future<CasoSuporte?> meuCaso(String modo) async => caso;

  @override
  Future<CasoSuporte> abrir({
    required String modo,
    required String assunto,
    String? pedido,
    required List<(String, String)> historico,
  }) async {
    this.historico = historico;
    this.assunto = assunto;
    return caso = CasoSuporte(
      id: 'c1',
      encerrado: false,
      mensagens: [
        for (final (i, (de, texto)) in historico.indexed)
          MensagemSuporte(id: i + 1, de: de, texto: texto),
        MensagemSuporte(
          id: historico.length + 1,
          de: 'nota',
          texto: 'Chamamos uma pessoa do Tatu. Ela já recebe esta conversa.',
        ),
      ],
    );
  }

  @override
  Future<CasoSuporte?> enviar(String id, String texto) async {
    enviadas.add(texto);
    final c = caso!;
    return caso = CasoSuporte(
      id: id,
      encerrado: false,
      mensagens: [
        ...c.mensagens,
        MensagemSuporte(id: c.mensagens.length + 1, de: 'pessoa', texto: texto),
      ],
    );
  }

  @override
  Future<CasoSuporte?> conversa(String id) async => caso;
}

void main() {
  late _Falso f;
  setUp(() => canalSuporte = f = _Falso());
  tearDown(() => canalSuporte = null);

  Future<void> abrir(WidgetTester t) async {
    t.view.physicalSize = const Size(1179, 2556);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: const ChatSuportePage(assunto: 'Minha conta'),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('#225: "Falar com uma pessoa" abre o caso com a conversa', (
    t,
  ) async {
    await abrir(t);
    await t.tap(find.text('Falar com uma pessoa'));
    await t.pumpAndSettle();
    expect(f.assunto, 'Minha conta');
    expect(f.historico.first.$1, 'assistente');
    expect(find.text('Esperando uma pessoa do Tatu'), findsOneWidget);
    expect(find.text('Falar com uma pessoa'), findsNothing);

    await t.enterText(find.byType(TextField), 'Não consigo trocar o e-mail');
    await t.testTextInput.receiveAction(TextInputAction.send);
    await t.pumpAndSettle();
    expect(f.enviadas, ['Não consigo trocar o e-mail']);

    // A resposta do painel chega na próxima leitura (5 s).
    f.responder('Oi! Já vou olhar sua conta.');
    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();
    expect(find.text('Oi! Já vou olhar sua conta.'), findsOneWidget);
    expect(find.text('Gustavo · pessoa do Tatu'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('#225: caso aberto continua ao voltar ao chat', (t) async {
    f.caso = const CasoSuporte(
      id: 'c9',
      encerrado: false,
      mensagens: [
        MensagemSuporte(id: 1, de: 'pessoa', texto: 'Cobraram duas vezes'),
        MensagemSuporte(id: 2, de: 'time', texto: 'Vou ver', autor: 'Ana'),
      ],
    );
    await abrir(t);
    expect(find.text('Cobraram duas vezes'), findsOneWidget);
    expect(find.text('Ana · pessoa do Tatu'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('#225: encerrado pelo time volta ao assistente', (t) async {
    await abrir(t);
    await t.tap(find.text('Falar com uma pessoa'));
    await t.pumpAndSettle();
    f.responder('Resolvido!', encerrar: true);
    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();
    expect(find.text('Resolvido!'), findsOneWidget);
    expect(find.text('Falar com uma pessoa'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
