import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/canal_tatu.dart';
import 'package:tatu/data/catalogo_servicos.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/conversas_profissional.dart';
import 'package:tatu/data/pagamentos.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/plano_fixo.dart' show diaMes;
import 'package:tatu/data/profissional.dart';
import 'package:tatu/data/meus_retornos.dart';
import 'package:tatu/data/retorno.dart';
import 'package:tatu/features/cliente/atividade/pedido_concluido_page.dart';
import 'package:tatu/features/profissional/atividade/ganhos_page.dart';

import 'retorno_v98_exemplos.dart';

/// Algo errado e retorno (RN-40, RN-45 a RN-49, RN-107, RN-108,
/// RN-183 a RN-196).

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

PedidoRetorno _pedido({
  String servico = '#TT-1',
  String profissional = 'Luiza Vilela',
  DateTime? em,
  double valor = 150,
}) => PedidoRetorno(
  servico: servico,
  servicoNome: 'Encanador',
  descricaoServico: 'Vazamento na pia',
  diaServico: '04 nov',
  profissional: profissional,
  profissionalFeminino: true,
  cliente: 'Ana Martins',
  clienteFeminina: true,
  valorServico: valor,
  descricao: 'A pia voltou a vazar no mesmo cano.',
  fotos: [FotoProva(tiradaEm: em ?? DateTime(2026, 11, 24))],
  pedidoEm: em ?? DateTime(2026, 11, 24, 21),
  retido: false,
);

