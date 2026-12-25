import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/atendimento_profissional.dart';
import 'package:tatu/data/codigo_porta.dart';
import 'package:tatu/data/duas_telas/lado_cliente.dart';
import 'package:tatu/data/duas_telas/ponte.dart';
import 'package:tatu/data/navegacao.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/prazos.dart';
import 'package:tatu/data/servico_profissional.dart';
import 'package:tatu/features/cliente/atividade/pedido_andamento_page.dart';
import 'package:tatu/features/cliente/home_page.dart';
import 'package:tatu/features/profissional/servico/andamento_page.dart';

/// Acompanhar o profissional (RN-165, RN-166) e código para iniciar
/// (RN-39, RN-167).

Future<void> _abrir(WidgetTester t, Widget tela) async {
  t.view.physicalSize = const Size(1179, 2556); // 393×852
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: tela));
}

Future<void> _digitar(WidgetTester t, String codigo) async {
  for (final d in codigo.split('')) {
    await t.tap(find.text(d).last);
    await t.pump();
  }
}

const _combinado = PedidoAndamento(
  servico: 'Encanador',
  profissao: 'Encanadora',
  profissional: 'Luiza Souza',
  nota: '4,9',
  endereco: 'Rua das Flores, 120',
  valor: r'R$ 190,00',
  pagamento: 'Visa 4242',
  etapasFeitas: 1,
);

