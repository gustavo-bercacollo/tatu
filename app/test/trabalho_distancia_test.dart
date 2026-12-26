import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/anexos.dart';
import 'package:tatu/data/arquivos_seguros.dart';
import 'package:tatu/data/atendimento_profissional.dart';
import 'package:tatu/data/avaliacoes_servidor.dart';
import 'package:tatu/data/aviso_mensagem.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/conversas_profissional.dart';
import 'package:tatu/data/conversas_servidor.dart';
import 'package:tatu/data/duas_telas/ponte.dart';
import 'package:tatu/data/ganhos.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/regras_distancia.dart';
import 'package:tatu/data/trabalho_distancia.dart';
import 'package:tatu/features/cliente/mensagens/chat_page.dart';
import 'package:tatu/features/cliente/mensagens/entrega_distancia.dart';
import 'package:tatu/features/profissional/chamado/chat_profissional_page.dart';

/// O trabalho à distância vindo do servidor (RN-99 a RN-105): o que cada
/// lado vê e o que o app manda. As contas e os prazos são conferidos em
/// `supabase/tests/a_distancia.sql`.
class _Falso extends DistanciaNoServidor {
  final feitos = <String>[];
  Object? resposta;
  ErroLogin? erro;

  Object? _dar(String o) {
    feitos.add(o);
    if (erro case final e?) throw e;
    return resposta;
  }

  @override
  Future<Object?> enviar(EnvioDistancia e) async =>
      _dar('${e.previa ? 'previa' : 'entrega'} ${e.arquivo.nome} ${e.chave}');

  @override
  Future<Object?> responder(
    String pedido,
    String entrega,
    AcaoEntrega acao,
    String? texto,
  ) async => _dar('${acao.name} $entrega ${texto ?? ''}'.trim());

  @override
  Future<Object?> pedirSinalDeVolta(String pedido) async => _dar('sinal');
}

final _agora = DateTime(2026, 12, 26, 15);
String _h(int horas) =>
    _agora.add(Duration(hours: horas)).toUtc().toIso8601String();

Map<String, Object?> _entrega(int n, {int horas = -1}) => {
  'id': 'e$n',
  'tipo': 'entrega',
  'numero': n,
  'caminho': 'p1/logo$n.pdf',
  'nome': 'logo$n.pdf',
  'bytes': 2 * 1024 * 1024,
  'enviada_em': _h(horas),
};

Map<String, Object?> _previa({int horas = -2}) => {
  'id': 'pv',
  'tipo': 'previa',
  'caminho': 'p1/previa.jpg',
  'nome': 'previa.jpg',
  'bytes': 1000,
  'enviada_em': _h(horas),
  'expira_em': _h(horas + 24),
};

Map<String, Object?> _trabalho({
  String situacao = 'em_servico',
  int sinal = 7500,
  List<Object?> arquivos = const [],
  Map<String, Object?> mais = const {},
}) => {
  'situacao': situacao,
  'agora': _h(0),
  'prazo_em': _h(72),
  'servico_centavos': 25000,
  'sinal_centavos': sinal,
  'sinal_situacao': sinal > 0 ? 'guardado' : 'sem_sinal',
  'arquivos': arquivos,
  ...mais,
};

Map<String, Object?> _conversa(
  Map<String, Object?> trabalho, {
  required bool cliente,
}) => {
  'id': 'c1',
  'sou_cliente': cliente,
  'cliente': 'Ana',
  'cliente_genero': 'mulher',
  'profissional': 'Marina Reis',
  'profissional_genero': 'mulher',
  'pedido': {
    'id': 'p1',
    'profissao': 'Designer gráfico',
    'descricao': 'Logo da padaria',
    'modo': 'distancia',
    'situacao': trabalho['situacao'],
    'valor_centavos': 25000,
    'distancia': trabalho,
  },
  'mensagens': [
    {'texto': 'Oi, Ana!', 'minha': !cliente, 'criada_em': _h(-48)},
    {'texto': 'Quero algo colorido.', 'minha': cliente, 'criada_em': _h(-47)},
  ],
  'nao_lidas': 0,
};

