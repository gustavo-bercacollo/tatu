import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/som/som_mensagem.dart';
import 'package:tatu/data/aviso_mensagem.dart';
import 'package:tatu/data/conversa_servidor.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/conversas_profissional.dart';
import 'package:tatu/data/conversas_servidor.dart';
import 'package:tatu/data/servico_profissional.dart';
import 'package:tatu/features/profissional/chamado/chat_profissional_page.dart';
import 'package:tatu/shared/widgets/aviso_mensagem.dart';

/// #276 a #278: a conversa depois do serviço concluído e o aviso no topo.
final _agora = DateTime.utc(2026, 12, 18, 20);

Map<String, Object?> _msg(
  String texto, {
  required int min,
  bool minha = false,
}) => {
  'texto': texto,
  'minha': minha,
  'criada_em': _agora.add(Duration(minutes: min)).toIso8601String(),
};

ConversaServidor _c(
  String situacao,
  List<Map<String, Object?>> mensagens, {
  bool souCliente = false,
  String pedido = 'p1',
}) => conversaDoServidor({
  'id': 'c1',
  'sou_cliente': souCliente,
  'cliente': 'Ana',
  'profissional': 'Luiza Souza',
  'pedido': {
    'id': pedido,
    'profissao': 'Eletricista',
    'descricao': 'Trocar tomada',
    'modo': 'local',
    'situacao': situacao,
    'concluido_em': situacao == 'concluido' ? _agora.toIso8601String() : null,
    'visita_centavos': 3000,
    'servico_centavos': 5000,
  },
  'mensagens': mensagens,
  'nao_lidas': 0,
})!;

