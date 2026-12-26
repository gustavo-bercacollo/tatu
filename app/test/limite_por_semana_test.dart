import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/exemplos.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/plano_fixo.dart';
import 'package:tatu/features/cliente/atividade/pedir_de_novo_sheet.dart';

class _Servidor implements Login {
  @override
  bool get ativo => true;

  @override
  Future<Object?> chamarFuncao(
    String funcao, [
    Map<String, Object?> args = const {},
  ]) async => funcao == 'da_para_chamar' ? {'situacao': 'limite'} : null;

  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _feito = PedidoConcluido(
  servico: 'Diarista',
  profissao: 'Diarista',
  profissional: 'Carla Souza',
  mulher: true,
  descricao: 'Faxina',
  endereco: 'Rua A, 1',
  pagamento: '',
  valor: '',
  dia: '',
  hora: '',
  mes: '',
);

/// RN-145: com 2 dias na semana, "Pedir de novo" diz o motivo.
void main() {
  late Login original;
  setUp(() {
    original = login;
    Exemplos.ligados = false;
    login = _Servidor();
    conversas.limpar();
    conversas
            .comecar(
              nome: 'Carla Souza',
              profissao: 'Diarista',
              feminino: true,
              servico: 'Diarista',
              rua: 'Rua A, 1',
            )
            .idServidor =
        'c1';
  });
  tearDown(() {
    Exemplos.ligados = true;
    login = original;
    conversas.restaurar();
  });

  testWidgets('a opção fica bloqueada e o toque explica', (t) async {
    t.view.physicalSize = const Size(1179, 2556);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () => abrirPedirDeNovo(c, _feito),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    // Já cai em "Chamar qualquer".
    expect(find.text('Chamar qualquer diarista'), findsNWidgets(2));
    await t.tap(find.textContaining('Já são 2 dias nesta semana'));
    await t.pumpAndSettle();
    expect(find.text('Até 2 dias por semana'), findsOneWidget);
    expect(find.text(RegrasPlanoFixo.avisoLimite), findsOneWidget);
    await t.tap(find.text('Entendi'));
    await t.pumpAndSettle();
    expect(find.text('Pedir de novo'), findsOneWidget);
  });
}
