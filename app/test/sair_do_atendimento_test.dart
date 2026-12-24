import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/alerta_servidor.dart';
import 'package:tatu/data/guardado/fila_acoes.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/pedido_servidor.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/seguranca.dart';
import 'package:tatu/data/servico_profissional.dart';
import 'package:tatu/features/entrada/seguranca.dart';

/// Issue #334 (RN-55): "Sair agora" chega ao servidor, e o app não diz que
/// o Tatu sabe quando a saída ainda não saiu do celular.
class _Servidor implements Login {
  bool rede = true;
  final chegou = <(String, Map<String, Object?>)>[];

  @override
  bool get ativo => true;

  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async {
    if (!rede) throw const ErroSemConexao();
    chegou.add((nome, dados));
    return null;
  }

  @override
  Future<Object?> chamarPublica(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async => null;
  @override
  Future<void> confirmar(String destino, String codigo) async {}
  @override
  Future<void> enviarCodigo(String destino) async {}
  @override
  Future<PessoaServidor?> minhaPessoa() async => null;
  @override
  Future<bool> retomar() async => true;
  @override
  Future<void> sair() async {}
}

const _cliente = Atendimento(
  doCliente: true,
  outro: 'Luiza Souza',
  outroFeminino: true,
  rua: 'Rua A, 10',
  idServidor: 'p9',
);

void main() {
  late Login original;
  late _Servidor servidor;
  final naFrente = find.textContaining('o Tatu ainda não sabe');

  setUp(() {
    original = login;
    login = servidor = _Servidor();
    seguranca.restaurar();
    pedidos.restaurar();
    AlertaServidor.ligar();
  });

  tearDown(() {
    filaAcoes.esquecer();
    SegurancaRepo.aoAlertar = null;
    SegurancaRepo.aoAlertaSair = null;
    SegurancaRepo.aoEncerrarAlerta = null;
    SegurancaRepo.aoSair = null;
    SegurancaRepo.saidaEsperando = (_, _) => false;
    pedidoEmConversa = null;
    login = original;
  });

  Future<void> sair(
    WidgetTester t,
    Atendimento s, {
    String botao = 'Sair agora',
  }) async {
    t.view.physicalSize = const Size(430, 932);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => sairDoAtendimento(context, s),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, botao));
    await t.pumpAndSettle();
  }

  testWidgets('cliente: o servidor recebe a saída com o pedido', (t) async {
    await sair(t, _cliente);
    expect(servidor.chegou.single.$1, 'sair_do_atendimento');
    expect(servidor.chegou.single.$2, {'p_modo': 'cliente', 'p_pedido': 'p9'});
    expect(find.text('Você saiu do atendimento'), findsOneWidget);
    expect(naFrente, findsNothing);
    expect(pedidos.andamento, isNull);
  });

  testWidgets('profissional: vai o pedido da conversa de agora', (t) async {
    pedidoEmConversa = 'p7';
    await sair(t, Atendimento.doServico(servicoExemplo));
    expect(servidor.chegou.single.$2, {
      'p_modo': 'profissional',
      'p_pedido': 'p7',
    });
  });

  testWidgets('sem internet: diz que não saiu, e manda quando volta', (
    t,
  ) async {
    servidor.rede = false;
    await sair(t, _cliente);
    expect(find.text('Você saiu do atendimento'), findsOneWidget);
    expect(naFrente, findsOneWidget);
    expect(t.takeException(), isNull);
    servidor.rede = true;
    await t.pump(FilaAcoes.intervalo);
    await t.pumpAndSettle();
    expect(servidor.chegou.single.$1, 'sair_do_atendimento');
    expect(naFrente, findsNothing);
  });

  testWidgets('"Continuar atendimento" não manda nada', (t) async {
    await sair(t, _cliente, botao: 'Continuar atendimento');
    expect(servidor.chegou, isEmpty);
    expect(filaAcoes.vazia, isTrue);
  });
}
