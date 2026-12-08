import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/consulta_cpf.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/features/cliente/chamar/cadastro_chamar_sheet.dart';
import 'package:tatu/features/profissional/cadastro/dados_page.dart';
import 'package:tatu/shared/widgets/tatu_field.dart';

/// RN-328 (issue #96): o outro perfil aproveita os dados da conta.
Future<void> _abrir(WidgetTester t, Widget tela) async {
  t.view.physicalSize = const Size(430, 1100);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: tela));
}

void main() {
  consultaCpf = ConsultaCpfMock(demora: Duration.zero);
  setUp(() {
    profissional.restaurar();
    conta.restaurar();
  });
  tearDown(conta.restaurar);

  testWidgets('cliente com CPF vê tudo preenchido e segue sem código', (
    t,
  ) async {
    conta.definirCpf('12345678909');
    await _abrir(t, const DadosProfissionalPage());
    expect(find.text('Ana Martins'), findsOneWidget);
    expect(find.text('123.456.789-09'), findsOneWidget);
    expect(find.text('(11) 98888-7777'), findsOneWidget);
    expect(
      find.text('Vieram da sua conta. Confira se está tudo certo.'),
      findsOneWidget,
    );
    expect(find.text('Não é você? Sair e criar a sua conta'), findsOneWidget);
    // O CPF da conta não muda (RN-01).
    final cpf = t.widget<TatuField>(
      find.ancestor(
        of: find.text('123.456.789-09'),
        matching: find.byType(TatuField),
      ),
    );
    expect(cpf.readOnly, isTrue);
    await t.ensureVisible(find.text('Continuar'));
    await t.tap(find.text('Continuar'));
    await t.pumpAndSettle();
    // Sem outro código: direto para os serviços.
    expect(find.text('Quais serviços você faz?'), findsOneWidget);
    expect(profissional.cpf, '12345678909');
    expect(profissional.nome, 'Ana Martins');
  });

  testWidgets('sem conta: campos vazios, como antes', (t) async {
    conta.limpar();
    await _abrir(t, const DadosProfissionalPage());
    expect(find.text('Como aparecem no seu documento.'), findsOneWidget);
    expect(find.text('Ana Martins'), findsNothing);
    expect(find.text('Não é você? Sair e criar a sua conta'), findsNothing);
  });

  testWidgets('profissional com CPF chama sem o cadastro do cliente', (
    t,
  ) async {
    conta.definirCpf('12345678909');
    late bool ok;
    await _abrir(
      t,
      Builder(
        builder: (c) => TextButton(
          onPressed: () async =>
              ok = await completarCadastroParaChamar(c, 'Encanador'),
          child: const Text('Chamar'),
        ),
      ),
    );
    await t.tap(find.text('Chamar'));
    await t.pumpAndSettle();
    expect(ok, isTrue);
    expect(find.text('Quase lá'), findsNothing);
  });
}
