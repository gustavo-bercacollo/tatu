import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/features/cliente/conta/editar_nome_page.dart';
import 'package:tatu/shared/formatadores.dart';

/// Nomes sem CAIXA ALTA (pedido do Gustavo, 06/12/2026): "MARIA DA SILVA"
/// vira "Maria da Silva", ao digitar e ao salvar.

TextEditingValue _digitar(String antes, String depois) =>
    NomeSemCaixaAltaFormatter().formatEditUpdate(
      TextEditingValue(text: antes),
      TextEditingValue(text: depois),
    );

void main() {
  tearDown(conta.restaurar);

  group('nomeProprio', () {
    test('CAIXA ALTA vira só a inicial maiúscula', () {
      expect(nomeProprio('MARIA DA SILVA'), 'Maria da Silva');
      expect(nomeProprio('JOÃO DOS SANTOS E SOUZA'), 'João dos Santos e Souza');
      expect(nomeProprio('ÂNGELA'), 'Ângela');
    });

    test('só a palavra em CAIXA ALTA muda', () {
      expect(nomeProprio('Maria SILVA'), 'Maria Silva');
      expect(nomeProprio('Ana McDonald'), 'Ana McDonald');
      expect(nomeProprio('ana'), 'ana');
    });

    test('hífen, apóstrofo, espaços e uma letra só', () {
      expect(nomeProprio('ANA-CLARA D\'ÁVILA'), 'Ana-Clara D\'Ávila');
      expect(nomeProprio('  PEDRO   HENRIQUE  '), 'Pedro Henrique');
      expect(nomeProprio('JOSÉ A SOUZA'), 'José A Souza');
      expect(nomeProprio(''), '');
    });

    test('"DE" no começo é nome, não ligação', () {
      expect(nomeProprio('DE SOUZA'), 'De Souza');
    });
  });

  group('ao digitar', () {
    test('a palavra muda quando termina (espaço)', () {
      expect(_digitar('MARIA', 'MARIA ').text, 'Maria ');
      expect(_digitar('Maria DA', 'Maria DA ').text, 'Maria da ');
    });

    test('no meio da palavra não mexe (deixa digitar)', () {
      expect(_digitar('MARI', 'MARIA').text, 'MARIA');
      // Apagando também não mexe.
      expect(_digitar('MARIA S', 'MARIA ').text, 'MARIA ');
    });
  });

  testWidgets('Editar nome: salva sem CAIXA ALTA', (t) async {
    conta.restaurar();
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const EditarNomePage()),
    );
    await t.enterText(find.byType(TextField).first, 'MARIA');
    await t.enterText(find.byType(TextField).last, 'DA SILVA');
    await t.pump();
    await t.tap(find.text('Salvar'));
    await t.pump();
    expect(conta.nome, 'Maria');
    expect(conta.sobrenome, 'da Silva');
  });

  test('conta vinda do servidor em CAIXA ALTA', () {
    conta.definirNome('ANA', 'SOUZA LIMA');
    expect(conta.nomeCompleto, 'Ana Souza Lima');
  });
}
