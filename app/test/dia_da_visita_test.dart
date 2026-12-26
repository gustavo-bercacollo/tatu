import 'dart:async';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/localizacao.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/arquivos_servidor.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/modo_app.dart';
import 'package:tatu/data/plano_fixo.dart';
import 'package:tatu/data/planos_servidor.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/data/retorno.dart' show FotoProva;
import 'package:tatu/features/cliente/plano_fixo/plano_fixo.dart';
import 'package:tatu/features/entrada/abrir_aviso.dart';
import 'package:tatu/features/entrada/camera_prova_page.dart';
import 'package:tatu/features/profissional/atividade/atividade_profissional_page.dart';
import 'package:tatu/features/profissional/plano_fixo/plano_fixo_profissional.dart';
import 'package:tatu/shared/widgets/borda_animada.dart';
import 'package:tatu/shared/widgets/selo_plano_fixo.dart';

/// #147 (RN-204, RN-206): o dia da visita do plano fixo, com um servidor de
/// mentira que segue `20261225000001_dia_da_visita.sql`.
final _agora = DateTime(2026, 12, 8, 9);

class _Servidor implements Login {
  bool souCliente = false, soHoje = false;
  String situacao = 'agendada';
  DateTime? chegaEm, chegouEm, iniciadoEm;
  int erros = 0;
  int? cobrado;
  bool ausente = false;
  String? foto;
  String? recusa;
  final passos = <String>[];
  final posicoes = <Map<String, Object?>>[];

  @override
  bool get ativo => true;

  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async {
    switch (nome) {
      case 'meus_planos':
        return [plano()];
      case 'enviar_posicao_visita':
        posicoes.add(dados);
        return 900;
      case 'agir_na_visita':
        // A resposta leva um tempo, como na internet.
        await Future<void>.delayed(const Duration(milliseconds: 50));
        if (recusa case final r?) throw ErroLogin(mensagensDoServidor[r]!);
        passos.add(dados['p_acao']! as String);
        switch (dados['p_acao']) {
          case 'sair':
            situacao = 'a_caminho';
          case 'cheguei':
            chegouEm = clock.now();
          case 'codigo':
            if (dados['p_codigo'] != '4821') {
              return ++erros >= 3 ? 'bloqueado' : 'errado';
            }
            situacao = 'em_servico';
            iniciadoEm = clock.now();
          case 'ninguem_atende':
            situacao = 'nao_vai';
          case 'concluir':
            situacao = 'feita';
            foto = dados['p_foto'] as String?;
        }
        return 'ok';
    }
    return null;
  }

