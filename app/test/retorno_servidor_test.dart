import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/retorno.dart';
import 'package:tatu/data/retornos_servidor.dart';

/// #94 (parte 3 da #84): o retorno pelo servidor
/// (`20261208000004_retorno.sql`).
Map<String, Object?> _linha({
  bool souCliente = true,
  String situacao = 'aguardando',
  List<Map<String, Object?>> horarios = const [],
  String? marcado,
  Map<String, Object?>? remarcacao,
  List<String> historico = const [],
}) => {
  'id': 'r1',
  'pedido_id': 'abcd1234-0000-0000-0000-000000000000',
  'sou_cliente': souCliente,
  'profissao': 'Encanador',
  'descricao_servico': 'Vazamento na pia',
  'concluido_em': '2026-12-06T15:00:00Z',
  'profissional': 'Luiza Souza',
  'profissional_genero': 'mulher',
  'cliente': 'Ana',
  'cliente_genero': 'mulher',
  'valor_centavos': 12000,
  'descricao': 'Voltou a pingar',
  'motivo': null,
  'fotos': ['2026-12-08T13:00:00Z'],
  'retido': false,
  'situacao': situacao,
  'falha': null,
  'contou_falta': true,
  'pedido_em': '2026-12-08T13:05:00Z',
  'aceito_em': situacao == 'aguardando' ? null : '2026-12-08T14:00:00Z',
  'horarios': horarios,
  'urgente': horarios.isNotEmpty,
  'marcado_para': marcado,
  'remarcou_cliente': remarcacao?['do_cliente'] == true,
  'remarcou_profissional': false,
  'remarcacao': remarcacao,
  'historico': historico,
};

RetornoServidor _r(Map<String, Object?> m, {String meuNome = 'Ana Lima'}) =>
    retornoDoServidor(m, meuNome: meuNome)!;

PedidoRetorno _local({String servico = '#TT-ABCD1234'}) => PedidoRetorno(
  servico: servico,
  servicoNome: 'Encanador',
  descricaoServico: 'Vazamento na pia',
  diaServico: '06 dez',
  profissional: 'Luiza Souza',
  profissionalFeminino: true,
  cliente: 'Ana Lima',
  clienteFeminina: true,
  valorServico: 120,
  descricao: 'Voltou a pingar',
  fotos: const [],
  pedidoEm: DateTime(2026, 12, 8, 10),
  retido: false,
);

