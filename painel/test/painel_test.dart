import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu_painel/dados/revisao.dart';
import 'package:tatu_painel/main.dart';
import 'package:tatu_painel/telas/registros_page.dart';
import 'package:tatu_painel/telas/alertas_caixa.dart';
import 'package:tatu_painel/telas/caso_page.dart';

class Falso implements ServidorPainel {
  Falso({this.doTime = true, this.gestor = false});
  bool doTime, gestor;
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
  Future<QuemSou?> quemSou() async =>
      doTime ? QuemSou('Gustavo', gestor: gestor) : null;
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

  // #268: Dashboard.
  final pedidosDashboard = <(String, bool)>[];
  bool dashboardVazio = false, dashboardFalha = false;
  @override
  Future<Dashboard> dashboard(
    String periodo, {
    bool contasTeste = false,
  }) async {
    pedidosDashboard.add((periodo, contasTeste));
    if (dashboardFalha) throw Exception('sem_acesso');
    return Dashboard.deJson(jsonDashboard(vazio: dashboardVazio));
  }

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

  // #333: alertas silenciosos.
  final listaAlertas = <AlertaPainel>[];
  bool alertasFalham = false;
  @override
  Future<List<AlertaPainel>> alertas() async {
    if (alertasFalham) throw Exception('sem rede');
    return [...listaAlertas];
  }

  @override
  Future<void> tratarAlerta(String id) async =>
      listaAlertas.removeWhere((a) => a.id == id);

  // #181: registros de profissão regulada.
  final decisoesRegistro = <(String, String, String?)>[];
  late final registros = <LinhaRegistro>[
    LinhaRegistro(
      id: 'r1',
      nome: 'Bruno Alves',
      cpf: '***.456.789-**',
      profissao: 'Advogado',
      conselho: 'OAB',
      uf: 'SP',
      numero: '123456',
      situacao: 'em_analise',
      desde: agora.subtract(const Duration(hours: 3)),
      prazo: agora.add(const Duration(days: 2)),
    ),
  ];

  // #296: retornos.
  final decisoesRetorno = <(String, int, String)>[];
  bool retornoRevisao = false, retornoSemFoto = false, retornoCobre = true;
  bool retornoFalha = false;
  int casosAbertos = 0;

  @override
  Future<List<LinhaRetorno>> filaRetornos() async => [
    if (decisoesRetorno.isEmpty)
      LinhaRetorno.deJson({
        'id': 't1',
        'tipo': retornoRevisao ? 'revisao' : 'decisao',
        'fim': retornoRevisao ? 'nao_respondeu' : null,
        'cliente': 'Ana P.',
        'profissional': 'Luiza V.',
        'profissao': 'Eletricista',
        'motivo': 'Ficou mal feito',
        'valor_centavos': 15000,
        'prazo': agora.add(const Duration(days: 3)).toIso8601String(),
      }),
  ];

  @override
  Future<CasoRetorno> casoRetorno(String id) async {
    casosAbertos++;
    return CasoRetorno.deJson({
      'id': id,
      'versao': 6 + casosAbertos,
      'situacao': retornoRevisao ? 'devolvido' : 'tatu_decide',
      'fim': retornoRevisao ? 'nao_respondeu' : null,
      'cliente': 'Ana P.',
      'profissional': 'Luiza V.',
      'profissao': 'Eletricista',
      'descricao_servico': 'Trocar a tomada da cozinha',
      'anexos_servico': [
        {'nome': 'planta.pdf', 'caminho': 'p1/planta.pdf'},
      ],
      'concluido_em': agora.toIso8601String(),
      'valor_centavos': 15000,
      'cobre': retornoCobre,
      'motivo': 'Ficou mal feito',
      'descricao': 'A tomada solta faísca',
      'explicacao': 'Testei com a cliente',
      'fotos': [
        if (!retornoSemFoto)
          {'caminho': 'p1/a.jpg', 'em': agora.toIso8601String()},
      ],
      'fotos_explicacao': [],
      'foto_pronto': {'caminho': null, 'em': agora.toIso8601String()},
      'fotos_agora': [
        {
          'caminho': 'p1/b.jpg',
          'em': agora.toIso8601String(),
          'do_cliente': true,
        },
      ],
      'revisao_texto': retornoRevisao ? 'O aviso não chegou' : null,
      'pode_dividir': !retornoSemFoto,
      'faltas_90_dias': 1,
      'sem_defeito_6_meses': 0,
      'eventos': [
        {
          'tipo': 'pediu',
          'em': agora.toIso8601String(),
          'dados': {},
          'desfeito': false,
          'autor': 'cliente',
        },
      ],
      'conversa': [
        {
          'em': agora.toIso8601String(),
          'texto': 'Pode ver a tomada?',
          'anexo': null,
          'autor': 'cliente',
        },
      ],
    });
  }

