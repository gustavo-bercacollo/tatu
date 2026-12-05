import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/duas_telas/ponte.dart';
import 'package:tatu/data/enderecos.dart';
import 'package:tatu/data/espera_cliente.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/pedido_servidor.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/data/servico_profissional.dart';

/// Fase 3b: o pedido e o aceite pelo servidor (RN-18 a RN-21,
/// RN-302 a RN-305). Um servidor falso responde às funções do banco.
class _Servidor implements Login {
  final chamadas = <(String, Map<String, Object?>)>[];

  /// Resposta (ou erro, se for String começando com "!") por função.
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

const _aceitou = {
  'situacao': 'aguardando_cliente',
  'trocas': 0,
  'aceito_em': '2026-12-05T10:00:00Z',
  'enviados': 2,
  'profissional': {
    'id': 'p1',
    'nome': 'Carla Souza',
    'genero': 'mulher',
    'sobre': 'Encanadora há 10 anos.',
    'especialidades': ['Vazamentos'],
    'distancia_km': 2.5,
    'servicos': 0,
    'nota': null,
  },
};

Future<void> _passar([int ms = 60]) =>
    Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  late Login original;
  late _Servidor servidor;
  late PonteServidor p;
  late List<Recado> recebidos;

  setUp(() {
    original = login;
    servidor = _Servidor();
    login = servidor;
    PonteServidor.intervaloCliente = const Duration(milliseconds: 10);
    PonteServidor.intervaloProfissional = const Duration(milliseconds: 10);
    enderecos.usar(
      const Endereco(
        id: 'casa',
        nome: 'Casa',
        tipo: TipoEndereco.casa,
        rua: 'Rua A, 10',
        bairro: 'Centro',
        complemento: 'apto 2',
        lat: -23.5,
        lng: -46.6,
      ),
    );
    p = PonteServidor();
    recebidos = [];
    p.recados.listen(recebidos.add);
  });

  tearDown(() {
    p.fechar();
    login = original;
    ladoClienteEncontrado = null;
    pedidoEmConversa = null;
    profissional.online = false;
    esperaCliente.restaurar();
    enderecos.restaurar();
  });

  Recado chamado(String id, {bool distancia = false}) => {
    'tipo': 'chamado',
    'id': id,
    'servico': 'Encanador',
    'descricao': 'Pia vazando',
    'distancia': distancia,
  };

  group('cliente', () {
    test('cria o pedido uma vez com o endereço do topo (RN-17)', () async {
      servidor.respostas['criar_pedido'] = 'ped1';
      servidor.respostas['acompanhar_pedido'] = {'situacao': 'buscando'};
      p.enviar(chamado('r1'));
      p.enviar(chamado('r1')); // a tela repete a cada 2 s
      await _passar();
      expect(servidor.nomes.where((n) => n == 'criar_pedido'), hasLength(1));
      final d = servidor.dadosDe('criar_pedido');
      expect(d['p_profissao'], 'Encanador');
      expect(d['p_modo'], 'local');
      expect(d['p_rua'], 'Rua A, 10');
      expect(d['p_bairro'], 'Centro');
      expect(d['p_lat'], -23.5);
      expect(p.pedido, 'ped1');
      expect(servidor.nomes, contains('acompanhar_pedido'));
      expect(recebidos, isEmpty);
    });

    test('à distância: sem endereço nem posição (RN-93)', () async {
      servidor.respostas['criar_pedido'] = 'ped1';
      p.enviar(chamado('r1', distancia: true));
      await _passar();
      final d = servidor.dadosDe('criar_pedido');
      expect(d['p_modo'], 'distancia');
      expect(d['p_rua'], '');
      expect(d['p_lat'], isNull);
    });

    test('alguém aceitou: "aceito" com os dados de quem aceitou', () async {
      servidor.respostas['criar_pedido'] = 'ped1';
      servidor.respostas['acompanhar_pedido'] = _aceitou;
      p.enviar(chamado('r1'));
      await _passar();
      expect(
        recebidos.where((r) => r['tipo'] == 'aceito').toList(),
        [
          {'tipo': 'aceito', 'id': 'r1'},
        ],
      );
      final f = ladoClienteEncontrado!;
      expect(f.nome, 'Carla Souza');
      expect(f.feminino, isTrue);
      // Sem avaliação ainda: nada inventado.
      expect(f.nota, 'Novo');
      expect(f.distancia, '2,5 km');
      expect(f.chegaEm, '11 min');
    });

    test('profissional desistiu: volta a buscar (RN-302)', () async {
      servidor.respostas['criar_pedido'] = 'ped1';
      servidor.respostas['acompanhar_pedido'] = _aceitou;
      p.enviar(chamado('r1'));
      await _passar();
      servidor.respostas['acompanhar_pedido'] = {'situacao': 'buscando'};
      await _passar();
      expect(recebidos.last, {'tipo': 'desistiu', 'id': 'r1'});
    });

    test('escolheu: escolher_profissional e para de acompanhar', () async {
      servidor.respostas['criar_pedido'] = 'ped1';
      servidor.respostas['acompanhar_pedido'] = _aceitou;
      p.enviar(chamado('r1'));
      await _passar();
      p.enviar({'tipo': 'escolheu', 'id': 'r1'});
      await _passar();
      expect(servidor.dadosDe('escolher_profissional'), {'p_pedido': 'ped1'});
      expect(pedidoEmConversa, 'ped1');
      expect(p.pedido, isNull);
      final antes = servidor.chamadas.length;
      await _passar();
      expect(servidor.chamadas.length, antes);
    });

    test('ver outro: ver_outro, sem "desistiu" e reaproveita o pedido '
        '(RN-305)', () async {
      servidor.respostas['criar_pedido'] = 'ped1';
      servidor.respostas['acompanhar_pedido'] = _aceitou;
      p.enviar(chamado('r1'));
      await _passar();
      servidor.respostas['acompanhar_pedido'] = {'situacao': 'buscando'};
      p.enviar({'tipo': 'escolheu_outro', 'id': 'r1'});
      await _passar();
      expect(servidor.dadosDe('ver_outro'), {'p_pedido': 'ped1'});
      expect(recebidos.where((r) => r['tipo'] == 'desistiu'), isEmpty);
      // A tela de busca abre de novo: mesmo pedido.
      p.enviar(chamado('r2'));
      await _passar();
      expect(servidor.nomes.where((n) => n == 'criar_pedido'), hasLength(1));
    });

    test('cancelou: cancelar_pedido', () async {
      servidor.respostas['criar_pedido'] = 'ped1';
      servidor.respostas['acompanhar_pedido'] = {'situacao': 'buscando'};
      p.enviar(chamado('r1'));
      await _passar();
      p.enviar({'tipo': 'cancelou'});
      await _passar();
      expect(servidor.dadosDe('cancelar_pedido'), {'p_pedido': 'ped1'});
      expect(p.pedido, isNull);
    });

    test('erro ao criar: avisa a tela uma vez só', () async {
      servidor.respostas['criar_pedido'] = '!sem_cpf';
      p.enviar(chamado('r1'));
      await _passar();
      p.enviar(chamado('r1'));
      await _passar();
      expect(recebidos, [
        {'tipo': 'erro', 'id': 'r1', 'mensagem': 'Falta o CPF da sua conta.'},
      ]);
      expect(servidor.nomes.where((n) => n == 'criar_pedido'), hasLength(1));
    });
  });

