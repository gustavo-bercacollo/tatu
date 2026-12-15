import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/avaliacoes_profissional.dart';
import 'package:tatu/data/encontrados.dart';
import 'package:tatu/data/exemplos.dart';
import 'package:tatu/data/pagamentos.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/features/cliente/pagamento/pagamento_page.dart';
import 'package:tatu/features/entrada/perfil_publico_page.dart';
import 'package:tatu/features/profissional/perfil/perfil_profissional_page.dart';
import 'package:tatu/features/profissional/perfil/previa_page.dart';

/// Issue #171: nenhum número inventado no Perfil do profissional e o texto
/// de pagamento sem "combinar direto" (todo pagamento é pelo app).
Future<void> _abrir(WidgetTester t, Widget tela) async {
  t.view.physicalSize = const Size(430, 3000);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: tela));
  await t.pumpAndSettle();
}

void main() {
  setUp(() {
    profissional.demo();
    avaliacoesProfissional.limpar();
  });
  tearDown(() {
    Exemplos.ligados = true;
    avaliacoesProfissional.restaurar();
  });

  testWidgets('Perfil sem avaliações: "Novo no Tatu", sem 4,9 nem 29', (
    t,
  ) async {
    await _abrir(t, const PerfilProfissionalPage());
    expect(find.text('Novo no Tatu'), findsOneWidget);
    expect(find.textContaining('4,9'), findsNothing);
    expect(find.textContaining('29 serviços'), findsNothing);
  });

  testWidgets('Perfil com avaliações: média e total de verdade', (t) async {
    avaliacoesProfissional.doServidor([
      AvaliacaoDeCliente(
        cliente: 'Ana M.',
        servico: 'Encanadora · Vazamento',
        nota: 5,
        data: '04 dez',
        comentario: 'Ótima.',
      ),
      AvaliacaoDeCliente(
        cliente: 'Caio P.',
        servico: 'Encanadora · Torneira',
        nota: 4,
        data: '03 dez',
      ),
    ], agora: DateTime(2026, 12, 12));
    await _abrir(t, const PerfilProfissionalPage());
    expect(find.text('4,5 · 2 avaliações'), findsOneWidget);
  });

  testWidgets('Prévia sem avaliações: nota "Novo", sem serviços, sem '
      'medalhas, sem seção de avaliações', (t) async {
    await _abrir(t, const PreviaPage());
    expect(find.text('Novo'), findsOneWidget);
    expect(find.text('serviços feitos'), findsNothing);
    expect(find.text('resposta média'), findsNothing);
    expect(find.text('Medalhas'), findsNothing);
    expect(find.text('Avaliações'), findsNothing);
    expect(find.textContaining('na plataforma desde'), findsNothing);
  });

  testWidgets('Prévia com avaliações: mostra as de verdade', (t) async {
    avaliacoesProfissional.doServidor([
      AvaliacaoDeCliente(
        cliente: 'Ana M.',
        servico: 'Encanadora · Vazamento',
        nota: 5,
        data: '04 dez',
        comentario: 'Chegou rápido.',
      ),
    ], agora: DateTime(2026, 12, 12));
    await _abrir(t, const PreviaPage());
    expect(find.text('Avaliações'), findsOneWidget);
    expect(find.text('Ana M.'), findsWidgets);
    expect(find.text('Chegou rápido.'), findsOneWidget);
    expect(find.text('Geovanna Berçacollo'), findsNothing);
  });

  testWidgets('Perfil de quem aceitou (app de verdade): sem avaliações nem '
      'fotos de exemplo, e sem resposta que o servidor não sabe', (t) async {
    Exemplos.ligados = false;
    final p = ProfissionalEncontrado(
      nome: 'Luiza Souza',
      profissao: 'Encanadora',
      feminino: true,
      nota: 'Novo',
      servicos: 0,
      chegaEm: '12 min',
      resposta: '–',
    );
    final perfil = perfilDe(p);
    expect(perfil.avaliacoes, isEmpty);
    expect(perfil.fotos, isEmpty);
    expect(perfil.resposta, isNull);
    await _abrir(
      t,
      PerfilPublicoPage(
        perfil: perfil,
        avatar: const SizedBox(),
        rodape: const SizedBox.shrink(),
      ),
    );
    expect(find.text('Novo'), findsOneWidget);
    expect(find.text('resposta média'), findsNothing);
    expect(find.text('Medalhas'), findsNothing);
    expect(find.text('Marcos P.'), findsNothing);
  });

  testWidgets('Pagamento sem cartão: nada de combinar direto', (t) async {
    pagamentos.limpar();
    await _abrir(t, const PagamentoPage());
    expect(find.textContaining('combinar direto'), findsNothing);
    expect(find.textContaining('Todo pagamento é pelo app'), findsOneWidget);
  });
}
