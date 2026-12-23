import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/conversas_servidor.dart';
import 'package:tatu/data/duas_telas/lado_cliente.dart';
import 'package:tatu/data/duas_telas/ponte.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/prazos.dart';
import 'package:tatu/features/cliente/atividade/avaliar_page.dart';
import 'package:tatu/features/cliente/atividade/pedido_andamento_page.dart';
import 'package:tatu/features/profissional/servico/conclusao_page.dart';

/// #336 (RN-31, RN-171, RN-172): quem confirma no fim das 2 horas é o
/// servidor; o app só mostra.
Map<String, Object?> _conversa(String situacao, DateTime concluiu) => {
  'id': 'c1',
  'sou_cliente': true,
  'profissional': 'Beto Lima',
  'profissional_genero': 'homem',
  'pedido': {
    'id': 'ped1',
    'profissao': 'Encanador',
    'descricao': 'Pia vazando',
    'modo': 'local',
    'situacao': situacao,
    'profissional_concluiu_em': concluiu.toUtc().toIso8601String(),
    'concluido_em': situacao == 'concluido'
        ? clock.now().toUtc().toIso8601String()
        : null,
    'visita_centavos': 0,
    'servico_centavos': 15000,
  },
  'mensagens': <Object>[],
};

void main() {
  late PonteMemoria daqui;
  late PonteMemoria la;
  setUp(() {
    PedidosRepo.confirmaSozinho = false;
    pedidos.limpar();
    conversas.limpar();
    ladoCliente.restaurar();
    (daqui, la) = PonteMemoria.par();
    ponte = daqui;
    ladoCliente.ligar(daqui);
  });
  tearDown(() {
    PedidosRepo.confirmaSozinho = true;
    ConversasRepo.aoConcluir = null;
    ladoCliente.restaurar();
    ponte = null;
    conversas.restaurar();
    pedidos.restaurar();
  });

  Future<void> abrir(WidgetTester t, Widget pagina) async {
    await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: pagina));
    await t.pump();
  }

  test('reabrir o app não recomeça a contagem', () {
    final ha = clock.now().subtract(const Duration(minutes: 90));
    aplicarConversas([_conversa('aguardando_confirmacao', ha)]);
    final falta = pedidos.andamento!.faltaConfirmar();
    expect(falta.inMinutes, inInclusiveRange(29, 30));
  });

  test('confirmado com o app fechado: sai de "Em andamento"', () {
    var releu = 0;
    ConversasRepo.aoConcluir = () => releu++;
    final ha = clock.now().subtract(const Duration(minutes: 119));
    aplicarConversas([_conversa('aguardando_confirmacao', ha)]);
    expect(pedidos.andamentos, hasLength(1));
    final antes = pedidos.concluidos.length;
    aplicarConversas([_conversa('concluido', ha)]);
    expect(pedidos.andamentos, isEmpty);
    // O card de Concluídos vem do servidor: não nasce outro aqui.
    expect(pedidos.concluidos, hasLength(antes));
    expect(releu, 1);
  });

  testWidgets('o app não confirma por conta própria; o servidor, sim', (
    t,
  ) async {
    final mandou = <Recado>[];
    final ouvindo = la.recados.listen(mandou.add);
    aplicarConversas([_conversa('aguardando_confirmacao', clock.now())]);
    await abrir(t, const PedidoAndamentoPage());
    expect(find.text('Sim, confirmar'), findsOneWidget);
    await t.pump(Prazos.confirmarConclusao + const Duration(minutes: 1));
    expect(find.text('Sim, confirmar'), findsOneWidget);
    expect(pedidos.andamentos, hasLength(1));

    // O servidor confirmou outro pedido: este continua.
    la.enviar({'tipo': 'confirmou_sozinho', 'pedido': 'outro'});
    await t.pump();
    expect(pedidos.andamentos, hasLength(1));

    la.enviar({'tipo': 'confirmou_sozinho', 'pedido': 'ped1'});
    await t.pumpAndSettle();
    expect(find.byType(AvaliarPage), findsOneWidget);
    expect(pedidos.andamentos, isEmpty);
    // Não manda de volta a confirmação que veio do servidor.
    expect(mandou.where((r) => r['tipo'] == 'conclusao_confirmada'), isEmpty);
    // Não sobra para o próximo pedido aberto.
    expect(pedidos.confirmadoSozinho, isNull);
    ouvindo.cancel().ignore();
  });

  testWidgets('profissional: só diz que confirmou quando o servidor avisa', (
    t,
  ) async {
    final antes = ConclusaoServicoPage.clienteConfirmaEm;
    ConclusaoServicoPage.clienteConfirmaEm = null;
    addTearDown(() => ConclusaoServicoPage.clienteConfirmaEm = antes);
    await abrir(
      t,
      ConclusaoServicoPage(
        concluidoEm: clock.now().subtract(const Duration(minutes: 90)),
      ),
    );
    expect(find.textContaining(RegExp(r'^0:(29|30)$')), findsOneWidget);
    await t.pump(const Duration(hours: 1));
    expect(find.text('Aguardando a Ana confirmar'), findsOneWidget);
    la.enviar({'tipo': 'conclusao_confirmada'});
    await t.pump();
    await t.pump();
    expect(find.text('Ana confirmou'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
