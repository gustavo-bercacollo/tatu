import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/conversa_servidor.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/conversas_profissional.dart';
import 'package:tatu/data/conversas_servidor.dart';
import 'package:tatu/data/servico_profissional.dart';

/// #95: as conversas e o histórico do chat voltam do servidor
/// (`20261208000005_conversas_historico.sql`).
Map<String, Object?> _linha({
  bool souCliente = true,
  String situacao = 'concluido',
  List<Map<String, Object?>>? mensagens,
  int naoLidas = 1,
}) => {
  'id': 'c1',
  'sou_cliente': souCliente,
  'cliente': 'Ana',
  'cliente_genero': 'mulher',
  'profissional': 'Luiza Souza',
  'profissional_genero': 'mulher',
  'pedido': {
    'id': 'p1',
    'profissao': 'Encanador',
    'descricao': 'Vazamento na pia',
    'modo': 'local',
    'bairro': 'Vila Mariana',
    'situacao': situacao,
    'concluido_em': situacao == 'concluido' ? '2026-12-06T15:00:00Z' : null,
    'visita_centavos': 4000,
    'servico_centavos': 15000,
  },
  'mensagens':
      mensagens ??
      [
        {
          'texto': 'Chego em 10 min',
          'minha': !souCliente,
          'criada_em': '2026-12-06T13:00:00Z',
        },
        {
          'texto': 'Voltou a pingar',
          'minha': souCliente,
          'criada_em': '2026-12-08T13:00:00Z',
        },
      ],
  'nao_lidas': naoLidas,
};

ConversaServidor _c(Map<String, Object?> m) => conversaDoServidor(m)!;

Map<String, Object?> _msg(String texto, bool minha, String em) => {
  'texto': texto,
  'minha': minha,
  'criada_em': em,
};

void main() {
  test('leitura: o outro lado, o pedido, o valor e as mensagens', () {
    final c = _c(_linha());
    expect(c.nome, 'Luiza Souza');
    expect(c.feminino, isTrue);
    expect(c.pedido, 'p1');
    expect(c.valor, 190);
    expect(c.concluido, isTrue);
    expect(c.encerrado, isTrue);
    expect(c.mensagens, hasLength(2));
    expect(c.ultima, 'Voltou a pingar');
    final p = _c(_linha(souCliente: false));
    expect(p.nome, 'Ana');
    expect(p.mensagens.first.$2, isTrue);
  });

  group('cliente', () {
    late ConversasRepo repo;
    final lidas = <String>[];
    setUp(() {
      repo = ConversasRepo()..limpar();
      lidas.clear();
      ConversasRepo.aoLer = (id, _) => lidas.add(id);
    });
    tearDown(() => ConversasRepo.aoLer = null);

    test('a conversa volta com o histórico e a marca do concluído', () {
      repo.doServidor([_c(_linha())]);
      final c = repo.conversas.single;
      expect(c.nome, 'Luiza Souza');
      expect(c.profissao, 'Encanadora');
      expect(c.emAndamento, isFalse);
      expect(c.concluidoEm, isNotNull);
      expect(c.idPedido, 'p1');
      expect(c.naoLidas, 1);
      expect(c.mensagens.map((m) => m.texto ?? m.concluido), [
        'Chego em 10 min',
        startsWith('Serviço concluído · R\$ 190,00'),
        'Voltou a pingar',
      ]);
      expect(c.mensagens.last.minha, isTrue);
      repo.marcarLida(c);
      expect(lidas, ['c1']);
    });

    test('mensagem nova do outro lado chega; a minha não repete', () {
      repo.doServidor([_c(_linha(naoLidas: 0))]);
      final c = repo.conversas.single;
      final antes = c.mensagens.length;
      repo.doServidor([
        _c(
          _linha(
            mensagens: [
              _msg('Chego em 10 min', false, '2026-12-06T13:00:00Z'),
              _msg('Voltou a pingar', true, '2026-12-08T13:00:00Z'),
              _msg('Oi! Volto amanhã', false, '2026-12-08T14:00:00Z'),
              _msg('Combinado', true, '2026-12-08T14:01:00Z'),
            ],
          ),
        ),
      ]);
      expect(c.mensagens, hasLength(antes + 1));
      expect(c.mensagens.last.texto, 'Oi! Volto amanhã');
      expect(c.naoLidas, 1);
    });

    test('#267: terminou com a conversa aberta: vai para Anteriores', () {
      final c = repo.comecar(
        nome: 'Luiza Souza',
        profissao: 'Encanadora',
        feminino: true,
        servico: 'Encanador',
        rua: 'Rua das Flores',
      );
      repo.doServidor([_c(_linha(situacao: 'negociando'))], pedidoAoVivo: 'p1');
      expect(c.emAndamento, isTrue);
      // Lista velha, com outro pedido ao vivo: não encerra.
      repo.doServidor([_c(_linha())], pedidoAoVivo: 'p2');
      expect(c.emAndamento, isTrue);
      repo.doServidor([_c(_linha())], pedidoAoVivo: 'p1');
      expect(c.emAndamento, isFalse);
      expect(c.podeLigar, isFalse);
      expect(c.mensagens.last.concluido, startsWith('Serviço concluído'));
      final antes = c.mensagens.length;
      repo.doServidor([_c(_linha())], pedidoAoVivo: 'p1');
      expect(c.mensagens, hasLength(antes), reason: 'a marca não repete');
      expect(c.quando, '8 dez');
    });

    test('conversa deste aparelho é adotada sem repetir mensagens', () {
      final local = repo.comecar(
        nome: 'Luiza Souza',
        profissao: 'Encanadora',
        feminino: true,
        servico: 'Encanador',
        rua: 'Rua das Flores',
      );
      final antes = local.mensagens.length;
      repo.doServidor([_c(_linha(situacao: 'negociando'))]);
      expect(repo.conversas.single, same(local));
      expect(local.idServidor, 'c1');
      expect(local.mensagens, hasLength(antes));
    });
  });

  group('profissional', () {
    late ConversasProfissionalRepo repo;
    setUp(() => repo = ConversasProfissionalRepo()..limpar());

    test('a conversa volta com o histórico e o valor do concluído', () {
      repo.doServidor([_c(_linha(souCliente: false))]);
      final c = repo.conversas.single;
      expect(c.nome, 'Ana');
      expect(c.concluida, isTrue);
      expect(c.concluidaPor, 190);
      expect(c.historico, [
        ('Chego em 10 min', true),
        ('Voltou a pingar', false),
      ]);
      expect(c.ultima, 'Voltou a pingar');
      expect(c.chamado.anexos, isEmpty);
    });

    test('mensagem nova chega; chamado novo do mesmo cliente a substitui', () {
      repo.doServidor([_c(_linha(souCliente: false, naoLidas: 0))]);
      final c = repo.conversas.single;
      repo.doServidor([
        _c(
          _linha(
            souCliente: false,
            mensagens: [
              _msg('Chego em 10 min', true, '2026-12-06T13:00:00Z'),
              _msg('Voltou a pingar', false, '2026-12-08T13:00:00Z'),
              _msg('Pode vir hoje?', false, '2026-12-08T14:00:00Z'),
            ],
          ),
        ),
      ]);
      expect(c.historico!.last, ('Pode vir hoje?', false));
      expect(c.naoLidas, 1);
      repo.comecarAoVivo(const ChamadoNovo(cliente: 'Ana'));
      expect(repo.conversas.single.historico, isNull);
    });
  });
}
