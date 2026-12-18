import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/avaliacoes_servidor.dart';
import 'package:tatu/data/conversas_profissional.dart';
import 'package:tatu/data/conversas_servidor.dart';
import 'package:tatu/data/exemplos.dart';
import 'package:tatu/data/ganhos.dart';

/// RN-324/RN-35: Concluídos e Ganhos do profissional pelo servidor.
void main() {
  // Sexta, 18/12/2026.
  final agora = DateTime(2026, 12, 18, 12);
  String iso(DateTime d) => d.toUtc().toIso8601String();

  Map<String, Object?> servico(
    DateTime em, {
    String situacao = 'concluido',
    int servico = 10000,
    int deslocamento = 0,
    String? canceladoPor,
    bool avaliei = false,
  }) => {
    'id': 'p${em.millisecondsSinceEpoch}',
    'profissao': 'Eletricista',
    'cliente': 'Gustavo',
    'genero': 'homem',
    'situacao': situacao,
    'criado_em': iso(em.subtract(const Duration(hours: 2))),
    'valor_confirmado_em': iso(em.subtract(const Duration(hours: 1))),
    'iniciado_em': iso(em.subtract(const Duration(minutes: 40))),
    'profissional_concluiu_em': situacao == 'cancelado' ? null : iso(em),
    'concluido_em': situacao == 'concluido' ? iso(em) : null,
    'cancelado_em': situacao == 'cancelado' ? iso(em) : null,
    'cancelado_por': canceladoPor,
    'deslocamento_centavos': deslocamento,
    'visita_centavos': 0,
    'servico_centavos': servico,
    'avaliei': avaliei,
  };

  setUp(() => Exemplos.ligados = false);
  tearDown(() {
    Exemplos.ligados = true;
    ganhos.limpar();
    conversasProfissional.restaurar();
  });

  test('soma hoje, semana e mês, com a taxa de 10%', () {
    withClock(Clock.fixed(agora), () {
      aplicarServicos([
        servico(DateTime(2026, 12, 18, 10)),
        servico(DateTime(2026, 12, 15, 9), servico: 20000),
        servico(DateTime(2026, 12, 2, 9), servico: 30000),
        servico(DateTime(2026, 12, 10, 9), servico: 5000),
      ], agora: agora);
      expect(ganhos.hoje.total, closeTo(90, .01));
      expect(ganhos.hoje.quantidade, 1);
      expect(ganhos.semana.bruto, closeTo(300, .01));
      expect(ganhos.semana.total, closeTo(270, .01));
      expect(ganhos.semana.anterior, closeTo(45, .01));
      expect(ganhos.semana.barras[1], closeTo(180, .01));
      expect(ganhos.semana.barras[4], closeTo(90, .01));
      expect(ganhos.semana.atual, 4);
      expect(ganhos.mes.total, closeTo(585, .01));
      // RN-35: cai 24 horas depois.
      expect(ganhos.proximoPix!.valor, closeTo(90, .01));
      expect(ganhos.proximoPix!.quando, 'amanhã às 10:00');
      expect(ganhos.concluidos.first.quando, 'hoje, 10:00');
      expect(ganhos.concluidos.first.mes, 'Dezembro');
    });
  });

  test('esperando confirmar fica em "A receber", fora do total', () {
    withClock(Clock.fixed(agora), () {
      aplicarServicos([
        servico(agora, situacao: 'aguardando_confirmacao'),
      ], agora: agora);
      expect(ganhos.semana.total, 0);
      expect(ganhos.semana.aReceber, closeTo(100, .01));
      expect(ganhos.semana.esperandoCliente, 1);
      expect(ganhos.concluidos, isEmpty);
      expect(ganhos.proximoPix, isNull);
    });
  });

  test('cancelado: deslocamento sem taxa; quem cancelou aparece', () {
    withClock(Clock.fixed(agora), () {
      aplicarServicos([
        servico(
          DateTime(2026, 12, 18, 11),
          situacao: 'cancelado',
          canceladoPor: 'cliente',
          deslocamento: 1200,
        ),
        servico(
          DateTime(2026, 12, 18, 9),
          situacao: 'cancelado',
          canceladoPor: 'profissional',
        ),
      ], agora: agora);
      final [a, b] = ganhos.servicos;
      expect(a.situacao, SituacaoGanho.deslocamento);
      expect(a.etapas.last.texto, 'O Gustavo cancelou');
      expect(a.canceladoPorMim, isFalse);
      expect(b.situacao, SituacaoGanho.cancelado);
      expect(b.etapas.last.texto, 'Você cancelou');
      expect(b.canceladoPorMim, isTrue);
      expect(ganhos.hoje.total, closeTo(12, .01));
      expect(ganhos.hoje.quantidade, 0);
    });
  });

  test('concluiu: a conversa sai de "Em andamento" e o histórico é relido', () {
    Map<String, Object?> conversa(String situacao) => {
      'id': 'c1',
      'sou_cliente': false,
      'cliente': 'Gustavo',
      'pedido': {
        'id': 'p1',
        'situacao': situacao,
        'concluido_em': situacao == 'concluido' ? iso(agora) : null,
        'servico_centavos': 10000,
      },
      'mensagens': <Object>[],
    };
    conversasProfissional.limpar();
    var leu = 0;
    ConversasProfissionalRepo.aoMudarSituacao = () => leu++;
    addTearDown(() => ConversasProfissionalRepo.aoMudarSituacao = null);
    aplicarConversas([conversa('aguardando_confirmacao')]);
    expect(conversasProfissional.emAndamento, hasLength(1));
    aplicarConversas([conversa('concluido')]);
    expect(conversasProfissional.emAndamento, isEmpty);
    expect(conversasProfissional.anteriores.single.concluidaPor, 100);
    expect(leu, 1);
    // Chamou de novo: volta para "Em andamento".
    aplicarConversas([conversa('negociando')]);
    expect(conversasProfissional.emAndamento, hasLength(1));
  });
}
