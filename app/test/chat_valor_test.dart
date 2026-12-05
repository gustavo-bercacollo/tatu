import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/pagamentos.dart';
import 'package:tatu/features/cliente/mensagens/chat_page.dart';

Future<Conversa> _chat(WidgetTester t) async {
  t.view.physicalSize = const Size(430, 1100);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  conversas.restaurar();
  pagamentos.restaurar();
  final c = conversas.conversas.first;
  await t.pumpWidget(
    MaterialApp(theme: tatuTheme(), home: ChatPage(conversa: c)),
  );
  return c;
}

/// RN-312: o valor grande é desenhado em partes; o rótulo tem o total.
Finder _total(String texto) => find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.label == texto,
);

void main() {
  testWidgets('Valor recebido: confirmar reserva no cartão', (t) async {
    // RN-251: conta que ainda não confirmou nenhum valor.
    conta.viuAvisoDeslocamento = false;
    final c = await _chat(t);
    expect(find.textContaining('Luiza enviou um valor · '), findsOneWidget);
    // RN-312: divisão com "+", valor grande e a linha do pagamento.
    expect(find.text('Visita R\$ 40 + serviço R\$ 150'), findsOneWidget);
    expect(_total('R\$ 190,00'), findsOneWidget);
    expect(find.text('VALOR DO SERVIÇO'), findsOneWidget);
    expect(find.text('Visa •••• 4242 · À vista'), findsOneWidget);
    expect(find.text('Reservamos agora, cobramos no fim'), findsOneWidget);
    expect(find.text('Confirmar R\$ 190'), findsOneWidget);
    await t.tap(find.textContaining('Confirmar R\$'));
    await t.pumpAndSettle();
    // D01 · RN-251: na 1ª confirmação, "Antes de confirmar".
    expect(find.text('Antes de confirmar'), findsOneWidget);
    expect(
      find.text('Isso vale para todos os seus pedidos.'),
      findsOneWidget,
    );
    await t.tap(find.text('Entendi, confirmar R\$ 190,00'));
    await t.pump();
    expect(conta.viuAvisoDeslocamento, isTrue);
    expect(c.valor!.situacao, SituacaoValor.confirmado);
    expect(find.text('Confirmado'), findsOneWidget);
    expect(find.text('Visa •••• 4242 · cobramos no fim'), findsOneWidget);
    // RN-76: confirmar começa o prazo da Luiza para sair.
    expect(pedidos.andamento?.etapasFeitas, 2);
    // RN-165: vai direto para o acompanhamento.
    await t.pumpAndSettle();
    expect(find.text('A Luiza vai sair já'), findsOneWidget);
    pedidos.restaurar(); // para os relógios do prazo
  });

  testWidgets('RN-312: a linha do pagamento abre a folha Pagamento', (
    t,
  ) async {
    final c = await _chat(t);
    await t.tap(find.text('Visa •••• 4242 · À vista'));
    await t.pumpAndSettle();
    expect(find.text('Pagamento'), findsOneWidget);
    expect(find.text('PARCELAS'), findsOneWidget);
    // Pix: sem parcelas; o card passa a dizer "Pix".
    await t.tap(find.text('Pix'));
    await t.pump();
    expect(find.text('PARCELAS'), findsNothing);
    await t.tap(find.text('Pronto'));
    await t.pumpAndSettle();
    expect(c.valor!.pix, isTrue);
    expect(find.text('Pix'), findsOneWidget);
  });

  testWidgets('Pedir outro valor: a profissional manda um novo', (t) async {
    final c = await _chat(t);
    await t.tap(find.text('Pedir outro valor'));
    await t.pumpAndSettle();
    expect(find.text('Quanto você quer pagar?'), findsOneWidget);
    expect(find.text('Valor 1 de 3'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, '150');
    await t.pump();
    await t.tap(find.text('Enviar para a Luiza'));
    await t.pumpAndSettle();
    expect(find.text('Aguardando a Luiza'), findsOneWidget);
    expect(_total('R\$ 150,00'), findsOneWidget);

    await t.pump(const Duration(seconds: 2));
    expect(c.valor!.rodada, 2);
    // meio do caminho
    expect(_total('R\$ 170,00'), findsOneWidget);
    expect(find.text('Visita R\$ 40 + serviço R\$ 130'), findsOneWidget);
    expect(find.textContaining('Confirmar R\$'), findsOneWidget);
  });
}
