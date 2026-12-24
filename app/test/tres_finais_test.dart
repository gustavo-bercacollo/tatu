import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/localizacao.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/atendimento_profissional.dart';
import 'package:tatu/data/avaliacoes_servidor.dart';
import 'package:tatu/data/servico_profissional.dart';
import 'package:tatu/data/aviso_mensagem.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/duas_telas/lado_cliente.dart';
import 'package:tatu/data/duas_telas/ponte.dart';
import 'package:tatu/data/fim_atendimento.dart';
import 'package:tatu/data/ganhos.dart';
import 'package:tatu/data/guardado/fila_acoes.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/navegacao.dart';
import 'package:tatu/data/pedido_servidor.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/prazos.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/features/cliente/atividade/pedido_andamento_page.dart';
import 'package:tatu/features/cliente/atividade/pedido_concluido_page.dart';
import 'package:tatu/features/profissional/atividade/detalhes_chamado_page.dart';
import 'package:tatu/features/profissional/servico/andamento_page.dart';

/// #335: "só a visita", "não apareceu" e "longe do endereço" passam pelo
/// servidor, e o cliente vê o que aconteceu com o valor certo.
class _Servidor implements Login {
  final chamadas = <(String, Map<String, Object?>)>[];
  final respostas = <String, Object?>{};

  @override
  bool get ativo => true;

  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async {
    chamadas.add((nome, dados));
    final r = respostas[nome];
    if (r is ErroLogin) throw r;
    return r;
  }

  int quantas(String nome) => chamadas.where((c) => c.$1 == nome).length;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Future<void> _abrir(WidgetTester t, Widget tela) async {
  t.view.physicalSize = const Size(1179, 2556); // 393×852
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: tela));
  await t.pump();
}

/// Abre [tela] por cima de um começo, para ver se ela fecha.
Future<void> _porCima(WidgetTester t, Widget tela) async {
  await _abrir(t, const Scaffold(body: Text('começo')));
  t
      .state<NavigatorState>(find.byType(Navigator))
      .push(MaterialPageRoute<void>(builder: (_) => tela));
  await t.pump();
  await t.pump(const Duration(seconds: 1));
}

