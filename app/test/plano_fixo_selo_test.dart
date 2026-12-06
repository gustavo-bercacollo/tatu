import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/conversas_profissional.dart';
import 'package:tatu/data/demo_plano_fixo.dart';
import 'package:tatu/data/pagamentos.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/plano_fixo.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/data/retorno.dart';
import 'package:tatu/features/cliente/atividade/atividade_page.dart';
import 'package:tatu/features/cliente/mensagens/chat_page.dart';
import 'package:tatu/features/cliente/mensagens/mensagens_page.dart';
import 'package:tatu/features/cliente/plano_fixo/plano_fixo.dart';
import 'package:tatu/features/profissional/atividade/atividade_profissional_page.dart';
import 'package:tatu/features/profissional/mensagens/mensagens_profissional_page.dart';

/// Identificação do plano fixo (RN-200 a RN-205).

/// Terça, 24 nov 2026, 8h (a visita do plano da demo é hoje às 9h).
final _terca = DateTime(2026, 11, 24, 8);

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

PlanoFixo _plano() => planosFixos.pedir(
  cliente: 'Ana Martins',
  profissional: 'Júlia Costa',
  endereco: 'Rua A',
  frequencia: FrequenciaPlano.mensal,
  visitasPorSemana: 1,
  dias: const [2],
  horario: '9:00',
  profissao: 'Diarista',
  agora: _terca,
)!;

