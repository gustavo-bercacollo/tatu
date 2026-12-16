import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/atendimento_profissional.dart';
import 'package:tatu/data/deslocamento.dart';
import 'package:tatu/data/limites.dart';
import 'package:tatu/data/navegacao.dart';
import 'package:tatu/data/prazos.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/data/pausa_conta.dart';
import 'package:tatu/features/profissional/chamado/enviar_valor_sheet.dart';
import 'package:tatu/features/profissional/servico/andamento_page.dart';

/// Taxa de deslocamento (RN-250 a RN-255).

Future<void> _abrir(WidgetTester t, Widget tela) async {
  t.view.physicalSize = const Size(430, 1000);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: tela));
  await t.pump();
}

void main() {
  tearDown(() => Prazos.aceleracao = 20);
  setUp(() {
    Prazos.aceleracao = 1;
    navegacao.restaurar();
    profissional.restaurar();
    atendimentoProfissional.encerrar();
    atendimentoProfissional.moverPara(0);
  });

  test('RN-250: R\$ 5 + R\$ 1 por km, até R\$ 25; visita menor vale', () {
    expect(RegrasDeslocamento.taxa(8), 13);
    // #175: 20 km (a maior etapa) dá o teto, R\$ 25.
    expect(RegrasDeslocamento.taxa(20), 25);
    expect(RegrasDeslocamento.taxa(30), 25);
    expect(const Deslocamento(km: 8, visita: 40).valor, 13);
    expect(const Deslocamento(km: 8, visita: 10).valor, 10);
    // Visita zero: vale a taxa.
    expect(const Deslocamento(km: 8).valor, 13);
    expect(const Deslocamento(km: 8).conta, r'R$ 5 + 8 km');
  });

  test('RN-252: grátis 2 min e sem se aproximar 0,5 km; depois o andado', () {
    expect(
      RegrasDeslocamento.custoCancelar(
        desdeQueSaiu: const Duration(seconds: 36),
        kmInicial: 8,
        kmFaltando: 5,
      ),
      isNull,
    );
    expect(
      RegrasDeslocamento.gratisPor(const Duration(seconds: 36)),
      const Duration(minutes: 1, seconds: 24),
    );
    expect(
      RegrasDeslocamento.custoCancelar(
        desdeQueSaiu: const Duration(minutes: 3),
        kmInicial: 8,
        kmFaltando: 5,
      ),
      8,
    );
    expect(
      RegrasDeslocamento.custoCancelar(
        desdeQueSaiu: const Duration(minutes: 3),
        kmInicial: 8,
        kmFaltando: 7.7,
      ),
      isNull,
    );
  });

  test('RN-254: mínimo de R\$ 30 (zero ainda não conta)', () {
    expect(RegrasDeslocamento.abaixoDoMinimo(20), isTrue);
    expect(RegrasDeslocamento.abaixoDoMinimo(0), isFalse);
    expect(RegrasDeslocamento.abaixoDoMinimo(30), isFalse);
    expect(
      RegrasDeslocamento.textoMinimo,
      r'O valor mínimo no Tatu é R$ 30,00.',
    );
  });

  testWidgets('W04 · RN-254: abaixo do mínimo, aviso e envio bloqueado', (
    t,
  ) async {
    await _abrir(
      t,
      Builder(
        builder: (ctx) => Scaffold(
          body: TextButton(
            onPressed: () => pedirValor(ctx, cliente: 'Ana', rodada: 1),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    expect(
      find.text('Se a Ana não estiver, você recebe o deslocamento.'),
      findsOneWidget,
    );
    // Só a visita digitada: sem aviso, mas ainda não envia.
    await t.enterText(find.byType(TextField).first, '20');
    await t.pump();
    expect(find.text(r'O valor mínimo no Tatu é R$ 30,00.'), findsNothing);
    expect(
      t
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Enviar para Ana'),
          )
          .onPressed,
      isNull,
    );
    await t.enterText(find.byType(TextField).last, '5');
    await t.pump();
    expect(find.text(r'O valor mínimo no Tatu é R$ 30,00.'), findsOneWidget);
    final b = t.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Enviar para Ana'),
    );
    expect(b.onPressed, isNull);
  });

  testWidgets('W02 · RN-253: longe, o tempo para; 5 min longe encerra', (
    t,
  ) async {
    await _abrir(t, const ACaminhoPage(perto: true));
    await t.tap(find.text('Cheguei'));
    await t.pump();
    await t.tap(find.text('A Ana não está? Ver tempo de espera'));
    await t.pump();
    await t.pump(const Duration(minutes: 2));
    expect(find.text('8:00'), findsOneWidget);
    atendimentoProfissional.moverPara(500);
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Tempo de espera · parado'), findsOneWidget);
    expect(find.text('Você saiu do endereço'), findsOneWidget);
    await t.pump(const Duration(minutes: 1));
    // Parado: continua 8:00 (o segundo de antes de sair já contou).
    expect(find.textContaining('7:5'), findsOneWidget);
    expect(find.text('Volte em 3:59'), findsOneWidget);
    // Voltou: continua de onde parou.
    atendimentoProfissional.moverPara(50);
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Tempo de espera'), findsOneWidget);
    expect(find.text('Você saiu do endereço'), findsNothing);
    // Longe por mais de 5 min: acaba e conta 1 abandono.
    atendimentoProfissional.moverPara(500);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(minutes: 5, seconds: 1));
    await t.pump();
    expect(profissional.abandonos, hasLength(1));
    await t.pump(const Duration(seconds: 4));
    await t.pumpAndSettle();
  });

  test('RN-255: 3 "não apareceu" suspeitos em 30 dias pausam a conta', () {
    for (var i = 0; i < Limites.naoApareceuSuspeitos; i++) {
      profissional.registrarNaoApareceu();
    }
    expect(profissional.pausa?.causa, CausaPausa.naoApareceu);
    profissional.restaurar();
    // Cliente que já faltou com outros profissionais não conta.
    for (var i = 0; i < 5; i++) {
      profissional.registrarNaoApareceu(suspeito: false);
    }
    expect(profissional.pausada, isFalse);
  });
}
