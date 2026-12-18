import 'package:tatu/data/exemplos.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/features/cliente/mensagens/chat_page.dart';
import 'package:tatu/data/atendimento_profissional.dart';
import 'package:tatu/data/conversa_servidor.dart';
import 'package:tatu/data/conversas_profissional.dart';
import 'package:tatu/data/pedido_servidor.dart';
import 'package:tatu/data/servico_profissional.dart';

ConversaServidor _conversa(String situacao) => ConversaServidor(
  id: 'c1',
  souCliente: false,
  nome: 'Gustavo',
  feminino: false,
  pedido: 'p1',
  profissao: 'Eletricista',
  descricao: 'tomada soltando faísca',
  situacao: situacao,
  mensagens: const [],
);

void main() {
  setUp(() {
    conversasProfissional.restaurar();
    atendimentoProfissional.restaurar();
  });

  test('#118: reabriu o app no meio do atendimento: ele volta', () {
    conversasProfissional.doServidor([_conversa('negociando')]);
    expect(atendimentoProfissional.ativo, isTrue);
    expect(atendimentoProfissional.chamado?.cliente, 'Gustavo');
    expect(atendimentoProfissional.chamado?.feminino, isFalse);
  });

  test('#118: pedido já acabado não volta como atendimento', () {
    conversasProfissional.doServidor([_conversa('concluido')]);
    expect(atendimentoProfissional.ativo, isFalse);
  });

  test('o chamado traz o gênero do cliente', () {
    final homem = ChamadoNovo.deRecado(
      chamadoDoServidor({
        'pedido': 'p1',
        'cliente': 'Gustavo',
        'cliente_genero': 'homem',
      }),
    );
    final mulher = ChamadoNovo.deRecado(
      chamadoDoServidor({
        'pedido': 'p2',
        'cliente': 'Ana',
        'cliente_genero': 'mulher',
      }),
    );
    expect(homem.feminino, isFalse);
    expect(mulher.feminino, isTrue);
  });

  testWidgets('cliente reabriu o app no meio do pedido: volta a acompanhar', (
    t,
  ) async {
    String? reaberto;
    reabrirConversaCliente = (p, {desde}) => reaberto = p;
    addTearDown(() => reabrirConversaCliente = null);
    conversas.doServidor([
      const ConversaServidor(
        id: 'cv9',
        souCliente: true,
        nome: 'koko',
        feminino: false,
        pedido: 'p9',
        profissao: 'Eletricista',
        descricao: 'tomada',
        situacao: 'negociando',
        mensagens: [],
      ),
    ]);
    final c = conversas.conversas.firstWhere((c) => c.idServidor == 'cv9');
    t.view.physicalSize = const Size(1179, 2556);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: ChatPage(conversa: c),
      ),
    );
    await t.pump();
    expect(reaberto, 'p9');
  });

  test('#238: reabriu com o guardado antes do servidor: acompanha depois e '
      'o código é o do servidor', () {
    Exemplos.ligados = false;
    addTearDown(() {
      Exemplos.ligados = true;
      reabrirConversaCliente = null;
      pedidoEmConversa = null;
      conversas.restaurar();
      pedidos.restaurar();
    });
    pedidoEmConversa = null;
    pedidos.comecarSemAndamento();
    const s = ConversaServidor(
      id: 'cv238',
      souCliente: true,
      nome: 'koko 3',
      feminino: false,
      pedido: 'p238',
      profissao: 'Eletricista',
      descricao: 'tomada',
      situacao: 'a_caminho',
      valor: 190,
      visita: 50,
      mensagens: [],
    );
    // 1ª lista: a guardada no aparelho, ainda sem ligação com o servidor.
    reabrirConversaCliente = null;
    conversas.doServidor([s]);
    var p = pedidos.doProfissional('koko 3')!;
    expect(p.codigo, '', reason: 'nunca um código sorteado');
    expect(p.semPrevisao, isTrue);
    expect(p.acompanhar(), EtapaAcompanhar.aCaminho);
    // 2ª lista: já com o servidor.
    String? reaberto;
    reabrirConversaCliente = (id, {desde}) => reaberto = id;
    conversas.doServidor([s]);
    expect(reaberto, 'p238');
    expect(
      conversas.conversas
          .firstWhere((c) => c.idServidor == 'cv238')
          .valor
          ?.situacao,
      SituacaoValor.confirmado,
    );

    pedidos.definirCodigo('7301');
    pedidos.posicaoDoProfissional(minutos: 9, km: 3.6);
    final saiu = pedidos.andamento!.saiuEm;
    pedidos.posicaoDoProfissional(minutos: 6, km: 2.4);
    p = pedidos.andamento!;
    expect(p.codigo, '7301');
    expect(p.minutosFaltando(), 6);
    expect(p.kmFaltando(), 2.4);
    expect(p.saiuEm, saiu, reason: 'a hora da saída não recomeça');
  });

  test('#238: profissional reabriu a caminho: volta a mandar a posição', () {
    final mandou = <String>[];
    pedidoEmConversa = null;
    addTearDown(() => retomarPosicaoACaminho = null);
    conversasProfissional.doServidor([_conversa('a_caminho')]);
    retomarPosicaoACaminho = mandou.add;
    conversasProfissional.doServidor([_conversa('a_caminho')]);
    conversasProfissional.doServidor([_conversa('a_caminho')]);
    expect(mandou, ['p1']);
  });
}
