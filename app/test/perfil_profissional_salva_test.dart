import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conexao.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/guardado/fila_acoes.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/features/profissional/cadastro/pix_page.dart';
import 'package:tatu/features/profissional/cadastro/profissoes_page.dart';
import 'package:tatu/features/profissional/perfil/dados_conta_profissional_page.dart';
import 'package:tatu/features/profissional/perfil/regiao_page.dart';
import 'package:tatu/features/profissional/perfil/sobre_page.dart';

/// Issue #170: o que o profissional muda no Perfil chega ao servidor. O
/// servidor falso guarda o cadastro, como o de verdade.
class _Servidor implements Login {
  bool rede = true;
  String? recusa;
  bool recusaLimite = false;
  final chamadas = <(String, Map<String, Object?>)>[];
  late Map<String, Object?> cadastro = {
    'verificacao': 'aprovada',
    'pix_tipo': 'cpf',
    'chave_pix': '12345678909',
    'sobre': null,
    'online': false,
    'raio_km': 10,
    'nascimento': '1990-04-12',
    'profissoes': [
      {
        'profissao': 'Encanador',
        'especialidades': ['Vazamentos'],
        'modo': 'local',
        'ativa': true,
      },
      {
        'profissao': 'Pintor',
        'especialidades': ['Paredes internas'],
        'modo': 'local',
        'ativa': false,
      },
    ],
  };

  int quantas(String nome) => chamadas.where((c) => c.$1 == nome).length;

