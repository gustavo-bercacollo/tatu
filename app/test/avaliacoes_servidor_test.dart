import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/avaliacoes.dart';
import 'package:tatu/data/avaliacoes_de_clientes.dart';
import 'package:tatu/data/avaliacoes_profissional.dart';
import 'package:tatu/data/avaliacoes_servidor.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/features/cliente/atividade/avaliar_page.dart';
import 'package:tatu/features/profissional/perfil/avaliacoes_profissional_page.dart';

/// Fase 6: avaliações e histórico pelo servidor (RN-41, RN-48, RN-236,
/// RN-249). Um servidor falso responde às funções do banco.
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

final _agora = DateTime(2026, 12, 5, 12);

Map<String, Object?> _avaliacao({
  required String id,
  required String papel,
  required int nota,
  String nome = 'Ana M.',
  String genero = 'mulher',
  List<String> elogios = const [],
  String? comentario,
  DateTime? criada,
  bool contestada = false,
}) => {
  'id': id,
  'pedido': 'ped-$id',
  'nome': nome,
  'genero': genero,
  'papel': papel,
  'profissao': 'Encanador',
  'descricao': 'Vazamento na pia',
  'nota': nota,
  'elogios': elogios,
  'comentario': comentario,
  'criada_em': (criada ?? _agora.subtract(const Duration(days: 3)))
      .toUtc()
      .toIso8601String(),
  'contestada': contestada,
};

const _pedidoServidor = {
  'id': 'a1b2c3d4-0000-0000-0000-000000000000',
  'profissao': 'Encanador',
  'descricao': 'Vazamento na pia',
  'modo': 'local',
  'profissional': 'Carla Souza',
  'genero': 'mulher',
  'rua': 'Rua das Flores, 120',
  'bairro': 'Vila Mariana',
  'criado_em': '2026-12-04T13:00:00Z',
  'concluido_em': '2026-12-04T15:02:00Z',
  'visita_centavos': 4000,
  'servico_centavos': 11000,
  'avaliacao': null,
};

