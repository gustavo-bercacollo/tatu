import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/atendimento_profissional.dart';
import 'package:tatu/data/cancelar_distancia.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/features/cliente/atividade/cancelar_pedido_sheet.dart';
import 'package:tatu/features/cliente/atividade/pedido_cancelado_page.dart';
import 'package:tatu/features/profissional/servico/cliente_cancelou_page.dart';

/// Cancelar um pedido à distância (RN-103). As contas são do servidor
/// (`supabase/tests/a_distancia.sql`); aqui, o que a pessoa lê e o que o
/// app manda.
class _Falso extends CancelamentoNoServidor {
  _Falso(this.respostas);

  /// Uma resposta por consulta (a última se repete).
  final List<Object?> respostas;
  final pedidos = <(String, bool, String?)>[];
  int vezes = 0;
  bool mudou = false;

  @override
  Future<CancelarDistancia?> ver(String pedido) async {
    final r = respostas[vezes.clamp(0, respostas.length - 1)];
    vezes++;
    if (r is ErroLogin) throw r;
    return r as CancelarDistancia?;
  }

  @override
  Future<void> cancelar(
    String pedido, {
    required bool sinalVolta,
    String? motivo,
  }) async {
    pedidos.add((pedido, sinalVolta, motivo));
    if (mudou) {
      mudou = false;
      throw const SinalMudou();
    }
  }
}

