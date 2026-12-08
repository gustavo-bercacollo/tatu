import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/canal_tatu.dart';
import 'package:tatu/data/plano_fixo.dart';
import 'package:tatu/data/planos_servidor.dart';

/// #92 (parte 1 da #84): negociação do plano fixo pelo servidor
/// (`20261208000002_plano_fixo_negociacao.sql`).
Map<String, Object?> _linha({
  bool souCliente = false,
  String status = 'pendente',
  List<Map<String, Object?>> propostas = const [],
  int? centavos,
}) => {
  'id': 'p1',
  'sou_cliente': souCliente,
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
  'status': status,
  'valor_centavos': centavos,
  'recusada': false,
  'propostas': propostas,
  'ativado_em': status == 'ativo' ? '2026-12-08T12:00:00Z' : null,
};

void main() {
  final acoes = <String>[];
  late PlanosFixosRepo repo;
  setUp(() {
    acoes.clear();
    repo = PlanosFixosRepo();
    PlanosFixosRepo.aoMudar = (a, p, [v]) => acoes.add(a);
  });
  tearDown(() => PlanosFixosRepo.aoMudar = null);

  test('lê a linha do servidor com os nomes de cada lado', () {
    final pro = planoDoServidor(_linha(), meuNome: 'Luiza Souza')!;
    expect(pro.cliente, 'Ana');
    expect(pro.profissional, 'Luiza Souza');
    expect(pro.frequencia, FrequenciaPlano.mensal);
    expect(pro.dias, [2]);
    final cli = planoDoServidor(
      _linha(souCliente: true),
      meuNome: 'Ana Martins',
    )!;
    expect(cli.cliente, 'Ana Martins');
    expect(planoDoServidor({'id': 1}, meuNome: 'x'), isNull);
  });

  test('profissional: pedido novo do cliente aparece e a vez é dele', () {
    repo.doServidor([planoDoServidor(_linha(), meuNome: 'Luiza Souza')!]);
    final p = repo.planoDoCliente('Ana')!;
    expect(p.idServidor, 'p1');
    expect(p.estado(), EstadoPlano.aguardandoValor);
    expect(repo.enviarValor(p, 150), isTrue);
    expect(acoes, ['enviar_valor']);
  });

  test('cliente: o valor do profissional chega e a confirmação vai ao '
      'servidor', () {
    final local = repo.pedir(
      cliente: 'Ana Martins',
      profissional: 'Luiza Souza',
      endereco: 'Rua das Flores, 120',
      frequencia: FrequenciaPlano.mensal,
      visitasPorSemana: 1,
      dias: const [2],
      horario: '9:00',
    )!;
    expect(acoes, ['pedir']);
    // O servidor responde com o valor: o pedido local é o mesmo plano.
    repo.doServidor([
      planoDoServidor(
        _linha(
          souCliente: true,
          centavos: 15000,
          propostas: [
            {'centavos': 15000, 'do_cliente': false, 'aceite': false},
          ],
        ),
        meuNome: 'Ana Martins',
      )!,
    ]);
    expect(repo.planos, hasLength(1));
    expect(local.idServidor, 'p1');
    expect(local.estado(), EstadoPlano.valorEnviado);
    expect(local.valorPorVisita, 150);
    repo.confirmar(local, cartao: 'Visa 4242');
    expect(acoes.last, 'confirmar');
    expect(local.visitas, isNotEmpty);
  });

  test('cliente pede outro valor; recusar só na vez dele', () {
    repo.doServidor([
      planoDoServidor(
        _linha(
          souCliente: true,
          propostas: [
            {'centavos': 15000, 'do_cliente': false},
          ],
        ),
        meuNome: 'Ana Martins',
      )!,
    ]);
    final p = repo.planos.single;
    expect(repo.pedirOutroValor(p, 130), isTrue);
    expect(acoes, ['pedir_outro']);
    repo.recusarValor(p); // não é a vez do cliente
    expect(acoes, ['pedir_outro']);
  });

  test('plano ativo no servidor ganha as visitas marcadas', () {
    repo.doServidor([
      planoDoServidor(
        _linha(
          status: 'ativo',
          centavos: 15000,
          propostas: [
            {'centavos': 15000, 'do_cliente': false},
          ],
        ),
        meuNome: 'Luiza Souza',
      )!,
    ]);
    final p = repo.planos.single;
    expect(p.status, StatusPlano.ativo);
    expect(p.visitas, hasLength(p.visitasNoPeriodo));
  });

  test('pedido recusado pelo servidor some', () {
    final p = repo.pedir(
      cliente: 'Ana Martins',
      profissional: 'Luiza Souza',
      endereco: 'Rua A',
      frequencia: FrequenciaPlano.semanal,
      visitasPorSemana: 1,
      dias: const [3],
      horario: '9:00',
    )!;
    repo.descartar(p);
    expect(repo.planos, isEmpty);
  });

  group('#93: agenda pelo servidor', () {
    Map<String, Object?> ativo({String situacao = 'agendada'}) => {
      ..._linha(
        status: 'ativo',
        centavos: 15000,
        propostas: [
          {'centavos': 15000, 'do_cliente': false},
        ],
      ),
      'inicio_periodo': '2026-12-08T12:00:00Z',
      'visitas': [
        {'id': 'v1', 'dia': '2026-12-09T12:00:00Z', 'situacao': situacao},
        {'id': 'v2', 'dia': '2026-12-16T12:00:00Z', 'situacao': 'agendada'},
      ],
      'cobrancas': [
        {
          'visitas_feitas': 1,
          'total_centavos': 15000,
          'comissao_centavos': 1500,
          'visitas': [
            {'dia': '2026-12-02T12:00:00Z', 'centavos': 15000},
          ],
        },
      ],
    };

    test('as visitas e as cobranças vêm do servidor', () {
      repo.doServidor([planoDoServidor(ativo(), meuNome: 'Luiza Souza')!]);
      final p = repo.planos.single;
      expect(p.visitas.map((v) => v.idServidor), ['v1', 'v2']);
      expect(p.cobrancas.single.repasse, 135);
      final v1 = p.visitas.first;
      // A mesma visita continua sendo o mesmo objeto (as telas guardam).
      repo.doServidor([
        planoDoServidor(ativo(situacao: 'nao_vai'), meuNome: 'Luiza Souza')!,
      ]);
      expect(identical(p.visitas.first, v1), isTrue);
      expect(v1.situacao, SituacaoVisita.naoVai);
    });

    test('"Não vou", pausar e cancelar vão ao servidor; o aviso do Tatu '
        'não nasce no aparelho', () {
      final visitas = <String?>[];
      PlanosFixosRepo.aoMudar = (a, p, [v]) {
        acoes.add(a);
        visitas.add(v?.idServidor);
      };
      repo.doServidor([planoDoServidor(ativo(), meuNome: 'Luiza Souza')!]);
      final p = repo.planos.single;
      final avisos = canalTatu.cliente.mensagens.length;
      repo.naoVou(p, p.visitas.first);
      expect(canalTatu.cliente.mensagens, hasLength(avisos));
      expect(acoes, ['nao_vou']);
      expect(visitas, ['v1']);
      repo.pausar(p);
      expect(p.noProximoPeriodo, StatusPlano.pausado);
      repo.cancelar(p);
      expect(acoes, ['nao_vou', 'pausar', 'cancelar']);
    });

    test('pausa e o que muda no próximo período vêm do servidor', () {
      repo.doServidor([
        planoDoServidor({
          ...ativo(),
          'status': 'pausado',
          'pausado_em': '2026-12-08T12:00:00Z',
          'semanas_sem_visita': 3,
          'visitas': <Object>[],
        }, meuNome: 'Ana Martins')!,
      ]);
      final p = repo.planos.single;
      expect(p.estado(), EstadoPlano.pausado);
      expect(p.visitas, isEmpty);
      expect(p.fimDaPausa, isNotNull);
    });
  });
}