  @override
  bool get ativo => true;
  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> d = const {},
  ]) async {
    chamadas.add((nome, d));
    if (!rede) throw const ErroSemConexao();
    if (recusa != null) throw ErroLogin(recusa!);
    if (recusaLimite && d['p_profissoes'] != null) {
      throw ErroLimite(
        'muitas_mudancas_profissoes',
        DateTime.utc(2027, 1, 15, 15),
      );
    }
    switch (nome) {
      case 'meu_cadastro_profissional':
        return cadastro;
      case 'salvar_perfil_profissional':
        if (d['p_sobre'] != null) cadastro['sobre'] = d['p_sobre'];
        if (d['p_raio_km'] != null) cadastro['raio_km'] = d['p_raio_km'];
        if (d['p_pix_tipo'] != null) {
          cadastro['pix_tipo'] = d['p_pix_tipo'];
          cadastro['chave_pix'] = d['p_pix_chave'];
        }
        if (d['p_profissoes'] != null) {
          cadastro['profissoes'] = d['p_profissoes'];
        }
      case 'receber_chamados_de':
        final fora = d['p_desligadas']! as List;
        cadastro['profissoes'] = [
          for (final p in cadastro['profissoes']! as List)
            {...p as Map, 'ativa': !fora.contains(p['profissao'])},
        ];
    }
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

void main() {
  late _Servidor servidor;
  late Login original;

  setUp(() async {
    original = login;
    login = servidor = _Servidor();
    conexao.definir(false);
    conta.entrouPeloServidor(
      const PessoaServidor(
        id: 'p1',
        email: 'ana@teste.invalid',
        nome: 'Ana Souza',
        cpf: '12345678909',
      ),
    );
    await profissional.carregarDoServidor();
    servidor.chamadas.clear();
  });

  tearDown(() {
    login = original;
    conexao.definir(false);
    conta.restaurar();
    profissional.restaurar();
  });

  /// Fecha e abre o app: só fica o que o servidor tem.
  Future<void> reabrir() async {
    profissional.restaurar();
    await profissional.carregarDoServidor();
  }

  Future<void> abrir(WidgetTester t, Widget tela) async {
    t.view.physicalSize = const Size(393 * 3, 852 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: Builder(
          builder: (c) => Scaffold(
            body: TextButton(
              onPressed: () =>
                  Navigator.of(c).push(MaterialPageRoute(builder: (_) => tela)),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
  }

  /// Espera a barra de erro sair de cima do botão.
  Future<void> avisoSair(WidgetTester t) async {
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 500));
    }
    expect(find.byType(SnackBar), findsNothing);
  }

  const semInternet = 'Sem internet. A mudança não foi salva.';

  testWidgets('Sobre você: salva e continua depois de reabrir', (t) async {
    await abrir(t, const SobrePage());
    await t.enterText(find.byType(TextField), 'Trabalho há 10 anos.');
    await t.pump();

    // Sem internet: avisa, não sai da tela e o texto continua lá.
    servidor.rede = false;
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    expect(find.text(semInternet), findsOneWidget);
    expect(find.text('Trabalho há 10 anos.'), findsOneWidget);
    expect(profissional.sobre, '');

    servidor.rede = true;
    await avisoSair(t);
    await t.tap(find.text('Salvar'));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Texto salvo'), findsOneWidget);
    await t.pumpAndSettle(const Duration(seconds: 4));
    await reabrir();
    expect(profissional.sobre, 'Trabalho há 10 anos.');
  });

  testWidgets('Região: salva e continua depois de reabrir', (t) async {
    await abrir(t, const RegiaoPage());
    // RN-356: as opções são as etapas da busca (2, 5, 10, 20 km).
    for (final o in ['2 km', '5 km', '10 km', '20 km']) {
      expect(find.text(o), findsWidgets);
    }
    t.widget<Slider>(find.byType(Slider)).onChanged!(1);
    await t.pump();
    expect(find.text('5 km'), findsWidgets);
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle(const Duration(seconds: 4));
    await reabrir();
    expect(profissional.raioKm, 5);
  });

  testWidgets('Região: escolha antiga fora das opções vai para a de cima', (
    t,
  ) async {
    // RN-356: 3 km deixou de existir; vira 5 km, sem aviso.
    servidor.cadastro['raio_km'] = 3;
    await reabrir();
    expect(profissional.raioKm, 5);
    servidor.cadastro['raio_km'] = 15;
    await reabrir();
    expect(profissional.raioKm, 20);
  });

  testWidgets('Região: só com o guardado, não mostra nem salva 10 km', (
    t,
  ) async {
    profissional.mostrarOnlineGuardado(false);
    conexao.definir(true);
    await abrir(t, const RegiaoPage());
    expect(find.text('Sem internet'), findsOneWidget);
    expect(find.text('Salvar'), findsNothing);
  });

  testWidgets('Onde receber: a chave nova fica; erro não diz "salva"', (
    t,
  ) async {
    await abrir(t, const PixPage(doPerfil: true));
    await t.tap(find.text('E-mail'));
    await t.pump();
    await t.enterText(find.byType(TextField), 'pix@teste.invalid');
    await t.pump();

    servidor.recusa = 'Muitas alterações seguidas.';
    await t.tap(find.text('Salvar e continuar'));
    await t.pump(const Duration(milliseconds: 1600));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Muitas alterações seguidas.'), findsOneWidget);
    expect(find.text('Chave salva'), findsNothing);
    expect(profissional.pixTipo, TipoPix.cpf);

    servidor.recusa = null;
    await avisoSair(t);
    await t.tap(find.text('Salvar e continuar'));
    await t.pump(const Duration(milliseconds: 1600));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Chave salva'), findsOneWidget);
    await t.pumpAndSettle(const Duration(seconds: 2));
    await reabrir();
    expect(profissional.pixTipo, TipoPix.email);
    expect(profissional.pixChave, 'pix@teste.invalid');
  });

  testWidgets('Onde receber no cadastro: nada vai antes da hora', (t) async {
    await abrir(t, const PixPage());
    await t.tap(find.text('Salvar e continuar'));
    await t.pump(const Duration(milliseconds: 1600));
    await t.pumpAndSettle(const Duration(seconds: 2));
    expect(servidor.quantas('salvar_perfil_profissional'), 0);
  });

  testWidgets('Profissões: ao voltar da edição, salva uma vez', (t) async {
    await abrir(t, const ProfissoesPage(doPerfil: true));
    expect(servidor.chamadas, isEmpty);

    await t.tap(find.text('Editar').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Vazamentos'));
    await t.pump();
    await t.tap(find.text('Desentupimento'));
    await t.pump();
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    expect(find.text('Suas profissões'), findsOneWidget);
    expect(servidor.quantas('salvar_perfil_profissional'), 1);
    await reabrir();
    expect(profissional.profissoes.first.especialidades, ['Desentupimento']);
  });

  testWidgets('Profissões: falhou, volta ao que o servidor tem', (t) async {
    await abrir(t, const ProfissoesPage(doPerfil: true));
    await t.tap(find.text('Editar').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Vazamentos'));
    await t.pump();
    await t.tap(find.text('Desentupimento'));
    await t.pump();
    servidor.rede = false;
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    expect(find.text(semInternet), findsOneWidget);
    expect(profissional.profissoes.first.especialidades, ['Vazamentos']);
    expect(servidor.quantas('salvar_perfil_profissional'), 1);
  });

  testWidgets('#229: remover profissão confirma e salva', (t) async {
    await abrir(t, const ProfissoesPage(doPerfil: true));
    expect(find.text('Remover'), findsNWidgets(2));
    await t.tap(find.text('Remover').last);
    await t.pumpAndSettle();
    expect(find.text('Remover Pintor?'), findsOneWidget);
    await t.tap(find.text('Remover').last);
    await t.pumpAndSettle();
    expect(servidor.quantas('salvar_perfil_profissional'), 1);
    await reabrir();
    expect(profissional.profissoes.map((p) => p.nome), ['Encanador']);
    // Com uma só, não aparece "Remover".
    await t.pumpAndSettle();
    expect(find.text('Remover'), findsNothing);
  });

  testWidgets('#229: passou do limite, a profissão volta e avisa', (t) async {
    await abrir(t, const ProfissoesPage(doPerfil: true));
    servidor.recusaLimite = true;
    await t.tap(find.text('Remover').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Remover').last);
    await t.pumpAndSettle();
    expect(
      find.textContaining('Você já mudou suas profissões 3 vezes'),
      findsOneWidget,
    );
    expect(profissional.profissoes.map((p) => p.nome), ['Encanador', 'Pintor']);
  });

  testWidgets('Profissões: sem internet, não abre a edição', (t) async {
    conexao.definir(true);
    await abrir(t, const ProfissoesPage(doPerfil: true));
    await t.tap(find.text('Editar').first);
    await t.pumpAndSettle();
    expect(find.text('Sem internet. Mude quando ela voltar.'), findsOneWidget);
    expect(find.text('Suas profissões'), findsOneWidget);
  });

  test('#181: situação do registro vem do Painel do time', () async {
    for (final (nome, sit) in [
      ('Psicólogo', 'nao_encontrada'),
      ('Advogado', 'liberada'),
      ('Nutricionista', 'em_analise'),
    ]) {
      (servidor.cadastro['profissoes']! as List).add({
        'profissao': nome,
        'especialidades': [],
        'modo': 'distancia',
        'ativa': true,
        'registro_conselho': 'X',
        'registro_uf': 'SP',
        'registro_numero': '1',
        'situacao': sit,
      });
    }
    await reabrir();
    expect(
      profissional.registros['Psicólogo']!.status,
      StatusRegistro.naoEncontrado,
    );
    expect(
      profissional.registros['Advogado']!.status,
      StatusRegistro.conferido,
    );
    expect(
      profissional.registros['Nutricionista']!.status,
      StatusRegistro.emAnalise,
    );
  });

  test('Registro corrigido: falhou, o número antigo volta', () async {
    (servidor.cadastro['profissoes']! as List).add({
      'profissao': 'Psicólogo',
      'especialidades': [],
      'modo': 'distancia',
      'ativa': true,
      'registro_conselho': 'CRP',
      'registro_uf': 'SP',
      'registro_numero': '111',
      'situacao': 'nao_encontrada',
    });
    await reabrir();
    profissional.corrigirRegistro('Psicólogo', uf: 'SP', numero: '222');
    expect(profissional.profissoesPorSalvar, isTrue);
    servidor.rede = false;
    await expectLater(
      profissional.gravarProfissoes(),
      throwsA(isA<ErroSemConexao>()),
    );
    expect(profissional.registros['Psicólogo']!.numero, '111');
    expect(profissional.profissoesPorSalvar, isFalse);
  });

  test('Receber chamados de: volta como ficou, também sem internet', () async {
    expect(profissional.chamadosDe, ['Encanador']);
    profissional.alternarChamadosDe('Pintor');
    await filaAcoes.tentar();
    await reabrir();
    expect(profissional.chamadosDe, ['Encanador', 'Pintor']);

    // Sem internet: a troca espera e não é desfeita por uma leitura antiga.
    servidor.rede = false;
    profissional.alternarChamadosDe('Encanador');
    await filaAcoes.tentar();
    expect(filaAcoes.tem(FilaAcoes.chamadosDe), isTrue);
    servidor.rede = true;
    profissional.lerDoServidor(servidor.cadastro);
    expect(profissional.chamadosDe, ['Pintor']);
    await filaAcoes.tentar();
    await reabrir();
    expect(profissional.chamadosDe, ['Pintor']);
  });

  testWidgets('Dados da conta: o nascimento aparece', (t) async {
    await abrir(t, const DadosContaProfissionalPage());
    expect(find.text('12/04/1990'), findsOneWidget);
  });

  test('Profissional novo não começa com o texto de exemplo', () {
    profissional.restaurar();
    expect(profissional.sobre, '');
  });
}
