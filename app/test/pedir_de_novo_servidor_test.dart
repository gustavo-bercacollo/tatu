import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/chamar_de_novo.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/duas_telas/lado_cliente.dart';
import 'package:tatu/data/duas_telas/ponte.dart';
import 'package:tatu/data/pedido_servidor.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/servico_profissional.dart';
import 'package:tatu/features/cliente/chamar/encontrado_page.dart';
import 'package:tatu/features/cliente/chamar/procurando_page.dart';
import 'package:tatu/features/cliente/chamar/som_encontrado.dart';
import 'package:tatu/features/cliente/mensagens/chat_page.dart';

/// #270: "Pedir de novo" à mesma pessoa com o servidor (RN-176 a RN-179).
const _feito = PedidoConcluido(
  servico: 'Eletricista',
  profissao: 'Eletricista',
  profissional: 'Carla Souza',
  mulher: true,
  descricao: 'Trocar uma tomada',
  endereco: 'Rua A, 1',
  pagamento: '',
  valor: '',
  dia: '',
  hora: '',
  mes: '',
);

Map<String, Object?> _quem(String nome) => {
  'id': 'p1',
  'nome': nome,
  'genero': 'mulher',
  'distancia_km': 2.5,
};

void main() {
  late PonteMemoria falsa, servidor;
  setUp(() {
    SomEncontrado.ativo = false;
    (falsa, servidor) = PonteMemoria.par();
    ponte = falsa;
    pedidos.comecarSemAndamento();
    conversas.limpar();
    ladoCliente.restaurar();
  });
  tearDown(() {
    ponte = null;
    ladoClienteEncontrado = null;
    ladoCliente.restaurar();
    conversas.restaurar();
    pedidos.restaurar();
  });

  Future<void> abrir(WidgetTester t) async {
    t.view.physicalSize = const Size(1179, 2556);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final c = conversas.comecar(
      nome: 'Carla Souza',
      profissao: 'Eletricista',
      feminino: true,
      servico: 'Eletricista',
      rua: 'Rua A, 1',
    )..idServidor = 'c1';
    conversas.profissionalCancelou(c);
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: const ProcurandoPage(
          servico: 'Eletricista',
          endereco: 'Rua A, 1',
          direto: 'Carla',
          descricao: 'Disjuntor caindo',
          deNovo: _feito,
        ),
      ),
    );
    await t.pump();
  }

  Future<void> aceitou(WidgetTester t, String nome) async {
    ladoClienteEncontrado = profissionalDoServidor(_quem(nome));
    servidor.enviar({'tipo': 'aceito', 'id': falsa.enviados.first['id']});
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
  }

  testWidgets('só para ela, e a escolha chega ao servidor', (t) async {
    await abrir(t);
    expect(falsa.enviados.first['conversa'], 'c1');
    await aceitou(t, 'Carla Souza');
    expect(falsa.enviados.map((r) => r['tipo']), contains('escolheu'));
    expect(find.byType(ChatPage), findsOneWidget);
    expect(conversas.conversas.single.descricao, 'Disjuntor caindo');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('ela recusou e outra pessoa aceitou: tela normal', (t) async {
    await abrir(t);
    await aceitou(t, 'Bia Lima');
    expect(find.byType(EncontradoPage), findsOneWidget);
    expect(falsa.enviados.map((r) => r['tipo']), isNot(contains('escolheu')));
    await t.pumpWidget(const SizedBox());
  });

  test('RN-178: o profissional vê que é de novo, por 2 min', () {
    final r = chamadoDoServidor(const {
      'pedido': 'x',
      'cliente': 'Gustavo',
      'profissao': 'Eletricista',
      'segundos': 120,
      'restante': 100,
      'de_novo_em': '2026-12-18T15:00:00Z',
    });
    final c = ChamadoNovo.deRecado(r);
    expect(c.pediuDeNovoEm, '18 dez');
    expect(c.segundos, 120);
  });

  test('RN-176: o texto vem do servidor', () {
    ChamarDeNovo de(String s, [num? km]) =>
        ChamarDeNovo.doServidor({'situacao': s, 'km': km});
    expect(de('online', 1.7).texto, 'Online · chega em ~9 min');
    expect(de('online').da, isTrue);
    expect(de('ocupado').da, isFalse);
    // RN-145.
    expect(de('limite').da, isFalse);
    expect(de('limite').texto, contains('2 dias nesta semana'));
    expect(de('longe', 30).texto, 'Longe deste endereço agora');
    expect(ChamarDeNovo.doServidor(null).texto, 'Offline agora');
  });
}
