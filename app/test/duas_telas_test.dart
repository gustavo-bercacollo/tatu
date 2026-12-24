// Modo de teste "duas telas" (docs/arquitetura.md, seção 9).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/som/som_mensagem.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/conversas_profissional.dart';
import 'package:tatu/data/duas_telas/lado_cliente.dart';
import 'package:tatu/data/duas_telas/ponte.dart';
import 'package:tatu/data/espera_cliente.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/data/servico_profissional.dart';
import 'package:tatu/features/cliente/chamar/procurando_page.dart';
import 'package:tatu/features/cliente/chamar/som_encontrado.dart';
import 'package:tatu/features/profissional/chamado/chat_profissional_page.dart';
import 'package:tatu/features/profissional/chamado/novo_chamado_page.dart';
import 'package:tatu/features/profissional/chamado/toque_chamado.dart';
import 'package:tatu/features/profissional/home/home_profissional_page.dart';

void main() {
  late PonteMemoria daqui;
  late PonteMemoria outra;
  var sons = 0;

  setUp(() {
    sons = 0;
    SomMensagem.tocar = () => sons++;
    ToqueChamado.ativo = false;
    SomEncontrado.ativo = false;
    (daqui, outra) = PonteMemoria.par();
    ponte = daqui;
    ladoCliente.restaurar();
    conversas.restaurar();
    profissional.restaurar();
  });

  tearDown(() {
    ponte = null;
    esperaCliente.restaurar();
  });

  Conversa comecar() => conversas.comecar(
    nome: 'Teste Silva',
    profissao: 'Encanador',
    feminino: false,
    servico: 'Encanador',
    rua: 'Rua A, 1',
  );

  test('sem o parâmetro, a demonstração continua sem ponte', () {
    expect(criarPonte(), isNull);
  });

  group('lado do cliente', () {
    setUp(() => ladoCliente.ligar(daqui));

    test('começa sem o valor de exemplo', () {
      final c = comecar();
      ladoCliente.comecou(c);
      expect(c.valor, isNull);
    });

    test('guarda o que chega antes de a conversa existir', () {
      outra.enviar({'tipo': 'valor', 'visita': 40, 'servico': 150});
      final c = comecar();
      ladoCliente.comecou(c);
      expect(c.valor!.total, 190);
      expect(c.valor!.rodada, 1);
    });

    test('mensagem do profissional entra na conversa', () {
      final c = comecar();
      ladoCliente.comecou(c);
      outra.enviar({'tipo': 'msg', 'texto': 'Chego já'});
      expect(c.mensagens.last.texto, 'Chego já');
      expect(c.mensagens.last.minha, isFalse);
    });

    test('fora da conversa: toca o som e conta como não lida', () {
      final c = comecar();
      ladoCliente.comecou(c);
      final antes = c.naoLidas;
      outra.enviar({'tipo': 'msg', 'texto': 'Chego já'});
      expect(sons, 1);
      expect(c.naoLidas, antes + 1);
    });

    test('dentro da conversa: sem som', () {
      final c = comecar();
      ladoCliente.comecou(c);
      conversas.conversaNaTela = () => c;
      addTearDown(() => conversas.conversaNaTela = null);
      final antes = c.naoLidas;
      outra.enviar({'tipo': 'msg', 'texto': 'Chego já'});
      expect(sons, 0);
      expect(c.naoLidas, antes);
    });

    test('2º valor sobe a rodada e expira o anterior', () {
      final c = comecar();
      ladoCliente.comecou(c);
      outra.enviar({'tipo': 'valor', 'visita': 40, 'servico': 150});
      outra.enviar({'tipo': 'valor', 'visita': 40, 'servico': 120});
      expect(c.valor!.rodada, 2);
      expect(c.valor!.total, 160);
      expect(c.valoresExpirados.single.total, 190);
    });

    test('profissional aceita a proposta: fica confirmado', () {
      final c = comecar();
      ladoCliente.comecou(c);
      outra.enviar({'tipo': 'valor', 'visita': 40, 'servico': 150});
      outra.enviar({'tipo': 'aceitou_proposta', 'total': 160});
      expect(c.valor!.total, 160);
      expect(c.valor!.situacao, SituacaoValor.confirmado);
    });
  });

  testWidgets('cliente repete o chamado até a outra janela', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: const ProcurandoPage(
          servico: 'Encanador',
          endereco: 'Rua A, 1',
          descricao: 'pia vazando',
        ),
      ),
    );
    await t.pump(const Duration(seconds: 5));
    expect(daqui.enviados.length, 3);
    expect(daqui.enviados.first['tipo'], 'chamado');
    expect(daqui.enviados.first['descricao'], 'pia vazando');
    await t.pumpWidget(const SizedBox());
    await t.pump();
  });

  test('chamado só para a profissão e o modo em que está online', () {
    profissional.demo();
    expect(
      profissional.recebeChamadoDe('Encanador', distancia: false),
      isFalse,
    );
    profissional.online = true;
    expect(profissional.recebeChamadoDe('Encanador', distancia: false), isTrue);
    expect(
      profissional.recebeChamadoDe('Eletricista', distancia: false),
      isFalse,
    );
    expect(
      profissional.recebeChamadoDe('Designer gráfico', distancia: true),
      isTrue,
    );
    expect(
      profissional.recebeChamadoDe('Designer gráfico', distancia: false),
      isFalse,
    );
    profissional.alternarChamadosDe('Encanador');
    expect(
      profissional.recebeChamadoDe('Encanador', distancia: false),
      isFalse,
    );
  });

  testWidgets('profissional online recebe e aceita o chamado', (t) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    profissional
      ..demo()
      ..online = true;
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const HomeProfissionalPage()),
    );
    final chamado = <String, dynamic>{
      'tipo': 'chamado',
      'id': '1',
      'cliente': 'Ana Martins',
      'servico': 'Encanador',
      'descricao': 'pia vazando',
      'endereco': 'Rua A, 1',
    };
    // Outra profissão: não chega.
    outra.enviar({...chamado, 'id': '0', 'servico': 'Eletricista'});
    // Designer só à distância: no local não chega.
    outra.enviar({...chamado, 'id': '9', 'servico': 'Designer gráfico'});
    await t.pump();
    expect(find.byType(NovoChamadoPage), findsNothing);
    outra.enviar(chamado);
    outra.enviar(chamado); // repetido: não abre duas telas
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(NovoChamadoPage), findsOneWidget);
    final tela = t.widget<NovoChamadoPage>(find.byType(NovoChamadoPage));
    expect(tela.idRemoto, '1');
    expect(tela.chamado, isA<ChamadoNovo>());
    expect(tela.chamado.descricao, 'pia vazando');

    await t.tap(find.textContaining('Aceitar'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(daqui.enviados, [
      {'tipo': 'aceito', 'id': '1'},
    ]);
    // RN-302: o chat só abre quando a cliente escolhe.
    expect(find.text('Aguardando a Ana'), findsOneWidget);
    expect(find.byType(ChatProfissionalPage), findsNothing);
    outra.enviar({'tipo': 'escolheu', 'id': '1'});
    await t.pump();
    await t.pumpAndSettle();
    expect(find.byType(ChatProfissionalPage), findsOneWidget);
    expect(find.text('A Ana escolheu você'), findsOneWidget);
    expect(sons, 1); // RN-304: som de mensagem
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 1));
  });

  testWidgets('profissional: mensagem com o chat fechado fica na conversa', (
    t,
  ) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final escolheEm = EsperaCliente.escolheEm;
    EsperaCliente.escolheEm = null;
    addTearDown(() => EsperaCliente.escolheEm = escolheEm);
    conversasProfissional.limpar();
    addTearDown(conversasProfissional.restaurar);
    final escuta = ligarLadoProfissional(daqui);
    addTearDown(escuta.cancel);
    profissional
      ..demo()
      ..online = true;
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const HomeProfissionalPage()),
    );
    esperaCliente.comecar(chamadoExemplo, idRemoto: '1');
    outra.enviar({'tipo': 'escolheu', 'id': '1'});
    await t.pumpAndSettle();
    expect(find.byType(ChatProfissionalPage), findsOneWidget);
    expect(conversasProfissional.conversas, hasLength(1));
    sons = 0; // o som do "escolheu"
    // Envia um valor antes de sair.
    await t.tap(find.text('Enviar valor'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, '190');
    await t.pump();
    await t.tap(find.text('Enviar para Ana'));
    await t.pumpAndSettle();

    // Sai do chat; a cliente escreve.
    await t.tap(find.bySemanticsLabel('Voltar'));
    await t.pumpAndSettle();
    outra.enviar({'tipo': 'msg', 'texto': 'Pode vir às 15h?'});
    outra.enviar({'tipo': 'contraproposta', 'total': 160});
    await t.pump();
    final c = conversasProfissional.conversas.single;
    expect(c.ultima, 'Pode vir às 15h?');
    expect(c.naoLidas, 2);
    // A contraproposta também avisa (RN-360).
    expect(sons, 2);

    // Mensagens mostra a conversa; abrir mostra a mensagem e a proposta.
    await t.tap(find.text('Mensagens'));
    await t.pumpAndSettle();
    expect(find.text('Pode vir às 15h?'), findsOneWidget);
    await t.tap(find.text('Pode vir às 15h?'));
    await t.pumpAndSettle();
    expect(find.text('Pode vir às 15h?'), findsOneWidget);
    expect(
      find.text('Oi! Aceitei seu pedido. Posso ir agora.'),
      findsOneWidget,
    );
    expect(find.text('Ana propôs outro valor'), findsOneWidget);
    expect(find.text(r'R$ 190,00'), findsOneWidget);
    expect(c.naoLidas, 0);
    expect(c.pendentes, isEmpty);

    // Com o chat aberto, a mensagem não entra duas vezes.
    outra.enviar({'tipo': 'msg', 'texto': 'Obrigada!'});
    await t.pump();
    await t.pump(); // a conversa desce até a mensagem nova
    expect(find.text('Obrigada!'), findsOneWidget);
    expect(c.aoVivo!.where((m) => m.$1 == 'Obrigada!'), hasLength(1));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 1));
  });
}
