import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/rota.dart';
import 'package:tatu/data/mapas.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/core/localizacao.dart';
import 'package:tatu/data/atendimento_profissional.dart';
import 'package:tatu/data/codigo_porta.dart';
import 'package:tatu/data/duas_telas/ponte.dart';
import 'package:tatu/data/enderecos.dart';
import 'package:tatu/data/espera_cliente.dart';
import 'package:tatu/data/aviso_limite_chat.dart';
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
    if (r is ErroLimite) throw r;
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
    escolhaRestanteServidor = null;
    pedidoEmConversa = null;
    enderecoLiberado = null;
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
      expect(recebidos.where((r) => r['tipo'] == 'aceito').toList(), [
        {'tipo': 'aceito', 'id': 'r1'},
      ]);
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
      int acompanhou() =>
          servidor.nomes.where((n) => n == 'acompanhar_pedido').length;
      final antes = acompanhou();
      await _passar();
      expect(acompanhou(), antes);
      // Fase 4: agora acompanha o chat do pedido.
      expect(servidor.nomes, contains('conversa_do_pedido'));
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

    test('#271: cancelado e repetido não cria outro pedido', () async {
      servidor.respostas['criar_pedido'] = 'ped1';
      servidor.respostas['acompanhar_pedido'] = {'situacao': 'buscando'};
      p.enviar(chamado('r1'));
      await _passar();
      p
        ..enviar({'tipo': 'cancelou'})
        ..enviar(chamado('r1'));
      await _passar();
      expect(servidor.nomes.where((n) => n == 'criar_pedido'), hasLength(1));
      expect(p.pedido, isNull);
      // Um chamado novo, depois, funciona.
      p.enviar(chamado('r2'));
      await _passar();
      expect(servidor.nomes.where((n) => n == 'criar_pedido'), hasLength(2));
    });

    test(
      '#271: cancelou antes de o pedido nascer: cancela em seguida',
      () async {
        servidor.respostas['criar_pedido'] = 'ped1';
        p
          ..enviar(chamado('r1'))
          ..enviar({'tipo': 'cancelou'});
        await _passar();
        expect(servidor.dadosDe('cancelar_pedido'), {'p_pedido': 'ped1'});
        expect(p.pedido, isNull);
      },
    );

    test(
      'aceito traz quanto falta para escolher, do servidor (RN-343)',
      () async {
        servidor.respostas['criar_pedido'] = 'ped1';
        servidor.respostas['acompanhar_pedido'] = {
          ..._aceitou,
          'restante_escolha': 170,
        };
        p.enviar(chamado('r1'));
        await _passar();
        expect(escolhaRestanteServidor, const Duration(seconds: 170));
        p.enviar({'tipo': 'viu'});
        await _passar();
        expect(servidor.dadosDe('vi_quem_aceitou'), {'p_pedido': 'ped1'});
      },
    );

    test('pausado (RN-308): para de acompanhar e guarda o pedido; buscar de '
        'novo tira da pausa sem criar outro', () async {
      servidor.respostas['criar_pedido'] = 'ped1';
      servidor.respostas['acompanhar_pedido'] = _aceitou;
      p.enviar(chamado('r1'));
      await _passar();
      servidor.respostas['acompanhar_pedido'] = {'situacao': 'pausado'};
      // O relógio da tela acabou: confere no servidor.
      p.enviar({'tipo': 'tempo_acabou', 'id': 'r1'});
      await _passar();
      expect(p.pedido, 'ped1');
      expect(servidor.nomes, isNot(contains('ver_outro')));
      int acompanhou() =>
          servidor.nomes.where((n) => n == 'acompanhar_pedido').length;
      final antes = acompanhou();
      await _passar();
      expect(acompanhou(), antes);
      // "Buscar de novo" abre a busca: o mesmo pedido sai da pausa.
      servidor.respostas['acompanhar_pedido'] = {'situacao': 'buscando'};
      p.enviar(chamado('r2'));
      await _passar();
      expect(servidor.dadosDe('buscar_de_novo'), {'p_pedido': 'ped1'});
      expect(servidor.nomes.where((n) => n == 'criar_pedido'), hasLength(1));
      expect(acompanhou(), greaterThan(antes));
      expect(recebidos.where((r) => r['tipo'] == 'desistiu'), isEmpty);
    });

    test('pausado: cancelar_pedido', () async {
      servidor.respostas['meu_pedido_buscando'] = {
        'situacao': 'pausado',
        'pedido': 'ped9',
        'profissao': 'Eletricista',
        'liberado': {'nome': 'Luiza Lima', 'genero': 'mulher'},
      };
      await p.retomar();
      p.enviar({'tipo': 'cancelou'});
      await _passar();
      expect(servidor.dadosDe('cancelar_pedido'), {'p_pedido': 'ped9'});
    });

    group('retomar ao abrir o app (RN-343)', () {
      test('nenhum pedido aberto: nulo e não acompanha', () async {
        servidor.respostas['meu_pedido_buscando'] = null;
        expect(await p.retomar(), isNull);
        await _passar();
        expect(servidor.nomes, ['meu_pedido_buscando']);
      });

      test('sem conexão: nulo', () async {
        servidor.respostas['meu_pedido_buscando'] = '!sem_conta';
        expect(await p.retomar(), isNull);
      });

      test('esperando a escolha: quem aceitou e o tempo do servidor', () async {
        servidor.respostas['meu_pedido_buscando'] = {
          ..._aceitou,
          'restante_escolha': 95,
          'pedido': 'ped1',
          'profissao': 'Encanador',
          'descricao': 'Pia vazando',
          'modo': 'local',
          'bairro': 'Centro',
          'rua': 'Rua A, 10',
          'trocas': 1,
        };
        servidor.respostas['acompanhar_pedido'] = _aceitou;
        final a = (await p.retomar())!;
        expect(a.situacao, SituacaoAberto.escolhendo);
        expect(a.restante, const Duration(seconds: 95));
        expect(a.encontrado!.nome, 'Carla Souza');
        expect(a.servico, 'Encanador');
        expect(a.endereco, 'Rua A, 10');
        expect(a.trocas, 1);
        expect(p.pedido, 'ped1');
        // Continua acompanhando, sem repetir o "aceito".
        await _passar();
        expect(servidor.nomes, contains('acompanhar_pedido'));
        expect(recebidos.where((r) => r['tipo'] == 'aceito'), isEmpty);
        // O profissional desistiu: o recado vai para a tela retomada.
        servidor.respostas['acompanhar_pedido'] = {'situacao': 'buscando'};
        await _passar();
        expect(recebidos.last, {'tipo': 'desistiu', 'id': a.recado});
      });

      test(
        'buscando: acompanha (a busca segue) e à distância sem rua',
        () async {
          servidor.respostas['meu_pedido_buscando'] = {
            'situacao': 'buscando',
            'pedido': 'ped2',
            'profissao': 'Designer',
            'modo': 'distancia',
          };
          servidor.respostas['acompanhar_pedido'] = {'situacao': 'buscando'};
          final a = (await p.retomar())!;
          expect(a.situacao, SituacaoAberto.buscando);
          expect(a.distancia, isTrue);
          expect(a.endereco, 'À distância');
          await _passar();
          expect(servidor.nomes, contains('acompanhar_pedido'));
        },
      );

      test('pausado: quem foi liberado e não acompanha', () async {
        servidor.respostas['meu_pedido_buscando'] = {
          'situacao': 'pausado',
          'pedido': 'ped3',
          'profissao': 'Eletricista',
          'descricao': 'Tomada soltando faísca',
          'modo': 'local',
          'bairro': 'Centro',
          'trocas': 2,
          'liberado': {'nome': 'Luiza Lima', 'genero': 'mulher'},
        };
        final a = (await p.retomar())!;
        expect(a.situacao, SituacaoAberto.pausado);
        expect(a.liberado, 'Luiza Lima');
        expect(a.liberadoFeminino, isTrue);
        expect(a.endereco, 'Centro');
        expect(a.trocas, 2);
        await _passar();
        expect(servidor.nomes, ['meu_pedido_buscando']);
      });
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

    test('#330: online só guardado: espera o servidor confirmar', () async {
      profissional.mostrarOnlineGuardado(true);
      await _passar();
      expect(servidor.nomes, isNot(contains('meus_chamados')));
      profissional.onlineConfirmado = true;
      profissional.notifyListeners();
      await _passar();
      expect(servidor.nomes, contains('meus_chamados'));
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

  group('chat (Fase 4)', () {
    Map<String, Object?> proposta(
      String id, {
      required bool minha,
      required String tipo,
      required String situacao,
      int visita = 0,
      int servico = 0,
    }) => {
      'id': id,
      'minha': minha,
      'tipo': tipo,
      'situacao': situacao,
      'rodada': 1,
      'visita_centavos': visita,
      'servico_centavos': servico,
    };

    Future<void> clienteEscolheu() async {
      servidor.respostas['criar_pedido'] = 'ped1';
      servidor.respostas['acompanhar_pedido'] = _aceitou;
      servidor.respostas['conversa_do_pedido'] = {
        'situacao': 'negociando',
        'mensagens': [],
        'propostas': [],
      };
      p.enviar(chamado('r1'));
      await _passar();
      p.enviar({'tipo': 'escolheu', 'id': 'r1'});
      await _passar();
      recebidos.clear();
    }

    test('cliente: mensagem vai e a do profissional chega uma vez', () async {
      await clienteEscolheu();
      p.enviar({'tipo': 'msg', 'texto': 'Oi'});
      await _passar();
      expect(servidor.dadosDe('enviar_mensagem'), {
        'p_pedido': 'ped1',
        'p_texto': 'Oi',
        // RN-352: chave única gerada no toque.
        'p_chave': isA<String>(),
      });
      servidor.respostas['conversa_do_pedido'] = {
        'situacao': 'negociando',
        'mensagens': [
          {'id': 'm1', 'texto': 'Chego em 10 min', 'criada_em': 't1'},
        ],
        'propostas': [],
      };
      await _passar();
      expect(recebidos.where((r) => r['tipo'] == 'msg').toList(), [
        {
          'tipo': 'msg',
          'texto': 'Chego em 10 min',
          'em': 't1',
          'pedido': 'ped1',
        },
      ]);
      expect(servidor.dadosDe('conversa_do_pedido')['p_desde'], 't1');
    });

    test(
      'cliente: valor chega; pedir outro e confirmar (RN-26, RN-27)',
      () async {
        await clienteEscolheu();
        servidor.respostas['conversa_do_pedido'] = {
          'situacao': 'negociando',
          'mensagens': [],
          'propostas': [
            proposta(
              'v1',
              minha: false,
              tipo: 'valor',
              situacao: 'pendente',
              visita: 5000,
              servico: 15000,
            ),
          ],
        };
        await _passar();
        expect(recebidos, [
          {'tipo': 'valor', 'visita': 50.0, 'servico': 150.0, 'sinal': 0.0},
        ]);
        p.enviar({'tipo': 'contraproposta', 'total': 180});
        await _passar();
        expect(servidor.dadosDe('pedir_outro_valor'), {
          'p_pedido': 'ped1',
          'p_total_centavos': 18000,
        });
        // #451: o servidor guarda se foi Pix.
        p.enviar({'tipo': 'confirmado', 'total': 200, 'pix': true});
        await _passar();
        expect(servidor.dadosDe('confirmar_valor'), {
          'p_pedido': 'ped1',
          'p_pix': true,
        });
      },
    );

    test('cliente: o profissional aceitou o valor pedido', () async {
      await clienteEscolheu();
      servidor.respostas['conversa_do_pedido'] = {
        'situacao': 'valor_confirmado',
        'mensagens': [],
        'propostas': [
          proposta(
            'c1',
            minha: true,
            tipo: 'contraproposta',
            situacao: 'confirmada',
            servico: 18000,
          ),
        ],
      };
      await _passar();
      expect(recebidos, [
        {'tipo': 'aceitou_proposta', 'total': 180.0, 'sinal': 0.0},
      ]);
    });

    test('profissional: valor, contraproposta, confirmado com endereço '
        '(RN-28)', () async {
      servidor.respostas['meu_aceite'] = 'escolheu';
      servidor.respostas['conversa_do_pedido'] = {
        'situacao': 'negociando',
        'mensagens': [],
        'propostas': [],
      };
      p.enviar({'tipo': 'aceito', 'id': 'ped1'});
      await _passar();
      expect(pedidoEmConversa, 'ped1');
      recebidos.clear();

      p.enviar({'tipo': 'valor', 'visita': 50, 'servico': 150});
      await _passar();
      expect(servidor.dadosDe('enviar_valor'), {
        'p_pedido': 'ped1',
        'p_visita_centavos': 5000,
        'p_servico_centavos': 15000,
        'p_chave': isA<String>(),
      });

      servidor.respostas['conversa_do_pedido'] = {
        'situacao': 'negociando',
        'mensagens': [],
        'propostas': [
          proposta(
            'v1',
            minha: true,
            tipo: 'valor',
            situacao: 'recusada',
            visita: 5000,
            servico: 15000,
          ),
          proposta(
            'c1',
            minha: false,
            tipo: 'contraproposta',
            situacao: 'pendente',
            servico: 18000,
          ),
        ],
      };
      await _passar();
      expect(recebidos, [
        {'tipo': 'contraproposta', 'total': 180.0, 'pedido': 'ped1'},
      ]);
      expect(enderecoLiberado, isNull);

      servidor.respostas['conversa_do_pedido'] = {
        'situacao': 'valor_confirmado',
        'mensagens': [],
        'propostas': [
          proposta('v1', minha: true, tipo: 'valor', situacao: 'recusada'),
          proposta(
            'c1',
            minha: false,
            tipo: 'contraproposta',
            situacao: 'recusada',
            servico: 18000,
          ),
          proposta(
            'v2',
            minha: true,
            tipo: 'valor',
            situacao: 'confirmada',
            visita: 5000,
            servico: 14000,
          ),
        ],
        'endereco': {
          'rua': 'Rua A, 10',
          'complemento': 'apto 2',
          'cidade': 'São Paulo',
        },
      };
      await _passar();
      expect(recebidos.last, {
        'tipo': 'confirmado',
        'total': 190.0,
        'visita': 50.0,
        'sinal': 0.0,
        'pedido': 'ped1',
      });
      final c = comEnderecoLiberado(
        const ChamadoNovo(rua: '', bairro: 'Centro'),
      );
      expect(c.rua, 'Rua A, 10');
      expect(c.complemento, 'apto 2');
      expect(c.bairro, 'Centro');
    });

    test('#118: profissional reabre o app no meio do atendimento', () async {
      servidor.respostas['conversa_do_pedido'] = {
        'situacao': 'a_caminho',
        'mensagens': [],
        'propostas': [
          proposta(
            'v1',
            minha: true,
            tipo: 'valor',
            situacao: 'confirmada',
            visita: 4000,
            servico: 16000,
          ),
        ],
      };
      reabrirConversaProfissional!('ped1', desde: 't9');
      await _passar();
      // Só as mensagens depois da última guardada; as propostas todas.
      expect(servidor.dadosDe('conversa_do_pedido'), {
        'p_pedido': 'ped1',
        'p_desde': 't9',
      });
      expect(recebidos, [
        {
          'tipo': 'confirmado',
          'total': 200.0,
          'visita': 40.0,
          'sinal': 0.0,
          'pedido': 'ped1',
          'antigo': true,
        },
        {'tipo': 'ja_saiu', 'antigo': true},
      ]);
      // As ações do chat voltam a ir para o pedido.
      p.enviar({'tipo': 'msg', 'texto': 'Já estou chegando'});
      await _passar();
      expect(servidor.dadosDe('enviar_mensagem')['p_pedido'], 'ped1');
    });

    test('#118: valor ainda sem resposta volta como "aguardando"', () async {
      servidor.respostas['conversa_do_pedido'] = {
        'situacao': 'negociando',
        'mensagens': [],
        'propostas': [
          proposta(
            'v1',
            minha: true,
            tipo: 'valor',
            situacao: 'pendente',
            visita: 0,
            servico: 12000,
          ),
        ],
      };
      reabrirConversaProfissional!('ped1');
      await _passar();
      expect(recebidos, [
        {
          'tipo': 'meu_valor',
          'rodada': 1,
          'visita': 0.0,
          'servico': 120.0,
          'sinal': 0.0,
        },
      ]);
    });

    test('RN-102: à distância, o sinal vai com o valor e volta', () async {
      servidor.respostas['meu_aceite'] = 'escolheu';
      servidor.respostas['conversa_do_pedido'] = {
        'situacao': 'negociando',
        'mensagens': [],
        'propostas': [],
      };
      p.enviar({'tipo': 'aceito', 'id': 'ped1'});
      await _passar();
      p.enviar({'tipo': 'valor', 'visita': 0, 'servico': 250, 'sinal': 75});
      await _passar();
      expect(servidor.dadosDe('enviar_valor')['p_sinal_centavos'], 7500);

      servidor.respostas['conversa_do_pedido'] = {
        'situacao': 'em_servico',
        'mensagens': [],
        'propostas': [
          {
            ...proposta(
              'v1',
              minha: true,
              tipo: 'valor',
              situacao: 'confirmada',
              servico: 25000,
            ),
            'sinal_centavos': 7500,
          },
        ],
      };
      await _passar();
      final r = recebidos.lastWhere((r) => r['tipo'] == 'confirmado');
      expect(r['total'], 250.0);
      expect(r['sinal'], 75.0);
    });

    test('profissional: o cliente recusou: "recusado" uma vez', () async {
      servidor.respostas['meu_aceite'] = 'escolheu';
      servidor.respostas['conversa_do_pedido'] = {
        'situacao': 'sem_acordo',
        'mensagens': [],
        'propostas': [],
      };
      p.enviar({'tipo': 'aceito', 'id': 'ped1'});
      await _passar(120);
      expect(recebidos.where((r) => r['tipo'] == 'recusado'), hasLength(1));
    });

    test('RN-325: encerrada sem resposta chega aos dois uma vez', () async {
      final encerrada = {
        'situacao': 'cancelado',
        'mensagens': [],
        'propostas': [],
        'cancelamento': {'por': 'tatu', 'deslocamento_centavos': 0},
      };
      await clienteEscolheu();
      servidor.respostas['conversa_do_pedido'] = encerrada;
      await _passar(120);
      expect(recebidos, [
        {'tipo': 'encerrada_sem_resposta'},
      ]);
    });

    test('RN-325: o profissional também recebe o aviso', () async {
      servidor.respostas['meu_aceite'] = 'escolheu';
      servidor.respostas['conversa_do_pedido'] = {
        'situacao': 'cancelado',
        'mensagens': [],
        'propostas': [],
        'cancelamento': {'por': 'tatu', 'deslocamento_centavos': 0},
      };
      p.enviar({'tipo': 'aceito', 'id': 'ped1'});
      await _passar(120);
      expect(
        recebidos.where((r) => r['tipo'] == 'encerrada_sem_resposta'),
        hasLength(1),
      );
      expect(
        recebidos.where((r) => r['tipo'] == 'cancelou_atendimento'),
        isEmpty,
      );
    });

    // RN-44 (bug de 06/12/2026): o profissional cancelava e o cliente não
    // via nada.
    test('RN-44: o profissional cancela no servidor', () async {
      servidor.respostas['meu_aceite'] = 'escolheu';
      servidor.respostas['conversa_do_pedido'] = {
        'situacao': 'negociando',
        'mensagens': [],
        'propostas': [],
      };
      p.enviar({'tipo': 'aceito', 'id': 'ped1'});
      await _passar(120);
      p.enviar({'tipo': 'profissional_cancelou'});
      await _passar();
      expect(servidor.dadosDe('cancelar_atendimento_profissional'), {
        'p_pedido': 'ped1',
      });
    });

    test('RN-44: o cliente recebe "profissional_cancelou" uma vez', () async {
      await clienteEscolheu();
      servidor.respostas['conversa_do_pedido'] = {
        'situacao': 'cancelado',
        'mensagens': [],
        'propostas': [],
        'cancelamento': {'por': 'profissional', 'deslocamento_centavos': 0},
      };
      await _passar(120);
      expect(recebidos, [
        {'tipo': 'profissional_cancelou'},
      ]);
    });

    test('a 21ª recusada: cartão laranja, enviar travado até a hora', () async {
      avisoLimiteChat.limpar();
      await clienteEscolheu();
      final libera = DateTime.now().add(const Duration(seconds: 40));
      servidor.respostas['enviar_mensagem'] = ErroLimite(
        'muitas_mensagens',
        libera,
      );
      p.enviar({'tipo': 'msg', 'texto': 'Oi'});
      await _passar();
      expect(
        avisoLimiteChat.texto,
        'Muitas mensagens seguidas. Espere alguns segundos para mandar a '
        'próxima.',
      );
      expect(avisoLimiteChat.travado, isTrue);
      // Issue #154: a recusada não fica na conversa; o texto volta.
      expect(avisoLimiteChat.devolvido, 'Oi');
      expect(avisoLimiteChat.pegarDevolvido(), 'Oi');
      expect(avisoLimiteChat.devolvido, isNull);
      // Liberou: a próxima vai e o aviso some.
      servidor.respostas.remove('enviar_mensagem');
      avisoLimiteChat.recusou(
        avisoLimiteChat.texto!,
        DateTime.now().subtract(const Duration(seconds: 1)),
      );
      expect(avisoLimiteChat.travado, isFalse);
      p.enviar({'tipo': 'msg', 'texto': 'De novo'});
      await _passar();
      expect(avisoLimiteChat.texto, isNull);
    });

    test('erro do servidor no chat vira "erro_chat"', () async {
      await clienteEscolheu();
      servidor.respostas['enviar_mensagem'] = '!chat_bloqueado';
      p.enviar({'tipo': 'msg', 'texto': 'Oi'});
      await _passar();
      expect(recebidos.first, {
        'tipo': 'erro_chat',
        'mensagem': 'Esta conversa está só para leitura.',
      });
    });
  });

  group('andamento no local', () {
    Map<String, Object?> conversa(String situacao, {String? codigo}) => {
      'situacao': situacao,
      'mensagens': [],
      'propostas': [],
      'codigo': ?codigo,
    };

    Future<void> clienteEscolheu() async {
      servidor.respostas['criar_pedido'] = 'ped1';
      servidor.respostas['acompanhar_pedido'] = _aceitou;
      servidor.respostas['conversa_do_pedido'] = conversa('negociando');
      p.enviar({
        'tipo': 'chamado',
        'id': 'r1',
        'servico': 'Encanador',
        'descricao': 'Pia vazando',
      });
      await _passar();
      p.enviar({'tipo': 'escolheu', 'id': 'r1'});
      await _passar();
      recebidos.clear();
    }

    test('cliente: código uma vez e cada etapa na ordem (RN-39, RN-76, '
        'RN-80, RN-31)', () async {
      await clienteEscolheu();
      servidor.respostas['conversa_do_pedido'] = conversa(
        'valor_confirmado',
        codigo: '7855',
      );
      await _passar();
      servidor.respostas['conversa_do_pedido'] = conversa(
        'a_caminho',
        codigo: '7855',
      );
      await _passar();
      // Uma consulta pulou "chegou": os dois avisos chegam na ordem.
      servidor.respostas['conversa_do_pedido'] = conversa('em_servico');
      await _passar();
      servidor.respostas['conversa_do_pedido'] = conversa(
        'aguardando_confirmacao',
      );
      await _passar();
      expect(recebidos, [
        {'tipo': 'codigo_porta', 'codigo': '7855'},
        {'tipo': 'a_caminho'},
        {'tipo': 'cheguei'},
        {'tipo': 'codigo_certo'},
        {'tipo': 'concluiu'},
      ]);
      p.enviar({'tipo': 'conclusao_confirmada'});
      await _passar();
      expect(servidor.dadosDe('confirmar_conclusao'), {'p_pedido': 'ped1'});
    });

    test('#336: a hora da conclusão e a confirmação do servidor', () async {
      await clienteEscolheu();
      const em = '2026-12-05T12:00:00+00:00';
      servidor.respostas['conversa_do_pedido'] = {
        ...conversa('aguardando_confirmacao'),
        'profissional_concluiu_em': em,
      };
      await _passar();
      expect(recebidos.last, {'tipo': 'concluiu', 'em': em});
      servidor.respostas['conversa_do_pedido'] = conversa('concluido');
      await _passar();
      expect(recebidos.last, {'tipo': 'confirmou_sozinho', 'pedido': 'ped1'});
      expect(
        recebidos.where((r) => r['tipo'] == 'confirmou_sozinho'),
        hasLength(1),
      );
    });

    test(
      'profissional: etapas vão ao servidor e a confirmação volta',
      () async {
        servidor.respostas['meu_aceite'] = 'escolheu';
        servidor.respostas['conversa_do_pedido'] = conversa('valor_confirmado');
        p.enviar({'tipo': 'aceito', 'id': 'ped1'});
        await _passar();
        p.enviar({'tipo': 'a_caminho'});
        p.enviar({'tipo': 'cheguei'});
        p.enviar({'tipo': 'concluiu'});
        await _passar();
        for (final f in ['estou_a_caminho', 'cheguei', 'concluir_servico']) {
          expect(servidor.dadosDe(f), {'p_pedido': 'ped1'});
        }
        servidor.respostas['conversa_do_pedido'] = conversa('concluido');
        await _passar();
        expect(
          recebidos.where((r) => r['tipo'] == 'conclusao_confirmada'),
          hasLength(1),
        );
      },
    );

    test(
      '#238: cliente vê o endereço e o profissional andando no mapa',
      () async {
        final antes = PonteServidor.intervaloPosicao;
        PonteServidor.intervaloPosicao = const Duration(milliseconds: 20);
        addTearDown(() => PonteServidor.intervaloPosicao = antes);
        pedidos.restaurar();
        addTearDown(pedidos.restaurar);
        servidor.respostas['lugar_do_pedido'] = {'lat': -22.95, 'lng': -43.7};
        servidor.respostas['onde_esta_profissional'] = {
          'lat': -22.93, 'lng': -43.71, 'km': 2.4, 'minutos': 6, //
        };
        await clienteEscolheu();
        servidor.respostas['conversa_do_pedido'] = conversa('a_caminho');
        await _passar();
        pedidos.definirCodigo('7855');
        if (pedidos.andamento!.etapasFeitas != 3) pedidos.saiu();
        await _passar();
        expect(pedidos.andamento!.lugar, const Posicao(-22.95, -43.7));
        expect(pedidos.andamento!.onde, const Posicao(-22.93, -43.71));
        servidor.respostas['onde_esta_profissional'] = {
          'lat': -22.94, 'lng': -43.705, 'km': 1.2, 'minutos': 3, //
        };
        await _passar();
        expect(pedidos.andamento!.onde, const Posicao(-22.94, -43.705));
        expect(pedidos.andamento!.minutosFaltando(), 3);
        expect(
          servidor.chamadas.where((x) => x.$1 == 'lugar_do_pedido'),
          hasLength(1),
          reason: 'o endereço não muda: pergunta uma vez',
        );
      },
    );

    test('#238: profissional a caminho: posição dele e do cliente no mapa, '
        'só depois do valor confirmado (RN-28)', () async {
      final gps = pegarPosicao;
      pegarPosicao = () async => const Posicao(-22.93, -43.71);
      addTearDown(() {
        pegarPosicao = gps;
        atendimentoProfissional.restaurar();
      });
      atendimentoProfissional.lugar = null;
      servidor.respostas['lugar_do_pedido'] = {'lat': -22.95, 'lng': -43.7};
      servidor.respostas['enviar_posicao_atendimento'] = 2400;
      servidor.respostas['meu_aceite'] = 'escolheu';
      servidor.respostas['conversa_do_pedido'] = conversa('negociando');
      p.enviar({'tipo': 'aceito', 'id': 'ped1'});
      await _passar();
      expect(atendimentoProfissional.lugar, isNull);
      servidor.respostas['conversa_do_pedido'] = conversa('a_caminho');
      await _passar();
      expect(atendimentoProfissional.lugar, const Posicao(-22.95, -43.7));
      expect(atendimentoProfissional.eu, const Posicao(-22.93, -43.71));
      expect(atendimentoProfissional.metrosAteCliente, 2400);
    });

    // #262: rota em linha reta, do ponto do GPS até o endereço.
    const linha = '~}bkC~fiiG~{B_}@';
    Map<String, Object> guardada(int versao) => {
      'linha': linha,
      'metros': 3000,
      'segundos': 600,
      'versao': versao,
    };

    Future<_MapasRota> aCaminho() async {
      final gps = pegarPosicao;
      final antes = mapas;
      final m = _MapasRota(Rota(linha: linha, metros: 3000, segundos: 600));
      mapas = m;
      pegarPosicao = () async => Rota.decodificar(linha).first;
      final intervalo = PonteServidor.intervaloPosicao;
      PonteServidor.intervaloPosicao = const Duration(milliseconds: 20);
      addTearDown(() {
        PonteServidor.intervaloPosicao = intervalo;
        mapas = antes;
        pegarPosicao = gps;
        atendimentoProfissional.restaurar();
      });
      atendimentoProfissional
        ..restaurar()
        ..irAteCliente(const ServicoAceito());
      final ate = Rota.decodificar(linha).last;
      servidor.respostas['lugar_do_pedido'] = {'lat': ate.lat, 'lng': ate.lng};
      servidor.respostas['enviar_posicao_atendimento'] = 2400;
      servidor.respostas['meu_aceite'] = 'escolheu';
      servidor.respostas['conversa_do_pedido'] = conversa('a_caminho');
      p.enviar({'tipo': 'aceito', 'id': 'ped1'});
      await _passar();
      await _passar();
      return m;
    }

    test('#262: a caminho busca a rota uma vez e guarda para o '
        'cliente', () async {
      servidor.respostas['pode_buscar_rota'] = true;
      servidor.respostas['guardar_rota'] = 1;
      final m = await aCaminho();
      expect(m.pedidas, 1);
      expect(atendimentoProfissional.trecho!.minutos, 10);
      // RN-165: com a rota, manda quanto falta (o servidor avisa o cliente).
      expect(servidor.dadosDe('enviar_posicao_atendimento')['p_segundos'], 600);
      expect(servidor.dadosDe('guardar_rota'), {
        'p_pedido': 'ped1',
        'p_linha': linha,
        'p_metros': 3000,
        'p_segundos': 600,
      });
    });

    test('#262: passou do limite grátis: não pergunta ao Google', () async {
      servidor.respostas['pode_buscar_rota'] = false;
      final m = await aCaminho();
      expect(m.pedidas, 0);
      expect(atendimentoProfissional.trecho, isNull);
      expect(
        servidor.dadosDe('enviar_posicao_atendimento'),
        isNot(contains('p_segundos')),
      );
      expect(atendimentoProfissional.metrosAteCliente, 2400);
    });

    test('#262: reabriu o app: usa a rota guardada', () async {
      servidor.respostas['pode_buscar_rota'] = true;
      servidor.respostas['rota_do_pedido'] = guardada(1);
      final m = await aCaminho();
      expect(m.pedidas, 0);
      expect(atendimentoProfissional.trecho!.metros, 3000);
    });

    test(
      '#262: cliente lê a rota só quando muda, e o tempo é o dela',
      () async {
        final antes = PonteServidor.intervaloPosicao;
        PonteServidor.intervaloPosicao = const Duration(milliseconds: 20);
        addTearDown(() => PonteServidor.intervaloPosicao = antes);
        pedidos.restaurar();
        addTearDown(pedidos.restaurar);
        final de = Rota.decodificar(linha).first;
        servidor.respostas['rota_do_pedido'] = guardada(1);
        servidor.respostas['onde_esta_profissional'] = {
          'lat': de.lat, 'lng': de.lng, 'km': 2.4, 'minutos': 6, //
          'rota_versao': 1,
        };
        await clienteEscolheu();
        pedidos.definirCodigo('7855');
        if (pedidos.andamento!.etapasFeitas != 3) pedidos.saiu();
        servidor.respostas['conversa_do_pedido'] = conversa('a_caminho');
        await _passar();
        await _passar();
        expect(pedidos.andamento!.caminho, hasLength(2));
        expect(pedidos.andamento!.minutosFaltando(), 10);
        expect(
          servidor.chamadas.where((x) => x.$1 == 'rota_do_pedido'),
          hasLength(1),
        );
      },
    );

    test('profissional: código conferido no servidor (RN-39/RN-167)', () async {
      servidor.respostas['meu_aceite'] = 'escolheu';
      servidor.respostas['conversa_do_pedido'] = conversa('chegou');
      p.enviar({'tipo': 'aceito', 'id': 'ped1'});
      await _passar();
      final conferir = codigoNoServidor!;
      servidor.respostas['conferir_codigo'] = 'errado';
      expect(await conferir('1111'), ResultadoCodigo.errado);
      expect(servidor.dadosDe('conferir_codigo'), {
        'p_pedido': 'ped1',
        'p_codigo': '1111',
      });
      servidor.respostas['conferir_codigo'] = 'certo';
      expect(await conferir('7855'), ResultadoCodigo.certo);
      servidor.respostas['conferir_codigo'] = 'bloqueado';
      expect(await conferir('0000'), ResultadoCodigo.bloqueado);
      servidor.respostas['conferir_codigo'] = '!etapa_invalida';
      expect(await conferir('0000'), isNull);
    });

    test('fechar a ponte solta a conferência no servidor', () {
      expect(codigoNoServidor, isNotNull);
      p.fechar();
      expect(codigoNoServidor, isNull);
      p = PonteServidor(ouvirProfissional: false);
    });
  });
}

class _MapasRota extends MapasExemplo {
  _MapasRota(this.resposta);

  final Rota resposta;
  int pedidas = 0;

  @override
  Future<Rota?> rota(Posicao de, Posicao ate) async {
    pedidas++;
    return resposta;
  }
}
