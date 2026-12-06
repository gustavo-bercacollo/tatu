import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/canal_tatu.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/conversas_profissional.dart';
import 'package:tatu/data/dicas.dart';
import 'package:tatu/data/exemplos.dart';
import 'package:tatu/data/notificacoes.dart';
import 'package:tatu/data/pagamentos.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/features/cliente/atividade/atividade_page.dart';
import 'package:tatu/features/cliente/atividade/cancelar_pedido_sheet.dart';
import 'package:tatu/features/cliente/home_page.dart';
import 'package:tatu/features/cliente/mensagens/chat_page.dart';
import 'package:tatu/features/cliente/mensagens/mensagens_page.dart';
import 'package:tatu/features/cliente/perfil_page.dart';
import 'package:tatu/features/entrada/dicas/ilustracoes.dart';
import 'package:tatu/features/profissional/chamado/chat_profissional_page.dart';
import 'package:tatu/features/profissional/home/home_profissional_page.dart';
import 'package:tatu/features/profissional/mensagens/mensagens_profissional_page.dart';
import 'package:tatu/features/profissional/perfil/perfil_profissional_page.dart';
import 'package:tatu/shared/widgets/dica.dart';

/// RN-326: onde ficam as dicas.

Future<void> _abrir(WidgetTester t, Widget tela, {Size? tamanho}) async {
  t.view.physicalSize = tamanho ?? const Size(393, 852);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: tela));
  await t.pumpAndSettle();
}

