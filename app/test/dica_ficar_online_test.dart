import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tatu/core/localizacao_fundo.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/guarda_dica.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/features/profissional/home/home_profissional_page.dart';

/// Issue #165: a dica do botão "Ficar online" é só da primeira vez.
Future<void> _abrirHome(WidgetTester t) async {
  t.view.physicalSize = const Size(393, 852);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(theme: tatuTheme(), home: const HomeProfissionalPage()),
  );
  await t.pump(const Duration(seconds: 1));
}

/// Android: conferir a permissão demora mais que um quadro da tela.
class _FundoAndroid extends SemLocalizacaoFundo {
  _FundoAndroid({required this.sempre});
  final bool sempre;

  Future<bool> _depois(bool v) =>
      Future.delayed(const Duration(milliseconds: 100), () => v);

  @override
  bool get possivel => true;
  @override
  Future<bool> temSempre() => _depois(sempre);
  @override
  Future<bool> jaExplicou() => _depois(false);
}

final _dica = find.textContaining('para começar?');

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    guardaDica = GuardaDicaPreferencias();
    profissional.demo();
    await profissional.carregarDica();
  });
  tearDown(() async {
    guardaDica = GuardaDicaNenhuma();
    await profissional.carregarDica();
    profissional.restaurar();
  });

  testWidgets('Vista uma vez, não volta ao reabrir nem ao sair da conta', (
    t,
  ) async {
    await _abrirHome(t);
    expect(_dica, findsOneWidget);
    await t.tap(find.text('Entendi'));
    await t.pump();
    expect(_dica, findsNothing);

    // Fechar e abrir: só vale o que ficou no aparelho.
    profissional.dicaVista = false;
    await profissional.carregarDica();
    await t.pump();
    expect(_dica, findsNothing);

    // Sair da conta limpa o profissional, mas a dica continua vista.
    profissional.restaurar();
    expect(profissional.dicaVista, isTrue);
  });

  testWidgets('Com a dica na tela, o botão liga quando o servidor responde', (
    t,
  ) async {
    profissional.mostrarOnlineGuardado(false);
    await _abrirHome(t);
    FilledButton botao() => t.widget<FilledButton>(
      find
          .ancestor(
            of: find.text('Ficar online'),
            matching: find.bySubtype<FilledButton>(),
          )
          .last,
    );
    expect(_dica, findsOneWidget);
    expect(botao().onPressed, isNull);

    profissional.onlineConfirmado = true;
    profissional.definirSobre(''); // avisa as telas
    await t.pump();
    expect(_dica, findsOneWidget);
    expect(botao().onPressed, isNotNull);
  });

  for (final sempre in [true, false]) {
    testWidgets('Tocar em "Ficar online" com a dica na tela liga na 1ª vez '
        '(permissão "sempre": $sempre)', (t) async {
      localizacaoFundo = _FundoAndroid(sempre: sempre);
      addTearDown(() => localizacaoFundo = SemLocalizacaoFundo());
      await _abrirHome(t);
      expect(_dica, findsOneWidget);
      await t.tap(find.text('Ficar online').last);
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      if (!sempre) {
        // RN-337: na 1ª vez, explica antes.
        await t.tap(find.text('Agora não'));
        await t.pump();
        await t.pump(const Duration(seconds: 1));
      }
      expect(profissional.online, isTrue);
      expect(_dica, findsNothing);
      profissional.ficarOnline(false);
      await t.pump(const Duration(seconds: 1));
    });
  }
}
