import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/atendimento_profissional.dart';
import 'package:tatu/data/conversas_profissional.dart';
import 'package:tatu/data/ligacao.dart';
import 'package:tatu/data/navegacao.dart';
import 'package:tatu/data/prazos.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/data/servico_profissional.dart';
import 'package:tatu/features/profissional/chamado/chat_profissional_page.dart';
import 'package:tatu/features/profissional/servico/andamento_page.dart';

/// #422 · RN-39, RN-80, RN-81, RN-167, RN-253: o código, o tempo de espera,
/// a mensagem e a ligação em uma tela só.
void main() {
  late ServicoAceito servico;

  setUp(() {
    Prazos.aceleracao = 1;
    navegacao.restaurar();
    conversasProfissional.restaurar();
    profissional.demo();
    atendimentoProfissional.restaurar();
    final c = conversasProfissional.emAndamento.first;
    servico = ServicoAceito(
      cliente: c.chamado.cliente,
      descricao: c.chamado.resumo,
      feminino: c.chamado.feminino,
    );
    atendimentoProfissional
      ..aceitar(c.chamado)
      ..irAteCliente(servico);
  });
  tearDown(() {
    Prazos.aceleracao = 20;
    conversasProfissional.restaurar();
    atendimentoProfissional.restaurar();
  });

  Future<void> chegar(
    WidgetTester t, {
    Size tela = const Size(393, 852),
    double letra = 1,
    bool semMovimento = false,
  }) async {
    t.view.physicalSize = tela * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(letra),
            disableAnimations: semMovimento,
          ),
          child: child!,
        ),
        home: ACaminhoPage(servico: servico, chegou: true),
      ),
    );
    await t.pump();
  }

  Future<void> digitar(WidgetTester t, String codigo) async {
    for (final d in codigo.split('')) {
      await t.tap(find.text(d).last);
      await t.pump();
    }
  }

  /// O número [d] está nas caixas (e não só no teclado).
  void nasCaixas(String d) => expect(find.text(d), findsNWidgets(2));

  Finder mensagem() => find.bySemanticsLabel('Mensagem para Ana');
  Finder ligar() => find.bySemanticsLabel('Ligar para Ana');

  testWidgets('tudo na mesma tela, sem ir e voltar', (t) async {
    await chegar(t);
    expect(find.text('Peça o código'), findsOneWidget);
    expect(find.text('Está no app da Ana.'), findsOneWidget);
    expect(find.text('Tempo de espera'), findsOneWidget);
    expect(find.text('10:00'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    for (final b in [mensagem(), ligar()]) {
      expect(t.getSize(b), const Size(44, 44));
    }
    expect(find.textContaining('Ver tempo de espera'), findsNothing);
    expect(find.textContaining('Aguardando'), findsNothing);
    expect(find.text('Digitar o código'), findsNothing);
  });

  testWidgets('abre a mensagem e volta: números e tempo continuam', (t) async {
    await chegar(t);
    await digitar(t, '48');
    await t.pump(const Duration(minutes: 1));
    await t.tap(mensagem());
    await t.pumpAndSettle();
    expect(find.byType(ChatProfissionalPage), findsOneWidget);
    await t.pump(const Duration(minutes: 1));
    await t.tap(find.text('Ver atendimento'));
    await t.pumpAndSettle();
    nasCaixas('4');
    nasCaixas('8');
    expect(find.textContaining(RegExp(r'^7:5\d$')), findsOneWidget);
    // Termina o código: o serviço começa.
    await digitar(t, '21');
    await t.pumpAndSettle();
    expect(find.byType(EmAndamentoPage), findsOneWidget);
  });

  testWidgets('"Ligar" faz a mesma coisa de antes', (t) async {
    await chegar(t);
    await digitar(t, '4');
    await t.tap(ligar());
    await t.pump(const Duration(milliseconds: 500));
    // Enquanto não existe ligação pelo Tatu, só avisa.
    expect(RegrasLigacao.existe, isFalse);
    expect(find.text('Ligação não disponível no momento'), findsOneWidget);
    await t.pump(const Duration(seconds: 10));
    await t.pump(const Duration(seconds: 1));
    nasCaixas('4');
  });

  testWidgets('10 min: o botão entra no lugar do tempo e nada pula', (t) async {
    await chegar(t);
    final titulo = t.getTopLeft(find.text('Peça o código'));
    final tecla = t.getTopLeft(find.text('5'));
    expect(find.text('Cliente não apareceu'), findsNothing);
    await t.pump(Prazos.esperaCliente);
    await t.pumpAndSettle();
    expect(find.text('Tempo de espera'), findsNothing);
    expect(find.text('Cliente não apareceu'), findsOneWidget);
    expect(t.getTopLeft(find.text('Peça o código')), titulo);
    expect(t.getTopLeft(find.text('5')), tecla);
    // O toque pede confirmação com o valor.
    await t.tap(find.text('Cliente não apareceu'));
    await t.pumpAndSettle();
    expect(find.text('A Ana não apareceu?'), findsOneWidget);
    expect(find.textContaining('Encerrar e receber'), findsOneWidget);
    await t.tap(find.text('Esperar mais'));
    await t.pumpAndSettle();
    // O código certo ainda começa o serviço.
    await digitar(t, '4821');
    await t.pumpAndSettle();
    expect(find.byType(EmAndamentoPage), findsOneWidget);
  });

  testWidgets('"Reduzir movimento": a troca é direta', (t) async {
    await chegar(t, semMovimento: true);
    await t.pump(Prazos.esperaCliente);
    await t.pump(const Duration(milliseconds: 1));
    expect(find.text('Tempo de espera'), findsNothing);
    expect(find.text('Cliente não apareceu'), findsOneWidget);
  });

  testWidgets('longe do endereço: laranja, sem o botão; volta e continua', (
    t,
  ) async {
    await chegar(t);
    await t.pump(const Duration(minutes: 4));
    atendimentoProfissional.moverPara(500);
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Você saiu do endereço'), findsOneWidget);
    expect(find.textContaining('Volte em'), findsOneWidget);
    expect(
      find.text('O tempo parou. Longe por 5 min, o atendimento acaba.'),
      findsOneWidget,
    );
    expect(find.text('Tempo de espera'), findsNothing);
    await t.pump(const Duration(minutes: 2));
    atendimentoProfissional.moverPara(50);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining(RegExp(r'^(6:00|5:5\d)$')), findsOneWidget);
    // Passou dos 10 min contados e saiu: o botão some.
    await t.pump(const Duration(minutes: 6));
    await t.pumpAndSettle();
    expect(find.text('Cliente não apareceu'), findsOneWidget);
    atendimentoProfissional.moverPara(500);
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(find.text('Cliente não apareceu'), findsNothing);
    expect(find.text('Você saiu do endereço'), findsOneWidget);
  });

  testWidgets('3 erros: sai o teclado, entra o suporte; o tempo segue', (
    t,
  ) async {
    await chegar(t);
    await digitar(t, '1111');
    expect(find.text('Incorreto. Restam 2 tentativas.'), findsOneWidget);
    await digitar(t, '2222');
    expect(find.text('Incorreto. Resta 1 tentativa.'), findsOneWidget);
    await digitar(t, '3333');
    expect(find.text('Código bloqueado'), findsOneWidget);
    expect(find.text('Foram 3 códigos incorretos.'), findsOneWidget);
    expect(find.text('5'), findsNothing);
    expect(find.text('Falar com o suporte'), findsOneWidget);
    expect(find.text('Tempo de espera'), findsOneWidget);
    expect(mensagem(), findsOneWidget);
    expect(ligar(), findsOneWidget);
    await t.pump(Prazos.esperaCliente);
    await t.pumpAndSettle();
    expect(find.text('Cliente não apareceu'), findsOneWidget);
    expect(find.text('Falar com o suporte'), findsOneWidget);
  });

  for (final (nome, tela, letra) in [
    ('360 × 640', const Size(360, 640), 1.0),
    ('360 × 640 com letra maior', const Size(360, 640), 1.6),
    ('letra maior', const Size(393, 852), 2.0),
  ]) {
    testWidgets('$nome: nada corta e o teclado fica inteiro', (t) async {
      await chegar(t, tela: tela, letra: letra);
      expect(t.takeException(), isNull);
      expect(
        t.getBottomLeft(find.bySemanticsLabel('Apagar')).dy,
        lessThanOrEqualTo(tela.height),
      );
      // O tempo é alcançado rolando a parte de cima.
      await t.ensureVisible(find.text('Tempo de espera'));
      await t.pump();
      expect(find.text('Tempo de espera').hitTestable(), findsOneWidget);
      atendimentoProfissional.moverPara(500);
      await t.pump(const Duration(seconds: 1));
      expect(t.takeException(), isNull);
    });
  }
}
