import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/consulta_cpf.dart';
import 'package:tatu/data/limites_uso.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/features/cliente/chamar/cadastro_chamar_sheet.dart';
import 'package:tatu/features/cliente/chamar/conferir_antes.dart';
import 'package:tatu/features/entrada/menor_de_idade_page.dart';

/// Issue #199 (RN-111, RN-357): no primeiro "Chamar", o servidor confere
/// CPF e nascimento na Receita antes de guardar. Falha nunca deixa passar.
class _Servidor implements Login {
  final salvos = <Map<String, Object?>>[];

  @override
  bool get ativo => true;
  @override
  Future<PessoaServidor?> minhaPessoa() async =>
      const PessoaServidor(id: 'p1', nome: 'Ana');
  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async {
    if (nome == 'salvar_meus_dados') salvos.add(dados);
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
  late ConferirCpf conferirOriginal;
  late Future<ResultadoCpf?> Function() guardadoOriginal;
  ResultadoCpf? resposta;
  var consultas = 0;
  bool? seguiu;

  setUp(() {
    original = login;
    conferirOriginal = conferirCpfNaReceita;
    guardadoOriginal = conferirCpfGuardado;
    login = servidor = _Servidor();
    consultas = 0;
    seguiu = null;
    conferirCpfNaReceita = (cpf, nascimento) async {
      consultas++;
      return resposta;
    };
    cpfConferidoNaSessao = false;
    limitesUso.restaurar();
    conta.limpar();
    conta.entrouPeloServidor(const PessoaServidor(id: 'p1', nome: 'Ana'));
  });

  tearDown(() {
    login = original;
    conferirCpfNaReceita = conferirOriginal;
    conferirCpfGuardado = guardadoOriginal;
    conta.restaurar();
  });

  Future<void> preencherEChamar(WidgetTester t) async {
    t.view.physicalSize = const Size(430, 1200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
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
    await t.pumpAndSettle();
    expect(find.byType(QuaseLa), findsOneWidget);
    final campos = find.descendant(
      of: find.byType(QuaseLa),
      matching: find.byType(TextField),
    );
    await t.enterText(campos.at(0), '52998224725');
    await t.enterText(campos.at(1), '14031992');
    await t.pump();
    final botao = find.descendant(
      of: find.byType(QuaseLa),
      matching: find.byType(FilledButton),
    );
    await t.ensureVisible(botao);
    await t.tap(botao);
    await t.pumpAndSettle();
  }

  test('lê a resposta da função', () {
    final ok = lerResultadoCpf(200, {
      'situacao': 'aprovado',
      'nome': 'Ana Martins',
      'menor_18': false,
    });
    expect(ok.situacao, SituacaoCpf.aprovado);
    expect(ok.nome, 'Ana Martins');
    expect(
      lerResultadoCpf(200, {'situacao': 'recusado_corrigivel'}).situacao,
      SituacaoCpf.naoBate,
    );
    expect(
      lerResultadoCpf(200, {'situacao': 'duvida'}).situacao,
      SituacaoCpf.duvida,
    );
    expect(lerResultadoCpf(429, {}).situacao, SituacaoCpf.limite);
    expect(
      lerResultadoCpf(503, {'situacao': 'erro'}).situacao,
      SituacaoCpf.erro,
    );
  });

  testWidgets('aprovado: guarda com o nome da Receita e segue', (t) async {
    resposta = const ResultadoCpf(SituacaoCpf.aprovado, nome: 'Ana Martins');
    await preencherEChamar(t);
    expect(consultas, 1);
    expect(servidor.salvos.single['p_nome'], 'Ana Martins');
    expect(servidor.salvos.single['p_cpf'], '52998224725');
    expect(seguiu, isTrue);
  });

  testWidgets('C1: não bate, texto vermelho e não guarda', (t) async {
    resposta = const ResultadoCpf(SituacaoCpf.naoBate);
    await preencherEChamar(t);
    expect(
      find.text('CPF e data de nascimento não batem com a Receita.'),
      findsOneWidget,
    );
    expect(servidor.salvos, isEmpty);
    expect(seguiu, isNot(true));
  });

  testWidgets('falha do servidor: avisa e não guarda', (t) async {
    resposta = const ResultadoCpf(SituacaoCpf.erro);
    await preencherEChamar(t);
    expect(
      find.text('Não deu para conferir agora. Tente em instantes.'),
      findsOneWidget,
    );
    expect(servidor.salvos, isEmpty);
  });

  testWidgets('RN-110: a Receita diz que é menor', (t) async {
    resposta = const ResultadoCpf(SituacaoCpf.aprovado, menor: true);
    await preencherEChamar(t);
    expect(find.byType(MenorDeIdadePage), findsOneWidget);
    expect(servidor.salvos, isEmpty);
  });

  Future<void> chamarComCpfGuardado(WidgetTester t, ResultadoCpf r) async {
    conta.entrouPeloServidor(
      const PessoaServidor(id: 'p1', nome: 'Ana', cpf: '52998224725'),
    );
    conferirCpfGuardado = () async {
      consultas++;
      return r;
    };
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () async =>
                  seguiu = await completarCadastroParaChamar(c, 'Encanador'),
              child: const Text('Chamar'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Chamar'));
    await t.pumpAndSettle();
  }

  testWidgets('conta antiga com CPF que bate: segue sem pedir nada', (t) async {
    await chamarComCpfGuardado(t, const ResultadoCpf(SituacaoCpf.aprovado));
    expect(consultas, 1);
    expect(find.byType(QuaseLa), findsNothing);
    expect(seguiu, isTrue);
    // Na mesma sessão, não consulta de novo.
    await t.tap(find.text('Chamar'));
    await t.pumpAndSettle();
    expect(consultas, 1);
  });

  testWidgets('conta antiga com CPF que não bate: corrige no Quase lá', (
    t,
  ) async {
    await chamarComCpfGuardado(t, const ResultadoCpf(SituacaoCpf.naoBate));
    expect(find.byType(QuaseLa), findsOneWidget);
    // Abre sem erro: a pessoa ainda não digitou nada.
    expect(
      find.text('CPF e data de nascimento não batem com a Receita.'),
      findsNothing,
    );
    expect(
      find.text('Seu nome e sua idade vêm do CPF, direto da Receita.'),
      findsOneWidget,
    );
    expect(seguiu, isNull);
  });

  testWidgets('conta antiga e servidor fora: não chama', (t) async {
    await chamarComCpfGuardado(t, const ResultadoCpf(SituacaoCpf.erro));
    expect(
      find.text('Não deu para conferir agora. Tente em instantes.'),
      findsOneWidget,
    );
    expect(seguiu, isFalse);
  });
}
