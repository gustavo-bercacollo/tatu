import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/avaliacoes_profissional.dart';
import 'package:tatu/data/conexao.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/enderecos.dart';
import 'package:tatu/data/exemplos.dart';
import 'package:tatu/data/guardado/cofre.dart';
import 'package:tatu/data/guardado/guardados.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/features/cliente/endereco/enderecos_page.dart';
import 'package:tatu/features/profissional/home/home_profissional_page.dart';
import 'package:tatu/features/profissional/perfil/perfil_profissional_page.dart';
import 'package:tatu/shared/widgets/esqueleto.dart';

/// Issue #164: todo esqueleto tem brilho (shimmer), e a Home e o Perfil do
/// profissional mostram esqueleto na 1ª vez, sem nada guardado (RN-355).
class _Servidor implements Login {
  @override
  bool get ativo => true;
  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async => null;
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
  late Login loginAntes;

  setUp(() async {
    loginAntes = login;
    login = _Servidor();
    Exemplos.ligados = false;
    conta.limpar();
    conta.entrouPeloServidor(
      const PessoaServidor(id: 'p1', email: 'ana@teste.invalid', nome: 'Ana'),
    );
    guardados.cofre = Cofre(
      armazem: ArmazemMemoria(),
      chave: GuardaChaveMemoria(),
    );
    await guardados.cofre!.abrir('p1');
    avaliacoesProfissional.limpar();
    conexao.definir(true);
  });

  tearDown(() {
    Brilho.animar = false;
    conexao.definir(false);
    guardados.desligar();
    login = loginAntes;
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

  testWidgets('entrar pelo código tira o esqueleto do Perfil do cliente', (
    t,
  ) async {
    guardados.desligar(); // o setUp já deu a conta como chegada
    conta.limpar();
    guardados.cofre = Cofre(
      armazem: ArmazemMemoria(),
      chave: GuardaChaveMemoria(),
    );
    expect(guardados.pronto('perfil'), isTrue); // sem conta: nada a esperar
    conta.entrouPeloServidor(
      const PessoaServidor(id: 'p2', email: 'bia@teste.invalid', nome: 'Bia'),
      guardado: true,
    );
    expect(guardados.pronto('perfil'), isFalse); // só o guardado
    conta.entrouPeloServidor(
      const PessoaServidor(id: 'p2', email: 'bia@teste.invalid', nome: 'Bia'),
    );
    expect(guardados.pronto('perfil'), isTrue); // o servidor respondeu
  });

  testWidgets('#283: com vezes, o brilho passa e para', (t) async {
    Brilho.animar = true;
    await t.pumpWidget(
      const MaterialApp(
        home: Brilho(vezes: 2, child: SizedBox(width: 80, height: 38)),
      ),
    );
    await t.pump(const Duration(milliseconds: 100));
    expect(t.hasRunningAnimations, isTrue);
    await t.pumpAndSettle();
    expect(t.hasRunningAnimations, isFalse);
  });

  testWidgets('um bloco solto tem o seu brilho; a lista, um só para todos', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: const Scaffold(
          body: Column(
            children: [
              BlocoEsqueleto(largura: 100),
              Expanded(child: EsqueletoLista(itens: 3)),
            ],
          ),
        ),
      ),
    );
    // Um do bloco solto + um da lista inteira (não um por bloco).
    expect(find.byType(Brilho), findsNWidgets(2));
    expect(find.byType(BlocoEsqueleto), findsAtLeastNWidgets(1 + 3 * 2));
  });

  testWidgets('o brilho anda sem parar; com "reduzir movimento", fica parado', (
    t,
  ) async {
    Brilho.animar = true;
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: const Scaffold(body: EsqueletoChat()),
      ),
    );
    await t.pump(const Duration(milliseconds: 400));
    expect(t.hasRunningAnimations, isTrue);

    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(body: EsqueletoChat()),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 400));
    expect(t.hasRunningAnimations, isFalse);
  });

  testWidgets('Perfil do profissional: 1ª vez, foto e nome em cinza', (
    t,
  ) async {
    profissionalGuardado();
    await abrir(t, const PerfilProfissionalPage());
    expect(find.byType(BlocoEsqueleto), findsNWidgets(2));
    expect(find.text('Novo no Tatu'), findsNothing);

    // O servidor respondeu: a foto, o nome e a nota de verdade.
    guardados.chegou('profissional');
    await t.pump();
    expect(find.byType(BlocoEsqueleto), findsNothing);
    expect(find.text('Novo no Tatu'), findsOneWidget);
  });

  testWidgets('Home do profissional: 1ª vez, título e frase em cinza', (
    t,
  ) async {
    profissionalGuardado();
    await abrir(t, const HomeProfissionalPage());
    expect(find.byType(BlocoEsqueleto), findsNWidgets(2));
    expect(find.text('Você está offline'), findsNothing);

    guardados.chegou('profissional');
    await t.pump();
    expect(find.byType(BlocoEsqueleto), findsNothing);
    expect(find.text('Você está offline'), findsOneWidget);
  });

  testWidgets('Endereços: "nenhum" só depois de o servidor responder', (
    t,
  ) async {
    enderecos.doServidor(const [], null);
    conexao.definir(
      false,
    ); // com internet: o esqueleto (sem, diz "Sem internet")
    await abrir(t, const EnderecosPage());
    expect(find.byType(BlocoEsqueleto), findsWidgets);
    expect(find.text('Nenhum endereço salvo'), findsNothing);

    guardados.chegou('enderecos');
    await t.pump();
    expect(find.byType(BlocoEsqueleto), findsNothing);
    expect(find.text('Nenhum endereço salvo'), findsOneWidget);
  });

  testWidgets('foto e texto que não chegaram: cinza com brilho', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: const Scaffold(
          body: Column(
            children: [
              SizedBox(width: 60, height: 60, child: EsqueletoPreencher()),
              EsqueletoTexto(linhas: 5),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(Brilho), findsNWidgets(2));
    expect(find.byType(BlocoEsqueleto), findsNWidgets(5));
  });
}