void main() {
  final acoes = <(String, Object?)>[];
  late RetornosRepo repo;
  setUp(() {
    acoes.clear();
    repo = RetornosRepo()..limpar();
    RetornosRepo.aoMudar = (a, r, [d]) => acoes.add((a, d));
  });
  tearDown(() => RetornosRepo.aoMudar = null);

  group('leitura', () {
    test('cliente se vê pelo nome da conta; profissional vê o 1º nome', () {
      final c = _r(_linha());
      expect(c.cliente, 'Ana Lima');
      expect(c.servico, '#TT-ABCD1234');
      expect(c.valorServico, 120);
      expect(c.fotos, hasLength(1));
      expect(c.situacao, SituacaoRetorno.aguardando);
      final p = _r(_linha(souCliente: false), meuNome: 'Luiza Souza');
      expect(p.cliente, 'Ana');
      expect(p.profissional, 'Luiza Souza');
    });

    test('horários, marcado, remarcação e histórico (RN-213/RN-214)', () {
      final s = _r(
        _linha(
          situacao: 'aceito',
          horarios: [
            {'dia': '2026-12-09', 'periodo': 'tarde'},
            {'dia': '2026-12-10', 'periodo': 'manha'},
          ],
          marcado: '2026-12-09T17:00:00Z',
          remarcacao: {
            'do_cliente': true,
            'dia': '2026-12-11',
            'periodo': 'noite',
          },
          historico: ['Cliente marcou: qua à tarde, qui de manhã'],
        ),
      );
      expect(s.situacao, SituacaoRetorno.aceito);
      expect(s.horarios, [
        OpcaoHorario(DateTime(2026, 12, 9), PeriodoDia.tarde),
        OpcaoHorario(DateTime(2026, 12, 10), PeriodoDia.manha),
      ]);
      expect(s.urgente, isTrue);
      expect(s.marcadoPara, DateTime.utc(2026, 12, 9, 17).toLocal());
      expect(s.remarcacao!.doCliente, isTrue);
      expect(s.remarcacao!.periodo, PeriodoDia.noite);
      expect(s.remarcouCliente, isTrue);
      expect(s.historico, hasLength(1));
    });
  });

  group('doServidor', () {
    test('adota o pedido local pelo serviço e mantém o mesmo objeto', () {
      final local = repo.pedir(_local())!;
      expect(acoes.single.$1, 'pedir');
      repo.doServidor([_r(_linha(situacao: 'aceito'))]);
      expect(repo.retornos.single, same(local));
      expect(local.idServidor, 'r1');
      expect(local.situacao, SituacaoRetorno.aceito);
      expect(local.semHorario, isTrue);
    });

    test('o outro lado recebe o retorno novo', () {
      repo.doServidor([_r(_linha(souCliente: false), meuNome: 'Luiza Souza')]);
      final r = repo.retornos.single;
      expect(r.cliente, 'Ana');
      expect(r.situacao, SituacaoRetorno.aguardando);
      expect(acoes, isEmpty);
    });

    test('a volta feita no aparelho não volta para "aceito"', () {
      repo.doServidor([_r(_linha(situacao: 'aceito'))]);
      final r = repo.retornos.single..situacao = SituacaoRetorno.feito;
      repo.doServidor([_r(_linha(situacao: 'aceito'))]);
      expect(r.situacao, SituacaoRetorno.feito);
    });

    test('prazo vencido no servidor (RN-188) e retorno que sumiu', () {
      repo.doServidor([_r(_linha())]);
      final r = repo.retornos.single;
      repo.doServidor([
        _r({
          ..._linha(),
          'situacao': 'resolvido_automatico',
          'falha': 'nao_respondeu',
          'decidido_em': '2026-12-10T14:00:00Z',
        }),
      ]);
      expect(r.situacao, SituacaoRetorno.resolvidoAutomatico);
      expect(r.falha, FalhaProfissional.naoRespondeu);
      repo.doServidor([]);
      expect(repo.retornos, isEmpty);
    });
  });

  group('ações vão ao servidor', () {
    test('volto, horários, aceitar, remarcar e confirmar', () {
      final agora = DateTime(2026, 12, 8, 10);
      final r = repo.pedir(_local())!;
      repo.voltoEArrumo(r, agora: agora);
      final o = OpcaoHorario(DateTime(2026, 12, 9), PeriodoDia.tarde);
      repo.novosHorarios(r, [o], urgente: true);
      repo.aceitar(r, o.as(14), agora: agora);
      repo.pedirRemarcar(
        r,
        cliente: true,
        dia: DateTime(2026, 12, 11),
        periodo: PeriodoDia.noite,
        agora: agora,
      );
      repo.confirmarRemarcar(r, 19);
      expect(acoes.map((a) => a.$1), [
        'pedir',
        'volto',
        'horarios',
        'aceitar',
        'remarcar',
        'confirmar_remarcar',
      ]);
      expect(acoes[3].$2, DateTime(2026, 12, 9, 14));
      expect(acoes[5].$2, 19);
    });

    test('dinheiro de volta, nenhum horário, devolver e não concordo', () {
      final agora = DateTime(2026, 12, 8, 10);
      final a = repo.pedir(_local())!;
      repo.voltoEArrumo(a, agora: agora);
      repo.preferirDinheiro(a, agora: agora);
      repo.devolver(a);
      final b = repo.pedir(_local(servico: '#TT-B'))!;
      repo.voltoEArrumo(b, agora: agora);
      repo.novosHorarios(b, [
        OpcaoHorario(DateTime(2026, 12, 9), PeriodoDia.manha),
      ]);
      repo.nenhumHorarioServe(b, agora: agora);
      final c = repo.pedir(_local(servico: '#TT-C'))!;
      repo.naoConcordo(c, 'Ficou certo', agora: agora);
      expect(acoes.map((a) => a.$1), [
        'pedir', 'volto', 'dinheiro', 'devolvo', //
        'pedir', 'volto', 'horarios', 'nenhum', //
        'pedir', 'nao_concordo',
      ]);
    });
  });
}