Future<List<CancelarDistancia?>> _abrir(
  WidgetTester t,
  _Falso falso, {
  double pago = 0,
}) async {
  cancelamentoDistancia = falso;
  t.view.physicalSize = const Size(1179, 2556);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  final saidas = <CancelarDistancia?>[];
  await t.pumpWidget(
    MaterialApp(
      theme: tatuTheme(),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => saidas.add(
              await mostrarCancelarDistancia(
                context,
                pedido: 'p1',
                profissional: 'Marina Alves',
                servico: 'Designer',
                feminino: true,
                pago: pago,
              ),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('abrir'));
  await t.pump();
  await t.pump(const Duration(seconds: 1));
  return saidas;
}

const _perde = CancelarDistancia(sinal: 75, sinalVolta: false);
const _volta = CancelarDistancia(sinal: 75, sinalVolta: true);

void main() {
  tearDown(() => cancelamentoDistancia = const CancelamentoNoServidor());

  test('lê a resposta do servidor', () {
    withClock(Clock.fixed(DateTime(2026, 12, 26, 9)), () {
      final x = CancelarDistancia.de({
        'agora': '2026-12-26T12:03:00Z',
        'prazo_em': '2027-01-02T12:00:00Z',
        'cancelar': {
          'sinal_centavos': 7500,
          'sinal_volta': true,
          'volta_ate': '2026-12-26T12:10:00Z',
        },
      })!;
      expect(x.sinal, 75);
      expect(x.perde, isFalse);
      expect(x.prazoPassou, isFalse);
      // O relógio do celular não importa: faltam 7 minutos.
      expect(x.voltaAte, DateTime(2026, 12, 26, 9, 7));
    });
    expect(CancelarDistancia.de({'cancelar': null}), isNull);
    expect(CancelarDistancia.de(null), isNull);
  });

  testWidgets('perde o sinal: diz antes e só cancela ao confirmar', (t) async {
    final f = _Falso([_perde]);
    final saidas = await _abrir(t, f);
    expect(find.text(r'Você perde o sinal de R$ 75'), findsOneWidget);
    expect(find.text('O sinal fica com a Marina'), findsOneWidget);
    expect(
      find.text('O resto não é cobrado. No Pix, volta para você'),
      findsOneWidget,
    );
    expect(f.pedidos, isEmpty);
    await t.tap(find.text('Está demorando'));
    await t.pump();
    await t.tap(find.text('Cancelar pedido'));
    await t.pumpAndSettle();
    expect(f.pedidos, [('p1', false, 'demorando')]);
    expect(saidas, [_perde]);
  });

  testWidgets('#455: pago no Pix, diz quanto volta', (t) async {
    await _abrir(t, _Falso([_perde]), pago: 250);
    expect(
      find.text(r'Os outros R$ 175 do Pix voltam para você'),
      findsOneWidget,
    );
    await t.pumpWidget(const SizedBox());
    await _abrir(t, _Falso([_volta]), pago: 250);
    expect(find.text(r'Os R$ 250 do Pix voltam para você'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('sinal volta, e "Manter pedido" não cancela', (t) async {
    final f = _Falso([_volta]);
    final saidas = await _abrir(t, f);
    expect(find.text(r'O sinal de R$ 75 volta para você'), findsOneWidget);
    await t.tap(find.text('Manter pedido'));
    await t.pumpAndSettle();
    expect(f.pedidos, isEmpty);
    expect(saidas, [null]);
  });

  testWidgets('sem sinal: sem custo', (t) async {
    await _abrir(
      t,
      _Falso([const CancelarDistancia(sinal: 0, sinalVolta: true)]),
    );
    expect(find.text('Você cancela sem custo'), findsOneWidget);
    expect(find.textContaining('sinal'), findsNothing);
  });

  testWidgets('já chegou uma entrega: não dá para cancelar', (t) async {
    await _abrir(t, _Falso([null]));
    expect(
      find.text('Este pedido não pode mais ser cancelado'),
      findsOneWidget,
    );
    expect(find.text('Cancelar pedido'), findsNothing);
  });

  testWidgets('os 10 minutos acabam com a folha aberta: mostra de novo', (
    t,
  ) async {
    final f = _Falso([
      CancelarDistancia(
        sinal: 75,
        sinalVolta: true,
        voltaAte: clock.now().add(const Duration(seconds: 30)),
      ),
      _perde,
    ]);
    await _abrir(t, f);
    expect(find.textContaining('Só por mais 0:'), findsOneWidget);
    await t.pump(const Duration(seconds: 31));
    await t.pump();
    expect(find.text(r'Você perde o sinal de R$ 75'), findsOneWidget);
    expect(f.vezes, 2);
  });

  testWidgets('mudou ao confirmar: não cancela e mostra o novo', (t) async {
    final f = _Falso([_volta, _perde])..mudou = true;
    final saidas = await _abrir(t, f);
    await t.tap(find.text('Cancelar pedido'));
    await t.pump();
    await t.pump();
    expect(saidas, isEmpty);
    expect(find.text(r'Você perde o sinal de R$ 75'), findsOneWidget);
    expect(find.text(mensagensDoServidor['sinal_mudou']!), findsOneWidget);
    await t.tap(find.text('Cancelar pedido'));
    await t.pumpAndSettle();
    expect(f.pedidos.map((p) => p.$2), [true, false]);
    expect(saidas, [_perde]);
  });

  testWidgets('sem internet: avisa e tenta de novo', (t) async {
    await _abrir(t, _Falso([const ErroSemConexao(), _volta]));
    expect(find.text('Não deu para conferir o sinal'), findsOneWidget);
    expect(find.text('Cancelar pedido'), findsNothing);
    await t.tap(find.text('Tentar de novo'));
    await t.pump();
    await t.pump();
    expect(find.text(r'O sinal de R$ 75 volta para você'), findsOneWidget);
  });

  testWidgets('depois: o cliente e o profissional leem para onde foi', (
    t,
  ) async {
    Future<void> tela(Widget w) =>
        t.pumpWidget(MaterialApp(theme: tatuTheme(), home: w));
    await tela(const PedidoCanceladoPage(profissional: 'Marina', sinal: 75));
    expect(
      find.textContaining(r'O sinal de R$ 75 ficou com ela'),
      findsOneWidget,
    );
    await tela(
      const PedidoCanceladoPage(
        profissional: 'Marina',
        sinal: 75,
        sinalVolta: true,
      ),
    );
    expect(find.textContaining('volta para você'), findsOneWidget);
    await tela(
      ClienteCancelouPage(
        cancelamento: ClienteCancelou(
          cliente: 'Ana Martins',
          feminino: true,
          em: DateTime(2026, 12, 26),
          recebe: 75,
          distancia: true,
        ),
      ),
    );
    expect(find.text('O sinal, já sem a taxa do Tatu'), findsOneWidget);
    expect(find.textContaining('deslocamento'), findsNothing);
  });
}