void main() {
  late Login original;
  late _Servidor servidor;

  setUpAll(() async {
    final f = FontLoader('Inter');
    for (final p in ['400', '500', '600', '700']) {
      f.addFont(rootBundle.load('assets/fonts/Inter-$p.ttf'));
    }
    await f.load();
  });

  setUp(() {
    original = login;
    servidor = _Servidor();
    login = servidor;
    conta.limpar();
    conta.entrouPeloServidor(const PessoaServidor(id: 'eu', nome: 'Ana'));
    esperaNovaTentativa = Duration.zero;
    avaliacoes.limpar();
    avaliacoesProfissional.limpar();
    avaliacoesDeClientes.restaurar();
    pedidos.restaurar();
  });

  tearDown(() {
    login = original;
    conta.restaurar();
    avaliacoes.restaurar();
    avaliacoesProfissional.restaurar();
    avaliacoesDeClientes.restaurar();
    pedidos.restaurar();
  });

  testWidgets('sem elogios nem mudança na nota, nada aparece vazio', (t) async {
    lerAvaliacoes({
      'recebidas': [_avaliacao(id: 'x', papel: 'profissional', nota: 5)],
      'enviadas': [],
    }, agora: _agora);
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const AvaliacoesProfissionalPage()),
    );
    await t.pump();
    expect(find.text('1 avaliação'), findsOneWidget);
    expect(find.text('MAIS ELOGIADO'), findsNothing);
    expect(find.textContaining('este mês'), findsNothing);
  });

  group('ler do servidor', () {
    test('separa o que é do cliente e o que é do profissional', () {
      lerAvaliacoes({
        'recebidas': [
          _avaliacao(
            id: 'r1',
            papel: 'cliente',
            nota: 5,
            nome: 'Marcos D.',
            genero: 'homem',
            elogios: ['Educada', 'Pagou rápido'],
          ),
          _avaliacao(
            id: 'r2',
            papel: 'profissional',
            nota: 5,
            elogios: ['Pontual', 'Limpeza'],
          ),
          _avaliacao(
            id: 'r3',
            papel: 'profissional',
            nota: 1,
            comentario: 'Não gostei.',
            elogios: ['Pontual'],
            // Mês passado: a média do mês sobe.
            criada: DateTime(2026, 11, 20),
          ),
        ],
        'enviadas': [
          _avaliacao(id: 'e1', papel: 'cliente', nota: 4, nome: 'Carla S.'),
          _avaliacao(id: 'e2', papel: 'profissional', nota: 5),
        ],
      }, agora: _agora);

      // Como cliente.
      expect(avaliacoes.recebidas.single.nome, 'Marcos D.');
      expect(avaliacoes.recebidas.single.quando, 'há 3 dias');
      expect(avaliacoes.recebidas.single.data, '02 dez');
      expect(avaliacoes.recebidas.single.profissao, 'Encanador');
      expect(avaliacoes.porNota[5], 1);
      expect(avaliacoes.tagsMaisCitadas, ['Educada', 'Pagou rápido']);
      expect(avaliacoes.enviadas.single.nome, 'Carla S.');
      expect(avaliacoes.enviadas.single.profissao, 'Encanadora');

      // Como profissional (RN-68).
      final r = avaliacoesProfissional;
      expect(r.total, 2);
      expect(r.media, 3);
      expect(r.porNota[5], 0.5);
      expect(r.porNota[1], 0.5);
      expect(r.variacaoMes, 2); // era 1 antes deste mês, agora 3
      expect(r.elogios.first, ('Pontual', 2));
      expect(r.queixa, isNull);
      expect(r.recentes.first.id, 'r2');
      expect(r.recentes.last.contestavel, isTrue);
      expect(r.recentes.first.servico, 'Encanador · Vazamento na pia');

      expect(avaliacoesDeClientes.avaliou('Ana M.'), isTrue);
    });

    test('nenhuma avaliação: estado vazio dos dois lados', () {
      lerAvaliacoes({'recebidas': [], 'enviadas': []}, agora: _agora);
      expect(avaliacoes.vazio, isTrue);
      expect(avaliacoesProfissional.vazio, isTrue);
      expect(avaliacoesProfissional.total, 0);
    });

    test('#282: a foto vem junto, recebidas e enviadas', () {
      Map<String, Object?> com(String papel, String foto) => {
        ..._avaliacao(id: foto, papel: papel, nota: 5),
        'foto': {'caminho': foto, 'avatar': null},
      };
      lerAvaliacoes({
        'recebidas': [com('cliente', 'a'), com('profissional', 'b')],
        'enviadas': [com('cliente', 'c')],
      }, agora: _agora);
      expect(avaliacoes.recebidas.single.foto?.caminho, 'a');
      expect(avaliacoesProfissional.recentes.single.foto?.caminho, 'b');
      expect(avaliacoes.enviadas.single.foto?.caminho, 'c');
    });

    test('histórico do cliente vira Concluídos', () async {
      servidor.respostas['meus_pedidos_concluidos'] = [
        {
          ..._pedidoServidor,
          'avaliacao': {
            'nota': 4,
            'elogios': ['Pontual'],
            'comentario': 'Bom.',
            'criada_em': '2026-12-04T16:00:00Z',
          },
        },
      ];
      await carregarHistorico();
      final p = pedidos.concluidos.single;
      expect(p.idServidor, _pedidoServidor['id']);
      expect(p.profissao, 'Encanadora');
      expect(p.profissional, 'Carla Souza');
      expect(p.valor, r'R$ 150,00');
      expect(p.valorServico, 110);
      expect(p.endereco, 'Rua das Flores, 120');
      expect(p.numero, '#TT-A1B2C3D4');
      expect(p.mes, 'Dezembro');
      expect(p.avaliacao, 4);
      expect(p.minhaAvaliacao!.tags, ['Pontual']);
      // RN-41: editável por 7 dias.
      expect(p.editavelAte, '11 dez');
    });

    test('fora do servidor não chama nada', () async {
      conta.limpar();
      await carregarFase6();
      expect(servidor.chamadas, isEmpty);
    });
  });

  group('enviar', () {
    test('RN-41: a avaliação vai com nota, elogios e comentário', () async {
      final erro = await avaliarNoServidor(
        'ped1',
        nota: 5,
        elogios: ['Pontual'],
        comentario: 'Ótima.',
      );
      expect(erro, isNull);
      expect(servidor.dadosDe('avaliar'), {
        'p_pedido': 'ped1',
        'p_nota': 5,
        'p_elogios': ['Pontual'],
        'p_comentario': 'Ótima.',
      });
    });

    test('erro: tenta 2 vezes e devolve o texto', () async {
      servidor.respostas['avaliar'] = '!avaliacao_encerrada';
      final erro = await avaliarNoServidor('ped1', nota: 3);
      expect(erro, 'Esta avaliação não pode mais ser mudada.');
      expect(servidor.nomes.where((n) => n == 'avaliar'), hasLength(2));
    });

    test('RN-48: contestação vai com o motivo e o relato', () async {
      expect(
        await contestarNoServidor('a1', motivo: 'Outro motivo', relato: 'x'),
        isNull,
      );
      expect(servidor.dadosDe('contestar_avaliacao'), {
        'p_avaliacao': 'a1',
        'p_motivo': 'Outro motivo',
        'p_relato': 'x',
      });
      servidor.respostas['contestar_avaliacao'] = '!ja_contestada';
      expect(
        await contestarNoServidor('a1', motivo: 'Outro motivo'),
        'Esta avaliação já foi contestada.',
      );
    });
  });

  group('telas', () {
    Future<void> abrir(WidgetTester t, Widget tela) async {
      t.view.physicalSize = const Size(1179, 2556); // 393×852
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: tela));
      await t.pump();
    }

    test('RN-05: o concluído traz a foto do profissional', () {
      final com = pedidoConcluidoDoServidor({
        ..._pedidoServidor,
        'foto': {'caminho': 'pessoa-1/perfil.jpg', 'avatar': null},
      });
      expect(com.foto?.caminho, 'pessoa-1/perfil.jpg');
      // Avaliar mantém a foto.
      expect(
        com.avaliado(const AvaliacaoEnviada(nota: 5)).foto?.caminho,
        'pessoa-1/perfil.jpg',
      );
      expect(pedidoConcluidoDoServidor(_pedidoServidor).foto, isNull);
    });

    testWidgets('cliente avalia um pedido do servidor', (t) async {
      final p = pedidoConcluidoDoServidor(_pedidoServidor);
      pedidos.concluidosDoServidor([p]);
      await abrir(t, AvaliarPage(pedido: p));
      await t.tap(find.bySemanticsLabel('5 estrelas'));
      await t.pump();
      await t.tap(find.text('Enviar avaliação'));
      await t.pumpAndSettle();
      expect(servidor.dadosDe('avaliar')['p_pedido'], _pedidoServidor['id']);
      expect(servidor.dadosDe('avaliar')['p_nota'], 5);
      expect(pedidos.concluidos.single.avaliacao, 5);
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('sem resposta do servidor: avisa e não marca', (t) async {
      servidor.respostas['avaliar'] = '!etapa_invalida';
      final p = pedidoConcluidoDoServidor(_pedidoServidor);
      pedidos.concluidosDoServidor([p]);
      await abrir(t, AvaliarPage(pedido: p));
      await t.tap(find.bySemanticsLabel('4 estrelas'));
      await t.pump();
      await t.tap(find.text('Enviar avaliação'));
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 10));
      }
      expect(find.text('Não deu para enviar'), findsOneWidget);
      expect(pedidos.concluidos.single.avaliacao, isNull);
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('RN-48: profissional contesta pelo servidor', (t) async {
      final a = AvaliacaoDeCliente(
        id: 'av1',
        cliente: 'Júlia C.',
        servico: 'Encanadora · Torneira',
        nota: 1,
        data: '02 dez',
      );
      await abrir(t, ContestarAvaliacaoPage(avaliacao: a, motivo: 0));
      await t.tap(find.text('Enviar para revisão'));
      await t.pumpAndSettle();
      expect(servidor.dadosDe('contestar_avaliacao'), {
        'p_avaliacao': 'av1',
        'p_motivo': motivosContestacao[0],
        'p_relato': '',
      });
      expect(a.contestada, isTrue);
    });
  });
}
