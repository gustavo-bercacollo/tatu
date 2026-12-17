import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu_painel/dados/revisao.dart';
import 'package:tatu_painel/main.dart';
import 'package:tatu_painel/telas/caso_page.dart';

class Falso implements ServidorPainel {
  Falso({this.doTime = true});
  bool doTime;
  bool logado = false;
  final decisoes = <(String, String, String?)>[];
  final agora = DateTime(2026, 12, 16, 12);

  @override
  Future<void> enviarCodigo(String email) async {}
  @override
  Future<void> confirmar(String email, String codigo) async => logado = true;
  @override
  Future<bool> retomar() async => logado;
  @override
  Future<String?> quemSou() async => doTime ? 'Gustavo' : null;
  @override
  Future<void> sair() async => logado = false;
  @override
  Future<List<CasoFila>> esperando() async => [
    if (decisoes.isEmpty)
      CasoFila(
        pessoaId: 'p1',
        nome: 'Carlos A. Souza',
        cpf: '···.456.789-··',
        motivo: 'Rosto inconclusivo',
        entrou: agora.subtract(const Duration(hours: 2)),
        prazo: agora.add(const Duration(hours: 22)),
      ),
  ];
  @override
  Future<List<Decidido>> decididos() async => [];
  @override
  Future<CasoDetalhe> caso(String pessoaId) async => CasoDetalhe.deJson({
    'pessoa_id': 'p1',
    'nome': 'Carlos A. Souza',
    'cpf': '···.456.789-··',
    'verificacao': 'em_analise',
    'entrou': agora.subtract(const Duration(hours: 2)).toIso8601String(),
    'prazo': agora.add(const Duration(hours: 22)).toIso8601String(),
    'motivo': {'tipo': 'cpf_selfie', 'situacao': 'duvida', 'motivo': 'revisao'},
    'profissoes': ['Eletricista'],
    'fotos': {},
    'conferencias': [
      {
        'tipo': 'cpf_receita',
        'situacao': 'aprovado',
        'resultado': {},
        'em': agora.toIso8601String(),
      },
      {
        'tipo': 'cpf_selfie',
        'situacao': 'duvida',
        'resultado': {'vida': 'Approved'},
        'em': agora.toIso8601String(),
      },
    ],
    'decisoes': [],
  });
  @override
  Future<void> decidir(
    String pessoaId,
    String decisao, {
    String? motivo,
  }) async => decisoes.add((pessoaId, decisao, motivo));
  @override
  Future<String> linkFoto(String caminho) async => '';

  // #225: suporte.
  final respostas = <String>[];
  bool encerrado = false;
  CasoSuporte _caso() => CasoSuporte.deJson({
    'id': 's1',
    'nome': 'Ana Lima',
    'cpf': '···.111.222-··',
    'modo': 'cliente',
    'assunto': 'Pagamento ou cobrança',
    'prioridade': 1,
    'situacao': encerrado
        ? 'encerrado'
        : respostas.isEmpty
        ? 'esperando'
        : 'respondido',
    'entrou': agora.toIso8601String(),
    'prazo': agora.add(const Duration(minutes: 15)).toIso8601String(),
    'mensagens': [
      {'de': 'assistente', 'texto': 'Como posso ajudar?'},
      {'de': 'pessoa', 'texto': 'Cobraram duas vezes'},
      for (final r in respostas) {'de': 'time', 'texto': r, 'autor': 'Gustavo'},
    ],
  });
  @override
  Future<List<LinhaSuporte>> filaSuporte(String aba) async => [
    if (aba == 'esperando' && respostas.isEmpty && !encerrado)
      LinhaSuporte(
        id: 's1',
        nome: 'Ana Lima',
        modo: 'cliente',
        assunto: 'Pagamento ou cobrança',
        prioridade: 1,
        desde: agora,
        prazo: agora.add(const Duration(minutes: 15)),
        ultima: 'Cobraram duas vezes',
      ),
  ];
  @override
  Future<CasoSuporte> casoSuporte(String id) async => _caso();
  @override
  Future<CasoSuporte> responderSuporte(String id, String texto) async {
    respostas.add(texto);
    return _caso();
  }

  @override
  Future<void> encerrarSuporte(String id) async => encerrado = true;
}

