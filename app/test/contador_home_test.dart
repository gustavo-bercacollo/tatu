import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/canal_tatu.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/nao_lidas.dart';
import 'package:tatu/features/cliente/abas.dart';
import 'package:tatu/shared/widgets/abas_cliente.dart';

/// Bug #214: a Home abre antes de a conta voltar do servidor e a barra
/// ficava sem o contador de mensagens (só Atividade e Mensagens mostravam).
void main() {
  testWidgets('contador aparece na Home quando a conta entra depois', (
    t,
  ) async {
    conta.restaurar();
    canalTatu.restaurar();
    conta.logada = false;
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: const Scaffold(
          bottomNavigationBar: AbasDoCliente(ativa: AbaCliente.inicio),
        ),
      ),
    );
    canalTatu.garantirBoasVindas(cliente: 'Ana');
    final n = NaoLidas.total(LadoMensagens.cliente);
    expect(n, greaterThan(0));
    expect(find.text(NaoLidas.rotulo(n)!), findsNothing);
    conta.entrar();
    await t.pump();
    expect(find.text(NaoLidas.rotulo(n)!), findsOneWidget);
  });
}