  @override
  Future<void> decidirRetorno(String id, int versao, String decisao) async {
    if (retornoFalha) throw Exception('caso_ja_decidido');
    decisoesRetorno.add((id, versao, decisao));
  }

  @override
  Future<String> linkRetorno(ArquivoRetorno a) async =>
      throw Exception('sem internet');

  final sugestoes = <SugestaoPainel>[
    SugestaoPainel(
      id: 's1',
      nome: 'Ana',
      modo: 'cliente',
      tipo: 'algo_nao_funciona',
      texto: 'O mapa não carrega',
      situacao: 'nova',
      em: DateTime.utc(2026, 12, 17, 12),
    ),
  ];
  final mudancas = <String>[];

  @override
  Future<List<SugestaoPainel>> filaSugestoes(String aba) async => [
    for (final s in sugestoes)
      if ((aba == 'novas' && (s.situacao == 'nova' || s.situacao == 'lida')) ||
          (aba == 'guardadas' && s.situacao == 'guardada') ||
          (aba == 'arquivadas' && s.situacao == 'arquivada'))
        s,
  ];

  @override
  Future<void> mudarSugestao(String id, String situacao) async {
    mudancas.add(situacao);
    final i = sugestoes.indexWhere((s) => s.id == id);
    final s = sugestoes[i];
    sugestoes[i] = SugestaoPainel(
      id: s.id,
      nome: s.nome,
      modo: s.modo,
      tipo: s.tipo,
      texto: s.texto,
      situacao: situacao,
      em: s.em,
    );
  }

  @override
  Future<void> apagarSugestao(String id) async =>
      sugestoes.removeWhere((s) => s.id == id);

  @override
  Future<String> linkPrint(String caminho) async => '';

  final profissoes = <SugestaoProfissaoPainel>[
    SugestaoProfissaoPainel(
      id: 'p1',
      nome: 'Afinador de piano',
      quem: 'Bruno',
      situacao: 'em_analise',
      pedidos: 2,
      prazo: DateTime.utc(2026, 12, 19, 12),
    ),
  ];
  final decisoesProfissao = <(String, String, String?)>[];

  @override
  Future<List<SugestaoProfissaoPainel>> filaProfissoes(String aba) async => [
    for (final p in profissoes)
      if ((aba == 'esperando') == (p.situacao == 'em_analise')) p,
  ];

  @override
  Future<void> decidirProfissao(
    String id,
    String decisao, {
    String? motivo,
  }) async {
    decisoesProfissao.add((id, decisao, motivo));
    final p = profissoes.single;
    profissoes[0] = SugestaoProfissaoPainel(
      id: p.id,
      nome: p.nome,
      quem: p.quem,
      situacao: decisao,
      pedidos: p.pedidos,
      prazo: p.prazo,
      motivo: motivo,
    );
  }

  @override
  Future<List<LinhaRegistro>> filaRegistros(String aba) async => [
    for (final r in registros)
      if ((aba == 'esperando') == (r.situacao == 'em_analise')) r,
  ];

  @override
  Future<void> decidirRegistro(
    String id,
    String decisao, {
    String? motivo,
  }) async {
    decisoesRegistro.add((id, decisao, motivo));
    final i = registros.indexWhere((r) => r.id == id);
    final r = registros[i];
    registros[i] = LinhaRegistro(
      id: r.id,
      nome: r.nome,
      cpf: r.cpf,
      profissao: r.profissao,
      conselho: r.conselho,
      uf: r.uf,
      numero: r.numero,
      situacao: decisao == 'liberar' ? 'liberada' : 'nao_encontrada',
      desde: r.desde,
      prazo: r.prazo,
      decididoEm: agora,
      motivo: motivo,
    );
  }
}

