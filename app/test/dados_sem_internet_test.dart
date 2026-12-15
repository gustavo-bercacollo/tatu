import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/atendimento_profissional.dart';
import 'package:tatu/data/avaliacoes.dart';
import 'package:tatu/data/avaliacoes_profissional.dart';
import 'package:tatu/data/canal_tatu.dart';
import 'package:tatu/data/canal_tatu_servidor.dart';
import 'package:tatu/data/conexao.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/contatos_servidor.dart';
import 'package:tatu/data/enderecos.dart';
import 'package:tatu/data/exemplos.dart';
import 'package:tatu/data/guardado/cofre.dart';
import 'package:tatu/data/guardado/guardados.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/mapas.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/plano_fixo.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/data/retorno.dart';
import 'package:tatu/data/seguranca.dart';
import 'package:tatu/features/cliente/atividade/atividade_page.dart';
import 'package:tatu/features/cliente/avaliacoes/minhas_avaliacoes_page.dart';
import 'package:tatu/features/cliente/endereco/buscar_endereco_page.dart';
import 'package:tatu/features/entrada/canal_tatu_page.dart';
import 'package:tatu/features/entrada/seguranca.dart';
import 'package:tatu/features/profissional/atividade/atividade_profissional_page.dart';
import 'package:tatu/features/profissional/cadastro/pix_page.dart';
import 'package:tatu/features/profissional/home/home_profissional_page.dart';
import 'package:tatu/features/profissional/perfil/avaliacoes_profissional_page.dart';
import 'package:tatu/features/profissional/perfil/dados_conta_profissional_page.dart';
import 'package:tatu/features/profissional/perfil/perfil_profissional_page.dart';

/// Issue #168: sem internet, nenhuma tela diz "não tem nada" sem ter
/// conferido, nem mostra dado inventado.
class _Servidor implements Login {
  bool rede = true;
  final chamadas = <String>[];
  Object? Function(String nome, Map<String, Object?> dados)? responder;