void main() {
  setUpAll(() => RegrasCodigo.sorteio = null);
  setUp(() {
    Prazos.aceleracao = 1;
    PedidosRepo.demoCodigo = false;
    PedidosRepo.demoConclusao = false;
    navegacao.restaurar();
    pedidos.restaurar();
    atendimentoProfissional.restaurar();
  });
  tearDown(() {
    Prazos.aceleracao = 20;
    PedidosRepo.demoCodigo = true;
    PedidosRepo.demoConclusao = true;
    pedidos.restaurar();
  });

  group('Profissional: código para iniciar', () {
    testWidgets('RN-39: código certo inicia o serviço sozinho', (t) async {
      await _abrir(t, const ACaminhoPage(perto: true));
      await t.tap(find.text('Cheguei'));
      await t.pump();
      expect(find.text('Peça o código'), findsOneWidget);
      expect(find.text('Está no app da Ana.'), findsOneWidget);
      expect(find.text('Iniciar serviço'), findsNothing);

      await _digitar(t, '4821');
      await t.pumpAndSettle();
      expect(find.text('Em serviço'), findsOneWidget);
      expect(atendimentoProfissional.etapa, EtapaAtendimento.emServico);
    });

    testWidgets('RN-167: 3 erros bloqueiam e oferecem o suporte', (t) async {
      await _abrir(t, const ACaminhoPage(perto: true));
      await t.tap(find.text('Cheguei'));
      await t.pump();

      await _digitar(t, '4831');
      expect(find.text('Incorreto. Restam 2 tentativas.'), findsOneWidget);
      await _digitar(t, '1111');
      expect(find.text('Incorreto. Resta 1 tentativa.'), findsOneWidget);
      await _digitar(t, '2222');
      expect(find.text('Falar com o suporte'), findsOneWidget);
      expect(find.text('Foram 3 códigos incorretos.'), findsOneWidget);
      // Sem teclado: não dá para tentar de novo, nem com o código certo.
      expect(find.text('5'), findsNothing);
      expect(atendimentoProfissional.codigo!.bloqueado, isTrue);
      expect(
        atendimentoProfissional.digitarCodigo('4821'),
        ResultadoCodigo.bloqueado,
      );
      expect(atendimentoProfissional.etapa, EtapaAtendimento.noLocal);
      // RN-80: a espera continua contando, com mensagem e ligar.
      expect(find.text('Código bloqueado'), findsOneWidget);
      expect(find.text('Tempo de espera'), findsOneWidget);
      expect(find.bySemanticsLabel('Mensagem para Ana'), findsOneWidget);
      expect(find.bySemanticsLabel('Ligar para Ana'), findsOneWidget);
    });

    test('RN-95: à distância não tem código', () {
      atendimentoProfissional.irAteCliente(servicoDistanciaExemplo);
      expect(atendimentoProfissional.codigo, isNull);
      expect(atendimentoProfissional.enviarPosicao(), isFalse);
    });
  });

  group('RN-166: localização do profissional', () {
    test('para de ser enviada depois do código', () {
      final a = atendimentoProfissional;
      // Antes do "Estou a caminho": nada.
      expect(a.enviarPosicao(), isFalse);
      a.irAteCliente(servicoExemplo);
      expect(a.enviarPosicao(), isTrue);
      a.chegou();
      expect(a.enviarPosicao(), isTrue);
      expect(a.digitarCodigo('4821'), ResultadoCodigo.certo);
      expect(a.etapa, EtapaAtendimento.emServico);
      expect(a.enviarPosicao(), isFalse);
      expect(a.posicoesEnviadas, 2);
    });

    test('para com "Cliente não apareceu"', () {
      final a = atendimentoProfissional
        ..irAteCliente(servicoExemplo)
        ..chegou();
      expect(a.enviarPosicao(), isTrue);
      a.encerrar();
      expect(a.enviarPosicao(), isFalse);
    });

    test('o cliente só vê a posição até o código', () {
      expect(pedidos.andamento!.mostraLocalizacao, isTrue);
      pedidos.chegou();
      expect(pedidos.andamento!.mostraLocalizacao, isTrue);
      pedidos.codigoDigitado();
      expect(pedidos.andamento!.mostraLocalizacao, isFalse);
      expect(pedidos.andamento!.acompanhar(), isNull);
    });
  });

  group('Cliente: acompanhar', () {
    test('o valor combinado no chat vai até Concluídos', () {
      // No app o pedido nasce sem valor; ele chega na confirmação.
      pedidos.aceitar(_combinado.copiar(valor: '', visita: 0));
      pedidos.valorConfirmado(valor: r'R$ 80,00', visita: 30);
      pedidos.chegou();
      pedidos.codigoDigitado();
      pedidos.profissionalConcluiu();
      final feito = pedidos.confirmarConclusao()!;
      expect(feito.valor, r'R$ 80,00');
      expect(feito.valorServico, 50);
    });

    test('RN-165: com a posição de verdade, "chegando" é menos de 2 min', () {
      pedidos.aceitar(_combinado);
      pedidos.valorConfirmado();
      pedidos.saiu();
      // O servidor e a rota arredondam para cima: 3 = de 2 a 3 minutos.
      pedidos.posicaoDoProfissional(minutos: 3, km: 1.2);
      expect(pedidos.andamento!.acompanhar(), EtapaAcompanhar.aCaminho);
      pedidos.posicaoDoProfissional(minutos: 2, km: 0.8);
      expect(pedidos.andamento!.acompanhar(), EtapaAcompanhar.chegando);
    });

    testWidgets('RN-165: vai sair já → a caminho → chegando → chegou', (
      t,
    ) async {
      pedidos.aceitar(_combinado);
      pedidos.valorConfirmado();
      await _abrir(t, const PedidoAndamentoPage());
      expect(find.text('A Luiza vai sair já'), findsOneWidget);
      expect(
        find.text('Ela tem até 10 min para sair · faltam 10 min'),
        findsOneWidget,
      );
      expect(find.text('Rua das Flores, 120'), findsOneWidget);
      expect(find.text(r'R$ 190,00'), findsOneWidget);
      expect(find.bySemanticsLabel('Ligar'), findsOneWidget);
      await t.pump(const Duration(minutes: 3));
      expect(find.textContaining('faltam 7 min'), findsOneWidget);

      pedidos.saiu();
      await t.pump();
      expect(find.text('Chega em 12 min'), findsOneWidget);
      expect(find.textContaining('A caminho · 2,3 km'), findsOneWidget);
      // Ainda sem código na tela.
      expect(find.text('4 8 2 1'), findsNothing);

      // RN-165: menos de 2 min: aviso no celular e código na tela.
      await t.pump(const Duration(minutes: 10, seconds: 30));
      await t.pump(const Duration(seconds: 1));
      expect(find.text('A Luiza está chegando'), findsOneWidget);
      expect(find.text('4 8 2 1'), findsOneWidget);
      expect(
        find.text('Só diga o código pessoalmente, nunca por mensagem.'),
        findsOneWidget,
      );
      expect(pedidos.avisos, ['A Luiza está chegando']);

      pedidos.chegou();
      await t.pump();
      expect(find.text('A Luiza chegou'), findsOneWidget);
      expect(
        find.text('Passe o código para ela começar o serviço'),
        findsOneWidget,
      );
      // RN-39: digitou, o serviço começa e o mapa sai.
      pedidos.codigoDigitado();
      await t.pump();
      expect(find.text('A Luiza chegou'), findsNothing);
      // RN-169: vira "está trabalhando".
      expect(find.text('A Luiza está trabalhando'), findsOneWidget);
    });

    testWidgets('RN-78: o atraso aparece no mapa', (t) async {
      await _abrir(t, const PedidoAndamentoPage());
      await t.pump(const Duration(minutes: 24, seconds: 1));
      await t.pump();
      expect(find.text('A Luiza está atrasada'), findsOneWidget);
      expect(find.text('Chamar outro encanador'), findsOneWidget);
      await t.tap(find.text('Continuar esperando'));
      await t.pump();
      expect(find.text('A Luiza está atrasada'), findsNothing);
      pedidos.restaurar();
    });

    testWidgets('RN-165: faixa na Home abre o mapa', (t) async {
      await _abrir(t, const HomeClientePage());
      expect(find.text('Luiza chega em 12 min'), findsOneWidget);
      expect(find.text('Encanadora · a caminho · ver no mapa'), findsOneWidget);
      await t.tap(find.text('Luiza chega em 12 min'));
      await t.pumpAndSettle();
      expect(find.text('Chega em 12 min'), findsOneWidget);
    });
  });

  testWidgets('RN-80 e demo: a profissional sai e chega sozinha', (t) async {
    PedidosRepo.demoSaida = true;
    PedidosRepo.demoCodigo = false;
    Prazos.aceleracao = 60;
    addTearDown(() {
      PedidosRepo.demoSaida = false;
      PedidosRepo.demoCodigo = true;
      Prazos.aceleracao = 20;
      pedidos.restaurar();
    });
    pedidos.restaurar();
    pedidos.valorConfirmado();
    await t.pump(const Duration(seconds: 4));
    expect(pedidos.andamento?.aCaminho, isTrue);
    await t.pump(const Duration(seconds: 13));
    expect(pedidos.andamento?.chegouEm, isNotNull);
    await t.pump(const Duration(seconds: 11));
    expect(pedidos.ausente, isNotNull);
  });

  group('Andamento pelo servidor (recados)', () {
    tearDown(() {
      ponte = null;
      codigoNoServidor = null;
    });

    testWidgets('RN-80/RN-39: "Cheguei" avisa e o servidor confere o código', (
      t,
    ) async {
      final (daqui, _) = PonteMemoria.par();
      ponte = daqui;
      codigoNoServidor = (d) async =>
          d == '7855' ? ResultadoCodigo.certo : ResultadoCodigo.errado;
      await _abrir(t, const ACaminhoPage(perto: true));
      await t.tap(find.text('Cheguei'));
      await t.pump();
      expect(daqui.enviados, [
        {'tipo': 'cheguei'},
      ]);
      // O código do aparelho ("4821") não vale: quem confere é o servidor.
      await _digitar(t, '4821');
      await t.pump();
      expect(find.text('Incorreto. Restam 2 tentativas.'), findsOneWidget);
      await _digitar(t, '7855');
      await t.pumpAndSettle();
      expect(find.text('Em serviço'), findsOneWidget);
      expect(atendimentoProfissional.etapa, EtapaAtendimento.emServico);
    });

    testWidgets('sem internet: avisa e não conta erro', (t) async {
      codigoNoServidor = (_) async => null;
      await _abrir(t, const ACaminhoPage(perto: true));
      await t.tap(find.text('Cheguei'));
      await t.pump();
      await _digitar(t, '1234');
      await t.pump();
      expect(find.text('Sem conexão'), findsOneWidget);
      expect(atendimentoProfissional.codigo!.erros, 0);
      await t.pump(const Duration(seconds: 4));
      await t.pumpAndSettle();
    });

    test('cliente: cada etapa do profissional muda o pedido aberto', () {
      final (daqui, la) = PonteMemoria.par();
      ladoCliente.ligar(la);
      ponte = la;
      pedidos.aceitar(_combinado);
      daqui.enviar({'tipo': 'codigo_porta', 'codigo': '7855'});
      expect(pedidos.andamento!.codigo, '7855');
      daqui.enviar({'tipo': 'a_caminho'});
      expect(pedidos.andamento!.saiuEm, isNotNull);
      daqui.enviar({'tipo': 'cheguei'});
      expect(pedidos.andamento!.chegouEm, isNotNull);
      daqui.enviar({'tipo': 'codigo_certo'});
      expect(pedidos.andamento!.etapasFeitas, 4);
      daqui.enviar({'tipo': 'concluiu'});
      expect(pedidos.andamento!.aguardandoConfirmacao, isTrue);
      expect(pedidos.confirmarConclusao(), isNotNull);
      expect(la.enviados, [
        {'tipo': 'conclusao_confirmada'},
      ]);
    });
  });
}