  group('profissional', () {
    const item = {
      'pedido': 'ped1',
      'profissao': 'Encanador',
      'descricao': 'Pia vazando',
      'modo': 'local',
      'bairro': 'Centro',
      'distancia_km': 1.0,
      'cliente': 'Ana',
      'cliente_pedidos': 3,
      'cliente_nota': 4.7,
    };

    test('online: os chamados chegam como recados (RN-310)', () async {
      servidor.respostas['meus_chamados'] = [item];
      profissional.online = true;
      profissional.notifyListeners();
      await _passar();
      final r = recebidos.firstWhere((r) => r['tipo'] == 'chamado');
      expect(r['id'], 'ped1');
      expect(r['endereco'], ''); // RN-28
      final c = ChamadoNovo.deRecado(r);
      expect(c.bairro, 'Centro');
      expect(c.distanciaKm, 1.0);
      expect(c.minutos, 7);
      expect(c.estimativaMax, 0);
      expect(c.pedidosCliente, 3);
    });

    test('offline: não consulta', () async {
      await _passar();
      expect(servidor.nomes, isNot(contains('meus_chamados')));
    });

    test('aceitou e o cliente escolheu (RN-304)', () async {
      servidor.respostas['meu_aceite'] = 'escolheu';
      p.enviar({'tipo': 'aceito', 'id': 'ped1'});
      await _passar();
      expect(servidor.dadosDe('aceitar_chamado'), {'p_pedido': 'ped1'});
      expect(recebidos.where((r) => r['tipo'] == 'escolheu').toList(), [
        {'tipo': 'escolheu', 'id': 'ped1'},
      ]);
    });

    test('outro aceitou antes (RN-20): "escolheu_outro"', () async {
      servidor.respostas['aceitar_chamado'] = '!chamado_indisponivel';
      p.enviar({'tipo': 'aceito', 'id': 'ped1'});
      await _passar();
      expect(recebidos, [
        {'tipo': 'escolheu_outro', 'id': 'ped1'},
      ]);
    });

    test('liberado (tempo ou ver outro): "escolheu_outro" (RN-305)', () async {
      servidor.respostas['meu_aceite'] = 'liberado';
      p.enviar({'tipo': 'aceito', 'id': 'ped1'});
      await _passar();
      expect(recebidos.last, {'tipo': 'escolheu_outro', 'id': 'ped1'});
    });

    test('desistiu: desistir_chamado (RN-302)', () async {
      servidor.respostas['meu_aceite'] = 'esperando';
      p.enviar({'tipo': 'aceito', 'id': 'ped1'});
      await _passar();
      p.enviar({'tipo': 'desistiu', 'id': 'ped1'});
      await _passar();
      expect(servidor.dadosDe('desistir_chamado'), {'p_pedido': 'ped1'});
      final antes = servidor.chamadas.length;
      await _passar();
      expect(servidor.chamadas.length, antes);
    });
  });
}
