import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/atendimento_profissional.dart';
import 'package:tatu/data/exemplos.dart';
import 'package:tatu/data/navegacao.dart';
import 'package:tatu/features/profissional/servico/andamento_page.dart';
import 'package:tatu/shared/widgets/marcador_mapa.dart';

void main() {
  testWidgets(
    '#238: mapa do profissional com as 2 fotos; "perto" só pelo GPS',
    (t) async {
      Exemplos.ligados = false;
      navegacao.localizacaoAtiva = true;
      addTearDown(() {
        Exemplos.ligados = true;
        atendimentoProfissional.restaurar();
      });
      atendimentoProfissional.metrosAteCliente = null;
      t.view.physicalSize = const Size(1179, 2556);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(theme: tatuTheme(), home: const ACaminhoPage()),
      );
      await t.pump(const Duration(seconds: 30));
      expect(find.byType(MarcadorMapa), findsNWidgets(2));
      expect(find.textContaining('chegou perto'), findsNothing);
      // Sem resposta do GPS, "Cheguei" não trava.
      final cheguei = find.widgetWithText(FilledButton, 'Cheguei');
      expect(t.widget<FilledButton>(cheguei).onPressed, isNotNull);
      atendimentoProfissional.andou(40);
      await t.pump();
      expect(find.textContaining('chegou perto'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );
}