void main() {
  final som = SomMensagem.tocar;
  setUp(() {
    SomMensagem.tocar = () {};
    avisoMensagem.fechar();
  });
  tearDown(() {
    SomMensagem.tocar = som;
    avisoMensagem.fechar();
    conversasProfissional
      ..conversaNaTela = null
      ..restaurar();
  });

  T nesta<T>(T Function() f) =>
      withClock(Clock.fixed(_agora.add(const Duration(minutes: 1))), f);

  test('#276 profissional: concluído, a mensagem nova chega uma vez', () {
    final repo = ConversasProfissionalRepo()..limpar();
    nesta(() {
      final c = repo.comecarAoVivo(const ChamadoNovo(cliente: 'Ana'));
      final antes = [_msg('Pode vir', min: -30)];
      repo.doServidor([_c('negociando', antes)], pedidoAoVivo: 'p1');
      // Chegou pelo chat do pedido.
      repo.receberComChatFechado({
        'tipo': 'msg',
        'texto': 'Pode vir',
        'em': antes.single['criada_em'],
        'pedido': 'p1',
      });
      expect(c.aoVivo, [('Pode vir', false)]);
      repo.doServidor([_c('concluido', antes)]);
      final depois = [...antes, _msg('Oi, obrigada!', min: 1)];
      repo
        ..doServidor([_c('concluido', depois)])
        ..doServidor([_c('concluido', depois)]);
      expect(c.aoVivo, [('Pode vir', false), ('Oi, obrigada!', false)]);
      expect(c.antesDaConclusao, 1);
      expect(avisoMensagem.atual?.texto, 'Oi, obrigada!');
      expect(avisoMensagem.atual?.doProfissional, isTrue);
    });
  });

  test('#276 cliente: concluído, a mensagem nova chega uma vez', () {
    final repo = ConversasRepo()..limpar();
    nesta(() {
      final antes = [_msg('Cheguei', min: -20)];
      repo.doServidor([_c('concluido', antes, souCliente: true)]);
      final c = repo.conversas.single;
      final n = c.mensagens.length;
      // A que já veio pelo chat do pedido não repete.
      repo.receberMensagem(
        c,
        'Valeu',
        em: _agora.add(const Duration(minutes: 1)).toLocal(),
      );
      final depois = [
        ...antes,
        _msg('Valeu', min: 1),
        _msg('Até mais', min: 2),
      ];
      repo.doServidor([_c('concluido', depois, souCliente: true)]);
      expect(c.mensagens.skip(n).map((m) => m.texto), ['Valeu', 'Até mais']);
      expect(avisoMensagem.atual?.nome, 'Luiza Souza');
      expect(avisoMensagem.atual?.texto, 'Até mais');
    });
  });

  test('#278: o que chegou com o app fechado não vira aviso', () {
    final repo = ConversasProfissionalRepo()..limpar();
    nesta(() {
      repo
        ..doServidor([
          _c('concluido', [_msg('a', min: -60)]),
        ])
        ..doServidor([
          _c('concluido', [_msg('a', min: -60), _msg('b', min: -30)]),
        ]);
      expect(repo.conversas.single.historico, hasLength(2));
      expect(repo.conversas.single.naoLidas, 1);
      expect(avisoMensagem.atual, isNull);
    });
  });

  test('#278: com a conversa na tela não há aviso nem não lida', () {
    final repo = ConversasProfissionalRepo()..limpar();
    nesta(() {
      repo.doServidor([
        _c('concluido', [_msg('a', min: -60)]),
      ]);
      final c = repo.conversas.single;
      repo
        ..conversaNaTela = (() => c)
        ..doServidor([
          _c('concluido', [_msg('a', min: -60), _msg('b', min: 1)]),
        ]);
      expect(c.historico, hasLength(2));
      expect(c.naoLidas, 0);
      expect(avisoMensagem.atual, isNull);
    });
  });

  test('#276: pedido novo do mesmo cliente guarda a conversa antiga', () {
    final repo = ConversasProfissionalRepo()..limpar();
    nesta(() {
      final velhas = [_msg('a', min: -60)];
      repo.doServidor([_c('concluido', velhas)]);
      final c = repo.comecarAoVivo(
        const ChamadoNovo(cliente: 'Ana'),
        mensagens: const [('Aceitei', true)],
      );
      expect(repo.conversas, [c]);
      expect(c.aoVivo, [('a', false), ('Aceitei', true)]);
      expect(c.antesDoPedido, 1);
      // Lista atrasada, ainda com o pedido anterior: nada muda.
      repo.doServidor([_c('concluido', velhas)], pedidoAoVivo: 'p2');
      expect(c.concluida, isFalse);
      repo.doServidor([
        _c('negociando', velhas, pedido: 'p2'),
      ], pedidoAoVivo: 'p2');
      expect(c.idPedido, 'p2');
    });
  });

  testWidgets('#277: concluído, o chat não mostra "Estou a caminho"', (
    t,
  ) async {
    t.view
      ..physicalSize = const Size(393, 852)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    simularPagamentoGarantido = null;
    final repo = conversasProfissional..limpar();
    final c = repo.comecarAoVivo(
      const ChamadoNovo(cliente: 'Ana'),
      mensagens: const [('Aceitei', true)],
    );
    repo.doServidor([_c('valor_confirmado', const [])], pedidoAoVivo: 'p1');
    c.estadoChat = {
      'estado': EstadoValor.combinado.index,
      'rodada': 1,
      'meuValor': 80.0,
      'meuDetalhe': '',
      'minhaVisita': 30.0,
      'proposta': 0.0,
      'combinado': 80.0,
      'garantido': true,
      'meuSinal': 0.0,
    };
    Widget chat() => MaterialApp(
      home: ChatProfissionalPage(
        key: UniqueKey(),
        chamado: c.chamado,
        conversa: c,
        concluidoPor: c.concluidaPor,
      ),
    );
    await t.pumpWidget(chat());
    await t.pumpAndSettle();
    expect(find.text('Estou a caminho'), findsOneWidget);
    // Terminou com o chat aberto.
    repo.doServidor([_c('concluido', const [])]);
    await t.pumpAndSettle();
    expect(find.text('Estou a caminho'), findsNothing);
    expect(find.textContaining('Serviço concluído'), findsOneWidget);
    // E ao abrir de novo.
    await t.pumpWidget(chat());
    await t.pumpAndSettle();
    expect(find.text('Estou a caminho'), findsNothing);
    // #280: um valor novo começa outro serviço.
    expect(find.text('Enviar novo valor'), findsOneWidget);
    expect(find.textContaining('Serviço concluído'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('#278: o aviso aparece, abre ao tocar e some sozinho', (t) async {
    MensagemChegou? aberta;
    await t.pumpWidget(
      MaterialApp(
        builder: (_, child) =>
            ComAvisoMensagem(aoAbrir: (m) => aberta = m, child: child!),
        home: const Scaffold(),
      ),
    );
    const m = MensagemChegou(
      nome: 'Gustavo',
      texto: 'Oi',
      pedido: 'p1',
      doProfissional: true,
    );
    avisoMensagem.chegou(m);
    await t.pumpAndSettle();
    expect(find.text('Gustavo'), findsOneWidget);
    await t.tap(find.text('Oi'));
    await t.pumpAndSettle();
    expect(aberta, m);
    expect(find.text('Oi'), findsNothing);
    avisoMensagem.chegou(m);
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();
    expect(find.text('Oi'), findsNothing);
  });
}