void main() {
  late _Falso falso;

  setUpAll(() async {
    final f = FontLoader('Inter');
    for (final p in ['400', '500', '600', '700']) {
      f.addFont(rootBundle.load('assets/fonts/Inter-$p.ttf'));
    }
    await f.load();
  });

  setUp(() {
    falso = _Falso();
    distanciaNoServidor = falso;
    ponte = PonteMemoria();
    seletorEntrega = SeletorArquivoMock(
      ArquivoEnviado('final.pdf', mb: 3, bytes: Uint8List(4)),
    );
    conversas.limpar();
    conversasProfissional.limpar();
    atendimentoProfissional.restaurar();
    pedidos.limpar();
  });
  tearDown(() {
    ponte = null;
    distanciaNoServidor = const DistanciaNoServidor();
    avisoMensagem.fechar();
    conversas.limpar();
    conversasProfissional.limpar();
    atendimentoProfissional.restaurar();
    pedidos.limpar();
  });

  void chegou(Map<String, Object?> t, {required bool cliente}) =>
      aplicarConversas([_conversa(t, cliente: cliente)]);

  Future<void> abrir(
    WidgetTester t,
    Map<String, Object?> trabalho, {
    required bool cliente,
  }) async {
    t.view.physicalSize = const Size(393, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    chegou(trabalho, cliente: cliente);
    final Widget tela;
    if (cliente) {
      tela = ChatPage(conversa: conversas.conversas.single);
    } else {
      final c = conversasProfissional.conversas.single;
      tela = ChatProfissionalPage(chamado: c.chamado, servidor: c);
    }
    await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: tela));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
  }

  Future<void> passar(WidgetTester t) async {
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
  }

  void noDia(String nome, Future<void> Function(WidgetTester) corpo) =>
      testWidgets(nome, (t) => withClock(Clock.fixed(_agora), () => corpo(t)));

  test('RN-102: o sinal nunca passa de 30%', () {
    expect(RegrasDistancia.sinalDe(250), 75);
    expect(RegrasDistancia.sinalDe(255), 76); // 76,50
    expect(RegrasDistancia.sinalDe(99), 29); // 29,70
  });

  test('uma leitura atrasada não desfaz o que já chegou', () {
    withClock(Clock.fixed(_agora), () {
      final novo = _trabalho(
        situacao: 'aguardando_confirmacao',
        arquivos: [_entrega(1)],
      );
      trabalhosDistancia
        ..receber('p1', novo, souCliente: true)
        ..receber('p1', _trabalho(), souCliente: true);
      final t = trabalhosDistancia.doPedido('p1')!;
      expect(t.entregas, hasLength(1));
      expect(t.esperaCliente, isTrue);
      expect(t.restante, 175);
    });
  });

  group('cliente', () {
    noDia('aprova: só muda depois que o servidor confirma', (t) async {
      await abrir(
        t,
        _trabalho(situacao: 'aguardando_confirmacao', arquivos: [_entrega(1)]),
        cliente: true,
      );
      expect(find.text('logo1.pdf'), findsOneWidget);
      expect(find.textContaining('Toque para abrir'), findsOneWidget);
      falso.erro = const ErroLogin('Sem internet.');
      await t.tap(find.text('Aprovar'));
      await passar(t);
      expect(find.text('Sem internet.'), findsOneWidget);
      expect(find.text('Você aprovou a entrega'), findsNothing);
      falso
        ..erro = null
        ..resposta = _trabalho(situacao: 'concluido', arquivos: [_entrega(1)]);
      await t.tap(find.text('Aprovar'));
      await passar(t);
      expect(falso.feitos, ['aprovar e1', 'aprovar e1']);
      expect(find.text('Você aprovou a entrega'), findsOneWidget);
      // O arquivo continua lá para abrir.
      expect(find.text('logo1.pdf'), findsOneWidget);
      expect(pedidos.andamentos, isEmpty);
    });

    noDia('pede ajuste na 1ª e reembolso na 2ª', (t) async {
      await abrir(
        t,
        _trabalho(situacao: 'aguardando_confirmacao', arquivos: [_entrega(1)]),
        cliente: true,
      );
      expect(find.text('Reembolso'), findsNothing);
      await t.tap(find.text('Pedir ajuste'));
      await passar(t);
      await t.enterText(find.byType(TextField).last, 'Letras maiores');
      await t.pump();
      falso.resposta = _trabalho(
        arquivos: [_entrega(1)],
        mais: {'ajuste': 'Letras maiores'},
      );
      await t.tap(find.byType(FilledButton).last);
      await passar(t);
      expect(falso.feitos, ['ajuste e1 Letras maiores']);
      expect(find.text('Você pediu um ajuste'), findsOneWidget);
      expect(find.text('Aprovar'), findsNothing);

      chegou(
        _trabalho(
          situacao: 'aguardando_confirmacao',
          arquivos: [_entrega(1), _entrega(2, horas: 0)],
          mais: {'ajuste': 'Letras maiores'},
        ),
        cliente: true,
      );
      await passar(t);
      expect(find.text('Aprovar'), findsOneWidget);
      expect(find.text('Reembolso'), findsOneWidget);
    });

    noDia('prazo sem entrega: espera ou pede o sinal de volta', (t) async {
      await abrir(t, _trabalho(mais: {'prazo_em': _h(-1)}), cliente: true);
      falso.resposta = _trabalho(
        mais: {'prazo_em': _h(-1), 'em_analise_desde': _h(0)},
      );
      await t.tap(find.text('Pedir sinal de volta'));
      await passar(t);
      expect(falso.feitos, ['sinal']);
      expect(find.text('Sinal de volta em análise'), findsOneWidget);
      expect(find.text('Pedir sinal de volta'), findsNothing);
    });

    noDia('sem sinal, o botão encerra o pedido', (t) async {
      await abrir(
        t,
        _trabalho(sinal: 0, mais: {'prazo_em': _h(-1)}),
        cliente: true,
      );
      expect(find.text('Encerrar pedido'), findsOneWidget);
      expect(find.textContaining(r'R$ 0'), findsNothing);
      await t.tap(find.text('Esperar mais'));
      await passar(t);
      expect(find.text('Encerrar pedido'), findsNothing);
      expect(falso.feitos, isEmpty);
    });

    noDia('prévia vale 24 h e depois não abre', (t) async {
      await abrir(t, _trabalho(arquivos: [_previa()]), cliente: true);
      expect(find.text('Só para ver · expira em 22h'), findsOneWidget);
      await t.tap(find.text('Prévia protegida'));
      await passar(t);
      expect(find.byType(PreviaProtegidaPage), findsOneWidget);
      // Sem conseguir baixar, avisa; nunca mostra uma arte inventada.
      expect(find.text('Não deu para abrir. Tentar de novo'), findsOneWidget);
      expect(find.text('Doces'), findsNothing);
    });

    noDia('a decisão do suporte aparece na conversa', (t) async {
      await abrir(
        t,
        _trabalho(
          situacao: 'concluido',
          arquivos: [_entrega(1), _entrega(2)],
          mais: {'decisao': 'parte', 'devolvido_centavos': 10000},
        ),
        cliente: true,
      );
      expect(find.textContaining('O suporte decidiu'), findsOneWidget);
      expect(find.text('Você aprovou a entrega'), findsNothing);
    });
  });

  group('profissional', () {
    Future<void> mandarEntrega(WidgetTester t) async {
      atendimentoProfissional.mudouTrabalho();
      await t.tap(find.text('Enviar entrega 2'));
      await passar(t);
    }

    Map<String, Object?> comAjuste() =>
        _trabalho(arquivos: [_entrega(1)], mais: {'ajuste': 'Letras maiores'});

    noDia('entrega: confirma, falha, tenta de novo com a mesma chave', (
      t,
    ) async {
      await abrir(t, comAjuste(), cliente: false);
      expect(find.text('Ana pediu um ajuste'), findsOneWidget);
      await mandarEntrega(t);
      expect(find.text('Enviar a entrega 2 de 2?'), findsOneWidget);
      expect(falso.feitos, isEmpty);
      falso.erro = const ErroLogin('Sem internet.');
      await t.tap(find.widgetWithText(FilledButton, 'Enviar entrega'));
      await passar(t);
      expect(find.text('Não foi enviado'), findsOneWidget);
      falso
        ..erro = null
        ..resposta = _trabalho(
          situacao: 'aguardando_confirmacao',
          arquivos: [_entrega(1), _entrega(2)],
          mais: {'ajuste': 'Letras maiores'},
        );
      await t.tap(find.text('Tentar de novo'));
      await passar(t);
      expect(falso.feitos, hasLength(2));
      expect(falso.feitos.toSet(), hasLength(1));
      expect(find.text('Não foi enviado'), findsNothing);
      expect(find.text('logo2.pdf'), findsOneWidget);
      expect(find.textContaining('aguardando a Ana aprovar'), findsOneWidget);
      expect(find.text('Enviar entrega 2'), findsNothing);
    });

    noDia('programa e arquivo grande não saem do celular', (t) async {
      await abrir(t, comAjuste(), cliente: false);
      seletorEntrega = SeletorArquivoMock(
        ArquivoEnviado('app.zip', mb: 3, bytes: Uint8List(4)),
      );
      await mandarEntrega(t);
      expect(
        find.text('Por enquanto vão foto, vídeo, PDF e Office.'),
        findsOneWidget,
      );
      seletorEntrega = SeletorArquivoMock(
        ArquivoEnviado('grande.pdf', mb: 51, bytes: Uint8List(4)),
      );
      await mandarEntrega(t);
      expect(find.text('Arquivo grande demais (até 50 MB).'), findsOneWidget);
      expect(falso.feitos, isEmpty);
    });

    noDia('RN-103: o lembrete aparece no topo uma vez só', (t) async {
      chegou(_trabalho(), cliente: false);
      final avisos = <String?>[];
      void ouvir() => avisos.add(avisoMensagem.atual?.titulo);
      avisoMensagem.addListener(ouvir);
      addTearDown(() => avisoMensagem.removeListener(ouvir));
      final lembrado = _trabalho(
        mais: {
          'lembrete': {
            'em': _h(0),
            'titulo': 'Dê notícias para a Ana',
            'texto': 'Mande uma mensagem ou uma prévia em até 4 horas.',
          },
        },
      );
      chegou(lembrado, cliente: false);
      chegou(lembrado, cliente: false);
      expect(avisos.whereType<String>(), ['Dê notícias para a Ana']);
      await t.pump(const Duration(seconds: 10));
    });

    noDia('aprovado: o atendimento sai do Início', (t) async {
      chegou(
        _trabalho(situacao: 'aguardando_confirmacao', arquivos: [_entrega(1)]),
        cliente: false,
      );
      // O app só retoma sozinho uma vez por abertura.
      atendimentoProfissional
        ..aceitar(conversasProfissional.conversas.single.chamado)
        ..etapaDoServidor('em_servico');
      expect(atendimentoProfissional.ativo, isTrue);
      expect(atendimentoProfissional.podeEntregar, isFalse);
      chegou(
        _trabalho(situacao: 'concluido', arquivos: [_entrega(1)]),
        cliente: false,
      );
      expect(atendimentoProfissional.ativo, isFalse);
      await t.pump(const Duration(seconds: 10));
    });
  });

  group('Ganhos', () {
    Map<String, Object?> servico(Map<String, Object?> mais) => {
      'id': 'p1',
      'cliente': 'Ana',
      'genero': 'mulher',
      'profissao': 'Designer gráfico',
      'servico_centavos': 25000,
      'criado_em': _h(-50),
      ...mais,
    };

    test('RN-103: o sinal que ficou entra com a taxa normal', () {
      final s = servicoFeitoDoServidor(
        servico({
          'situacao': 'cancelado',
          'cancelado_por': 'cliente',
          'cancelado_em': _h(-1),
          'sinal_pago_centavos': 7500,
        }),
        _agora,
      );
      expect(s.soSinal, isTrue);
      expect(s.situacao, SituacaoGanho.pago);
      expect(s.servicos, 75);
      expect(s.taxa, closeTo(7.5, 0.001));
      expect(s.valor, closeTo(67.5, 0.001));
    });

    test('o sinal que voltou não entra e não tem taxa', () {
      final s = servicoFeitoDoServidor(
        servico({
          'situacao': 'cancelado',
          'cancelado_por': 'cliente',
          'cancelado_em': _h(-1),
          'sinal_pago_centavos': 0,
        }),
        _agora,
      );
      expect(s.situacao, SituacaoGanho.cancelado);
      expect(s.valor, 0);
      expect(s.taxa, 0);
    });

    test('RN-104: o que o suporte devolveu sai dos dois lados', () {
      final s = servicoFeitoDoServidor(
        servico({
          'situacao': 'concluido',
          'concluido_em': _h(-1),
          'devolvido_centavos': 10000,
        }),
        _agora,
      );
      expect(s.servicos, 150);
      expect(s.valor, closeTo(135, 0.001));
      final p = pedidoConcluidoDoServidor({
        'id': 'p1',
        'profissional': 'Marina Reis',
        'genero': 'mulher',
        'profissao': 'Designer gráfico',
        'modo': 'distancia',
        'servico_centavos': 25000,
        'criado_em': _h(-50),
        'concluido_em': _h(-1),
        'devolvido_centavos': 10000,
        'entregas': [_entrega(1)],
      });
      expect(p.valor, contains('150'));
      expect(p.devolvido, 100);
      expect(p.entregas.single.nome, 'logo1.pdf');
    });
  });
}
