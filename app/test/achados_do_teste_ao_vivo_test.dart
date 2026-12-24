import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/conversas_servidor.dart';
import 'package:tatu/data/exemplos.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/seguranca.dart';
import 'package:tatu/features/cliente/chamar/procurando_page.dart';
import 'package:tatu/features/entrada/seguranca.dart';

/// O que o teste em 2 aparelhos de 24/12/2026 achou (#419, #420).
Map<String, Object?> _naPorta(DateTime? chegou) => {
  'id': 'v1',
  'sou_cliente': true,
  'profissional': 'Koko Silva',
  'profissional_genero': 'homem',
  'pedido': {
    'id': 'p1',
    'profissao': 'Eletricista',
    'descricao': 'Tomada',
    'modo': 'local',
    'situacao': chegou == null ? 'a_caminho' : 'chegou',
    'saiu_em': '2026-12-18T10:10:00Z',
    'chegou_em': chegou?.toUtc().toIso8601String(),
    'visita_centavos': 4000,
    'servico_centavos': 6000,
  },
  'mensagens': <Object>[],
};

/// O selo como as telas usam: `const` dentro de quem ouve a segurança.
Widget _seloNaTela() => MaterialApp(
  theme: tatuTheme(),
  home: Scaffold(
    body: ListenableBuilder(
      listenable: seguranca,
      builder: (_, _) => seguranca.alertaProfissional
          ? const Center(child: SeloAlertaAtivo(cliente: false))
          : const SizedBox.shrink(),
    ),
  ),
);

void main() {
  group('#419: o selo do alerta acompanha o envio', () {
    setUp(seguranca.restaurar);
    tearDown(() {
      SegurancaRepo.aoAlertar = null;
      seguranca.restaurar();
    });

    for (final (id, texto) in [
      ('a1', 'Alerta ativo'),
      (null, 'O alerta não saiu · ligue 190'),
    ]) {
      testWidgets(texto, (t) async {
        final resposta = Completer<String?>();
        SegurancaRepo.aoAlertar = (_, _) => resposta.future;
        await t.pumpWidget(_seloNaTela());
        seguranca.acionarAlerta(cliente: false).ignore();
        await t.pump();
        expect(find.text('Enviando alerta…'), findsOneWidget);
        resposta.complete(id);
        await t.pump();
        await t.pump();
        expect(find.text(texto), findsOneWidget);
        expect(find.text('Enviando alerta…'), findsNothing);
        seguranca.esquecerAlertas();
      });
    }
  });

  testWidgets('#420: sem animações, a busca não corre', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    ProcurandoPage.aceitaEm = null;
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: const ProcurandoPage(servico: 'Encanador', endereco: 'Rua A, 1'),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(find.textContaining('Expandindo'), findsNothing);
    for (var i = 0; i < 25; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(find.textContaining('Expandindo'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    pedidos.restaurar();
  });

  test('#420: a espera na porta conta da hora do servidor', () {
    Exemplos.ligados = false;
    pedidos.limpar();
    conversas.limpar();
    addTearDown(() {
      Exemplos.ligados = true;
      conversas.restaurar();
      pedidos.restaurar();
    });
    aplicarConversas([_naPorta(null)]);
    pedidos.chegou(); // o aviso chegou antes da lista
    final certa = DateTime.now().subtract(const Duration(seconds: 9));
    expect(pedidos.andamento!.chegouEm!.isAfter(certa), isTrue);
    aplicarConversas([_naPorta(certa)]);
    expect(pedidos.andamento!.chegouEm!.isAtSameMomentAs(certa), isTrue);
    expect(conversas.chegadas['p1']!.isAtSameMomentAs(certa), isTrue);
  });
}