Future<void> entrar(WidgetTester t, Falso f) async {
  t.view.physicalSize = const Size(1440, 900);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(PainelApp(servidor: f));
  await t.pumpAndSettle();
  await t.enterText(find.byType(TextField).first, 'gustavo@apptatu.com.br');
  await t.tap(find.text('Receber código'));
  await t.pumpAndSettle();
  await t.enterText(find.byKey(const Key('codigo')), '123456');
  await t.tap(find.text('Entrar'));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('conta comum não entra (P1)', (t) async {
    final f = Falso(doTime: false);
    await entrar(t, f);
    expect(find.text('Esta conta não tem acesso ao painel.'), findsOneWidget);
    expect(find.text('Revisão'), findsNothing);
    expect(f.logado, isFalse);
  });

  testWidgets('time vê a fila (P2) e aprova (P3)', (t) async {
    final f = Falso();
    await entrar(t, f);
    expect(find.text('Carlos A. Souza'), findsOneWidget);
    expect(find.text('Rosto inconclusivo'), findsOneWidget);
    await t.tap(find.text('Carlos A. Souza'));
    await t.pumpAndSettle();
    expect(find.text('Pessoa real'), findsOneWidget);
    expect(find.text('Confere'), findsOneWidget);
    await t.tap(find.text('Aprovar'));
    await t.pumpAndSettle();
    expect(f.decisoes.single.$2, 'aprovar');
    expect(find.text('Nenhum caso esperando.'), findsOneWidget);
  });

  testWidgets('pedir selfie de novo', (t) async {
    final f = Falso();
    await entrar(t, f);
    await t.tap(find.text('Carlos A. Souza'));
    await t.pumpAndSettle();
    await t.tap(find.text('Pedir selfie de novo'));
    await t.pumpAndSettle();
    expect(f.decisoes.single.$2, 'pedir_selfie');
  });

  testWidgets('recusar exige motivo (P4)', (t) async {
    final f = Falso();
    await entrar(t, f);
    await t.tap(find.text('Carlos A. Souza'));
    await t.pumpAndSettle();
    await t.tap(find.text('Recusar').first);
    await t.pumpAndSettle();
    final botao = find.widgetWithText(FilledButton, 'Recusar').last;
    expect(t.widget<FilledButton>(botao).onPressed, isNull);
    await t.tap(find.text('Outro'));
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(botao).onPressed, isNull);
    await t.enterText(find.byKey(const Key('outro')), 'Foto de tela');
    await t.pumpAndSettle();
    await t.tap(botao);
    await t.pumpAndSettle();
    expect(f.decisoes.single, ('p1', 'recusar', 'Foto de tela'));
  });

  test('antecedentes: motivo e conferência (#204)', () {
    expect(
      motivoDoCaso({'tipo': 'antecedentes', 'motivo': 'antecedentes_consta'}),
      'Antecedentes: consta',
    );
    expect(
      motivoDoCaso({
        'tipo': 'antecedentes',
        'motivo': 'antecedentes_inconclusivo',
      }),
      'Antecedentes: inconclusivo',
    );
    final c = CasoDetalhe.deJson({
      'pessoa_id': 'p',
      'entrou': '2026-12-16T10:00:00Z',
      'prazo': '2026-12-17T10:00:00Z',
      'verificacao': 'em_analise',
      'conferencias': [
        {
          'tipo': 'antecedentes',
          'situacao': 'duvida',
          'resultado': {'motivo': 'antecedentes_consta'},
          'em': '2026-12-16T10:00:00Z',
        },
      ],
    });
    expect(c.conferencias.last.valor, 'Consta');
  });

  test('motivos de recusa da P4', () {
    expect(motivosRecusa.last, 'Outro');
  });

  test('prazos', () {
    final a = DateTime(2026, 12, 16, 12);
    expect(haQuanto(a.subtract(const Duration(hours: 2)), a), 'há 2 h');
    expect(venceEm(a.add(const Duration(hours: 22)), a), 'vence em 22 h');
    expect(venceEm(a.subtract(const Duration(hours: 1)), a), 'venceu');
  });

  testWidgets('#225: suporte no menu, fila e resposta', (t) async {
    final f = Falso();
    await entrar(t, f);
    await t.tap(find.text('Suporte'));
    await t.pumpAndSettle();
    expect(find.text('Ana Lima'), findsOneWidget);
    expect(find.text('Urgente'), findsOneWidget);
    await t.tap(find.text('Ana Lima'));
    await t.pumpAndSettle();
    expect(find.text('Cobraram duas vezes'), findsOneWidget);
    expect(find.text('Assistente virtual'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Já estornei a segunda.');
    await t.tap(find.text('Responder'));
    await t.pumpAndSettle();
    expect(f.respostas, ['Já estornei a segunda.']);
    expect(find.text('Já estornei a segunda.'), findsOneWidget);
    await t.tap(find.text('Encerrar conversa'));
    await t.pumpAndSettle();
    expect(f.encerrado, isTrue);
    expect(find.text('Ninguém esperando.'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
