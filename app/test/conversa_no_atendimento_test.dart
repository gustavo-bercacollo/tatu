import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/atendimento_profissional.dart';
import 'package:tatu/data/conversas_profissional.dart';
import 'package:tatu/data/navegacao.dart';
import 'package:tatu/data/novo_valor.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/data/servico_profissional.dart';
import 'package:tatu/features/profissional/chamado/chat_profissional_page.dart';
import 'package:tatu/features/profissional/servico/andamento_page.dart';

/// #380 · RN-168: no atendimento, o chat fica a um toque.
void main() {
  late ServicoAceito servico;

  setUp(() {
    navegacao.restaurar();
    conversasProfissional.restaurar();
    profissional.demo();
    atendimentoProfissional.restaurar();
    final c = conversasProfissional.emAndamento.first;
    servico = ServicoAceito(
      cliente: c.chamado.cliente,
      notaCliente: 4.9,
      rua: 'Rua A, 10',
      referencia: '',
      descricao: c.chamado.resumo,
      valor: 190,
      visita: 40,
      distanciaKm: 1,
      minutos: 5,
      feminino: c.chamado.feminino,
      bairro: 'Centro',
    );
    atendimentoProfissional
      ..aceitar(c.chamado)
      ..irAteCliente(servico);
  });
  tearDown(() {
    conversasProfissional.restaurar();
    atendimentoProfissional.restaurar();
  });

  /// Abre [tela] por cima de um "Início", como no app.
  Future<void> abrir(WidgetTester t, Widget tela) async {
    t.view.physicalSize = const Size(1179, 2556);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => tela)),
            child: const Text('Início'),
          ),
        ),
      ),
    );
    await t.tap(find.text('Início'));
    await t.pumpAndSettle();
  }

  Future<void> tocar(WidgetTester t, String texto) async {
    await t.ensureVisible(find.text(texto));
    await t.pumpAndSettle();
    await t.tap(find.text(texto));
    await t.pumpAndSettle();
  }

  /// "Mensagem" fica na tela do código (#422).
  Future<void> verEspera(WidgetTester t) async {
    await t.tap(find.text('Cheguei'));
    await t.pump();
    await t.pumpAndSettle();
  }

  testWidgets('no local: "Mensagem" abre a conversa e volta', (t) async {
    await abrir(t, ACaminhoPage(servico: servico, perto: true));
    await verEspera(t);
    await t.tap(find.bySemanticsLabel(RegExp('Mensagem para')));
    await t.pumpAndSettle();
    expect(
      t
          .widget<ChatProfissionalPage>(find.byType(ChatProfissionalPage))
          .chamado
          .cliente,
      servico.cliente,
    );
    // Já saiu: nada de mandar valor nem de "Estou a caminho" de novo.
    expect(find.text('Enviar valor'), findsNothing);
    expect(find.text('Estou a caminho'), findsNothing);
    await tocar(t, 'Ver atendimento');
    expect(find.byType(ChatProfissionalPage), findsNothing);
    expect(find.byType(ACaminhoPage), findsOneWidget);
    expect(atendimentoProfissional.ativo, isTrue);
  });

  // #417: com um novo valor esperando, o cartão leva à conversa.
  testWidgets('em serviço: o novo valor pendente abre a conversa', (t) async {
    atendimentoProfissional.iniciar(DateTime.now());
    await abrir(t, EmAndamentoPage(servico: servico, inicio: DateTime.now()));
    atendimentoProfissional.receberNovoValor(
      NovoValor(
        id: 'n1',
        visita: 40,
        servico: 210,
        valeAte: DateTime.now().add(const Duration(hours: 3)),
      ),
    );
    await t.pumpAndSettle();
    await tocar(t, r'Novo valor: R$ 250,00');
    expect(find.byType(ChatProfissionalPage), findsOneWidget);
    // Passado o prazo de saída, não pergunta "Ainda vai?".
    await t.pump(const Duration(hours: 1));
    expect(find.textContaining('Ainda vai'), findsNothing);
    expect(atendimentoProfissional.etapa, EtapaAtendimento.emServico);
    await tocar(t, 'Ver atendimento');
    expect(find.byType(EmAndamentoPage), findsOneWidget);
    atendimentoProfissional.restaurar();
  });

  testWidgets('sem a conversa ainda: avisa, em vez de abrir outra', (t) async {
    conversasProfissional.conversas.clear();
    await abrir(t, ACaminhoPage(servico: servico, perto: true));
    await verEspera(t);
    await t.tap(find.bySemanticsLabel(RegExp('Mensagem para')));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Não deu para abrir'), findsOneWidget);
    expect(find.byType(ChatProfissionalPage), findsNothing);
    await t.pump(const Duration(seconds: 10));
    await t.pumpAndSettle();
  });

  testWidgets('cancelar pelo chat volta ao Início', (t) async {
    await abrir(t, ACaminhoPage(servico: servico, perto: true));
    await verEspera(t);
    await t.tap(find.bySemanticsLabel(RegExp('Mensagem para')));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Opções da conversa'));
    await t.pumpAndSettle();
    await tocar(t, 'Cancelar atendimento');
    await t.tap(find.text('Cancelar atendimento').last);
    await t.pumpAndSettle();
    expect(find.text('Início'), findsOneWidget);
    expect(find.byType(ACaminhoPage), findsNothing);
  });
}