/// A resposta de `painel_dashboard`, como o servidor manda.
Map<String, dynamic> jsonDashboard({bool vazio = false}) => {
  'em': '2026-12-22T15:00:00Z',
  'atual': vazio
      ? {'pedidos': 0, 'nota': null, 'cancelados_por': {}}
      : {
          'cadastros': 31,
          'novos_profissionais': 9,
          'clientes_ativos': 27,
          'pedidos': 40,
          'aceitos': 30,
          'confirmados': 24,
          'concluidos': 20,
          'sem_ninguem': 6,
          'aceite_minutos': 2.4,
          'cancelados': 8,
          'cancelados_por': {'cliente': 5, 'profissional': 2, 'tatu': 1},
          'cancelados_etapa': {'busca': 4, 'conversa': 3, 'a_caminho': 1},
          'servicos': 21,
          'valor_centavos': 512350,
          'comissao_centavos': 51235,
          'medio_centavos': 24398,
          'nota': 4.8,
          'avaliacoes': 15,
          'servicos_avaliados': 14,
          'suporte_minutos': 75,
        },
  'anterior': vazio ? {} : {'pedidos': 33, 'cadastros': 25, 'sem_ninguem': 8},
  'agora': vazio
      ? {}
      : {
          'pessoas': 180,
          'profissionais': 42,
          'online': 12,
          'em_andamento': 3,
          'verificacao': {'em_analise': 4, 'aprovada': 35},
          'suporte_abertos': 2,
          'suporte_atrasados': 1,
        },
  'volta': {'base': vazio ? 0 : 10, 'voltaram': vazio ? 0 : 4},
  'por_dia': [
    for (var i = 0; i < 7; i++)
      {'dia': '2026-12-${16 + i}', 'pedidos': vazio ? 0 : 3 + i},
  ],
  'profissoes': [
    if (!vazio)
      {'nome': 'Encanador', 'pedidos': 14, 'sem_ninguem': 5, 'online': 1},
  ],
  'bairros': [
    if (!vazio) {'nome': 'Pinheiros', 'pedidos': 9, 'sem_ninguem': 1},
  ],
  'uso': {
    'rotas': vazio ? 0 : 260,
    'rotas_limite': 300,
    'emails_limite': 100,
    'ia_limite': 2000,
    'ia_ligada': false,
  },
  'dinheiro_teste': true,
};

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
  test('RN-265: o Painel recebe as fotos de agora dos dois, com o nome', () {
    Map<String, Object?> foto(String c, bool doCliente) => {
      'caminho': c,
      'em': '2026-12-22T12:00:00Z',
      'do_cliente': doCliente,
    };
    final c = CasoRetorno.deJson({
      'id': 'r',
      'versao': 1,
      'cliente': 'Ana P.',
      'profissional': 'Luiza S.',
      'situacao': 'tatu_decide',
      'fotos_agora': [foto('p/a.jpg', true), foto('p/b.jpg', false)],
    });
    final (_, fotos) = c.fotos.singleWhere((g) => g.$1 == 'Fotos de agora');
    expect(fotos, hasLength(2));
    expect(fotos.first.autor, contains('Ana'));
    expect(fotos.last.autor, contains('Luiza'));
  });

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

  testWidgets('#333: alerta silencioso em cima do Suporte', (t) async {
    final f = Falso();
    f.listaAlertas.add(
      AlertaPainel.deJson({
        'id': 'a1',
        'modo': 'cliente',
        'criado_em': DateTime.now().toUtc().toIso8601String(),
        'nome': 'Bia Rocha',
        'celular': '11988887777',
        'outro_nome': 'Carlos Souza',
        'outro_celular': '11977776666',
        'endereco': 'Rua A, 10',
        'profissao': 'Encanador',
        'latitude': -23.5,
        'longitude': -46.6,
        'posicao_em': DateTime.now().toUtc().toIso8601String(),
      }),
    );
    final abertos = <Uri>[];
    final antes = abrirMapa;
    abrirMapa = (u) async => abertos.add(u);
    addTearDown(() => abrirMapa = antes);
    await entrar(t, f);
    await t.tap(find.text('Suporte'));
    await t.pumpAndSettle();
    expect(find.text('Alerta silencioso · Bia Rocha'), findsOneWidget);
    expect(find.textContaining('11988887777'), findsOneWidget);
    expect(find.textContaining('Carlos Souza'), findsOneWidget);
    expect(find.textContaining('Rua A, 10'), findsOneWidget);
    await t.tap(find.text('Ver no mapa'));
    expect(abertos.single.query, contains('-23.5'));
    await t.tap(find.text('Já tratei'));
    await t.pumpAndSettle();
    await t.tap(find.text('Voltar'));
    await t.pumpAndSettle();
    expect(f.listaAlertas, hasLength(1));
    await t.tap(find.text('Já tratei'));
    await t.pumpAndSettle();
    await t.tap(find.text('Já tratei').last);
    await t.pumpAndSettle();
    expect(find.text('Alerta silencioso · Bia Rocha'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('#334: quem saiu por segurança aparece como saída', (t) async {
    final f = Falso();
    f.listaAlertas.add(
      AlertaPainel.deJson({
        'id': 's1',
        'tipo': 'saida',
        'modo': 'cliente',
        'criado_em': DateTime.now().toUtc().toIso8601String(),
        'encerrado_em': DateTime.now().toUtc().toIso8601String(),
        'nome': 'Bia Rocha',
        'celular': '11988887777',
        'outro_nome': 'Carlos Souza',
      }),
    );
    await entrar(t, f);
    await t.tap(find.text('Suporte'));
    await t.pumpAndSettle();
    expect(find.text('Saiu por segurança · Bia Rocha'), findsOneWidget);
    expect(find.textContaining('Fale com Bia Rocha'), findsOneWidget);
    expect(find.textContaining('Alerta silencioso'), findsNothing);
    expect(find.textContaining('O alerta foi encerrado'), findsNothing);
    expect(find.textContaining('Sem posição'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('#333: falha nos alertas aparece', (t) async {
    final f = Falso()..alertasFalham = true;
    await entrar(t, f);
    await t.tap(find.text('Suporte'));
    await t.pumpAndSettle();
    expect(
      find.text('Não deu para conferir os alertas de segurança.'),
      findsOneWidget,
    );
    expect(find.text('Ana Lima'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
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

  testWidgets(
    '#181: registros — consulta, não encontrado com motivo e liberar',
    (t) async {
      final f = Falso();
      final abertos = <Uri>[];
      abrirConsulta = (u) async => abertos.add(u);
      await entrar(t, f);
      await t.tap(find.text('Registros'));
      await t.pumpAndSettle();
      expect(find.text('Bruno Alves'), findsOneWidget);
      expect(find.text('OAB 123456/SP'), findsOneWidget);
      await t.tap(find.text('Abrir consulta do OAB'));
      expect(abertos.single.queryParameters['q'], contains('OAB SP'));
      expect(abertos.single.toString(), isNot(contains('123456')));

      // Não encontrado exige motivo.
      await t.tap(find.text('Não encontrado'));
      await t.pumpAndSettle();
      final botao = find.widgetWithText(FilledButton, 'Não encontrado');
      expect(t.widget<FilledButton>(botao).onPressed, isNull);
      await t.tap(find.text('Cancelar'));
      await t.pumpAndSettle();
      expect(f.decisoesRegistro, isEmpty);

      await t.tap(find.text('Liberar'));
      await t.pumpAndSettle();
      expect(f.decisoesRegistro, [('r1', 'liberar', null)]);
      expect(find.text('Nenhum registro esperando.'), findsOneWidget);
      await t.tap(find.text('Decididos'));
      await t.pumpAndSettle();
      expect(find.text('Liberado'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets('#231: sugestões — lida, guardar, issue sem nome, apagar', (
    t,
  ) async {
    final f = Falso();
    final abertos = <Uri>[];
    abrirConsulta = (u) async => abertos.add(u);
    await entrar(t, f);
    await t.tap(find.text('Sugestões'));
    await t.pumpAndSettle();
    expect(find.text('O mapa não carrega'), findsOneWidget);
    await t.tap(find.text('Algo não funciona'));
    await t.pumpAndSettle();
    expect(f.mudancas, ['lida']);
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(find.text('Nenhuma sugestão aqui.'), findsOneWidget);
    await t.tap(find.text('Guardadas'));
    await t.pumpAndSettle();
    await t.tap(find.text('Algo não funciona'));
    await t.pumpAndSettle();
    await t.tap(find.text('Criar issue'));
    expect(abertos.single.toString(), contains('issues/new'));
    expect(abertos.single.toString(), isNot(contains('Ana')));
    await t.tap(find.text('Apagar agora'));
    await t.pumpAndSettle();
    await t.tap(find.text('Apagar'));
    await t.pumpAndSettle();
    expect(f.sugestoes, isEmpty);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('#233: profissões — juntas, recusar com motivo e aprovar', (
    t,
  ) async {
    final f = Falso();
    final abertos = <Uri>[];
    abrirConsulta = (u) async => abertos.add(u);
    await entrar(t, f);
    await t.tap(find.text('Profissões'));
    await t.pumpAndSettle();
    expect(find.text('Afinador de piano'), findsOneWidget);
    expect(find.text('2 profissionais pediram'), findsOneWidget);
    await t.tap(find.text('Recusar'));
    await t.pumpAndSettle();
    final botao = find.widgetWithText(FilledButton, 'Recusar');
    expect(t.widget<FilledButton>(botao).onPressed, isNull);
    await t.tap(find.text('Cancelar'));
    await t.pumpAndSettle();
    expect(f.decisoesProfissao, isEmpty);
    await t.tap(find.text('Aprovar'));
    await t.pumpAndSettle();
    expect(f.decisoesProfissao, [('p1', 'aprovada', null)]);
    expect(abertos.single.toString(), contains('issues/new'));
    expect(abertos.single.toString(), isNot(contains('Bruno')));
    expect(find.text('Nenhuma profissão esperando.'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  group('#296: Retornos', () {
    Future<void> abrir(WidgetTester t, Falso f) async {
      await entrar(t, f);
      await t.tap(find.text('Retornos'));
      await t.pumpAndSettle();
      await t.tap(find.text('Ana P. × Luiza V.'));
      await t.pumpAndSettle();
    }

    Future<void> tocar(WidgetTester t, String texto) async {
      await t.ensureVisible(find.text(texto));
      await t.tap(find.text(texto));
      await t.pumpAndSettle();
    }

    testWidgets('provas, confirmação e decisão com a versão do caso', (
      t,
    ) async {
      final f = Falso();
      await abrir(t, f);
      expect(find.text('Trocar a tomada da cozinha'), findsOneWidget);
      expect(find.textContaining('A tomada solta faísca'), findsOneWidget);
      expect(find.text('Testei com a cliente'), findsOneWidget);
      expect(find.text('Pode ver a tomada?'), findsOneWidget);
      expect(find.text('planta.pdf'), findsOneWidget);
      expect(find.textContaining('Luiza V.: 1 falta em 90'), findsOneWidget);
      // Foto só com a data (retorno antigo) não vira quadro vazio.
      expect(find.text('Depois do retorno'), findsNothing);
      expect(find.text('Manter como está'), findsNothing);

      await tocar(t, 'Tem defeito');
      expect(f.decisoesRetorno, isEmpty);
      await tocar(t, 'Cancelar');
      expect(f.decisoesRetorno, isEmpty);
      await tocar(t, 'Tem defeito');
      await tocar(t, 'Confirmar');
      expect(f.decisoesRetorno.single, ('t1', 7, 'tem_defeito'));
      expect(find.text('Nenhum caso esperando.'), findsOneWidget);
    });

    testWidgets('RN-266: sem foto do problema não divide', (t) async {
      final f = Falso()..retornoSemFoto = true;
      await abrir(t, f);
      await tocar(t, 'Não dá para saber');
      expect(find.text('Confirmar'), findsNothing);
      expect(find.textContaining('Só existe com foto'), findsOneWidget);
    });

    testWidgets('RN-188: sem saldo não promete devolver', (t) async {
      final f = Falso()..retornoCobre = false;
      await abrir(t, f);
      expect(find.textContaining('voltam para'), findsNothing);
      expect(find.textContaining('o Tatu paga outro'), findsOneWidget);
    });

    testWidgets('RN-198: a revisão pode manter', (t) async {
      final f = Falso()..retornoRevisao = true;
      await abrir(t, f);
      expect(find.text('Profissional não respondeu'), findsOneWidget);
      expect(find.text('O aviso não chegou'), findsOneWidget);
      await tocar(t, 'Manter como está');
      await tocar(t, 'Confirmar');
      expect(f.decisoesRetorno.single.$3, 'manter');
    });

    testWidgets('RN-368: o caso mudou, avisa e mostra o novo', (t) async {
      final f = Falso()..retornoFalha = true;
      await abrir(t, f);
      await tocar(t, 'Não tem defeito');
      await tocar(t, 'Confirmar');
      expect(find.textContaining('A decisão não foi salva'), findsOneWidget);
      f.retornoFalha = false;
      await tocar(t, 'Não tem defeito');
      await tocar(t, 'Confirmar');
      expect(f.decisoesRetorno.single, ('t1', 8, 'sem_defeito'));
    });
  });

  testWidgets('#268: suporte não vê a aba Dashboard', (t) async {
    final f = Falso();
    await entrar(t, f);
    expect(find.text('Suporte'), findsOneWidget);
    expect(find.text('Dashboard'), findsNothing);
    expect(f.pedidosDashboard, isEmpty);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('#268: gestor vê os números e troca os filtros', (t) async {
    final f = Falso(gestor: true);
    await entrar(t, f);
    t.view.physicalSize = const Size(1440, 2600); // a página inteira
    await t.tap(find.text('Dashboard'));
    await t.pumpAndSettle();
    expect(f.pedidosDashboard, [('7d', false)]);
    expect(find.text('antes: 33'), findsOneWidget);
    expect(find.text('6 de 40 · antes: 24%'), findsOneWidget);
    expect(find.text('30 · 75%'), findsOneWidget); // aceitos
    expect(find.text('Encanador'), findsOneWidget);
    expect(find.text('Pinheiros'), findsOneWidget);
    expect(find.text('R\$ 5.123,50'), findsOneWidget);
    expect(find.text('Teste'), findsOneWidget); // pagamento simulado
    expect(find.text('4,8'), findsOneWidget);
    expect(find.text('1 h 15 min'), findsOneWidget);
    expect(find.text('260 de 300 · perto do limite'), findsOneWidget);
    expect(find.byTooltip('22/12 · 9 pedidos'), findsOneWidget);

    await t.tap(find.text('30 dias'));
    await t.pumpAndSettle();
    await t.tap(find.byType(Switch));
    await t.pumpAndSettle();
    expect(f.pedidosDashboard.skip(1), [('30d', false), ('30d', true)]);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('#268: sem dados mostra vazio; falha avisa', (t) async {
    final f = Falso(gestor: true)..dashboardVazio = true;
    await entrar(t, f);
    t.view.physicalSize = const Size(1000, 3200); // janela estreita
    await t.tap(find.text('Dashboard'));
    await t.pumpAndSettle();
    expect(find.text('Sem dados ainda.'), findsNWidgets(4));
    expect(find.text('Nenhum cancelado.'), findsOneWidget);
    expect(find.text('—'), findsWidgets);
    expect(find.textContaining('NaN'), findsNothing);

    f.dashboardFalha = true;
    await t.tap(find.text('Hoje'));
    await t.pumpAndSettle();
    expect(find.text('Não deu para carregar. Tente de novo.'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  test('#268: contas do Dashboard', () {
    expect(porcento(0, 0), '—');
    expect(porcento(1, 3), '33%');
    expect(reaisDeCentavos(null), '—');
    expect(reaisDeCentavos(123456705), 'R\$ 1.234.567,05');
    expect(duracao(0.4), '< 1 min');
    expect(duracao(120), '2 h');
  });
}
