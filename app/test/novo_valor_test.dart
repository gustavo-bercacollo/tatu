import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/som/som_mensagem.dart';
import 'package:tatu/data/servico_profissional.dart';
import 'package:tatu/data/atendimento_profissional.dart';
import 'package:tatu/data/aviso_mensagem.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/conversas_profissional.dart';
import 'package:tatu/data/conversas_servidor.dart';
import 'package:tatu/data/pedido_servidor.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/features/cliente/mensagens/chat_page.dart';
import 'package:tatu/features/profissional/atividade/atividade_profissional_page.dart';
import 'package:tatu/data/trabalho_distancia.dart';
import 'package:tatu/features/profissional/chamado/chat_profissional_page.dart';
import 'package:tatu/shared/widgets/esqueleto.dart';
import 'package:tatu/shared/widgets/estrelas.dart';

/// #280 (RN-87/RN-181), #284 e #286.
Map<String, Object?> _linha({
  required bool souCliente,
  String pedido = 'p1',
  String situacao = 'concluido',
  bool novo = false,
  bool peloChat = false,
  String modo = 'local',
  String? canceladoPor,
}) => {
  'id': 'c1',
  'sou_cliente': souCliente,
  'cliente': 'Ana',
  'cliente_genero': 'mulher',
  'profissional': 'Luiza Souza',
  'profissional_genero': 'mulher',
  'pedido': {
    'id': pedido,
    'profissao': 'Encanador',
    'descricao': peloChat ? 'Trocar o sifão' : 'Vazamento na pia',
    'modo': modo,
    'bairro': 'Centro',
    'situacao': situacao,
    'concluido_em': situacao == 'concluido' ? '2026-12-06T15:00:00Z' : null,
    'visita_centavos': 4000,
    'servico_centavos': 15000,
    'pelo_chat': peloChat,
    'cancelado_em': canceladoPor == null ? null : '2026-12-06T15:00:00Z',
    'cancelado_por': canceladoPor,
    'deslocamento_centavos': 0,
  },
  'novo_valor': novo
      ? {
          'id': 'v1',
          'descricao': 'Trocar o sifão',
          'visita_centavos': 3000,
          'servico_centavos': 5000,
          'criada_em': DateTime.now().toUtc().toIso8601String(),
          'vale_ate': DateTime.now()
              .toUtc()
              .add(const Duration(minutes: 30))
              .toIso8601String(),
        }
      : null,
  'mensagens': [
    {'texto': 'Oi', 'minha': false, 'criada_em': '2026-12-06T13:00:00Z'},
  ],
  'nao_lidas': 0,
};

