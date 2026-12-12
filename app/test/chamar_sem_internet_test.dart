import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/aceites_servidor.dart';
import 'package:tatu/data/conexao.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/duas_telas/ponte.dart';
import 'package:tatu/data/guardado/cofre.dart';
import 'package:tatu/data/guardado/guardados.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/features/cliente/chamar/cadastro_chamar_sheet.dart';
import 'package:tatu/features/cliente/chamar/conferir_antes.dart';
import 'package:tatu/features/cliente/chamar/procurando_page.dart';
import 'package:tatu/features/cliente/home_page.dart';

/// Issue #167: sem internet, "Chamar" não pede o CPF de quem já tem
/// cadastro, nem abre a busca.
class _Servidor implements Login {
  bool rede = true;
  String? cpf = '52998224725';
  bool sessao = true;
  int perguntas = 0;
  Completer<void>? lento;

  @override
  bool get ativo => true;
  @override
  Future<PessoaServidor?> minhaPessoa() async {
    perguntas++;
    await lento?.future;
    if (!rede) throw const ErroSemConexao();
    return sessao ? PessoaServidor(id: 'p1', nome: 'Ana', cpf: cpf) : null;
  }

  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async {
    if (!rede) throw const ErroSemConexao();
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
  Future<bool> retomar() async => true;
  @override
  Future<void> sair() async {}
}

void main() {
  late _Servidor servidor;
  late Login original;
  bool? seguiu;

  setUp(() {
    original = login;
    login = servidor = _Servidor();
    seguiu = null;
    conta.limpar();
    Conexao.provar = () async => servidor.rede;
  });

  tearDown(() {
    conexao.definir(false);
    Conexao.provar = null;
    guardados.desligar();
    login = original;
    conta.restaurar();
  });

  /// Como ao reabrir o app: a conta vem do aparelho, sem o CPF.
  void contaGuardada() => conta.entrouPeloServidor(
    const PessoaServidor(id: 'p1', nome: 'Ana'),
    guardado: true,
  );

  /// O começo do "Chamar": confere e, se der, completa o cadastro.
  Future<void> chamar(WidgetTester t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () async {
                seguiu = false;
                if (!await conferirAntesDeChamar(c) || !c.mounted) return;
                seguiu = await completarCadastroParaChamar(c, 'Encanador');
              },
              child: const Text('Chamar'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Chamar'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
  }

  const aviso = 'Sem internet. Chame de novo quando ela voltar.';

  testWidgets('conta guardada e sem internet: só avisa', (t) async {
    contaGuardada();
    servidor.rede = false;
    await chamar(t);
    expect(find.text(aviso), findsOneWidget);
    expect(find.text('Quase lá'), findsNothing);
    expect(seguiu, isFalse);
    conexao.definir(false);
  });

  testWidgets('conta guardada e com internet: segue sem pedir nada', (t) async {
    contaGuardada();
    await chamar(t);
    expect(find.text('Quase lá'), findsNothing);
    expect(seguiu, isTrue);
    expect(conta.cpf, isNotNull);
  });

  testWidgets('quem não tem CPF mesmo: o servidor diz e o app pede', (t) async {
    contaGuardada();
    servidor.cpf = null;
    await chamar(t);
    await t.pumpAndSettle();
    expect(find.text('Quase lá'), findsOneWidget);
  });

  testWidgets('a internet caiu com o app aberto: descobre no toque', (t) async {
    conta.entrouPeloServidor(
      const PessoaServidor(id: 'p1', cpf: '52998224725'),
    );
    expect(conexao.semInternet, isFalse);
    servidor.rede = false;
    await chamar(t);
    expect(find.text(aviso), findsOneWidget);
    expect(seguiu, isFalse);
    expect(servidor.perguntas, 0);
    conexao.definir(false);
  });

  testWidgets('sem conta e sem internet: não abre o cadastro', (t) async {
    servidor.rede = false;
    await chamar(t);
    expect(find.text(aviso), findsOneWidget);
    expect(seguiu, isFalse);
    conexao.definir(false);
  });

  testWidgets('internet lenta: mostra "Conectando…"', (t) async {
    contaGuardada();
    servidor.lento = Completer();
    await chamar(t);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Conectando…'), findsOneWidget);
    servidor.lento!.complete();
    await t.pumpAndSettle();
    expect(find.text('Conectando…'), findsNothing);
    expect(seguiu, isTrue);
  });

  testWidgets('sessão vencida: não pede o CPF', (t) async {
    contaGuardada();
    servidor.sessao = false;
    await chamar(t);
    expect(find.text('Entre na sua conta de novo.'), findsOneWidget);
    expect(find.text('Quase lá'), findsNothing);
    expect(seguiu, isFalse);
  });

  testWidgets('Home: a descrição continua escrita e guardada', (t) async {
    t.view.physicalSize = const Size(393, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    conta.entrouPeloServidor(
      const PessoaServidor(id: 'p1', nome: 'Ana', cpf: '52998224725'),
    );
    guardados.cofre = Cofre(
      armazem: ArmazemMemoria(),
      chave: GuardaChaveMemoria(),
    );
    // Segura a folha dos Termos (RN-151): não é o assunto deste teste.
    aceitesProntos = Completer<void>().future;
    addTearDown(() => aceitesProntos = null);
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const HomeClientePage()),
    );
    await t.pump(const Duration(seconds: 1));
    await t.enterText(find.byType(TextField).first, 'Torneira pingando');
    await t.pump(const Duration(seconds: 2));
    servidor.rede = false;
    final botao = find.textContaining('Chamar encanador');
    expect(botao, findsOneWidget);
    await t.tap(botao);
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text(aviso), findsOneWidget);
    expect(find.byType(ProcurandoPage), findsNothing);
    expect(find.text('Torneira pingando'), findsOneWidget);
    expect(guardados.rascunho('pedido'), 'Torneira pingando');
    conexao.definir(false);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('pedido recusado na busca: a descrição fica guardada', (t) async {
    guardados.cofre = Cofre(
      armazem: ArmazemMemoria(),
      chave: GuardaChaveMemoria(),
    );
    final (cliente, servidorFalso) = PonteMemoria.par();
    ponte = cliente;
    addTearDown(() => ponte = null);
    aceitesProntos = Completer<void>().future;
    addTearDown(() => aceitesProntos = null);
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: const ProcurandoPage(
          servico: 'Encanador',
          endereco: 'Rua A, 1',
          descricao: 'Torneira pingando',
        ),
      ),
    );
    servidorFalso.enviar({
      'tipo': 'erro',
      'id': cliente.enviados.first['id'],
      'mensagem': 'Sem conexão. Tente de novo.',
    });
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Não deu para chamar'), findsOneWidget);
    expect(guardados.rascunho('pedido'), 'Torneira pingando');
    await t.pump(const Duration(seconds: 5));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  test('o guardado não traz o CPF e espera o servidor', () async {
    final armazem = ArmazemMemoria();
    final chave = GuardaChaveMemoria();
    final antes = Cofre(armazem: armazem, chave: chave);
    await antes.abrir('p1');
    await antes.guardar('perfil', {
      'pessoa': {'id': 'p1', 'nome': 'Ana'},
    });
    await guardados.abrir(Cofre(armazem: armazem, chave: chave));
    expect(conta.pessoaId, 'p1');
    expect(conta.confirmada, isFalse);
    conta.entrouPeloServidor(const PessoaServidor(id: 'p1'));
    expect(conta.confirmada, isTrue);
  });
}
