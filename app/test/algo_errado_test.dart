import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/canal_tatu.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/data/retorno.dart';
import 'package:tatu/data/retorno_acoes.dart';
import 'package:tatu/features/cliente/atividade/contestar_page.dart';
import 'package:tatu/features/cliente/retorno/caso_page.dart';
import 'package:tatu/features/profissional/retorno/caso_pro_page.dart';

/// "Algo errado" simples (RN-262 a RN-269).

final _agora = DateTime(2026, 12, 3, 10);

PedidoRetorno _pedido({String servico = '#TT-1', bool comFoto = true}) =>
    PedidoRetorno(
      servico: servico,
      servicoNome: 'Eletricista',
      descricaoServico: 'tomada da sala',
      diaServico: '02 dez',
      profissional: 'Luiza Souza',
      profissionalFeminino: true,
      cliente: conta.nomeCompleto,
      clienteFeminina: true,
      valorServico: 150,
      descricao: 'A tomada ficou torta.',
      fotos: [if (comFoto) FotoProva(tiradaEm: _agora)],
      pedidoEm: _agora,
      retido: true,
      motivo: 'Ficou mal feito',
    );

Future<void> _abrir(WidgetTester t, Widget tela) async {
  t.view.physicalSize = const Size(430, 950);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: tela));
  await t.pump();
}

void main() {
  setUp(() {
    retornos
      ..restaurar()
      ..retornos.clear();
    conta.restaurar();
    canalTatu.restaurar();
    profissional.restaurar();
  });

  test('RN-263/RN-188: sem resposta em 48 h, devolve e conta falta', () {
    final r = retornos.pedir(_pedido())!;
    var faltas = 0;
    retornos.conferirPrazos(
      agora: _agora.add(const Duration(hours: 49)),
      falta: (_) => faltas++,
    );
    expect(r.situacao, SituacaoRetorno.resolvidoAutomatico);
    expect(faltas, 1);
  });

  test('RN-264: nenhum horário serve devolve sem falta', () {
    final r = retornos.pedir(_pedido())!;
    retornos.voltoEArrumo(r, agora: _agora);
    retornos.novosHorarios(r, [
      OpcaoHorario(_agora.add(const Duration(days: 2)), PeriodoDia.tarde),
    ]);
    expect(retornos.nenhumHorarioServe(r), isTrue);
    expect(r.situacao, SituacaoRetorno.resolvidoAutomatico);
    expect(r.contouFalta, isFalse);
  });

  test('RN-264: cliente não marca em 48 h, o caso fecha sem devolver', () {
    final r = retornos.pedir(_pedido())!;
    retornos.voltoEArrumo(r, agora: _agora);
    retornos.conferirPrazos(agora: _agora.add(const Duration(hours: 49)));
    expect(r.situacao, SituacaoRetorno.encerrado);
    expect(r.decisao, isNull);
  });

  test('RN-264: prefiro o dinheiro: o profissional tem 48 h', () {
    final r = retornos.pedir(_pedido())!;
    retornos.voltoEArrumo(r, agora: _agora);
    retornos.preferirDinheiro(r, agora: _agora);
    expect(retornos.voltoEArrumo(r), isFalse);
    expect(retornos.devolver(r), isTrue);
    expect(r.situacao, SituacaoRetorno.devolvido);
  });

  test('RN-265: "Não" vai para o Tatu; "Sim" fecha', () {
    final a = retornos.pedir(_pedido())!;
    retornos.feito(a, agora: _agora);
    retornos.resolveu(a, false);
    expect(a.situacao, SituacaoRetorno.emMediacao);
    expect(a.motivoMediacao, MotivoMediacao.naoResolveu);
    final b = retornos.pedir(_pedido(servico: '#TT-2'))!;
    retornos.feito(b, agora: _agora);
    retornos.resolveu(b, true);
    expect(b.situacao, SituacaoRetorno.encerrado);
  });

  test('RN-266: "Não dá para saber" só com foto; meio a meio', () {
    final sem = retornos.pedir(_pedido(comFoto: false))!;
    expect(
      sem.decisoesPossiveis,
      isNot(contains(DecisaoMediacao.naoDaParaSaber)),
    );
    final r = retornos.pedir(_pedido(servico: '#TT-2'))!;
    retornos.naoConcordo(r, 'Ficou firme.', agora: _agora);
    decidirRetorno(r, DecisaoMediacao.naoDaParaSaber, agora: _agora);
    expect(r.decisao, DecisaoMediacao.naoDaParaSaber);
    expect(
      canalTatu.cliente.mensagens.last.decisao?.titulo,
      'Devolvemos R\$ 75,00',
    );
    expect(canalTatu.cliente.mensagens.last.textoDepois, avisoDecisao);
  });

  test('RN-268: 2 "sem defeito" em 6 meses tiram a decisão do Tatu', () {
    withClock(Clock.fixed(_agora), () {
      for (final n in ['#a', '#b']) {
        final r = retornos.pedir(_pedido(servico: n))!;
        retornos.naoConcordo(r, 'Ok.');
        retornos.decidir(r, DecisaoMediacao.semDefeito);
      }
      expect(retornos.semDecisaoAte(), isNotNull);
      final r = retornos.pedir(_pedido(servico: '#c'))!;
      retornos.naoConcordo(r, 'Ok.');
      expect(r.situacao, SituacaoRetorno.encerrado);
    });
  });

  testWidgets('C1: "O que deu errado?" envia para a profissional', (t) async {
    await _abrir(t, const ContestarServicoPage(nome: 'Luiza'));
    for (final texto in [
      'Vai primeiro para a Luiza. O valor fica retido até resolver.',
      'Ficou mal feito',
      'Outro motivo',
      'FOTOS DO PROBLEMA · SÓ PELA CÂMERA',
      'Enviar para a Luiza',
    ]) {
      expect(find.text(texto), findsOneWidget, reason: texto);
    }
  });

  testWidgets('C2 a C5: a tela do caso muda com a situação', (t) async {
    final r = retornos.pedir(_pedido())!;
    await _abrir(t, CasoClientePage(retorno: r));
    expect(find.text('Enviado para a Luiza'), findsOneWidget);
    expect(find.text('Valor retido · não foi cobrado'), findsOneWidget);
    expect(find.text('Você avisou o problema'), findsOneWidget);
    retornos.voltoEArrumo(r);
    await t.pump();
    expect(find.text('A Luiza vai voltar e arrumar'), findsOneWidget);
    await t.tap(find.text('Prefiro o dinheiro de volta'));
    await t.pump();
    retornos.naoConcordo(r, 'Ficou firme.');
    await t.pump();
    expect(find.text('A Luiza não concordou'), findsOneWidget);
    expect(find.text(avisoDecisao), findsOneWidget);
  });

  testWidgets('W1/W2: 3 opções e "Não concordo"', (t) async {
    final r = retornos.pedir(_pedido())!;
    await _abrir(t, CasoProPage(retorno: r));
    expect(find.text('Volto e arrumo'), findsOneWidget);
    expect(find.text('Devolvo o dinheiro'), findsOneWidget);
    await t.tap(find.text('Não concordo'));
    await t.pumpAndSettle();
    expect(find.text('Por que está tudo certo?'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'A tomada ficou firme.');
    await t.pump();
    await t.ensureVisible(find.text('Enviar ao Tatu'));
    await t.tap(find.text('Enviar ao Tatu'));
    await t.pumpAndSettle();
    expect(r.situacao, SituacaoRetorno.emMediacao);
  });
}