void main() {
  setUpAll(_carregarInter);
  setUp(() {
    retornos.restaurar();
    pedidos.restaurar();
    conversas.restaurar();
    conversasProfissional.restaurar();
    pagamentos.restaurar();
    conta.restaurar();
    canalTatu.restaurar();
    profissional
      ..restaurar()
      ..demo();
  });

  group('RN-183: prazo de retorno', () {
    test('vem da coluna Retorno do catálogo (30 ou 90 dias)', () {
      expect(catalogoServicos.porNome('Encanador')!.retornoDias, 90);
      expect(catalogoServicos.porNome('Diarista')!.retornoDias, 30);
      expect(RegrasRetorno.prazoDias('Diarista'), 30);
      // Na dúvida, 90.
      expect(RegrasRetorno.prazoDias('Profissão que não existe'), 90);
    });

    test('conta da conclusão; o cliente vê só a data', () {
      final ate = RegrasRetorno.retornoAte(
        'Encanador',
        DateTime(2026, 11, 4, 15),
      );
      expect(ate, DateTime(2027, 2, 2, 15));
      expect(diaMes(ate), '2 fev');
    });

    test('RN-45: 24 horas de pagamento protegido', () {
      final c = DateTime(2026, 11, 24, 14, 20);
      expect(
        RegrasRetorno.protegidoAgora(c, DateTime(2026, 11, 25, 14)),
        isTrue,
      );
      expect(
        RegrasRetorno.protegidoAgora(c, DateTime(2026, 11, 25, 14, 21)),
        isFalse,
      );
    });
  });

  group('RN-184 a RN-189: pedido e resposta', () {
    test('um pedido por serviço', () {
      expect(retornos.pedir(_pedido()), isNotNull);
      expect(retornos.pedir(_pedido()), isNull);
    });

    test('RN-188: marcado e não veio (sem código) resolve sozinho', () {
      final r = retornos.pedir(_pedido())!;
      retornos.aceitar(
        r,
        DateTime(2026, 11, 28, 14),
        agora: DateTime(2026, 11, 24),
      );
      retornos.conferirPrazos(agora: DateTime(2026, 11, 28, 17));
      expect(r.falha, FalhaProfissional.naoVeio);
    });

    test('RN-187: sem "Resolveu?" em 48 h, resolvido', () {
      final r = retornos.pedir(_pedido())!;
      retornos.aceitar(
        r,
        DateTime(2026, 11, 28, 14),
        agora: DateTime(2026, 11, 24),
      );
      retornos.feito(r, agora: DateTime(2026, 11, 28, 15));
      retornos.conferirPrazos(agora: DateTime(2026, 11, 30, 16));
      expect(r.situacao, SituacaoRetorno.encerrado);
    });

    test('RN-187: cliente ausente: dado como cumprido', () {
      final r = retornos.pedir(_pedido())!;
      retornos.aceitar(
        r,
        DateTime(2026, 11, 28, 14),
        agora: DateTime(2026, 11, 24),
      );
      retornos.clienteAusente(r);
      expect(r.situacao, SituacaoRetorno.cumpridoAusente);
      expect(r.aberto, isFalse);
    });
  });

  group('RN-190 a RN-193: mediação, dinheiro e abuso', () {
    test('RN-192: só o serviço volta; o Tatu devolve a comissão', () {
      final d = RegrasRetorno.devolucao(150);
      expect(d.total, 150);
      expect(d.doTatu, closeTo(15, 0.001));
      expect(d.doProfissional, closeTo(135, 0.001));
      expect(RegrasRetorno.devolucao(150, fracao: 0.5).total, 75);
    });

    test('RN-193: 3 faltas em 90 dias pausam a conta', () {
      final hoje = DateTime(2026, 11, 24);
      final f = [
        hoje.subtract(const Duration(days: 80)),
        hoje.subtract(const Duration(days: 10)),
      ];
      expect(RegrasRetorno.pausaPorFaltas(f, hoje), isFalse);
      expect(RegrasRetorno.pausaPorFaltas([...f, hoje], hoje), isTrue);
      expect(
        RegrasRetorno.pausaPorFaltas([
          hoje.subtract(const Duration(days: 120)),
          ...f,
        ], hoje),
        isFalse,
      );
    });

    test('RN-191: prazo de 3 dias úteis pula o fim de semana', () {
      // Sexta, 27 nov → quarta, 2 dez.
      expect(
        RegrasRetorno.prazoMediacao(DateTime(2026, 11, 27)),
        DateTime(2026, 12, 2),
      );
    });
  });

  test('RN-194: pacote de provas guardado ao confirmar a conclusão', () {
    retornos.fotoServicoPronto = FotoProva(tiradaEm: clock.now());
    pedidos.codigoDigitado();
    pedidos.profissionalConcluiu();
    final feito = pedidos.confirmarConclusao()!;
    final p = retornos.provas[feito.numero]!;
    expect(p.codigoPorta, isNotNull);
    expect(p.fotos, hasLength(1));
    expect(p.chat, isNotEmpty);
  });

  testWidgets('C223 · RN-45: nas primeiras 24 h, "Pagamento protegido"', (
    t,
  ) async {
    final agora = clock.now();
    final p = PedidoConcluido(
      servico: 'Encanador',
      profissao: 'Encanadora',
      profissional: 'Luiza Souza',
      descricao: 'Vazamento na pia',
      endereco: 'Rua das Flores, 120',
      pagamento: 'Visa 4242',
      valor: r'R$ 150,00',
      dia: 'hoje',
      hora: '14:20',
      mes: 'Novembro',
      numero: '#TT-9',
      idServidor: 'p1',
      concluidoEm: agora,
    );
    await _abrir(t, PedidoConcluidoPage(pedido: p));
    expect(find.text('Pagamento protegido por 24h'), findsOneWidget);
    await t.tap(find.text('Pagamento protegido por 24h'));
    await t.pumpAndSettle();
    expect(find.text('O que deu errado?'), findsOneWidget);
    // RN-323: com o retorno pedido, o mesmo card leva a ele.
    Navigator.of(t.element(find.text('O que deu errado?'))).pop();
    meusRetornos.aplicar([exemplos['10-atividade-avisamos']!.json]);
    addTearDown(meusRetornos.limpar);
    await t.pumpAndSettle();
    expect(find.text('Pagamento protegido por 24h'), findsNothing);
    expect(find.text('Retorno em andamento'), findsOneWidget);
  });

  testWidgets('P158 · RN-185: Ganhos mostra o repasse preso', (t) async {
    addTearDown(meusRetornos.limpar);
    final j = exemplos['01-atividade-pediram-retorno']!.json;
    meusRetornos.aplicar([j]);
    await _abrir(t, const GanhosPage());
    expect(find.text('R\$ 150,00 presos'), findsOneWidget);
    // RN-188: sem saldo que cubra, não diz que o dinheiro está preso.
    meusRetornos.aplicar([
      {...j, 'cobre': false},
    ]);
    await t.pump();
    expect(find.textContaining('presos'), findsNothing);
    meusRetornos.aplicar([j]);
    await t.pump();
    expect(
      find.text('Retorno da Ana aberto · solta ao resolver'),
      findsOneWidget,
    );
  });
}