  Map<String, Object?> plano() => {
    'id': 'p1',
    'sou_cliente': souCliente,
    'cliente': 'Ana',
    'cliente_genero': 'mulher',
    'profissional': 'Luiza Souza',
    'profissional_genero': 'mulher',
    'profissao': 'Diarista',
    'endereco': 'Rua das Flores, 120',
    'local': souCliente ? null : {'complemento': 'Casa 2', 'cidade': 'SP'},
    'frequencia': 'mensal',
    'visitas_por_semana': 1,
    'dias': [2],
    'horario': '9:00',
    'status': 'ativo',
    'valor_centavos': 15000,
    'recusada': false,
    'propostas': <Object>[],
    'inicio_periodo': '2026-12-01T12:00:00Z',
    'visitas': [
      {
        'id': 'v1',
        'dia': _agora.toUtc().toIso8601String(),
        'situacao': situacao,
        'chega_em': chegaEm?.toUtc().toIso8601String(),
        'chegou_em': chegouEm?.toUtc().toIso8601String(),
        'iniciado_em': iniciadoEm?.toUtc().toIso8601String(),
        'codigo_erros': erros,
        'cobrado_centavos': cobrado,
        'ausente': ausente,
        'codigo': souCliente && situacao == 'a_caminho' ? '4821' : null,
      },
      if (!soHoje)
        {
          'id': 'v2',
          'dia': _agora.add(const Duration(days: 7)).toUtc().toIso8601String(),
          'situacao': 'agendada',
        },
    ],
    'cobrancas': <Object>[],
  };

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Guarda implements Arquivos {
  final enviados = <String>[];

  @override
  Future<void> enviar(
    String bucket,
    String caminho,
    Uint8List bytes, {
    required String tipo,
  }) async => enviados.add('$bucket $caminho');

  @override
  Future<Uint8List> baixar(String bucket, String caminho) async => Uint8List(0);
}

void main() {
  BordaAnimada.girar = false;
  late _Servidor servidor;
  late Login antes;
  late _Guarda guarda;
  var fotos = 0;
  final camera = CameraProvaPage.semCameraAoVivo;
  final gps = pegarPosicao;

  setUp(() {
    antes = login;
    servidor = _Servidor();
    login = servidor;
    arquivos = guarda = _Guarda();
    fotos = 0;
    CameraProvaPage.semCameraAoVivo = () async {
      fotos++;
      return FotoProva(tiradaEm: _agora, imagem: Uint8List.fromList([1, 2]));
    };
    conta.pessoaId = 'eu';
    planosFixos.restaurar();
    pegarPosicao = () async => null;
    tentativasAviso = 1;
    intervaloAviso = Duration.zero;
  });
  tearDown(() {
    planosFixos
      ..removeListener(posicaoDaVisita.conferir)
      ..restaurar();
    posicaoDaVisita.conferir();
    login = antes;
    arquivos = null;
    CameraProvaPage.semCameraAoVivo = camera;
    conta.pessoaId = null;
    pegarPosicao = gps;
    guardaModo = GuardaModoMemoria();
  });

  Future<void> abrir(WidgetTester t, Widget Function(PlanoFixo) tela) async {
    t.view.physicalSize = const Size(1179, 2556);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await carregarPlanos();
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        navigatorKey: chaveNavegacao,
        home: tela(planosFixos.planos.single),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tocar(WidgetTester t, String texto) async {
    await t.tap(find.text(texto));
    await t.pumpAndSettle();
  }

  testWidgets('RN-206: sai, chega, digita o código e conclui', (t) async {
    await withClock(Clock.fixed(_agora), () async {
      await abrir(t, (p) => PlanoFixoProfissionalPage(plano: p));
      expect(find.text('VISITA DE HOJE'), findsOneWidget);
      expect(find.text('Rua das Flores, 120 · Casa 2'), findsOneWidget);
      expect(find.text('PRÓXIMA VISITA'), findsOneWidget);
      await tocar(t, 'Estou a caminho');
      expect(find.text('Abrir rota'), findsOneWidget);
      await tocar(t, 'Cheguei');
      expect(find.text('Peça o código à Ana'), findsOneWidget);
      // RN-81: "Ninguém atende" só depois da espera.
      expect(find.text('Ninguém atende'), findsNothing);
      await t.showKeyboard(find.byType(TextField));
      t.testTextInput.enterText('1111');
      await t.pump();
      // Conferindo: o teclado fica, mas o que for digitado não entra.
      expect(t.testTextInput.isVisible, isTrue);
      t.testTextInput.enterText('9');
      await t.pumpAndSettle();
      expect(find.text('Código incorreto. Confira com a Ana.'), findsOneWidget);
      expect(find.text('9'), findsNothing);
      // Errou: digita de novo sem tocar no campo.
      expect(t.testTextInput.isVisible, isTrue);
      t.testTextInput.enterText('4821');
      await t.pump();
      await t.pumpAndSettle();
      expect(find.text('Em serviço'), findsOneWidget);
      // RN-40: só conclui com a foto; voltar da câmera não conclui.
      await tocar(t, 'Concluir visita');
      expect(find.text('Obrigatória para concluir'), findsOneWidget);
      await t.tap(find.bySemanticsLabel('Voltar'));
      await t.pumpAndSettle();
      expect(servidor.passos.last, 'codigo');
      // Sem internet depois da foto: tenta de novo com a mesma.
      servidor.recusa = 'etapa_invalida';
      await tocar(t, 'Concluir visita');
      await t.tap(find.bySemanticsLabel('Tirar foto'));
      await t.pumpAndSettle();
      expect(find.text('Visita concluída'), findsNothing);
      servidor.recusa = null;
      await tocar(t, 'Concluir visita');
      expect(fotos, 1);
      expect(guarda.enviados, hasLength(1));
      expect(guarda.enviados.single, startsWith('visitas v1/'));
      expect(servidor.foto, guarda.enviados.single.split(' ').last);
      expect(servidor.passos, [
        'sair',
        'cheguei',
        'codigo',
        'codigo',
        'concluir',
      ]);
      expect(planosFixos.planos.single.feitas, 1);
      expect(find.text('Visita concluída'), findsOneWidget);
      expect(find.text('VISITA DE HOJE'), findsNothing);
    });
  });

  testWidgets('RN-204: a visita de hoje aparece uma vez na Atividade', (
    t,
  ) async {
    await withClock(Clock.fixed(_agora), () async {
      final nome = profissional.nome;
      profissional.nome = 'Luiza Souza';
      addTearDown(() => profissional.nome = nome);
      await abrir(t, (_) => const AtividadeProfissionalPage(aba: 0));
      expect(find.text('Ana · Diarista'), findsOneWidget);
      expect(find.text('Hoje às 9h'), findsOneWidget);
      // As iniciais são só do nome, nos dois cartões.
      expect(find.text('A·'), findsNothing);
      expect(find.text('A'), findsNWidgets(2));
      // Em "Próximas", a da semana que vem, e não a de hoje.
      expect(find.text('Terça, 15 dez · 9h'), findsOneWidget);
      expect(find.text('Terça, 8 dez · 9h'), findsNothing);
      // Só a de hoje marcada: o plano não se repete embaixo.
      servidor.soHoje = true;
      await carregarPlanos();
      await t.pumpAndSettle();
      expect(find.text('Hoje às 9h'), findsOneWidget);
      expect(find.text('PRÓXIMAS VISITAS DO PLANO'), findsNothing);
      servidor.situacao = 'feita';
      await carregarPlanos();
      await t.pumpAndSettle();
      expect(find.text('Sem visita marcada'), findsOneWidget);
    });
  });

  testWidgets('RN-167: 3 erros bloqueiam; RN-81: ninguém atende', (t) async {
    servidor
      ..situacao = 'a_caminho'
      ..erros = 2
      ..chegouEm = _agora.subtract(const Duration(minutes: 11));
    await withClock(Clock.fixed(_agora), () async {
      await abrir(t, (p) => PlanoFixoProfissionalPage(plano: p));
      await t.enterText(find.byType(TextField), '1111');
      await t.pump();
      await t.pumpAndSettle();
      expect(find.text('Falar com o suporte'), findsOneWidget);
      final gps = Completer<Posicao?>();
      pegarPosicao = () => gps.future;
      await tocar(t, 'Ninguém atende');
      expect(find.textContaining('paga só o seu deslocamento'), findsOneWidget);
      await tocar(t, 'Encerrar visita');
      // O GPS demora: a tela diz o que está fazendo.
      expect(find.textContaining('Conferindo se você'), findsOneWidget);
      gps.complete(const Posicao(-23.5, -46.6));
      await t.pumpAndSettle();
      // RN-253: o servidor confere onde ele está.
      expect(servidor.posicoes, hasLength(1));
      expect(find.text('Visita encerrada'), findsOneWidget);
      expect(servidor.passos.last, 'ninguem_atende');
      expect(find.text('VISITA DE HOJE'), findsNothing);
    });
  });

  testWidgets('recusado pelo servidor: avisa e a visita não anda', (t) async {
    servidor.recusa = 'em_outro_servico';
    await withClock(Clock.fixed(_agora), () async {
      await abrir(t, (p) => PlanoFixoProfissionalPage(plano: p));
      await tocar(t, 'Estou a caminho');
      expect(
        find.text(mensagensDoServidor['em_outro_servico']!),
        findsOneWidget,
      );
      expect(find.text('Cheguei'), findsNothing);
    });
  });

  testWidgets('cliente: a etapa, o tempo e o código da porta', (t) async {
    servidor
      ..souCliente = true
      ..situacao = 'a_caminho'
      ..chegaEm = _agora.add(const Duration(minutes: 8));
    await withClock(Clock.fixed(_agora), () async {
      await abrir(t, (p) => PlanoFixoPage(plano: p));
      final p = planosFixos.planos.single;
      expect(find.text('A Luiza chega em 8 min'), findsOneWidget);
      expect(find.text('4 8 2 1'), findsOneWidget);
      servidor.chegouEm = _agora;
      await carregarPlanos();
      await t.pumpAndSettle();
      expect(find.text('Diga este código à Luiza'), findsOneWidget);
      expect(fraseVisitaHoje(p), 'A Luiza chegou · passe o código');
      servidor.situacao = 'em_servico';
      await carregarPlanos();
      await t.pumpAndSettle();
      expect(find.text('A Luiza está trabalhando'), findsOneWidget);
      expect(find.text('4 8 2 1'), findsNothing);
    });
  });

  testWidgets('RN-146/RN-250: os dois veem o que o mês já somou', (t) async {
    servidor
      ..situacao = 'nao_vai'
      ..ausente = true
      ..cobrado = 1200;
    await withClock(Clock.fixed(_agora), () async {
      await abrir(t, (p) => PlanoFixoProfissionalPage(plano: p));
      expect(find.textContaining('R\$ 12,00 de deslocamento'), findsOneWidget);
      planosFixos.restaurar();
      servidor.souCliente = true;
      await t.pumpWidget(const SizedBox());
      await abrir(t, (p) => PlanoFixoPage(plano: p));
      expect(
        find.textContaining('R\$ 12,00 (com deslocamento'),
        findsOneWidget,
      );
    });
  });

  testWidgets('o lembrete do profissional abre o plano dele', (t) async {
    guardaModo = GuardaModoMemoria()..modo = ModoApp.profissional;
    await withClock(Clock.fixed(_agora), () async {
      await abrir(t, (_) => const SizedBox());
      final aviso = {
        'tela': 'plano_profissional',
        'plano': 'p1',
        'modo': 'profissional',
      };
      await t.runAsync(() => abrirAviso(aviso));
      await t.pumpAndSettle();
      expect(find.byType(PlanoFixoProfissionalPage), findsOneWidget);
      expect(find.byType(PlanoFixoPage), findsNothing);
    });
  });

  testWidgets('tocar no aviso da visita abre o plano', (t) async {
    servidor.souCliente = true;
    guardaModo = GuardaModoMemoria()..modo = ModoApp.cliente;
    await withClock(Clock.fixed(_agora), () async {
      await abrir(t, (_) => const SizedBox());
      final aviso = {'tela': 'plano', 'plano': 'p1', 'modo': 'cliente'};
      await t.runAsync(() => abrirAviso(aviso));
      await t.pumpAndSettle();
      expect(find.byType(PlanoFixoPage), findsOneWidget);
      // Já aberta: não abre outra por cima.
      await t.runAsync(() => abrirAviso(aviso));
      await t.pumpAndSettle();
      expect(find.byType(PlanoFixoPage, skipOffstage: false), findsOneWidget);
    });
  });

  test('a posição só vai a caminho, e só do profissional', () async {
    pegarPosicao = () async => const Posicao(-23.5, -46.6);
    planosFixos.addListener(posicaoDaVisita.conferir);
    await carregarPlanos();
    await pumpEventQueue();
    expect(servidor.posicoes, isEmpty);
    servidor.situacao = 'a_caminho';
    await carregarPlanos();
    await pumpEventQueue();
    expect(servidor.posicoes.single['p_visita'], 'v1');
    final v = planosFixos.planos.single.visitas.first;
    expect(posicaoDaVisita.metrosDe(v), 900);
    servidor.chegouEm = _agora;
    await carregarPlanos();
    expect(posicaoDaVisita.metrosDe(v), isNull);
    // No aparelho do cliente, nunca.
    planosFixos.restaurar();
    servidor
      ..souCliente = true
      ..chegouEm = null
      ..posicoes.clear();
    await carregarPlanos();
    await pumpEventQueue();
    expect(servidor.posicoes, isEmpty);
  });

  test('saiu e entrou na mesma conta: os planos voltam', () async {
    await carregarPlanos();
    planosFixos.restaurar();
    await carregarPlanos();
    expect(planosFixos.planos, hasLength(1));
  });
}
