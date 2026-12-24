import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/atendimento_profissional.dart';
import 'package:tatu/core/som/som_mensagem.dart';
import 'package:tatu/data/aviso_mensagem.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/conversas_profissional.dart';
import 'package:tatu/data/duas_telas/ponte.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/navegacao.dart';
import 'package:tatu/data/novo_valor.dart';
import 'package:tatu/data/pagamento.dart';
import 'package:tatu/data/pagamentos.dart';
import 'package:tatu/data/pedido_servidor.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/data/servico_profissional.dart';
import 'package:tatu/features/cliente/atividade/servico_em_andamento.dart';
import 'package:tatu/features/cliente/mensagens/chat_page.dart';
import 'package:tatu/features/profissional/chamado/chat_profissional_page.dart';
import 'package:tatu/features/profissional/servico/andamento_page.dart';

/// #417 · RN-32, RN-223, RN-229, RN-240: novo valor no meio do serviço.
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

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Future<void> _abrir(WidgetTester t, Widget tela) async {
  t.view.physicalSize = const Size(1179, 2556); // 393×852
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: tela));
  await t.pumpAndSettle();
}

NovoValor _novo(
  String id,
  double servico, {
  SituacaoNovoValor situacao = SituacaoNovoValor.pendente,
}) => NovoValor(
  id: id,
  visita: 40,
  servico: servico,
  valeAte: clock.now().add(const Duration(minutes: 30)),
  situacao: situacao,
);