  @override
  bool get ativo => true;
  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async {
    chamadas.add(nome);
    if (!rede) throw const ErroSemConexao();
    return responder?.call(nome, dados);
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

class _Mapas extends ServicoMapas {
  bool rede = false;
  @override
  Future<List<ResultadoEndereco>> buscar(String texto) async {
    if (!rede) throw const ErroMapas();
    return const [];
  }

  @override
  Future<ResultadoEndereco?> detalhar(ResultadoEndereco r) async => null;
  @override
  Future<ResultadoEndereco?> enderecoDe(double lat, double lng) async => null;
}

void main() {
  late Login loginAntes;
  late ServicoMapas mapasAntes;
  late _Servidor servidor;
  late ArmazemMemoria armazem;
  late GuardaChaveMemoria chave;

  Cofre cofre() => Cofre(armazem: armazem, chave: chave);

  setUp(() async {
    loginAntes = login;
    mapasAntes = mapas;
    login = servidor = _Servidor();
    Exemplos.ligados = false;
    armazem = ArmazemMemoria();
    chave = GuardaChaveMemoria();
    conta.limpar();
    conta.entrouPeloServidor(
      const PessoaServidor(id: 'p1', email: 'ana@teste.invalid', nome: 'Ana'),
    );
    guardados.cofre = cofre();
    await guardados.cofre!.abrir('p1');
    pedidos.limpar();
    planosFixos.restaurar();
    retornos.limpar();
    seguranca.limpar();
    canalTatu.cliente.limpar();
    canalTatu.profissional.limpar();
    avaliacoes.limpar();
    avaliacoesProfissional.limpar();
    atendimentoProfissional.restaurar();
    conexao.definir(true);
  });

  tearDown(() {
    conexao.definir(false);
    guardados.desligar();
    login = loginAntes;
    mapas = mapasAntes;
    Exemplos.ligados = true;
    conta.restaurar();
    profissional.restaurar();
  });

  Future<void> abrir(WidgetTester t, Widget tela) async {
    t.view.physicalSize = const Size(393, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: tela));
    await t.pump(const Duration(milliseconds: 300));
  }

  /// O perfil de quem já tem Pix, só com o que fica guardado.
  void profissionalGuardado() {
    profissional.lerDoServidor({
      'verificacao': 'aprovada',
      'profissoes': [
        {'profissao': 'Encanador', 'especialidades': [], 'modo': 'local'},
      ],
    });
    profissional
      ..dicaVista = true
      ..mostrarOnlineGuardado(false);
  }

  testWidgets('Home e Perfil: não pedem o Pix sem saber se há um', (t) async {
    profissionalGuardado();
    await abrir(t, const HomeProfissionalPage());
    expect(find.text('Cadastre onde receber'), findsNothing);

    await abrir(t, const PerfilProfissionalPage());
    expect(find.text('Onde receber'), findsOneWidget);
    expect(find.text('Cadastrar'), findsNothing);

    // O servidor respondeu: sem chave, aí sim.
    await t.pumpWidget(const SizedBox());
    profissional.onlineConfirmado = true;
    guardados.chegou('profissional');
    await abrir(t, const PerfilProfissionalPage());
    expect(find.text('Cadastrar'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Onde receber e Dados da conta: nenhum CPF inventado', (t) async {
    profissionalGuardado();
    await abrir(t, const PixPage(doPerfil: true));
    expect(find.text('Sem internet'), findsOneWidget);
    expect(find.text('Salvar e continuar'), findsNothing);
    expect(find.textContaining('000.000'), findsNothing);

    // Voltou: a tela abre com a chave de verdade.
    profissional
      ..cpf = '12345678909'
      ..pixTipo = TipoPix.email
      ..pixChave = 'ana@teste.invalid'
      ..onlineConfirmado = true;
    guardados.chegou('profissional');
    conexao.definir(false);
    await t.pump();
    expect(find.text('Salvar e continuar'), findsOneWidget);
    expect(find.text('ana@teste.invalid'), findsOneWidget);

    conexao.definir(true);
    profissionalGuardado();
    // CPF e nascimento (issue #170).
    await abrir(t, const DadosContaProfissionalPage());
    expect(find.textContaining('000.000'), findsNothing);
    expect(find.text('Sem internet'), findsNWidgets(2));
  });

  testWidgets('Contatos de confiança: nunca "0" sem conferir', (t) async {
    expect(quantosContatos, isNull);
    await abrir(t, const ContatosConfiancaPage());
    expect(find.text('Sem internet'), findsOneWidget);
    expect(find.text('Adicionar contato'), findsNothing);

    servidor.responder = (_, _) => const [];
    await carregarContatos();
    conexao.definir(false);
    await t.pump();
    expect(quantosContatos, '0');
    expect(find.text('Adicionar contato'), findsOneWidget);
  });

  testWidgets('Avaliações e Atividade: "nenhuma" só com resposta', (t) async {
    final telas = <(Widget, String, String)>[
      (const MinhasAvaliacoesPage(), 'Nenhuma avaliação ainda', 'avaliacoes'),
      (
        const AvaliacoesProfissionalPage(),
        'Nenhuma avaliação ainda',
        'avaliacoes',
      ),
      (const AtividadePage(), 'Nenhum pedido agora', 'andamento'),
      (const AtividadeProfissionalPage(), 'Nenhum serviço agora', 'andamento'),
    ];
    servidor.rede = false;
    for (final (tela, vazio, _) in telas) {
      await abrir(t, tela);
      expect(find.text(vazio), findsNothing, reason: '$tela');
      expect(find.text('Sem internet'), findsWidgets, reason: '$tela');
      await t.pumpWidget(const SizedBox());
    }
    conexao.definir(false);
    guardados
      ..chegou('avaliacoes')
      ..chegou('andamento');
    for (final (tela, vazio, _) in telas) {
      await abrir(t, tela);
      expect(find.text(vazio), findsOneWidget, reason: '$tela');
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Mensagens → Tatu: nunca em branco', (t) async {
    await abrir(
      t,
      CanalTatuPage(canal: canalTatu.cliente, onDestino: (_, _) {}),
    );
    expect(find.textContaining('As mensagens do Tatu'), findsOneWidget);
  });

  test('o canal do Tatu fica guardado e não repete as boas-vindas', () async {
    servidor.responder = (nome, d) => nome != 'meu_canal_tatu'
        ? null
        : {
            'lido_em': '2026-12-09T10:00:00Z',
            'mensagens': [
              {
                'chave': 'boas-vindas',
                'em': '2026-12-08T10:00:00Z',
                'conteudo': boasVindasCliente('Ana').toJson(),
              },
            ],
          };
    await carregarCanalTatu(cliente: 'Ana');
    await Future<void>.delayed(const Duration(milliseconds: 50));

    // Fechou o app e abriu sem internet.
    guardados.desligar();
    canalTatu.cliente.limpar();
    canalTatu.profissional.limpar();
    servidor.rede = false;
    await guardados.abrir(cofre());
    expect(canalTatu.cliente.mensagens.single.id, 'boas-vindas');
    expect(canalTatu.cliente.naoLidas, 0);

    canalTatu.cliente.limpar();
    await carregarCanalTatu(cliente: 'Ana');
    expect(
      canalTatu.cliente.mensagens,
      isEmpty,
      reason: 'sem resposta, não inventa boas-vindas com a hora de agora',
    );
  });

  test('busca no mapa: falhar é diferente de não achar', () async {
    var codigo = 200;
    var rede = true;
    final m = MapasGoogle(
      chave: 'teste',
      cliente: MockClient((_) async {
        if (!rede) throw http.ClientException('sem rede');
        return http.Response('{}', codigo);
      }),
    );
    expect(await m.buscar('Rua A, 10'), isEmpty);
    codigo = 500;
    await expectLater(m.buscar('Rua A, 10'), throwsA(isA<ErroMapas>()));
    rede = false;
    await expectLater(m.buscar('Rua A, 10'), throwsA(isA<ErroMapas>()));
  });

  testWidgets('Buscar endereço: diz que é a internet e busca de novo', (
    t,
  ) async {
    final m = _Mapas();
    mapas = m;
    await abrir(t, const BuscarEnderecoPage());
    await t.enterText(find.byType(TextField), 'Rua das Flores');
    await t.pump(const Duration(milliseconds: 500));
    await t.pump();
    expect(find.textContaining('Nenhum endereço'), findsNothing);
    expect(find.textContaining('Sem internet'), findsOneWidget);

    m.rede = true;
    conexao.definir(false);
    await t.pump();
    await t.pump();
    expect(find.textContaining('Nenhum endereço'), findsOneWidget);
  });
}
