// RN-302 a RN-305: o profissional aceitou e espera o cliente escolher.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/som/som_mensagem.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/duas_telas/lado_cliente.dart';
import 'package:tatu/data/atendimento_profissional.dart';
import 'package:tatu/data/duas_telas/ponte.dart';
import 'package:tatu/data/espera_cliente.dart';
import 'package:tatu/data/prazos.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/data/servico_profissional.dart';
import 'package:tatu/features/profissional/chamado/chat_profissional_page.dart';
import 'package:tatu/features/profissional/chamado/novo_chamado_page.dart';
import 'package:tatu/features/profissional/chamado/toque_chamado.dart';
import 'package:tatu/features/profissional/home/home_profissional_page.dart';

void main() {
  var sons = 0;
  Duration? escolheEm;

  setUp(() {
    atendimentoProfissional.encerrar();
    sons = 0;
    SomMensagem.tocar = () => sons++;
    ToqueChamado.ativo = false;
    escolheEm = EsperaCliente.escolheEm;
    EsperaCliente.escolheEm = null; // o teste decide quando escolhe
    profissional
      ..demo()
      ..online = true;
  });

  tearDown(() {
    EsperaCliente.escolheEm = escolheEm;
    esperaCliente.restaurar();
    ponte = null;
  });

  Future<void> home(WidgetTester t) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: const HomeProfissionalPage(chamadoEm: Duration(seconds: 1)),
      ),
    );
    await t.pump();
  }

  testWidgets('RN-302: painel "Aguardando a Ana" sem o endereço exato', (
    t,
  ) async {
    esperaCliente.comecar(chamadoExemplo);
    await home(t);
    expect(find.text('Aguardando a Ana'), findsOneWidget);
    expect(find.text('Ela está vendo seu perfil.'), findsOneWidget);
    expect(find.text('3:00'), findsOneWidget);
    expect(find.textContaining('Vila Mariana · 1,2 km'), findsOneWidget);
    expect(find.textContaining('Rua das Flores'), findsNothing);
    expect(
      find.text('Enquanto espera, você não recebe outros chamados.'),
      findsOneWidget,
    );
    await t.pump(const Duration(seconds: 2));
    expect(find.text('2:58'), findsOneWidget);
    // RN-302: nenhum chamado novo chega na espera.
    expect(find.byType(NovoChamadoPage), findsNothing);
    esperaCliente.restaurar();
  });

  testWidgets('RN-302: desistir não tem penalidade e avisa a outra janela', (
    t,
  ) async {
    final (daqui, _) = PonteMemoria.par();
    ponte = daqui;
    esperaCliente.comecar(chamadoExemplo, idRemoto: '7');
    await home(t);
    await t.tap(find.text('Desistir'));
    await t.pump();
    expect(esperaCliente.aguardando, isFalse);
    expect(daqui.enviados, [
      {'tipo': 'desistiu', 'id': '7'},
    ]);
    expect(find.text('Você está online'), findsOneWidget);
    expect(find.textContaining('escolheu outro'), findsNothing);
    expect(profissional.online, isTrue);
  });

  testWidgets('RN-303/RN-304: faixa nas outras abas; escolheu abre o chat', (
    t,
  ) async {
    esperaCliente.comecar(chamadoExemplo);
    await home(t);
    await t.tap(find.text('Atividade'));
    await t.pumpAndSettle();
    expect(find.text('Aguardando a Ana'), findsOneWidget);
    expect(find.text('3:00'), findsOneWidget);
    // A faixa volta para o painel.
    await t.tap(find.bySemanticsLabel(RegExp('Aguardando a Ana')));
    await t.pumpAndSettle();
    expect(find.text('Ela está vendo seu perfil.'), findsOneWidget);

    await t.tap(find.text('Mensagens'));
    await t.pumpAndSettle();
    esperaCliente.escolheu();
    await t.pumpAndSettle();
    expect(find.byType(ChatProfissionalPage), findsOneWidget);
    expect(find.text('A Ana escolheu você'), findsOneWidget);
    expect(
      find.text('Combinem os detalhes e o valor por aqui.'),
      findsOneWidget,
    );
    expect(sons, 1);
    expect(esperaCliente.aguardando, isFalse);
  });

  testWidgets('RN-305: o tempo acabou: continua online, aviso com X', (
    t,
  ) async {
    esperaCliente.comecar(chamadoExemplo);
    await home(t);
    await t.pump(Prazos.escolhaCliente + const Duration(seconds: 1));
    expect(esperaCliente.aguardando, isFalse);
    expect(profissional.online, isTrue);
    expect(find.text('A Ana escolheu outro profissional.'), findsOneWidget);
    expect(find.text('Não conta contra você.'), findsOneWidget);
    expect(find.text('Você está online'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Fechar aviso'));
    await t.pump();
    expect(find.textContaining('escolheu outro'), findsNothing);
    // Não abre chat nem conta como recusa.
    expect(find.byType(ChatProfissionalPage), findsNothing);
  });

  testWidgets('RN-305: a outra janela escolheu outro', (t) async {
    final (daqui, outra) = PonteMemoria.par();
    ponte = daqui;
    esperaCliente.comecar(chamadoExemplo, idRemoto: '3');
    await home(t);
    outra.enviar({'tipo': 'escolheu_outro', 'id': '9'}); // outro chamado
    await t.pump();
    expect(esperaCliente.aguardando, isTrue);
    outra.enviar({'tipo': 'escolheu_outro', 'id': '3'});
    await t.pump();
    expect(find.text('A Ana escolheu outro profissional.'), findsOneWidget);
  });

  test('cliente: avisa a outra janela uma vez só', () {
    final (daqui, _) = PonteMemoria.par();
    ponte = daqui;
    ladoCliente
      ..restaurar()
      ..idChamado = '5'
      ..escolheu()
      ..escolheuOutro();
    expect(daqui.enviados, [
      {'tipo': 'escolheu', 'id': '5'},
    ]);
  });

  test('relógio no formato 2:41', () {
    expect(relogioEspera(const Duration(minutes: 3)), '3:00');
    expect(relogioEspera(const Duration(seconds: 161)), '2:41');
    expect(relogioEspera(const Duration(milliseconds: 4200)), '0:05');
  });
}