void main() {
  setUpAll(_carregarInter);
  setUp(() {
    planosFixos.restaurar();
    conversas.restaurar();
    conversasProfissional.restaurar();
    pedidos.restaurar();
    pagamentos.restaurar();
    conta.restaurar();
    retornos.restaurar();
    profissional
      ..restaurar()
      ..demo();
  });

  group('RN-205: estados (selo · barra)', () {
    test('aguardando e valor enviado: sem selo; laranja só para o cliente', () {
      withClock(Clock.fixed(_terca), () {
        final p = _plano();
        expect(p.estado(), EstadoPlano.aguardandoValor);
        expect(p.selo(), isNull);
        expect(
          p.barra(cliente: true)!.texto,
          'Plano fixo · aguardando o valor da Júlia',
        );
        planosFixos.enviarValor(p, 150);
        expect(p.estado(), EstadoPlano.valorEnviado);
        final b = p.barra(cliente: true)!;
        expect(b.texto, 'Plano fixo · confirme o valor');
        expect(b.direita, r'R$ 150/visita');
        expect(b.laranja, isTrue);
        final pro = p.barra(cliente: false)!;
        expect(pro.texto, 'Plano fixo · aguardando a Ana confirmar');
        expect(pro.laranja, isFalse);
      });
    });

    test('ativo, sem visita na semana, pausado, cancelado e encerrado', () {
      withClock(Clock.fixed(_terca), () {
        final p = _plano();
        planosFixos
          ..enviarValor(p, 150)
          ..confirmar(p, cartao: 'Visa 4242', inicio: _terca);
        expect(p.estado(), EstadoPlano.ativo);
        expect(p.selo(), 'Plano fixo');
        expect(p.barra(cliente: true)!.texto, 'Plano fixo · toda terça, 9h');
        expect(p.barra(cliente: true)!.direita, 'Próxima: 24 nov');

        // "Não vou nesta semana": sem visita na semana.
        planosFixos.naoVou(p, p.visitas.first);
        expect(p.estado(), EstadoPlano.semVisitaNaSemana);
        expect(p.selo(), 'Plano fixo');
        expect(p.barra(cliente: true)!.texto, 'Sem visita nesta semana');
        expect(p.barra(cliente: true)!.direita, 'Próxima: 1 dez');

        planosFixos.cancelar(p);
        expect(p.estado(), EstadoPlano.cancelado);
        expect(p.selo(), startsWith('Plano até '));
        expect(p.barra(cliente: true)!.texto, startsWith('Plano termina em '));

        planosFixos.fecharPeriodo(p);
        expect(p.estado(), EstadoPlano.encerrado);
        expect(p.selo(), isNull);
        expect(p.barra(cliente: true), isNull);
        expect(p.encerradoEm, isNotNull);
      });
    });

    test('pausado: "Plano pausado", apagado', () {
      withClock(Clock.fixed(_terca), () {
        final p = _plano();
        planosFixos
          ..enviarValor(p, 150)
          ..confirmar(p, cartao: 'Visa 4242', inicio: _terca);
        p.status = StatusPlano.pausado;
        expect(p.selo(), 'Plano pausado');
        expect(p.seloApagado, isTrue);
        expect(
          p.barra(cliente: true)!.texto,
          'Plano pausado · volta quando quiser',
        );
      });
    });
  });

  testWidgets('RN-201: selo nas Mensagens do cliente', (t) async {
    await withClock(Clock.fixed(_terca), () async {
      sementeDemoPlanoFixo();
      await _abrir(t, const MensagensPage());
      expect(find.text('Júlia Costa'), findsOneWidget);
      expect(find.text('Plano fixo'), findsOneWidget);
    });
  });

  testWidgets('RN-202/RN-203: chat com subtítulo, barra e visita feita', (
    t,
  ) async {
    await withClock(Clock.fixed(_terca), () async {
      sementeDemoPlanoFixo();
      final c = conversas.conversas.firstWhere((c) => c.nome == 'Júlia Costa');
      await _abrir(t, ChatPage(conversa: c));
      expect(find.text('Diarista · Plano fixo'), findsOneWidget);
      expect(find.text('Plano fixo · toda terça, 9h'), findsOneWidget);
      expect(find.text('Próxima: 24 nov'), findsOneWidget);
      expect(find.text('Visita do plano · 17 nov · feita'), findsOneWidget);
      // O marcador não cobre a primeira mensagem.
      final marcador = t.getRect(
        find
            .ancestor(
              of: find.text('Visita do plano · 17 nov · feita'),
              matching: find.byType(Container),
            )
            .first,
      );
      final balao = t.getRect(find.text('Tudo limpinho! Deixei a chave.'));
      expect(balao.top - marcador.bottom, greaterThanOrEqualTo(12));
    });
  });

  testWidgets('C222 · RN-206: card da visita agendada (cliente)', (t) async {
    await withClock(Clock.fixed(_terca), () async {
      sementeDemoPlanoFixo();
      await _abrir(t, const AtividadePage());
      // Nome em cima, iniciais do nome ("JC"), profissão · Plano fixo.
      expect(find.text('Júlia Costa'), findsOneWidget);
      expect(find.text('JC'), findsOneWidget);
      expect(find.text('Diarista · Plano fixo'), findsOneWidget);
      expect(find.text('Hoje, 9h'), findsOneWidget);
      expect(find.text('Visita 2 de 4 de novembro'), findsOneWidget);
      expect(find.text('toda terça'), findsOneWidget);
      // A pílula cinza saiu deste card.
      expect(find.text('Plano fixo · visita 2 de 4'), findsNothing);
      await t.tap(find.text('Concluídos'));
      await t.pumpAndSettle();
      // C238 · RN-233: o mês do plano, com as visitas pagas.
      expect(find.text('Plano fixo · 4 visitas'), findsNothing);
      expect(find.text('R\$ 600,00'), findsOneWidget);
      expect(find.text('4 visitas pagas'), findsOneWidget);
      // Só os quadradinhos do plano (o card avulso de R\$ 150 fica fora).
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text('4 visitas pagas'),
            matching: find.byType(InkWell),
          ),
          matching: find.text('R\$ 150'),
        ),
        findsNWidgets(4),
      );
      expect(find.text('Ver plano'), findsOneWidget);
      expect(find.text('Recibos'), findsOneWidget);
    });
  });

  testWidgets('C223 · RN-206: a caminho, mesma altura do card', (t) async {
    await withClock(Clock.fixed(_terca), () async {
      sementeDemoPlanoFixo();
      await _abrir(t, const AtividadePage());
      Rect card() => t.getRect(
        find
            .ancestor(
              of: find.text('Júlia Costa'),
              matching: find.byType(InkWell),
            )
            .first,
      );
      final antes = card().height;
      final p = planosFixos.ultimoCom(profissional: 'Júlia Costa')!;
      planosFixos.saiuParaVisita(p.visitaDeHoje()!, minutos: 8);
      await t.pumpAndSettle();
      expect(find.text('8 min'), findsOneWidget);
      expect(find.text('Diarista · visita 2 de 4'), findsOneWidget);
      final daJulia = find
          .ancestor(
            of: find.text('Júlia Costa'),
            matching: find.byType(InkWell),
          )
          .first;
      for (final e in ['Agendada', 'A caminho', 'Serviço', 'Feita']) {
        expect(
          find.descendant(of: daJulia, matching: find.text(e)),
          findsOneWidget,
        );
      }
      expect(
        find.descendant(of: daJulia, matching: find.text('Pagamento')),
        findsNothing,
      );
      expect(card().height, antes);
    });
  });

  testWidgets('RN-201/RN-204: profissional (Mensagens e Atividade)', (t) async {
    await withClock(Clock.fixed(_terca), () async {
      sementeDemoPlanoFixo();
      await _abrir(t, const MensagensProfissionalPage());
      expect(find.text('Plano pausado'), findsOneWidget);
      await _abrir(t, const AtividadeProfissionalPage(aba: 0));
      expect(find.text('PRÓXIMAS VISITAS DO PLANO'), findsOneWidget);
      expect(find.text('Roberto Alves · Diarista'), findsOneWidget);
      expect(find.text('Pausado'), findsOneWidget);
    });
  });

  testWidgets('C216 · RN-202: "Mensagem" na tela do plano abre o chat', (
    t,
  ) async {
    await withClock(Clock.fixed(_terca), () async {
      sementeDemoPlanoFixo();
      final p = planosFixos.ultimoCom(profissional: 'Júlia Costa')!;
      await _abrir(t, PlanoFixoPage(plano: p));
      expect(find.text('Mensagem'), findsOneWidget);
      await t.tap(find.text('Mensagem'));
      await t.pumpAndSettle();
      expect(find.byType(ChatPage), findsOneWidget);
      expect(find.text('Diarista · Plano fixo'), findsOneWidget);
    });
  });

  testWidgets('RN-202: aberta pelo chat, "Mensagem" só volta', (t) async {
    await withClock(Clock.fixed(_terca), () async {
      sementeDemoPlanoFixo();
      final c = conversas.conversas.firstWhere((c) => c.nome == 'Júlia Costa');
      await _abrir(t, ChatPage(conversa: c));
      await t.tap(find.text('Plano fixo · toda terça, 9h'));
      await t.pumpAndSettle();
      expect(find.byType(PlanoFixoPage), findsOneWidget);
      await t.tap(find.text('Mensagem'));
      await t.pumpAndSettle();
      expect(find.byType(PlanoFixoPage), findsNothing);
      expect(find.byType(ChatPage), findsOneWidget);
    });
  });
}
