import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/dicas_cliente.dart';
import 'package:tatu/data/dicas_profissional.dart';
import 'package:tatu/data/partes.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/plano_fixo.dart';
import 'package:tatu/features/cliente/atividade/atividade_page.dart';
import 'package:tatu/features/cliente/mensagens/chat_page.dart';
import 'package:tatu/features/cliente/mensagens/mensagens_page.dart';

/// #112: com a chave desligada, nenhuma entrada do plano fixo aparece.

Future<void> _abrir(WidgetTester t, Widget tela) async {
  t.view.physicalSize = const Size(1179, 2556);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: tela));
  await t.pumpAndSettle();
}

void _comPlano(String nome) => planosFixos.pedir(
  cliente: conta.nomeCompleto,
  profissional: nome,
  endereco: 'Rua das Flores, 120',
  frequencia: FrequenciaPlano.semanal,
  visitasPorSemana: 1,
  dias: const [2],
  horario: '9:00',
  feminino: false,
);

final _entrada = find.textContaining(RegExp(r'Tornar .*fix[ao]'));

void main() {
  setUp(() {
    conta.restaurar();
    conversas.restaurar();
    pedidos.restaurar();
    planosFixos.restaurar();
  });

  test('a chave vem do servidor; sem ela, nada muda', () {
    Partes.restaurar();
    expect(Partes.planoFixo, isFalse);
    Partes.aplicarDoServidor({'parte_plano_fixo': 1});
    expect(Partes.planoFixo, isTrue);
    Partes.aplicarDoServidor({'raio_etapa_1_km': 2});
    expect(Partes.planoFixo, isTrue);
    Partes.aplicarDoServidor({'parte_plano_fixo': 0});
    expect(Partes.planoFixo, isFalse);
  });

  for (final ligada in [true, false]) {
    final quer = ligada ? findsOneWidget : findsNothing;
    group('chave ${ligada ? 'ligada' : 'desligada'}', () {
      setUp(() => Partes.planoFixo = ligada);

      testWidgets('"Pedir de novo"', (t) async {
        await _abrir(t, const AtividadePage(aba: 1));
        await t.tap(find.text('Pedir de novo').first);
        await t.pumpAndSettle();
        expect(find.text('Precisa toda semana?'), quer);
        expect(_entrada, quer);
      });

      testWidgets('segurar a conversa', (t) async {
        await _abrir(t, const MensagensPage());
        await t.longPress(find.text('Marcos Dias').first);
        await t.pumpAndSettle();
        expect(find.textContaining('Ver perfil'), findsOneWidget);
        expect(_entrada, quer);
      });

      testWidgets('menu do chat', (t) async {
        await _abrir(t, ChatPage(conversa: conversas.conversas.first));
        await t.tap(find.bySemanticsLabel(RegExp('^Opções da conversa')));
        await t.pumpAndSettle();
        expect(find.text('Ver pedido'), findsOneWidget);
        expect(_entrada, quer);
      });

      test('dicas', () {
        final textos = [
          for (final s in [...dicasCliente, ...dicasProfissional])
            for (final a in s.artigos) ...[a.titulo, ...a.dicas],
        ].join('\n');
        final fala = RegExp('Tornar fixa|deixe fixo|Plano fixo');
        expect(fala.hasMatch(textos), ligada);
      });
    });
  }

  testWidgets('desligada, quem já tem plano continua vendo o dele', (t) async {
    Partes.planoFixo = false;
    _comPlano('Marcos Dias');
    await _abrir(t, const MensagensPage());
    await t.longPress(find.text('Marcos Dias').first);
    await t.pumpAndSettle();
    expect(find.text('Ver plano fixo'), findsOneWidget);
  });
}
