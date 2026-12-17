import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/data/seguranca.dart';
import 'package:tatu/data/verificacao_selfie.dart';
import 'package:tatu/features/cliente/verificar_identidade_page.dart';
import 'package:tatu/features/cliente/perfil_page.dart';
import 'package:tatu/features/cliente/preferencias_cliente_page.dart';
import 'package:tatu/features/profissional/cadastro/verificacao_page.dart';

void main() {
  CameraVerificacaoPage.cameraAoVivo = false;
  setUp(() {
    conferirSelfie = (_) async => null;
    seguranca.restaurar();
    profissional.restaurar();
  });

  testWidgets('Cliente verifica a identidade para preferir mulheres', (
    t,
  ) async {
    t.view.physicalSize = const Size(1179, 2556); // 393×852
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final bytes = File('assets/avatares/avatar-2.png').readAsBytesSync();
    profissional.tirarFoto = ({required bool frontal}) async => bytes;
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const PreferenciasClientePage()),
    );
    seguranca.definirIdentidade(Identidade.mulher);
    await t.pump();
    await t.tap(find.byType(CupertinoSwitch));
    await t.pumpAndSettle();
    expect(find.text('Confirme que é você'), findsOneWidget);
    expect(find.text('Sua selfie não aparece para ninguém.'), findsOneWidget);
    expect(seguranca.preferirMulheres, isFalse);

    // C3 (#203): só a selfie, sem documento.
    await t.tap(find.text('Tirar selfie'));
    await t.pumpAndSettle();
    expect(find.text('Frente do documento'), findsNothing);
    await t.tap(find.bySemanticsLabel('Tirar foto'));
    await t.pumpAndSettle();
    await t.tap(find.text('Usar esta foto'));
    await t.pumpAndSettle();

    expect(find.text('Identidade verificada'), findsOneWidget);
    expect(seguranca.preferirMulheres, isTrue);
    await t.tap(find.text('Concluir'));
    await t.pumpAndSettle();
    expect(find.text('Preferências de atendimento'), findsOneWidget);
    // Da próxima vez liga direto, sem pedir de novo.
    await t.tap(find.byType(CupertinoSwitch));
    await t.pump();
    expect(seguranca.preferirMulheres, isFalse);
    await t.tap(find.byType(CupertinoSwitch));
    await t.pumpAndSettle();
    expect(seguranca.preferirMulheres, isTrue);
    expect(find.text('Confirme que é você'), findsNothing);
  });

  testWidgets('Verificar identidade pelo Perfil não liga a preferência', (
    t,
  ) async {
    t.view.physicalSize = const Size(1179, 2556); // 393×852
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final bytes = File('assets/avatares/avatar-2.png').readAsBytesSync();
    profissional.tirarFoto = ({required bool frontal}) async => bytes;
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const PerfilClientePage()),
    );
    await t.scrollUntilVisible(find.text('Verificar identidade'), 200);
    await t.ensureVisible(find.text('Verificar identidade'));
    await t.pumpAndSettle();
    await t.tap(find.text('Verificar identidade'));
    await t.pumpAndSettle();
    expect(
      find.textContaining('só atendem clientes verificados'),
      findsOneWidget,
    );
    await t.tap(find.text('Tirar selfie'));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Tirar foto'));
    await t.pumpAndSettle();
    await t.tap(find.text('Usar esta foto'));
    await t.pumpAndSettle();
    expect(find.text('Identidade verificada'), findsOneWidget);
    await t.tap(find.text('Concluir'));
    await t.pumpAndSettle();
    expect(seguranca.identidadeVerificada, isTrue);
    expect(seguranca.preferirMulheres, isFalse);
    expect(find.text('Verificada'), findsOneWidget);
  });

  Future<void> selfieCom(WidgetTester t, ResultadoSelfie r) async {
    t.view.physicalSize = const Size(1179, 2556);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final bytes = File('assets/avatares/avatar-2.png').readAsBytesSync();
    profissional.tirarFoto = ({required bool frontal}) async => bytes;
    conferirSelfie = (_) async => r;
    addTearDown(() => conferirSelfie = (_) async => null);
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const VerificarIdentidadePage()),
    );
    await t.tap(find.text('Tirar selfie'));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Tirar foto'));
    await t.pumpAndSettle();
    await t.tap(find.text('Usar esta foto'));
    await t.pumpAndSettle();
  }

  testWidgets('#203: selfie ruim pede outra e não dá o selo', (t) async {
    await selfieCom(t, const ResultadoSelfie(SituacaoSelfie.tenteDeNovo));
    expect(find.text('A selfie não ficou boa'), findsOneWidget);
    expect(seguranca.identidadeVerificada, isFalse);
    await t.tap(find.text('Tirar de novo'));
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('Tirar foto'), findsOneWidget);
  });

  testWidgets('#203: dúvida fica em análise, sem selo', (t) async {
    await selfieCom(t, const ResultadoSelfie(SituacaoSelfie.analise));
    expect(find.text('Estamos analisando'), findsOneWidget);
    expect(seguranca.identidadeVerificada, isFalse);
    expect(seguranca.preferirMulheres, isFalse);
  });

  testWidgets('#203: falha do servidor nunca aprova', (t) async {
    await selfieCom(t, const ResultadoSelfie(SituacaoSelfie.erro));
    expect(find.text('Não deu para conferir'), findsOneWidget);
    expect(seguranca.identidadeVerificada, isFalse);
  });

  testWidgets('#203: aprovada ganha o selo e liga a preferência', (t) async {
    await selfieCom(t, const ResultadoSelfie(SituacaoSelfie.aprovado));
    expect(find.text('Identidade verificada'), findsOneWidget);
    expect(seguranca.identidadeVerificada, isTrue);
    expect(seguranca.preferirMulheres, isTrue);
  });
}
