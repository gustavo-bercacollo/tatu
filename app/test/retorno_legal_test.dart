import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/canal_tatu.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/pagamentos.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/data/recibo.dart';
import 'package:tatu/data/retorno.dart';
import 'package:tatu/features/cliente/atividade/recibo_page.dart';

/// Ajustes legais do retorno (RN-191, RN-192, RN-197 a RN-199).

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
    provasServico.limpar();
    pedidos.restaurar();
    conversas.restaurar();
    pagamentos.restaurar();
    conta.restaurar();
    canalTatu.restaurar();
    recibos.restaurar();
    profissional
      ..restaurar()
      ..demo();
  });

  group('RN-197: termo de garantia no recibo', () {
    test('mesmo bloco no PDF e no e-mail', () {
      final p = pedidos.concluidos.first;
      expect(
        garantiaDe(p).linhaRetorno,
        'Retorno sem custo até 02 fev (90 dias)',
      );
      final pdf = recibos.gerarPdf(p);
      expect(
        pdf,
        containsAll([
          'Garantia',
          'Retorno sem custo até 02 fev (90 dias)',
          'Como pedir: Atividade → serviço → Algo errado?',
          'Seus direitos pelo Código do Consumidor continuam.',
        ]),
      );
      recibos.enviarEmail(p, 'ana@exemplo.com');
      expect(recibos.emails.single.$2, pdf);
    });

    testWidgets('C144: bloco "Garantia" e link para a seção 11', (t) async {
      await _abrir(t, ReciboPage(pedido: pedidos.concluidos.first));
      expect(find.text('Garantia'), findsOneWidget);
      expect(
        find.text('Retorno sem custo até 02 fev (90 dias)'),
        findsOneWidget,
      );
      expect(find.text('Ver termo de garantia'), findsOneWidget);
      await t.ensureVisible(find.text('Ver termo de garantia'));
      await t.tap(find.text('Ver termo de garantia'));
      await t.pumpAndSettle();
      expect(
        find.textContaining('11. Algo errado, retorno e garantia'),
        findsWidgets,
      );
    });
  });

  group('RN-198: pedir revisão de decisão automática', () {
    test('vale por 7 dias e uma vez por decisão', () {
      final em = DateTime(2026, 11, 20);
      expect(
        provasServico.pedirRevisao(
          decisao: DecisaoAutomatica.pausaPorFaltas,
          quem: 'Luiza Vilela',
          decididoEm: em,
          servico: '#TT-7',
          agora: DateTime(2026, 11, 28),
        ),
        isNull,
      );
      final p = provasServico.pedirRevisao(
        decisao: DecisaoAutomatica.pausaPorFaltas,
        quem: 'Luiza Vilela',
        decididoEm: em,
        servico: '#TT-7',
        agora: DateTime(2026, 11, 26), // quinta
      )!;
      // 3 dias úteis: sexta, segunda e terça, 1º dez.
      expect(p.respostaAte, DateTime(2026, 12, 1));
      expect(
        provasServico.pedirRevisao(
          decisao: DecisaoAutomatica.pausaPorFaltas,
          quem: 'Luiza Vilela',
          decididoEm: em,
          servico: '#TT-7',
          agora: DateTime(2026, 11, 26),
        ),
        isNull,
      );
    });
  });

  test('RN-192: a dívida é da conta no Tatu', () {
    profissional.registrarDivida(50);
    expect(profissional.comDivida, isTrue);
    expect(provasServico.cpfComDivida(profissional.cpf), isTrue);
  });
}