Future<void> _segurarTatu(WidgetTester t) async {
  await t.longPress(find.text('Tatu').first);
  await t.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    final f = FontLoader('Inter');
    for (final p in ['400', '500', '600', '700']) {
      f.addFont(rootBundle.load('assets/fonts/Inter-$p.ttf'));
    }
    await f.load();
  });
  setUp(() {
    IlustracaoDica.animar = false;
    conversas.restaurar();
    conversasProfissional.restaurar();
    canalTatu.restaurar();
    conta.restaurar();
    notificacoes.restaurar();
    pagamentos.restaurar();
    pedidos.restaurar();
    profissional.demo();
  });
  tearDown(() {
    IlustracaoDica.animar = true;
    Exemplos.ligados = true;
    simularPagamentoGarantido = null;
    pedidos.restaurar();
    profissional.restaurar();
  });

  test('"Novo" só nos primeiros 7 dias', () {
    final l = RegrasDicas.lancamento;
    expect(RegrasDicas.novo(l), isTrue);
    expect(RegrasDicas.novo(l.add(const Duration(days: 6, hours: 23))), isTrue);
    expect(RegrasDicas.novo(l.add(const Duration(days: 7))), isFalse);
  });

  group('Segurar a conversa do Tatu', () {
    testWidgets('cliente: 4 opções; Ver dicas e Avisos do Tatu', (t) async {
      await _abrir(t, const MensagensPage());
      await _segurarTatu(t);
      for (final o in [
        'Ver dicas',
        'Central de ajuda',
        'Falar com o suporte',
        'Avisos do Tatu',
      ]) {
        expect(find.text(o), findsOneWidget, reason: o);
      }
      await t.tap(find.text('Ver dicas'));
      await t.pumpAndSettle();
      expect(find.text('Para ser bem atendido e não pagar a mais.'), findsOne);
      Navigator.of(t.element(find.text('Dicas para você'))).pop();
      await t.pumpAndSettle();

      await _segurarTatu(t);
      await t.tap(find.text('Avisos do Tatu'));
      await t.pumpAndSettle();
      expect(find.text('Notificações'), findsWidgets);
    });

    testWidgets('cliente: Central de ajuda e Falar com o suporte', (t) async {
      await _abrir(t, const MensagensPage());
      await _segurarTatu(t);
      await t.tap(find.text('Central de ajuda'));
      await t.pumpAndSettle();
      expect(find.text('Buscar na ajuda'), findsOneWidget);
      Navigator.of(t.element(find.text('Buscar na ajuda'))).pop();
      await t.pumpAndSettle();
      await _segurarTatu(t);
      await t.tap(find.text('Falar com o suporte'));
      await t.pumpAndSettle();
      expect(find.text('Sobre o que é?'), findsWidgets);
    });

    testWidgets('profissional: Ver dicas abre as dicas dele', (t) async {
      await _abrir(t, const MensagensProfissionalPage());
      await _segurarTatu(t);
      expect(find.text('Avisos do Tatu'), findsOneWidget);
      await t.tap(find.text('Ver dicas'));
      await t.pumpAndSettle();
      expect(find.text('Para ganhar mais e não perder dinheiro.'), findsOne);
    });

    testWidgets('tocar (sem segurar) continua abrindo a conversa', (t) async {
      await _abrir(t, const MensagensPage());
      await t.tap(find.text('Tatu').first);
      await t.pumpAndSettle();
      expect(find.text('Ver dicas'), findsNothing);
    });
  });

  group('Perfil', () {
    Future<void> verLinha(WidgetTester t, Widget tela) async {
      await _abrir(t, tela);
      await t.scrollUntilVisible(find.text('Dicas Tatu'), 200);
      await t.pumpAndSettle();
      // Logo acima de "Ajuda".
      final dicas = t.getTopLeft(find.text('Dicas Tatu'));
      final ajuda = t.getTopLeft(find.text('Ajuda'));
      expect(dicas.dy, lessThan(ajuda.dy));
      expect(ajuda.dy - dicas.dy, lessThan(60));
    }

    testWidgets('cliente: "Dicas Tatu" com "Novo" e abre as dicas', (t) async {
      await withClock(
        Clock.fixed(RegrasDicas.lancamento.add(const Duration(days: 2))),
        () async {
          await verLinha(t, const PerfilClientePage());
          expect(find.text('Novo'), findsOneWidget);
          await t.tap(find.text('Dicas Tatu'));
          await t.pumpAndSettle();
          expect(find.text('Dicas para você'), findsOneWidget);
          expect(find.text('Pedir e escolher bem'), findsOneWidget);
        },
      );
    });

    testWidgets('cliente: depois de 7 dias, sem "Novo"', (t) async {
      await withClock(
        Clock.fixed(RegrasDicas.lancamento.add(const Duration(days: 8))),
        () async {
          await verLinha(t, const PerfilClientePage());
          expect(find.text('Novo'), findsNothing);
        },
      );
    });

    testWidgets('profissional: "Dicas Tatu" abre as dicas dele', (t) async {
      await withClock(
        Clock.fixed(RegrasDicas.lancamento.add(const Duration(days: 1))),
        () async {
          await verLinha(t, const PerfilProfissionalPage());
          expect(find.text('Novo'), findsOneWidget);
          await t.tap(find.text('Dicas Tatu'));
          await t.pumpAndSettle();
          expect(find.text('Ganhar mais chamados'), findsOneWidget);
        },
      );
    });
  });

  group('Na hora certa', () {
    testWidgets('folha "Cancelar pedido?" → Quanto custa cancelar?', (t) async {
      await _abrir(
        t,
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => mostrarCancelarPedido(
                  context,
                  profissional: 'Luiza Souza',
                  servico: 'Encanador',
                  feminino: true,
                  reserva: 445,
                ),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('abrir'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.byType(LinkDica), findsOneWidget);
      await t.tap(find.text('Quanto custa cancelar?'));
      await t.pumpAndSettle();
      expect(find.text('Cancelou ou não estava? Quanto custa'), findsOneWidget);
    });

    testWidgets('card de valor → Como funciona a reserva?', (t) async {
      await _abrir(
        t,
        ChatPage(conversa: conversas.conversas.first),
        tamanho: const Size(430, 1100),
      );
      expect(find.byType(LinkDica), findsOneWidget);
      await t.ensureVisible(find.text('Como funciona a reserva?'));
      await t.pumpAndSettle();
      await t.tap(find.text('Como funciona a reserva?'));
      await t.pumpAndSettle();
      expect(find.text('Como funciona o pagamento?'), findsOneWidget);
      expect(find.textContaining('ele fica reservado'), findsOneWidget);
    });

    testWidgets('profissional antes de sair → Só saia com Pagamento '
        'garantido', (t) async {
      simularPagamentoGarantido = const Duration(seconds: 2);
      await _abrir(
        t,
        const ChatProfissionalPage(),
        tamanho: const Size(430, 1100),
      );
      await t.tap(find.text('Enviar valor'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).last, '150');
      await t.pump();
      await t.tap(find.text('Enviar para Ana'));
      await t.pumpAndSettle();
      await t.pump(const Duration(seconds: 3)); // a Ana pede outro
      await t.tap(find.text('Enviar outro valor'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).last, '130');
      await t.pump();
      await t.tap(find.text('Enviar para Ana'));
      await t.pumpAndSettle();
      await t.pump(const Duration(seconds: 3)); // a Ana aceita
      expect(find.text('Aguardando o pagamento da Ana'), findsOneWidget);
      expect(find.byType(LinkDica), findsOneWidget);
      await t.ensureVisible(find.text('Só saia com Pagamento garantido'));
      await t.pumpAndSettle();
      await t.tap(find.text('Só saia com Pagamento garantido'));
      await t.pumpAndSettle();
      expect(find.text('Só saia com "Pagamento garantido"'), findsOneWidget);
      Navigator.of(t.element(find.text('Só saia com "Pagamento garantido"')))
          .pop();
      await t.pumpAndSettle();
      // Pagamento garantido: o link some.
      await t.pump(const Duration(seconds: 2));
      expect(find.text('Pagamento garantido · pode ir'), findsOneWidget);
      expect(find.byType(LinkDica), findsNothing);
    });
  });

  group('Telas vazias', () {
    testWidgets('Atividade sem pedidos → "Primeiro pedido?"', (t) async {
      pedidos.limpar();
      await _abrir(t, const AtividadePage());
      expect(find.text('Nenhum pedido agora'), findsOneWidget);
      expect(find.text('Primeiro pedido?'), findsOneWidget);
      await t.tap(find.text('Veja como descrever e escolher bem'));
      await t.pumpAndSettle();
      expect(find.text('Descreva e mande uma foto'), findsOneWidget);
    });

    testWidgets('Atividade vazia de quem já pediu: sem a dica', (t) async {
      final feitos = pedidos.concluidos;
      pedidos.limpar();
      pedidos.concluidos = feitos;
      await _abrir(t, const AtividadePage());
      expect(find.text('Nenhum pedido agora'), findsOneWidget);
      expect(find.text('Primeiro pedido?'), findsNothing);
    });

    testWidgets('Início offline até o primeiro serviço', (t) async {
      Exemplos.ligados = false;
      await _abrir(t, const HomeProfissionalPage());
      expect(find.text('Você está offline'), findsOneWidget);
      expect(find.text('Primeiros dias no Tatu?'), findsOneWidget);
      await t.tap(find.text('Como receber mais chamados'));
      await t.pumpAndSettle();
      expect(find.text('Quem aceita primeiro, leva'), findsOneWidget);
    });

    testWidgets('Início offline depois do primeiro serviço: sem a dica', (
      t,
    ) async {
      Exemplos.ligados = true;
      await _abrir(t, const HomeProfissionalPage());
      expect(find.text('Você está offline'), findsOneWidget);
      expect(find.text('Primeiros dias no Tatu?'), findsNothing);
    });
  });

  testWidgets('Home do cliente nunca mostra dicas', (t) async {
    pedidos.limpar();
    await _abrir(t, const HomeClientePage());
    expect(find.byType(LinkDica), findsNothing);
    expect(find.byType(CartaoDica), findsNothing);
    expect(find.textContaining('Dicas'), findsNothing);
  });
}
