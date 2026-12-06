import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/duas_telas/lado_cliente.dart';
import 'package:tatu/data/duas_telas/ponte.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/features/cliente/home_page.dart';

/// RN-44 (bug de 06/12/2026): o profissional cancelava e o cliente não
/// via nada. Agora o cliente vê "Pedido cancelado · Por ela", nada
/// cobrado, a reserva liberada e "Pedir de novo"; o pedido sai de "em
/// andamento" (e, se estava aberto, aparece o imprevisto).

Future<void> _carregarInter() async {
  final f = FontLoader('Inter');
  for (final p in ['400', '500', '600', '700']) {
    f.addFont(rootBundle.load('assets/fonts/Inter-$p.ttf'));
  }
  await f.load();
}

void main() {
  setUpAll(_carregarInter);
  setUp(() {
    conversas.restaurar();
    pedidos.restaurar();
    ladoCliente.restaurar();
  });

  test('RN-44: o recado cancela a conversa sem cobrar', () {
    final (servidor, app) = PonteMemoria.par();
    ladoCliente.ligar(app);
    final c = conversas.conversas.firstWhere((c) => c.nome == 'Luiza Souza');
    final aberto = pedidos.andamento;
    expect(aberto?.profissional, 'Luiza Souza');
    ladoCliente.comecou(c);
    servidor.enviar({'tipo': 'profissional_cancelou'});
    expect(c.cancelamento?.porVoce, isFalse);
    expect(c.cancelamento?.semResposta, isFalse);
    expect(c.cancelamento?.cobrado, 0);
    // O pedido aberto vira o aviso de imprevisto.
    expect(pedidos.imprevisto, same(aberto));
    expect(pedidos.doProfissional('Luiza Souza'), isNull);
    // Repetido não muda nada.
    final antes = c.cancelamento;
    servidor.enviar({'tipo': 'profissional_cancelou'});
    expect(c.cancelamento, same(antes));
  });

  testWidgets('RN-44: o cliente vê o cancelamento no chat', (t) async {
    t.view.physicalSize = const Size(1179, 2556); // 393×852
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final c = conversas.conversas.firstWhere((c) => c.nome == 'Rafael Lima');
    conversas.profissionalCancelou(c);
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const HomeClientePage()),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Mensagens'));
    await t.pumpAndSettle();
    await t.tap(find.text('Rafael Lima'));
    await t.pumpAndSettle();
    expect(find.text('Pedido cancelado'), findsOneWidget);
    expect(find.textContaining('Por ele'), findsOneWidget);
    expect(find.text('Cobrado'), findsOneWidget);
    expect(find.text('Pedir de novo'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });
}