void main() {
  setUp(() {
    SomMensagem.tocar = () {};
    conversas.limpar();
    conversasProfissional.limpar();
    atendimentoProfissional.encerrar();
  });
  tearDown(() {
    confirmarNovoValor = null;
    conversas.restaurar();
    conversasProfissional.restaurar();
    atendimentoProfissional.encerrar();
    pedidos.restaurar();
  });

  test('cliente: o novo valor chega uma vez, com aviso no topo', () {
    final avisos = <String>[];
    void ouvir() {
      if (avisoMensagem.atual case final m?) avisos.add(m.texto);
    }

    avisoMensagem.addListener(ouvir);
    addTearDown(() => avisoMensagem.removeListener(ouvir));
    conversas.doServidor([conversaDoServidor(_linha(souCliente: true))!]);
    for (var i = 0; i < 2; i++) {
      conversas.doServidor([
        conversaDoServidor(_linha(souCliente: true, novo: true))!,
      ]);
    }
    final c = conversas.conversas.single;
    expect(c.valor?.total, 80);
    expect(c.valor?.descricao, 'Trocar o sifão');
    expect(c.valor?.idServidor, 'v1');
    expect(c.naoLidas, 1);
    expect(avisos.toSet(), {'Enviou um novo valor: R\$ 80,00'});
  });

  testWidgets('cliente confirma: vira o pedido novo do servidor', (t) async {
    conversas.doServidor([
      conversaDoServidor(_linha(souCliente: true, novo: true))!,
    ]);
    final pedidosFeitos = <String>[];
    confirmarNovoValor = (v) async {
      pedidosFeitos.add(v);
      return 'p2';
    };
    final c = conversas.conversas.single;
    t.view.physicalSize = const Size(393, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: ChatPage(conversa: c)));
    await t.pump(const Duration(milliseconds: 400));
    // Sim ou nada: o resto é conversa.
    expect(find.text('Pedir outro valor'), findsNothing);
    await t.ensureVisible(find.textContaining('Confirmar R\$'));
    await t.tap(find.textContaining('Confirmar R\$'));
    await t.pump(const Duration(milliseconds: 400));
    expect(pedidosFeitos, ['v1']);
    expect(c.idPedido, 'p2');
    expect(c.emAndamento, isTrue);
    // Uma lista atrasada, ainda do pedido antigo, não desfaz nada.
    conversas.doServidor([conversaDoServidor(_linha(souCliente: true))!]);
    expect(c.idPedido, 'p2');
    expect(c.emAndamento, isTrue);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets('#453: à distância, o pedido novo já começa', (t) async {
    conversas.doServidor([
      conversaDoServidor(
        _linha(souCliente: true, novo: true, modo: 'distancia'),
      )!,
    ]);
    confirmarNovoValor = (v) async => 'p2';
    final c = conversas.conversas.single;
    t.view.physicalSize = const Size(393, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: ChatPage(conversa: c)));
    await t.pump(const Duration(milliseconds: 400));
    await t.ensureVisible(find.textContaining('Confirmar R\$'));
    await t.tap(find.textContaining('Confirmar R\$'));
    await t.pump(const Duration(milliseconds: 400));
    final p = pedidos.doProfissional('Luiza Souza')!;
    expect(p.distancia, isTrue);
    expect(p.idServidor, 'p2');
    expect(p.etapasFeitas, 3);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets('#455: o novo valor vem depois da entrega já aprovada', (
    t,
  ) async {
    conversas.doServidor([
      conversaDoServidor(
        _linha(souCliente: true, novo: true, modo: 'distancia'),
      )!,
    ]);
    trabalhosDistancia.receber('p1', {
      'situacao': 'concluido',
      'prazo_em': '2026-12-13T13:10:00Z',
      'arquivos': [
        {
          'id': 'e1',
          'tipo': 'entrega',
          'numero': 1,
          'caminho': 'p1/a.pdf',
          'nome': 'cartao.pdf',
          'bytes': 1000,
          'enviada_em': '2026-12-06T14:00:00Z',
        },
      ],
    }, souCliente: true);
    final c = conversas.conversas.single;
    t.view.physicalSize = const Size(393, 1800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: ChatPage(conversa: c)));
    await t.pump(const Duration(milliseconds: 400));
    expect(
      t.getTopLeft(find.textContaining('Confirmar R\$')).dy,
      greaterThan(t.getTopLeft(find.text('cartao.pdf')).dy),
    );

    // Pix escolhido e ainda não pago: nenhum cartão foi recusado.
    c.valor!.pix = true;
    conversas.gerarPix(c);
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Falta pagar o Pix'), findsOneWidget);
    expect(find.text('Cartão recusado'), findsNothing);
    expect(find.text('Usar cartão'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });

  Future<void> abrirPro(WidgetTester t) async {
    final c = conversasProfissional.conversas.single;
    await t.pumpWidget(
      MaterialApp(
        home: ChatProfissionalPage(
          chamado: c.chamado,
          concluidoPor: c.concluidaPor,
          concluidoEm: c.concluidaEm,
          servidor: c,
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 400));
  }

  testWidgets('profissional: manda, espera e o serviço novo começa', (t) async {
    conversasProfissional.doServidor([
      conversaDoServidor(_linha(souCliente: false))!,
    ]);
    await abrirPro(t);
    expect(find.text('Enviar novo valor'), findsOneWidget);
    conversasProfissional.doServidor([
      conversaDoServidor(_linha(souCliente: false, novo: true))!,
    ]);
    await t.pump();
    expect(find.text('Enviar novo valor'), findsNothing);
    conversasProfissional.doServidor([
      conversaDoServidor(
        _linha(
          souCliente: false,
          pedido: 'p2',
          situacao: 'valor_confirmado',
          peloChat: true,
        ),
      )!,
    ]);
    await t.pump();
    expect(atendimentoProfissional.ativo, isTrue);
    expect(atendimentoProfissional.chamado?.resumo, 'Trocar o sifão');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('#284: cancelado ao reabrir é só leitura', (t) async {
    conversasProfissional.doServidor([
      conversaDoServidor(
        _linha(
          souCliente: false,
          situacao: 'cancelado',
          canceladoPor: 'cliente',
        ),
      )!,
    ]);
    await abrirPro(t);
    expect(find.text('Enviar valor'), findsNothing);
    expect(find.text('Estou a caminho'), findsNothing);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('#290: "Ver atendimento" abre a conversa inteira', (t) async {
    final c = conversasProfissional.comecarAoVivo(
      const ChamadoNovo(cliente: 'Ana'),
      mensagens: const [('Oi! Aceitei seu pedido.', true)],
    )..idPedido = 'p1';
    atendimentoProfissional.aceitar(c.chamado);
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => abrirAtendimento(context),
            child: const Text('Ver atendimento'),
          ),
        ),
      ),
    );
    await t.tap(find.text('Ver atendimento'));
    await t.pumpAndSettle();
    expect(find.text('Oi! Aceitei seu pedido.'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('#291: recado antigo não vira serviço novo', (t) async {
    final c = conversasProfissional.comecarAoVivo(
      const ChamadoNovo(cliente: 'Ana'),
    );
    conversasProfissional.doServidor([
      conversaDoServidor(_linha(souCliente: false))!,
    ]);
    c.pendentes.add({'tipo': 'confirmado', 'total': 80.0, 'pedido': 'p1'});
    expect(c.concluida, isTrue);
    await t.pumpWidget(
      MaterialApp(
        home: ChatProfissionalPage(
          chamado: c.chamado,
          concluidoPor: c.concluidaPor,
          conversa: c,
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('Novo serviço iniciado'), findsNothing);
    expect(find.text('Estou a caminho'), findsNothing);
    expect(find.text('Enviar novo valor'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('#286: as estrelas brilham a cada nota dada', (t) async {
    var nota = 0;
    await t.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (_, muda) =>
              EstrelasEscolha(nota: nota, onMudar: (n) => muda(() => nota = n)),
        ),
      ),
    );
    expect(find.byType(Brilho), findsNothing);
    await t.tap(find.byType(GestureDetector).last);
    await t.pump();
    expect(nota, 5);
    expect(t.widget<Brilho>(find.byType(Brilho)).vezes, 1);
    await t.pumpAndSettle();
  });
}
