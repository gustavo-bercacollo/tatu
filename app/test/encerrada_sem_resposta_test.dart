import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/atendimento_profissional.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/duas_telas/lado_cliente.dart';
import 'package:tatu/data/duas_telas/ponte.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/data/servico_profissional.dart';
import 'package:tatu/features/cliente/home_page.dart';
import 'package:tatu/features/profissional/chamado/chat_profissional_page.dart';

/// RN-325: negociação parada há 30 min, encerrada pelo Tatu ("Conversa
/// encerrada por falta de resposta"), sem custo e sem contar para ninguém.

Future<void> _carregarInter() async {
  final f = FontLoader('Inter');
  for (final p in ['400', '500', '600', '700']) {
    f.addFont(rootBundle.load('assets/fonts/Inter-$p.ttf'));
  }
  await f.load();
}

Future<void> _abrir(WidgetTester t, Widget tela) async {
  t.view.physicalSize = const Size(1179, 2556); // 393×852
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: tela));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(_carregarInter);
  setUp(() {
    conversas.restaurar();
    pedidos.restaurar();
    atendimentoProfissional.restaurar();
    ladoCliente.restaurar();
  });

  test('RN-325: o recado do servidor encerra a conversa do cliente', () {
    final (servidor, app) = PonteMemoria.par();
    ladoCliente.ligar(app);
    final c = conversas.conversas.first;
    ladoCliente.comecou(c);
    servidor.enviar({'tipo': 'encerrada_sem_resposta'});
    expect(c.cancelamento?.semResposta, isTrue);
    expect(c.cancelamento?.cobrado, 0);
    expect(c.emAndamento, isFalse);
  });

  testWidgets('RN-325: cliente vê o aviso e "Pedir de novo"', (t) async {
    pedidos.limpar();
    final c = conversas.conversas.firstWhere((c) => c.nome == 'Luiza Souza');
    conversas.encerrarSemResposta(c);
    final antes = pedidos.concluidos.length;
    await _abrir(t, const HomeClientePage());
    await t.tap(find.text('Mensagens'));
    await t.pumpAndSettle();
    await t.tap(find.text('Luiza Souza'));
    await t.pumpAndSettle();
    expect(
      find.text('Conversa encerrada por falta de resposta'),
      findsOneWidget,
    );
    expect(find.text('Nada foi cobrado.'), findsOneWidget);
    expect(find.text('Pedir de novo'), findsOneWidget);
    expect(find.text('Cobrado'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    // Não entra em Concluídos.
    expect(pedidos.concluidos.length, antes);
  });

  testWidgets('#446: offline, não diz "Você continua online"', (t) async {
    atendimentoProfissional.aceitar(chamadoExemplo);
    atendimentoProfissional.encerradaSemResposta();
    await _abrir(t, const ChatProfissionalPage());
    expect(find.text('Não conta contra você.'), findsOneWidget);
    expect(find.textContaining('continua online'), findsNothing);
  });

  testWidgets('RN-325: profissional vê o aviso e continua online', (t) async {
    profissional.online = true;
    addTearDown(() => profissional.online = false);
    atendimentoProfissional.aceitar(chamadoExemplo);
    atendimentoProfissional.encerradaSemResposta();
    final x = atendimentoProfissional.cancelados[chamadoExemplo.cliente]!;
    expect(x.semResposta, isTrue);
    expect(x.recebe, 0);
    expect(atendimentoProfissional.avisoCancelado, isNull);
    expect(atendimentoProfissional.chamado, isNull);
    await _abrir(t, const ChatProfissionalPage());
    expect(
      find.text('Conversa encerrada por falta de resposta'),
      findsOneWidget,
    );
    expect(
      find.text('Não conta contra você. Você continua online.'),
      findsOneWidget,
    );
    expect(find.text('Voltar ao início'), findsOneWidget);
  });
}
