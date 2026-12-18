import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/localizacao.dart';
import 'package:tatu/data/ajuda.dart';
import 'package:tatu/data/ajuda_recentes.dart';
import 'package:tatu/data/atendimento_profissional.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/conversas_profissional.dart';
import 'package:tatu/data/conversas_servidor.dart';
import 'package:tatu/data/exemplos.dart';
import 'package:tatu/data/ganhos.dart';
import 'package:tatu/data/navegacao.dart';
import 'package:tatu/data/pedidos.dart';

Map<String, dynamic> _json({
  required bool souCliente,
  String situacao = 'chegou',
  DateTime? chegou,
}) => {
  'id': 'v1',
  'sou_cliente': souCliente,
  'cliente': 'Gustavo',
  'cliente_genero': 'homem',
  'profissional': 'Koko Silva',
  'profissional_genero': 'homem',
  'pedido': {
    'id': 'p1',
    'profissao': 'Eletricista',
    'descricao': 'Tomada',
    'modo': 'local',
    'bairro': 'Centro',
    'situacao': situacao,
    'criado_em': '2026-12-18T10:00:00Z',
    'saiu_em': '2026-12-18T10:10:00Z',
    'chegou_em': chegou?.toUtc().toIso8601String(),
    'visita_centavos': 4000,
    'servico_centavos': 6000,
  },
  'mensagens': [],
  'nao_lidas': 0,
};

void main() {
  setUp(() {
    Exemplos.ligados = false;
    conversas.limpar();
    conversasProfissional.limpar();
    atendimentoProfissional.restaurar();
  });
  tearDown(() {
    Exemplos.ligados = true;
    conversas.restaurar();
    conversasProfissional.restaurar();
    atendimentoProfissional.restaurar();
    pedidos.restaurar();
    navegacao.restaurar();
  });

  test('#240: pedido novo com quem tinha cancelado: o chat destrava', () {
    Conversa comecar() => conversas.comecar(
      nome: 'Koko Silva',
      profissao: 'Eletricista',
      feminino: false,
      servico: 'Eletricista',
      rua: 'Rua A, 1',
    );
    final c = comecar();
    expect(c.valor, isNull, reason: 'nenhum valor inventado');
    conversas.profissionalCancelou(c);
    expect(c.emAndamento, isFalse);
    final nova = comecar();
    expect(nova.cancelamento, isNull);
    expect(nova.emAndamento, isTrue);
    expect(nova.valor, isNull);
  });

  test('#241: o artigo vem do gênero, não da profissão', () {
    const p = PedidoAndamento(
      servico: 'Eletricista',
      profissao: 'Eletricista',
      profissional: 'Koko Silva',
      mulher: false,
      nota: '',
      endereco: '',
      valor: '',
      pagamento: '',
      etapasFeitas: 1,
    );
    expect(p.artigoNome, 'O Koko');
    expect(p.copiar(etapasFeitas: 2).feminino, isFalse);
  });

  test('#243: reabriu na porta: a espera continua de onde estava', () {
    final agora = DateTime(2026, 12, 18, 12);
    withClock(Clock.fixed(agora), () {
      conversasProfissional.doServidor([
        conversaDoServidor(
          _json(
            souCliente: false,
            chegou: agora.subtract(const Duration(minutes: 4)),
          ),
        )!,
      ]);
      expect(atendimentoProfissional.etapa, EtapaAtendimento.noLocal);
      expect(
        atendimentoProfissional.chegouEm!.toLocal(),
        agora.subtract(const Duration(minutes: 4)),
      );
    });
  });

  test('#244: cancelado vai para Anteriores, não some', () {
    conversasProfissional.doServidor([
      conversaDoServidor(_json(souCliente: false, situacao: 'negociando'))!,
    ]);
    final c = conversasProfissional.emAndamento.single;
    conversasProfissional.cancelar(c.chamado);
    expect(conversasProfissional.emAndamento, isEmpty);
    expect(conversasProfissional.anteriores.single.nome, 'Gustavo');
  });

  test('#246: suporte só com pedidos de verdade', () {
    expect(recentesDaAjuda(conteudoProfissional), isEmpty);
    conversasProfissional.doServidor([
      conversaDoServidor(_json(souCliente: false))!,
    ]);
    expect(recentesDaAjuda(conteudoProfissional).single.servico, 'Gustavo');
  });

  test('#272: cada serviço feito aparece, mesmo com o mesmo cliente', () {
    addTearDown(ganhos.limpar);
    ganhos.doServidor([
      for (final dia in [18, 17])
        ServicoFeito(
          'Gustavo',
          'Eletricista',
          'hoje',
          72,
          SituacaoGanho.pago,
          combinado: 80,
          em: DateTime(2026, 12, dia),
        ),
    ]);
    final l = recentesDaAjuda(conteudoProfissional);
    expect([for (final r in l) r.quando], ['18 dez', '17 dez']);
    expect(l.first.titulo, 'Gustavo · R\$ 80');
  });

  test('#272: valor confirmado mostra "Combinado", também ao reabrir', () {
    conversasProfissional.doServidor([
      conversaDoServidor(
        _json(souCliente: false, situacao: 'valor_confirmado'),
      )!,
    ]);
    expect(atendimentoProfissional.selo, 'Combinado');
    expect(atendimentoProfissional.feitas, 2);
    atendimentoProfissional.aceitar(atendimentoProfissional.chamado!);
    expect(atendimentoProfissional.selo, 'Combinando');
  });

  test('#242: a localização vem do aparelho', () async {
    final antes = localizacaoLiberada;
    addTearDown(() => localizacaoLiberada = antes);
    localizacaoLiberada = () async => true;
    expect(await navegacao.conferirLocalizacao(), isTrue);
    localizacaoLiberada = () async => false;
    expect(await navegacao.conferirLocalizacao(), isFalse);
  });
}
