import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/catalogo_servicos.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/features/profissional/cadastro/especialidades_page.dart';

/// Issue #22 (RN-07/RN-161): as especialidades do cadastro vêm da lista da
/// profissão em `docs/catalogo-de-servicos.md`.
Future<void> _abrir(WidgetTester t) async {
  t.view.physicalSize = const Size(430, 2000);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: tatuTheme(),
      home: const EspecialidadesPage(indice: 0, edicao: true),
    ),
  );
}

void main() {
  setUp(profissional.restaurar);

  test('toda profissão tem de 1 a 15 especialidades, sem repetir', () {
    final todas = catalogoServicos.todas.toList();
    expect(todas, hasLength(75));
    for (final p in todas) {
      expect(p.especialidades, isNotEmpty, reason: p.nome);
      expect(p.especialidades.length, lessThanOrEqualTo(15), reason: p.nome);
      expect(
        p.especialidades.toSet(),
        hasLength(p.especialidades.length),
        reason: p.nome,
      );
    }
  });

  test('cada profissão tem a lista dela, também pelo nome curto', () {
    expect(especialidadesDe('Encanador'), contains('Desentupimento'));
    expect(especialidadesDe('Encanador'), isNot(contains('Quadro de luz')));
    expect(especialidadesDe('Diarista'), contains('Pós-obra'));
    expect(especialidadesDe('Diarista'), isNot(contains('Reparos')));
    // Atalhos com nome curto ou sinônimo.
    expect(especialidadesDe('Montador'), contains('Guarda-roupa'));
    expect(especialidadesDe('Limpeza'), contains('Limpeza pesada'));
    expect(especialidadesDe('Ar-condicionado'), contains('Recarga de gás'));
    expect(especialidadesDe('Jardinagem'), contains('Corte de grama'));
    // Fora do catálogo: nada inventado.
    expect(especialidadesDe('Fonoaudiólogo'), isEmpty);
  });

  testWidgets('a tela mostra as especialidades da profissão escolhida', (
    t,
  ) async {
    profissional.definirProfissoes(const [ProfissaoEscolhida('Diarista', [])]);
    await _abrir(t);
    expect(find.text('Limpeza padrão'), findsOneWidget);
    expect(find.text('Pós-obra'), findsOneWidget);
    expect(find.text('Reparos'), findsNothing);
  });

  testWidgets('escolha antiga fora da lista não volta marcada', (t) async {
    profissional.definirProfissoes(const [
      ProfissaoEscolhida('Encanador', ['Reparos', 'Vazamentos']),
    ]);
    await _abrir(t);
    expect(find.text('1 de 3 escolhida'), findsOneWidget);
    await t.tap(find.widgetWithText(FilledButton, 'Salvar'));
    await t.pumpAndSettle();
    expect(profissional.profissoes.first.especialidades, ['Vazamentos']);
  });

  testWidgets('profissão sem lista no catálogo segue sem especialidade', (
    t,
  ) async {
    profissional.definirProfissoes(const [
      ProfissaoEscolhida('Fonoaudiólogo', []),
    ]);
    await _abrir(t);
    expect(
      find.text(
        'Ainda não temos especialidades para esta profissão. '
        'Você pode seguir assim.',
      ),
      findsOneWidget,
    );
    final botao = t.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Salvar'),
    );
    expect(botao.onPressed, isNotNull);
  });
}