void main() {
  setUpAll(() async {
    final f = FontLoader('Inter');
    for (final p in ['400', '500', '600', '700']) {
      f.addFont(rootBundle.load('assets/fonts/Inter-$p.ttf'));
    }
    await f.load();
  });

  setUp(() {
    Prazos.aceleracao = 1;
    navegacao
      ..restaurar()
      ..ativarLocalizacao();
    conversas.restaurar();
    pedidos.restaurar();
    ladoCliente.restaurar();
    profissional.restaurar();
    atendimentoProfissional.encerrar();
    avisoMensagem.fechar();
  });
  tearDown(() {
    Prazos.aceleracao = 20;
    encerrarNoServidor = null;
    filaAcoes.esquecer();
    atendimentoProfissional.encerrar();
    avisoMensagem.fechar();
    pedidos.restaurar();
  });

  group('ponte', () {
    late Login original;
    late _Servidor servidor;
    late PonteServidor p;
    late List<Recado> recebidos;
    final intervalo = PonteServidor.intervaloPosicao;

    Map<String, Object?> conversa(String situacao, [Map? fim]) => {
      'situacao': situacao,
      'mensagens': [],
      'propostas': [],
      'cancelamento': ?fim,
    };
    Future<void> passar() =>
        Future<void>.delayed(const Duration(milliseconds: 60));

    setUp(() {
      original = login;
      login = servidor = _Servidor();
      PonteServidor.intervaloCliente = const Duration(milliseconds: 10);
      PonteServidor.intervaloProfissional = const Duration(milliseconds: 10);
      PonteServidor.intervaloPosicao = const Duration(milliseconds: 20);
      p = PonteServidor(ouvirProfissional: false);
      recebidos = [];
      p.recados.listen(recebidos.add);
    });
    tearDown(() {
      p.fechar();
      login = original;
      pedidoEmConversa = null;
      PonteServidor.intervaloPosicao = intervalo;
    });

    test('encerra no servidor e devolve o cobrado', () async {
      pedidoEmConversa = 'ped1';
      servidor.respostas['encerrar_so_visita'] = {'centavos': 5000};
      expect(await encerrarNoServidor!(FimAtendimento.soVisita), 50);
      servidor.respostas['cliente_nao_apareceu'] = {'centavos': 1300};
      expect(await encerrarNoServidor!(FimAtendimento.naoApareceu), 13);
      expect(
        servidor.chamadas.firstWhere((c) => c.$1 == 'cliente_nao_apareceu').$2,
        {'p_pedido': 'ped1'},
      );
    });

    test('sem internet, vai para a fila e sai depois', () async {
      pedidoEmConversa = 'ped1';
      servidor.respostas['encerrar_so_visita'] = const ErroSemConexao();
      expect(await encerrarNoServidor!(FimAtendimento.soVisita), isNull);
      expect(filaAcoes.tem(FilaAcoes.encerrar('ped1')), isTrue);
      await passar();
      servidor.respostas['encerrar_so_visita'] = {'centavos': 5000};
      expect(await filaAcoes.tentar(), isTrue);
      expect(filaAcoes.vazia, isTrue);
    });

    test('recusa do servidor não encerra nem vai para a fila', () async {
      pedidoEmConversa = 'ped1';
      servidor.respostas['cliente_nao_apareceu'] = ErroLogin(
        mensagensDoServidor['espera_nao_acabou']!,
      );
      await expectLater(
        encerrarNoServidor!(FimAtendimento.naoApareceu),
        throwsA(isA<ErroLogin>()),
      );
      expect(filaAcoes.vazia, isTrue);
    });

    test('na porta, manda a posição e o servidor conta a espera', () async {
      final pegar = pegarPosicao;
      pegarPosicao = () async => const Posicao(-23.5, -46.6);
      addTearDown(() => pegarPosicao = pegar);
      atendimentoProfissional.aceitar(chamadoExemplo);
      servidor.respostas['meu_aceite'] = 'escolheu';
      servidor.respostas['conversa_do_pedido'] = conversa('chegou');
      servidor.respostas['esperar_no_endereco'] = {'espera': 90, 'longe': 30};
      p.enviar({'tipo': 'aceito', 'id': 'ped1'});
      await passar();
      await passar();
      final e = atendimentoProfissional.espera!;
      expect(e.contada, const Duration(seconds: 90));
      expect(e.longeHa, const Duration(seconds: 30));
      expect(atendimentoProfissional.longeDoEndereco, isTrue);
      // A posição da espera não vai para o cliente.
      expect(servidor.quantas('enviar_posicao_atendimento'), 0);

      // O servidor encerrou por distância.
      servidor.respostas['conversa_do_pedido'] = conversa('cancelado', {
        'por': 'profissional',
        'em': '2026-12-24T10:00:00Z',
        'encerramento': 'longe',
      });
      servidor.respostas['esperar_no_endereco'] = {'acabou': true};
      await passar();
      await passar();
      expect(atendimentoProfissional.ativo, isFalse);
      final antes = servidor.quantas('esperar_no_endereco');
      await passar();
      expect(servidor.quantas('esperar_no_endereco'), antes);
    });
  });

  group('cliente', () {
    late Ponte servidor;
    late Conversa c;

    void encerrar(String fim, {double cobrado = 0, double? km}) =>
        servidor.enviar({
          'tipo': 'encerrado',
          'fim': fim,
          'cobrado': cobrado,
          'km': km,
        });

    setUp(() {
      final (a, b) = PonteMemoria.par();
      servidor = a;
      ladoCliente.ligar(b);
      c = conversas.conversas.firstWhere((c) => c.nome == 'Luiza Souza');
      ladoCliente.comecou(c);
    });

    testWidgets('só a visita: aviso no topo e o pedido com o valor certo', (
      t,
    ) async {
      await _abrir(t, const PedidoAndamentoPage());
      encerrar('so_visita', cobrado: 50);
      // Aparece também com a tela do pedido aberta, e toca para o pedido.
      final aviso = avisoMensagem.atual!;
      expect(
        aviso.texto,
        r'A Luiza encerrou o atendimento. Você paga só a visita: R$ 50.',
      );
      expect(aviso.abreEncerrado, isTrue);
      expect(aviso.jaNaTela!(), isFalse);
      expect(c.cancelamento?.cobrado, 50);
      expect(c.cancelamento?.porVoce, isFalse);
      expect(pedidos.doProfissional('Luiza Souza'), isNull);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.byType(PedidoCanceladoDetalhePage), findsOneWidget);
      expect(find.text('Visita'), findsOneWidget);
      expect(find.text(r'R$ 50,00'), findsNWidgets(2)); // visita e total
      expect(find.text('Preciso de ajuda com este pedido'), findsOneWidget);
    });

    test('não apareceu: só o deslocamento, com o km do servidor', () {
      encerrar('nao_apareceu', cobrado: 13, km: 8);
      expect(
        avisoMensagem.atual!.texto,
        r'Você não estava no local. Você paga só o deslocamento: R$ 13.',
      );
      expect(pedidos.ausente?.km, 8);
      expect(c.cancelamento?.cobrado, 13);
    });

    test('longe: imprevisto, nada cobrado', () {
      encerrar('longe');
      expect(
        avisoMensagem.atual!.texto,
        'Teve um imprevisto. Nada foi cobrado',
      );
      expect(pedidos.imprevisto, isNotNull);
      expect(c.cancelamento?.cobrado, 0);
    });

    testWidgets('no app de verdade a espera não encerra sozinha', (t) async {
      PedidosRepo.encerraAusente = false;
      addTearDown(() => PedidosRepo.encerraAusente = true);
      PedidosRepo.demoCodigo = false;
      addTearDown(() => PedidosRepo.demoCodigo = true);
      pedidos.chegou();
      await t.pump(const Duration(hours: 1));
      expect(pedidos.ausente, isNull);
      expect(pedidos.andamento, isNotNull);
    });
  });

  group('profissional', () {
    Future<void> tocarSoVisita(WidgetTester t) async {
      final link = find.text('Encerrar e cobrar só a visita');
      await t.ensureVisible(link);
      await t.tap(link);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      await t.tap(find.textContaining(r'Encerrar e cobrar R$'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
    }

    testWidgets('só a visita: fecha e mostra o valor do servidor', (t) async {
      final pedidos = <FimAtendimento>[];
      encerrarNoServidor = (f) async {
        pedidos.add(f);
        return 45;
      };
      await _porCima(t, EmAndamentoPage(inicio: DateTime.now()));
      await tocarSoVisita(t);
      expect(pedidos, [FimAtendimento.soVisita]);
      expect(find.byType(EmAndamentoPage), findsNothing);
      expect(find.textContaining(r'R$ 45,00'), findsOneWidget);
      expect(profissional.visitas.last, isTrue);
      await t.pump(const Duration(seconds: 6));
      await t.pumpAndSettle();
    });

    testWidgets('servidor recusou: continua no atendimento', (t) async {
      encerrarNoServidor = (_) async =>
          throw const ErroLogin('Este valor não tem visita para cobrar.');
      await _porCima(t, EmAndamentoPage(inicio: DateTime.now()));
      final antes = profissional.visitas.length;
      await tocarSoVisita(t);
      expect(find.byType(EmAndamentoPage), findsOneWidget);
      expect(find.text('Não deu para encerrar'), findsOneWidget);
      expect(find.text('Visita cobrada'), findsNothing);
      expect(profissional.visitas, hasLength(antes));
      await t.pump(const Duration(seconds: 6));
      await t.pumpAndSettle();
    });

    testWidgets('sem internet: fecha sem dizer que cobrou', (t) async {
      encerrarNoServidor = (_) async => null;
      await _porCima(t, EmAndamentoPage(inicio: DateTime.now()));
      await tocarSoVisita(t);
      expect(find.byType(EmAndamentoPage), findsNothing);
      expect(find.text('Visita cobrada'), findsNothing);
      await t.pumpAndSettle();
    });

    testWidgets('a tela da espera segue o tempo do servidor', (t) async {
      atendimentoProfissional.aceitar(chamadoExemplo);
      await _porCima(t, const ACaminhoPage(chegou: true));
      await t.tap(find.text('A Ana não está? Ver tempo de espera'));
      await t.pump();
      atendimentoProfissional.esperaDoServidor(
        contada: const Duration(minutes: 4),
      );
      await t.pump();
      expect(find.text('6:00'), findsOneWidget);
      atendimentoProfissional.esperaDoServidor(
        contada: const Duration(minutes: 4),
        longeHa: const Duration(minutes: 1),
      );
      await t.pump();
      expect(find.text('Volte em 4:00'), findsOneWidget);
      // Quem encerra é o servidor, não o relógio da tela.
      await t.pump(const Duration(minutes: 6));
      expect(find.byType(ACaminhoPage), findsOneWidget);
      expect(profissional.abandonos, isEmpty);
      atendimentoProfissional.encerradoPorDistancia();
      await t.pump();
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.byType(ACaminhoPage), findsNothing);
      expect(find.text('Atendimento encerrado'), findsOneWidget);
      expect(profissional.abandonos, hasLength(1));
      await t.pump(const Duration(seconds: 6));
      await t.pumpAndSettle();
    });
  });

  group('histórico', () {
    Map<String, Object?> item(String? fim, {int desl = 0, int visita = 0}) => {
      'id': 'ped1',
      'profissao': 'Encanador',
      'profissional': 'Luiza Souza',
      'cliente': 'Ana',
      'genero': 'mulher',
      'situacao': 'cancelado',
      'cancelado': true,
      'cancelado_por': 'profissional',
      'cancelado_em': '2026-12-24T10:00:00Z',
      'criado_em': '2026-12-24T09:00:00Z',
      'encerramento': fim,
      'deslocamento_centavos': desl,
      'visita_cobrada_centavos': visita,
      'visita_centavos': 5000,
      'servico_centavos': 13000,
    };

    test('cliente: valor cobrado e quem encerrou', () {
      final v = pedidoConcluidoDoServidor(item('so_visita', visita: 5000));
      expect(v.cobrado, isTrue);
      expect(v.totalCobrado, r'R$ 50,00');
      expect(v.descricaoCobrada, 'Visita · pedido cancelado');
      expect(v.etapas.last.texto, 'A Luiza encerrou · só a visita');
      final a = pedidoConcluidoDoServidor(item('nao_apareceu', desl: 1300));
      expect(a.totalCobrado, r'R$ 13,00');
      expect(a.etapas.last.texto, 'Você não estava no local');
      // Antes dizia "Você cancelou" mesmo quando foi o profissional.
      final p = pedidoConcluidoDoServidor(item(null));
      expect(p.cobrado, isFalse);
      expect(p.etapas.last.texto, 'A Luiza cancelou');
    });

    testWidgets('profissional: recebe a visita menos a taxa', (t) async {
      final s = servicoFeitoDoServidor(
        item('so_visita', visita: 5000),
        DateTime(2026, 12, 24, 12),
      );
      expect(s.situacao, SituacaoGanho.pago);
      expect(s.recebido, 45);
      expect(s.taxa, 5);
      final n = servicoFeitoDoServidor(
        item('nao_apareceu', desl: 1300),
        DateTime(2026, 12, 24, 12),
      );
      expect(n.recebido, 13);
      expect(n.taxa, 0);
      expect(n.canceladoPorMim, isFalse);
      await _abrir(t, DetalhesChamadoPage(servico: s));
      expect(find.text('Visita'), findsOneWidget);
      expect(find.text('Avaliar cliente'), findsNothing);
      expect(find.text(r'R$ 45,00'), findsOneWidget);
    });
  });
}
