import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/aceites.dart';
import 'package:tatu/data/aceites_servidor.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/documentos_legais.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/features/cliente/home_page.dart';

/// RN-150/RN-151: o aceite dos Termos fica na conta, no servidor. Antes
/// ficava só na memória e "Atualizamos os Termos de uso" voltava a cada
/// vez que o app abria.
class _Servidor implements Login {
  final chamadas = <(String, Map<String, Object?>)>[];
  final guardados = <Map<String, Object?>>[];

  @override
  bool get ativo => true;

  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async {
    chamadas.add((nome, dados));
    if (nome == 'registrar_aceite') {
      guardados.add({
        'tipo': dados['p_tipo'],
        'versao_termos': dados['p_versao_termos'],
        'versao_politica': dados['p_versao_politica'],
        'em': '2026-12-06T15:00:00Z',
      });
    }
    if (nome == 'meus_aceites') return [...guardados];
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
  Future<bool> retomar() async => false;

  @override
  Future<void> sair() async {}
}

Future<void> _abrirHome(WidgetTester t) async {
  t.view.physicalSize = const Size(1179, 2556);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(theme: tatuTheme(), home: const HomeClientePage()),
  );
  await t.pump();
  await t.pump(const Duration(milliseconds: 600));
}

void main() {
  late Login original;
  late _Servidor servidor;
  setUpAll(() async {
    final f = FontLoader('Inter');
    for (final p in ['400', '500', '600', '700']) {
      f.addFont(rootBundle.load('assets/fonts/Inter-$p.ttf'));
    }
    await f.load();
    await documentosLegais.carregarTodos();
  });
  setUp(() {
    original = login;
    servidor = _Servidor();
    login = servidor;
    pedidos
      ..restaurar()
      ..cancelarAndamento();
    aceites.restaurar(comDemo: false);
    conta.limpar();
    conta.entrouPeloServidor(const PessoaServidor(id: 'eu', nome: 'Ana'));
    ligarAceitesNoServidor();
  });
  tearDown(() {
    login = original;
    AceitesRepo.aoRegistrar = null;
    aceitesProntos = null;
    aceites.restaurar();
    conta.restaurar();
    pedidos.restaurar();
  });

  test('a conta do servidor é a dona do aceite', () {
    expect(conta.chaveDoAceite, 'eu');
  });

  testWidgets('aceitou uma vez: ao abrir de novo, não pergunta', (t) async {
    // 1ª vez: sem aceite na conta, a folha aparece.
    await _abrirHome(t);
    await t.pumpAndSettle();
    expect(find.text('Concordo e continuar'), findsOneWidget);
    await t.tap(find.text('Concordo e continuar'));
    await t.pumpAndSettle();
    expect(servidor.chamadas.map((c) => c.$1), contains('registrar_aceite'));
    expect(servidor.guardados.single['tipo'], 'cliente');

    // Fecha o app: a memória some; a sessão volta e lê os aceites.
    await t.pumpWidget(const SizedBox());
    aceites.restaurar(comDemo: false);
    aceitesProntos = carregarAceites();
    await _abrirHome(t);
    expect(find.text('Concordo e continuar'), findsNothing);
  });

  testWidgets('a Home espera a sessão voltar antes de conferir', (t) async {
    servidor.guardados.add({
      'tipo': 'cliente',
      'versao_termos': versaoVigente(documentosLegais.termos!),
      'versao_politica': versaoVigente(documentosLegais.politica!),
      'em': '2026-12-01T10:00:00Z',
    });
    // A sessão ainda está voltando quando a Home abre.
    aceitesProntos = Future<void>.delayed(
      const Duration(milliseconds: 300),
      carregarAceites,
    );
    await _abrirHome(t);
    await t.pumpAndSettle();
    expect(find.text('Concordo e continuar'), findsNothing);
  });
}