void main() {
  setUpAll(() async {
    final f = FontLoader('Inter');
    for (final p in ['400', '500', '600', '700']) {
      f.addFont(rootBundle.load('assets/fonts/Inter-$p.ttf'));
    }
    await f.load();
  });

  setUp(() {
    SomMensagem.tocar = () {};
    navegacao.restaurar();
    conversas.restaurar();
    pagamentos.restaurar();
    pedidos.restaurar();
    conversasProfissional.restaurar();
    profissional.demo();
    atendimentoProfissional.restaurar();
    avisoMensagem.fechar();
    pedidoEmConversa = null;
  });
  tearDown(() {
    enviarNovoValorNoServidor = null;
    responderNovoValorNoServidor = null;
    atendimentoProfissional.restaurar();
    avisoMensagem.fechar();
    pedidos.restaurar();
  });

  group('profissional', () {
    late ServicoAceito servico;
    final a = atendimentoProfissional;

    setUp(() {
      final c = conversasProfissional.emAndamento.first;
      servico = ServicoAceito(
        cliente: c.chamado.cliente,
        notaCliente: 4.9,
        rua: 'Rua A, 10',
        referencia: '',
        descricao: c.chamado.resumo,
        valor: 190,
        visita: 40,
        distanciaKm: 1,
        minutos: 5,
        feminino: true,
        bairro: 'Centro',
      );
      a
        ..aceitar(c.chamado)
        ..irAteCliente(servico)
        ..iniciar(DateTime.now());
    });

    Future<void> abrirServico(WidgetTester t) =>
        _abrir(t, EmAndamentoPage(servico: servico, inicio: DateTime.now()));

    Future<void> digitar(WidgetTester t, String valor) async {
      await t.tap(find.text('Precisa mudar o valor?'));
      await t.pumpAndSettle();
      expect(find.text('Novo valor'), findsOneWidget);
      await t.enterText(find.byType(TextField), valor);
      await t.pump();
    }

    bool podeEnviar(WidgetTester t) =>
        t
            .widget<FilledButton>(
              find.widgetWithText(
                FilledButton,
                'Enviar para ${servico.primeiroNome}',
              ),
            )
            .onPressed !=
        null;

    testWidgets('manda, espera e o confirmado vale na conclusão', (t) async {
      await abrirServico(t);
      // Tem que ser maior que o combinado (R$ 150 de serviço).
      await digitar(t, '150');
      expect(podeEnviar(t), isFalse);
      await t.enterText(find.byType(TextField), '210');
      await t.pump();
      expect(find.text(r'R$ 250,00'), findsOneWidget); // total com a visita
      await t.tap(find.text('Enviar para ${servico.primeiroNome}'));
      await t.pumpAndSettle();

      expect(find.text(r'Novo valor: R$ 250,00'), findsOneWidget);
      expect(find.textContaining('Aguardando a'), findsOneWidget);
      // Até confirmar, vale o combinado.
      expect(find.textContaining(r'· R$ 190,00'), findsOneWidget);
      expect(
        find.textContaining(r'Se concluir agora, vale R$ 190,00'),
        findsOneWidget,
      );
      expect(a.podeEnviarNovoValor, isFalse);

      final n = a.novoValorPendente!;
      a.receberNovoValor(
        NovoValor(
          id: n.id,
          visita: n.visita,
          servico: n.servico,
          valeAte: n.valeAte,
          situacao: SituacaoNovoValor.confirmada,
        ),
      );
      await t.pumpAndSettle();
      expect(find.textContaining(r'· R$ 250,00'), findsOneWidget);
      expect(a.servico!.valor, 250);
      // Reabrir pela Atividade com o serviço antigo dá o valor novo.
      expect(a.comNovoValor(servico).valor, 250);
      expect(find.textContaining('confirmou'), findsOneWidget);
    });

    testWidgets('recusado: vale o combinado; no 2º, para e diz por quê', (
      t,
    ) async {
      await abrirServico(t);
      a.receberNovoValor(_novo('n1', 210));
      a.receberNovoValor(
        _novo('n1', 210, situacao: SituacaoNovoValor.recusada),
      );
      await t.pumpAndSettle();
      expect(
        find.textContaining(r'recusou R$ 250,00. Vale o combinado'),
        findsOneWidget,
      );
      expect(a.servico!.valor, 190);
      a.receberNovoValor(
        _novo('n2', 200, situacao: SituacaoNovoValor.recusada),
      );
      await t.pumpAndSettle();
      expect(find.textContaining('recusou 2 valores'), findsOneWidget);
      // Desativado: abre a conversa, não a folha.
      await t.tap(find.text('Precisa mudar o valor?'));
      await t.pumpAndSettle();
      expect(find.byType(ChatProfissionalPage), findsOneWidget);
      expect(find.text('Recusado. Vale o combinado'), findsNWidgets(2));
    });

    testWidgets('venceu sem resposta: libera outro', (t) async {
      await abrirServico(t);
      a.receberNovoValor(_novo('n1', 210));
      await t.pumpAndSettle();
      expect(find.textContaining('Aguardando a'), findsOneWidget);
      await t.pump(const Duration(minutes: 31));
      await t.pumpAndSettle();
      expect(find.textContaining('venceu sem resposta'), findsOneWidget);
      expect(a.podeEnviarNovoValor, isTrue);
    });

    testWidgets('o servidor recusou: avisa e nada muda', (t) async {
      enviarNovoValorNoServidor = (_) async =>
          throw ErroLogin(mensagensDoServidor['novo_valor_pendente']!);
      await abrirServico(t);
      await digitar(t, '210');
      await t.tap(find.text('Enviar para ${servico.primeiroNome}'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('O valor não foi enviado'), findsOneWidget);
      expect(a.novosValores, isEmpty);
      await t.pump(const Duration(seconds: 10));
      await t.pumpAndSettle();
    });
  });

  group('cliente', () {
    late Conversa c;

    setUp(() {
      c = conversas.conversas.firstWhere((c) => c.nome == 'Luiza Souza');
      c.valor = ValorProposta(
        visita: 40,
        servico: 150,
        situacao: SituacaoValor.confirmado,
      )..pagamento = PagamentoValor(situacao: SituacaoPagamento.garantido);
      pedidos.aceitar(
        PedidoAndamento(
          servico: 'Encanador',
          profissao: 'Encanadora',
          profissional: c.nome,
          mulher: true,
          nota: '',
          endereco: 'Centro',
          descricao: 'Vazamento',
          valor: r'R$ 190,00',
          pagamento: '',
          visita: 40,
          etapasFeitas: 4,
          chegaEm: '',
          iniciadoEm: DateTime.now(),
        ),
      );
    });

    Future<void> verValor(WidgetTester t, String texto) async {
      await t.scrollUntilVisible(
        find.text(texto),
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await t.pumpAndSettle();
    }

    test('chegou com o chat fechado: conta e avisa; não troca o combinado', () {
      final antes = c.naoLidas;
      conversas.receberNovoValorNoServico(c, _novo('n1', 210));
      expect(c.naoLidas, antes + 1);
      expect(avisoMensagem.atual?.texto, contains(r'R$ 250,00'));
      expect(pedidos.doProfissional(c.nome)!.valor, r'R$ 190,00');
      // A mesma leitura de novo não repete.
      conversas.receberNovoValorNoServico(c, _novo('n1', 210));
      expect(c.naoLidas, antes + 1);
    });

    testWidgets('confirma: total novo no pedido', (t) async {
      final respostas = <(String, bool)>[];
      responderNovoValorNoServidor = (id, {required aceito}) async =>
          respostas.add((id, aceito));
      await _abrir(t, ChatPage(conversa: c));
      conversas.receberNovoValorNoServico(c, _novo('n1', 210));
      await t.pumpAndSettle();
      await verValor(t, r'Confirmar R$ 250');
      expect(find.text('Pedir outro valor'), findsNothing);
      expect(
        find.textContaining(r'continua valendo R$ 190,00'),
        findsOneWidget,
      );
      await t.tap(find.text(r'Confirmar R$ 250'));
      await t.pumpAndSettle();
      expect(respostas, [('n1', true)]);
      expect(c.valor!.situacao, SituacaoValor.confirmado);
      expect(c.valor!.total, 250);
      expect(pedidos.doProfissional(c.nome)!.valor, r'R$ 250,00');
      // Continua no serviço: a etapa não volta.
      expect(pedidos.doProfissional(c.nome)!.etapasFeitas, 4);
      expect(find.byType(ChatPage), findsOneWidget);
    });

    testWidgets('recusa: vale o combinado', (t) async {
      final respostas = <(String, bool)>[];
      responderNovoValorNoServidor = (id, {required aceito}) async =>
          respostas.add((id, aceito));
      await _abrir(t, ChatPage(conversa: c));
      conversas.receberNovoValorNoServico(c, _novo('n1', 210));
      await t.pumpAndSettle();
      await verValor(t, 'Recusar valor');
      await t.tap(find.text('Recusar valor'));
      await t.pumpAndSettle();
      expect(find.text('Recusar o novo valor?'), findsOneWidget);
      await t.tap(find.text('Recusar'));
      await t.pumpAndSettle();
      expect(respostas, [('n1', false)]);
      expect(c.valor!.total, 190);
      expect(pedidos.doProfissional(c.nome)!.valor, r'R$ 190,00');
      expect(find.textContaining('Valor recusado'), findsOneWidget);
      // Uma leitura atrasada não traz de volta.
      conversas.receberNovoValorNoServico(c, _novo('n1', 210));
      expect(c.valor!.total, 190);
    });

    testWidgets('já não valia no servidor: avisa e nada muda', (t) async {
      responderNovoValorNoServidor = (_, {required aceito}) async =>
          throw ErroLogin(mensagensDoServidor['valor_indisponivel']!);
      await _abrir(t, ChatPage(conversa: c));
      conversas.receberNovoValorNoServico(c, _novo('n1', 210));
      await t.pumpAndSettle();
      await verValor(t, r'Confirmar R$ 250');
      await t.tap(find.text(r'Confirmar R$ 250'));
      await t.pumpAndSettle();
      expect(find.textContaining('não vale mais'), findsOneWidget);
      expect(pedidos.doProfissional(c.nome)!.valor, r'R$ 190,00');
      // O serviço terminou: o servidor venceu o pendente.
      conversas.receberNovoValorNoServico(
        c,
        _novo('n1', 210, situacao: SituacaoNovoValor.expirada),
      );
      await t.pumpAndSettle();
      expect(c.valor!.total, 190);
    });

    test('RN-223: cartão recusado: só o novo valor para', () {
      PagamentosRepo.recusarReservas = true;
      addTearDown(() => PagamentosRepo.recusarReservas = false);
      conversas.receberNovoValorNoServico(c, _novo('n1', 210));
      expect(conversas.reservarValor(c), isFalse);
      expect(c.valor!.pagamento!.situacao, SituacaoPagamento.recusado);
      expect(c.valor!.anterior!.total, 190);
      expect(pedidos.doProfissional(c.nome)!.valor, r'R$ 190,00');
      conversas.conferirPagamento(
        c,
        agora: DateTime.now().add(const Duration(days: 1)),
      );
      expect(c.valor!.total, 190);
      expect(c.valor!.situacao, SituacaoValor.confirmado);
    });

    test('RN-229: venceu: volta o combinado', () {
      conversas.receberNovoValorNoServico(c, _novo('n1', 210));
      conversas.conferirValidade(
        c,
        agora: DateTime.now().add(const Duration(hours: 1)),
      );
      expect(c.valor!.total, 190);
      expect(c.valoresExpirados.last.total, 250);
    });

    testWidgets('na tela do serviço, o cartão leva ao chat', (t) async {
      var abriu = 0;
      await _abrir(
        t,
        ServicoEmAndamento(
          pedido: pedidos.doProfissional(c.nome)!,
          onMensagem: () => abriu++,
          onLigar: () {},
        ),
      );
      expect(find.text('Novo valor?'), findsOneWidget);
      conversas.receberNovoValorNoServico(c, _novo('n1', 210));
      await t.pumpAndSettle();
      await t.tap(find.text(r'Novo valor: R$ 250,00'));
      expect(abriu, 1);
      expect(find.text('Novo valor?'), findsNothing);
    });
  });

  group('ponte', () {
    late Login original;
    late _Servidor servidor;
    late PonteServidor p;
    late List<Recado> recebidos;

    Map<String, Object?> proposta(
      String id,
      String tipo,
      String situacao,
      int servico, {
      bool minha = true,
    }) => {
      'id': id,
      'minha': minha,
      'tipo': tipo,
      'situacao': situacao,
      'rodada': 1,
      'visita_centavos': 4000,
      'servico_centavos': servico,
      'vale_ate': DateTime.now()
          .add(const Duration(minutes: 20))
          .toUtc()
          .toIso8601String(),
    };
    void responder(List<Map<String, Object?>> propostas) =>
        servidor.respostas['conversa_do_pedido'] = {
          'situacao': 'em_servico',
          'mensagens': [],
          'propostas': propostas,
        };
    Future<void> passar() =>
        Future<void>.delayed(const Duration(milliseconds: 60));

    setUp(() {
      original = login;
      login = servidor = _Servidor();
      PonteServidor.intervaloCliente = const Duration(milliseconds: 10);
      PonteServidor.intervaloProfissional = const Duration(milliseconds: 10);
      p = PonteServidor(ouvirProfissional: false);
      recebidos = [];
      p.recados.listen(recebidos.add);
    });
    tearDown(() {
      p.fechar();
      login = original;
      pedidoEmConversa = null;
    });

    test('manda só o serviço, com chave única', () async {
      pedidoEmConversa = 'ped1';
      await enviarNovoValorNoServidor!(210);
      final (_, dados) = servidor.chamadas.firstWhere(
        (c) => c.$1 == 'enviar_valor_no_servico',
      );
      expect(dados, {
        'p_pedido': 'ped1',
        'p_servico_centavos': 21000,
        'p_chave': isA<String>(),
      });
      await responderNovoValorNoServidor!('n1', aceito: false);
      expect(servidor.chamadas.last.$1, 'responder_valor_no_servico');
      expect(servidor.chamadas.last.$2, {'p_valor': 'n1', 'p_aceito': false});
    });

    test('reabriu o app: o confirmado antes do novo valor volta', () async {
      responder([
        proposta('v1', 'valor', 'substituida', 15000),
        proposta('n1', 'novo_valor', 'confirmada', 21000),
      ]);
      reabrirConversaProfissional!('ped1');
      await passar();
      expect(recebidos.map((r) => r['tipo']), contains('confirmado'));
      final n = recebidos.lastWhere((r) => r['tipo'] == 'novo_valor');
      expect(n['situacao'], 'confirmada');
      expect(n['cliente'], isFalse);
      expect(NovoValor.doRecado(n)!.total, 250);
      expect(recebidos.any((r) => r['tipo'] == 'meu_valor'), isFalse);
    });

    test('cliente: chega uma vez por situação', () async {
      responder([
        proposta('v1', 'valor', 'confirmada', 15000, minha: false),
        proposta('n1', 'novo_valor', 'pendente', 21000, minha: false),
      ]);
      reabrirConversaCliente!('ped1');
      await passar();
      final novos = recebidos.where((r) => r['tipo'] == 'novo_valor').toList();
      expect(novos, hasLength(1));
      expect(novos.single['cliente'], isTrue);
      responder([
        proposta('v1', 'valor', 'confirmada', 15000, minha: false),
        proposta('n1', 'novo_valor', 'expirada', 21000, minha: false),
      ]);
      await passar();
      expect(recebidos.last['situacao'], 'expirada');
    });
  });
}
