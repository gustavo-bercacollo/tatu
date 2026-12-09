import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/localizacao.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/enderecos.dart';
import 'package:tatu/data/exemplos.dart';
import 'package:tatu/data/mapas.dart';
import 'package:tatu/features/cliente/endereco/onde_sheet.dart';
import 'package:tatu/shared/widgets/tatu_field.dart';

/// Issue #98 (RN-274/RN-327): localização atual mostra a rua; sem rua ou
/// sem número abre o pino; "Não achou?" sempre abre o mapa.
class _Mapas extends ServicoMapas {
  _Mapas(this.rua);

  /// A rua que o "Google" devolve para qualquer ponto (nula = nenhuma).
  final String? rua;

  @override
  Future<List<ResultadoEndereco>> buscar(String texto) async => const [];

  @override
  Future<ResultadoEndereco?> detalhar(ResultadoEndereco r) async =>
      r.lat == null
      ? ResultadoEndereco(r.rua, r.bairro, r.cidade, lat: -23.5, lng: -46.6)
      : r;

  @override
  Future<ResultadoEndereco?> enderecoDe(double lat, double lng) async =>
      rua == null
      ? null
      : ResultadoEndereco(rua!, 'Consolação', 'São Paulo', lat: lat, lng: lng);
}

Future<void> _abrir(WidgetTester t) async {
  t.view.physicalSize = const Size(430, 932);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: tatuTheme(),
      home: Builder(
        builder: (c) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => abrirOndeServico(c),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('abrir'));
  await t.pumpAndSettle();
}

String _campoEndereco(WidgetTester t) => t
    .widget<TatuField>(find.widgetWithText(TatuField, 'Endereço'))
    .controller!
    .text;

void main() {
  late ServicoMapas antes;

  setUp(() {
    antes = mapas;
    Exemplos.ligados = false;
    enderecos.limpar();
    pegarPosicao = () async => const Posicao(-23.55, -46.65);
  });

  tearDown(() {
    mapas = antes;
    Exemplos.ligados = true;
    enderecos.restaurar();
    pegarPosicao = () async => null;
  });

  test('número na rua', () {
    expect(temNumero('Rua Augusta, 500'), isTrue);
    expect(temNumero('Rua Augusta'), isFalse);
    expect(temNumero('Rua 25 de Março'), isFalse);
  });

  testWidgets('localização atual com rua e número: usa e mostra a rua', (
    t,
  ) async {
    mapas = _Mapas('Rua Augusta, 500');
    await _abrir(t);
    // A rua do GPS aparece na linha antes de tocar.
    expect(find.text('Rua Augusta, 500 · Consolação'), findsOneWidget);
    await t.tap(find.text('Usar localização atual'));
    await t.pumpAndSettle();
    expect(find.text('Onde vai ser o serviço?'), findsNothing);
    expect(enderecos.atual?.rua, 'Rua Augusta, 500');
    expect(enderecos.atual?.lat, -23.55);
  });

  testWidgets('localização atual sem número: abre o pino para confirmar', (
    t,
  ) async {
    mapas = _Mapas('Rua Augusta');
    await _abrir(t);
    await t.tap(find.text('Usar localização atual'));
    await t.pumpAndSettle();
    expect(find.text('Confirme o endereço'), findsOneWidget);
    expect(_campoEndereco(t), 'Rua Augusta');
    expect(enderecos.atual, isNull);
    // Escreve o número e confirma.
    await t.enterText(
      find.widgetWithText(TatuField, 'Endereço'),
      'Rua Augusta, 77',
    );
    await t.tap(find.text('Confirmar endereço'));
    await t.pumpAndSettle();
    expect(enderecos.atual?.rua, 'Rua Augusta, 77');
    expect(enderecos.atual?.lat, -23.55);
  });

  testWidgets('sem GPS: tela de localização desativada', (t) async {
    mapas = _Mapas(null);
    pegarPosicao = () async => null;
    await _abrir(t);
    await t.tap(find.text('Usar localização atual'));
    await t.pumpAndSettle();
    expect(find.textContaining('Ative nos Ajustes'), findsOneWidget);
  });

  testWidgets('"Não achou?" sem nenhuma pista abre o mapa mesmo assim', (
    t,
  ) async {
    mapas = _Mapas(null);
    pegarPosicao = () async => null;
    await _abrir(t);
    await t.tap(find.text('Não achou? Ajuste o pino no mapa'));
    await t.pumpAndSettle();
    expect(find.text('Confirme o endereço'), findsOneWidget);
    expect(_campoEndereco(t), '');
    // Sem rua, não confirma.
    await t.tap(find.text('Confirmar endereço'));
    await t.pump();
    expect(find.text('Escreva a rua e o número.'), findsOneWidget);
    await t.enterText(
      find.widgetWithText(TatuField, 'Endereço'),
      'Rua das Flores, 120',
    );
    await t.tap(find.text('Confirmar endereço'));
    await t.pumpAndSettle();
    expect(enderecos.atual?.rua, 'Rua das Flores, 120');
    expect(enderecos.atual?.lat, isNotNull);
  });
}
