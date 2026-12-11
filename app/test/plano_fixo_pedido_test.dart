import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/avaliacoes_servidor.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/plano_fixo.dart';
import 'package:tatu/data/planos_servidor.dart';
import 'package:tatu/shared/widgets/selo_plano_fixo.dart';

/// RN-144/RN-210: o pedido do plano fixo chega ao profissional. Antes, o
/// app pegava o primeiro serviço do histórico (até um cancelado), não
/// tentava de novo sem histórico e, se o servidor recusasse, o cliente
/// ficava "aguardando o valor" só no aparelho dele.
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
    if (r is String && r.startsWith('!')) {
      throw ErroLogin(mensagensDoServidor[r.substring(1)] ?? r);
    }
    return r;
  }

  List<String> get nomes => [for (final (n, _) in chamadas) n];

  Map<String, Object?> dadosDe(String nome) =>
      chamadas.lastWhere((c) => c.$1 == nome).$2;

  @override
  Future<Object?> chamarPublica(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async => null;

  @override
  Future<void> confirmar(String destino, String codigo) async {}

  @override
  Future<void> enviarCodigo(String destino) async {}

  @override
  Future<PessoaServidor?> minhaPessoa() async => null;

  @override
  Future<bool> retomar() async => false;

  @override
  Future<void> sair() async {}
}

Map<String, Object?> _servico(String id, {bool cancelado = false}) => {
  'id': id,
  'profissao': 'Diarista',
  'descricao': 'Limpeza da casa',
  'modo': 'local',
  'profissional': 'Luiza Souza',
  'genero': 'mulher',
  'rua': 'Rua das Flores, 120',
  'criado_em': '2026-12-04T13:00:00Z',
  'concluido_em': cancelado ? null : '2026-12-04T15:02:00Z',
  'cancelado_em': cancelado ? '2026-12-06T10:00:00Z' : null,
  'cancelado': cancelado,
  'visita_centavos': 4000,
  'servico_centavos': 11000,
  'avaliacao': null,
};

PlanoFixo? _pedir() => planosFixos.pedir(
  cliente: 'Ana Martins',
  profissional: 'Luiza Souza',
  endereco: 'Rua das Flores, 120',
  frequencia: FrequenciaPlano.mensal,
  visitasPorSemana: 1,
  dias: const [2],
  horario: '9:00',
  profissao: 'Diarista',
  feminino: true,
);

Map<String, Object?> _linha({
  List<Map<String, Object?>> propostas = const [],
}) => {
  'id': 'p1',
  'sou_cliente': false,
  'cliente': 'Ana',
  'cliente_genero': 'mulher',
  'profissional': 'Luiza Souza',
  'profissional_genero': 'mulher',
  'profissao': 'Diarista',
  'endereco': 'Rua das Flores, 120',
  'frequencia': 'mensal',
  'visitas_por_semana': 1,
  'dias': [2],
  'horario': '9:00',
  'status': 'pendente',
  'recusada': false,
  'propostas': propostas,
};

void main() {
  late Login original;
  late _Servidor servidor;
  final recusas = <String>[];

  setUp(() {
    original = login;
    servidor = _Servidor()..respostas['meus_planos'] = <Object?>[];
    login = servidor;
    conta.limpar();
    conta.entrouPeloServidor(
      const PessoaServidor(id: 'eu', nome: 'Ana Martins'),
    );
    pedidos.limpar();
    conversas.limpar();
    planosFixos.restaurar();
    recusas.clear();
    aoRecusarPedidoPlano = (_, m) => recusas.add(m);
    intervaloPlanos = const Duration(days: 1);
    ligarPlanosNoServidor();
  });

  tearDown(() {
    login = original;
    PlanosFixosRepo.aoMudar = null;
    aoRecusarPedidoPlano = null;
    conta.restaurar();
    pedidos.restaurar();
    conversas.restaurar();
    planosFixos.restaurar();
  });

  test('pula o serviço cancelado e pede pelo concluído', () async {
    pedidos.concluidosDoServidor([
      pedidoConcluidoDoServidor(_servico('cancelado', cancelado: true)),
      pedidoConcluidoDoServidor(_servico('feito')),
    ]);
    servidor.respostas['pedir_plano'] = 'p1';
    final p = _pedir()!;
    await pumpEventQueue();
    expect(servidor.dadosDe('pedir_plano')['p_pedido'], 'feito');
    expect(p.idServidor, 'p1');
    expect(planosFixos.planos, [p]);
    expect(recusas, isEmpty);
  });

  test('sem histórico no aparelho, lê de novo antes de pedir', () async {
    servidor.respostas['meus_pedidos_concluidos'] = [_servico('feito')];
    servidor.respostas['pedir_plano'] = 'p1';
    _pedir();
    await pumpEventQueue();
    expect(
      servidor.nomes,
      containsAllInOrder(['meus_pedidos_concluidos', 'pedir_plano']),
    );
    expect(servidor.dadosDe('pedir_plano')['p_pedido'], 'feito');
  });

  test('servidor recusa: o plano some e o cliente fica sabendo', () async {
    pedidos.concluidosDoServidor([pedidoConcluidoDoServidor(_servico('f'))]);
    servidor.respostas['pedir_plano'] = '!plano_ja_existe';
    _pedir();
    await pumpEventQueue();
    expect(planosFixos.planos, isEmpty);
    expect(recusas, [mensagensDoServidor['plano_ja_existe']]);
  });

  test('sem nenhum serviço concluído: avisa por quê', () async {
    servidor.respostas['meus_pedidos_concluidos'] = <Object?>[];
    _pedir();
    await pumpEventQueue();
    expect(servidor.nomes, isNot(contains('pedir_plano')));
    expect(planosFixos.planos, isEmpty);
    expect(recusas, [semServicoParaPlano]);
  });

  testWidgets('Mensagens: a vez de cada um aparece em laranja', (t) async {
    // Profissional: pedido novo, sem valor ainda.
    final pro = PlanosFixosRepo()
      ..doServidor([planoDoServidor(_linha(), meuNome: 'Luiza Souza')!]);
    final plano = pro.planoDoCliente('Ana')!;
    Future<void> ver(Widget? w) => t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: Scaffold(body: w ?? const SizedBox()),
      ),
    );
    await ver(SeloPlanoFixo.naLista(plano, cliente: false));
    expect(find.text('Plano fixo · responda'), findsOneWidget);
    // O cliente, esperando o valor: nada em laranja.
    await ver(SeloPlanoFixo.naLista(plano, cliente: true));
    expect(find.textContaining('Plano fixo ·'), findsNothing);

    // O valor chegou: a vez é do cliente.
    pro.doServidor([
      planoDoServidor(
        _linha(
          propostas: [
            {'centavos': 15000, 'do_cliente': false, 'aceite': false},
          ],
        ),
        meuNome: 'Luiza Souza',
      )!,
    ]);
    await ver(SeloPlanoFixo.naLista(plano, cliente: true));
    expect(find.text('Plano fixo · confirme o valor'), findsOneWidget);
    await ver(SeloPlanoFixo.naLista(plano, cliente: false));
    expect(find.textContaining('Plano fixo ·'), findsNothing);
  });
}
