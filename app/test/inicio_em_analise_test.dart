import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/features/profissional/cadastro/resultado_page.dart';
import 'package:tatu/features/profissional/cadastro/verificacao_page.dart';
import 'package:tatu/features/profissional/home/home_profissional_page.dart';
import 'package:tatu/features/profissional/home/situacao_cadastro.dart';

/// #217 (H1/H2): o Início mostra a situação do cadastro, nunca uma barra.
Future<void> _abrir(WidgetTester t) async {
  t.view.physicalSize = const Size(1179, 2556);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(theme: tatuTheme(), home: const HomeProfissionalPage()),
  );
  await t.pump();
}

void main() {
  CameraVerificacaoPage.cameraAoVivo = false;
  setUp(() {
    profissional.demo();
    profissional.analiseTerminou = null;
  });

  testWidgets('em análise: H1, botão apagado e sem barra', (t) async {
    profissional.verificacao = Verificacao.emAnalise;
    profissional.analiseAte = DateTime.now().add(const Duration(days: 1));
    await _abrir(t);
    expect(find.text('Em análise'), findsOneWidget);
    expect(find.text('Cadastro em análise'), findsOneWidget);
    expect(find.text('Conferindo sua identidade'), findsOneWidget);
    expect(find.textContaining('até amanhã, '), findsOneWidget);
    expect(find.text('Liberado para receber chamados'), findsOneWidget);
    final botao = find.ancestor(
      of: find.text('Ficar online'),
      matching: find.bySubtype<ButtonStyleButton>(),
    );
    expect(t.widget<ButtonStyleButton>(botao).onPressed, isNull);
    await t.tap(find.text('Ficar online'), warnIfMissed: false);
    await t.pump();
    expect(find.byType(SnackBar), findsNothing);
    expect(profissional.online, isFalse);
  });

  testWidgets('falta um passo: H2 e o botão abre a câmera', (t) async {
    profissional.verificacao = Verificacao.refazer;
    await _abrir(t);
    expect(find.text('Falta um passo'), findsOneWidget);
    expect(find.text('Precisamos de outra selfie'), findsOneWidget);
    expect(find.text('Nova selfie'), findsOneWidget);
    await t.tap(find.text('Tirar selfie de novo'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(CameraVerificacaoPage), findsOneWidget);
  });

  testWidgets('aprovado: Início normal e a tela do resultado', (t) async {
    profissional.verificacao = Verificacao.emAnalise;
    await _abrir(t);
    profissional.lerDoServidor({'verificacao': 'aprovada'});
    // O mesmo que carregarDoServidor faz depois de ler.
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    profissional.notifyListeners();
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(AprovadoPage), findsOneWidget);
    Navigator.of(t.element(find.byType(AprovadoPage))).pop();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('Cadastro em análise'), findsNothing);
  });

  test('dia e hora', () {
    final agora = DateTime(2026, 12, 16, 10);
    expect(
      diaEHora(DateTime(2026, 12, 16, 18, 40), agora: agora),
      'hoje, 18:40',
    );
    expect(
      diaEHora(DateTime(2026, 12, 17, 8, 5), agora: agora),
      'amanhã, 08:05',
    );
    expect(
      diaEHora(DateTime(2026, 12, 21, 18, 40), agora: agora),
      'seg., 21/12, 18:40',
    );
  });
}
