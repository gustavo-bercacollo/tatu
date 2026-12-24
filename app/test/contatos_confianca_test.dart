import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/agenda.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/seguranca.dart';
import 'package:tatu/features/entrada/seguranca.dart';
import 'package:tatu/shared/widgets/tatu_field.dart';

/// RN-329/RN-330 (telas 60 a 64): adicionar contato de confiança.
class _Agenda extends AgendaCelular {
  _Agenda(this.lista);

  /// Nulo = sem permissão.
  final List<ContatoAgenda>? lista;
  int pedidos = 0;

  @override
  bool get disponivel => true;

  @override
  Future<List<ContatoAgenda>?> contatos() async {
    pedidos++;
    return lista;
  }
}

Future<void> _abrir(WidgetTester t) async {
  t.view.physicalSize = const Size(430, 932);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(theme: tatuTheme(), home: const ContatosConfiancaPage()),
  );
  await t.tap(find.text('Adicionar contato'));
  await t.pumpAndSettle();
}

Finder _campo(String dica) => find.widgetWithText(TatuField, dica);

FilledButton _botao(WidgetTester t) =>
    t.widget<FilledButton>(find.byType(FilledButton));

void main() {
  late AgendaCelular antes;
  setUp(() {
    antes = agenda;
    seguranca.restaurar();
    conta.restaurar();
  });
  tearDown(() {
    agenda = antes;
    SegurancaRepo.aoAdicionar = null;
    SegurancaRepo.aoRemover = null;
    seguranca.restaurar();
    conta.restaurar();
  });

  group('regras', () {
    test('celular inválido, o próprio número e repetido', () async {
      expect(
        () => seguranca.adicionar(
          nome: 'Carla',
          celular: '(11) 8888-1234',
          relacao: 'Irmã',
        ),
        throwsA(
          isA<ErroContato>().having((e) => e.mensagem, 'm', 'Confira o número'),
        ),
      );
      conta.celular = '11955554444';
      expect(
        () => seguranca.adicionar(
          nome: 'Eu',
          celular: '(11) 95555-4444',
          relacao: 'Outro',
        ),
        throwsA(
          isA<ErroContato>().having(
            (e) => e.mensagem,
            'm',
            'Use o celular de outra pessoa',
          ),
        ),
      );
      // Mariana (irmã) já está com este número.
      expect(
        () => seguranca.adicionar(
          nome: 'Outra',
          celular: '(11) 98888-1234',
          relacao: 'Amiga',
        ),
        throwsA(
          isA<ErroContato>().having(
            (e) => e.mensagem,
            'm',
            'A Mariana já está nos seus contatos',
          ),
        ),
      );
    });

    test('adiciona com SMS e para no 5º (RN-53)', () async {
      final c = await seguranca.adicionar(
        nome: 'Carla Souza',
        celular: '(11) 98888-0001',
        relacao: 'Irmã',
      );
      expect(c.relacao, 'irmã');
      expect(c.celular, '11988880001');
      expect(c.celularMascarado, '(11) 9••••-0001');
      expect(c.smsRecente, isTrue);
      expect(c.feminino, isTrue);
      await seguranca.adicionar(
        nome: 'Beto',
        celular: '11988880002',
        relacao: 'Amigo',
      );
      await seguranca.adicionar(
        nome: 'Ciro',
        celular: '11988880003',
        relacao: 'Pai',
      );
      expect(seguranca.contatos, hasLength(5));
      expect(
        () => seguranca.adicionar(
          nome: 'Dani',
          celular: '11988880004',
          relacao: 'Outro',
        ),
        throwsA(isA<ErroContato>()),
      );
    });

    test('o servidor recebe, devolve o contato e apaga ao remover', () async {
      final removidos = <String>[];
      SegurancaRepo.aoAdicionar = (nome, cel, rel) async => ContatoConfianca(
        id: 'srv-1',
        nome: nome,
        relacao: rel,
        celular: cel,
        smsEnviadoEm: DateTime.now(),
      );
      SegurancaRepo.aoRemover = removidos.add;
      final c = await seguranca.adicionar(
        nome: 'Carla',
        celular: '(11) 98888-0001',
        relacao: 'Cônjuge',
      );
      expect(c.id, 'srv-1');
      expect(c.relacao, 'cônjuge');
      seguranca.remover(c);
      expect(removidos, ['srv-1']);
      // Erro do servidor chega com o texto.
      SegurancaRepo.aoAdicionar = (_, _, _) async =>
          throw const ErroContato('Confira o número');
      expect(
        () => seguranca.adicionar(
          nome: 'X',
          celular: '11988880009',
          relacao: 'Outro',
        ),
        throwsA(isA<ErroContato>()),
      );
    });

    test('leitura do servidor', () {
      final c = ContatoConfianca.fromJson({
        'id': 'a',
        'nome': 'Carla Souza',
        'celular': '11988881234',
        'relacao': 'irmã',
        'sms_enviado_em': DateTime.now().toUtc().toIso8601String(),
      })!;
      expect(c.smsRecente, isTrue);
      expect(ContatoConfianca.fromJson({'id': 1}), isNull);
      seguranca.doServidor([c]);
      expect(seguranca.contatos.single.nome, 'Carla Souza');
    });
  });

  group('telas', () {
    testWidgets('digitar, escolher "Quem é?" e adicionar (61, 63, 64)', (
      t,
    ) async {
      agenda = _Agenda(const []);
      await _abrir(t);
      expect(find.text('Escolher da agenda'), findsOneWidget);
      expect(find.text('ou digite'), findsOneWidget);
      expect(_botao(t).onPressed, isNull);
      expect(find.widgetWithText(FilledButton, 'Adicionar'), findsOneWidget);
      await t.enterText(_campo('Como você chama'), 'Carla Souza');
      await t.enterText(_campo('(11) 00000-0000'), '11988880001');
      await t.pump();
      // Falta o "Quem é?".
      expect(_botao(t).onPressed, isNull);
      await t.tap(find.text('Irmã'));
      await t.pump();
      expect(_botao(t).onPressed, isNotNull);
      await t.tap(find.text('Adicionar Carla'));
      await t.pumpAndSettle(const Duration(milliseconds: 300));
      expect(find.text('Carla Souza · irmã'), findsOneWidget);
      expect(find.text('SMS enviado'), findsOneWidget);
      expect(find.text('Carla foi adicionada'), findsOneWidget);
      expect(find.text('Recebeu um SMS avisando.'), findsOneWidget);
      await t.pumpAndSettle(const Duration(seconds: 4));
    });

    testWidgets('número repetido mostra o erro no campo', (t) async {
      agenda = _Agenda(const []);
      await _abrir(t);
      await t.enterText(_campo('Como você chama'), 'Outra');
      await t.enterText(_campo('(11) 00000-0000'), '11977775678');
      await t.tap(find.text('Amiga'));
      await t.pump();
      await t.tap(find.text('Adicionar Outra'));
      await t.pumpAndSettle();
      expect(find.text('O João já está nos seus contatos'), findsOneWidget);
      // Ao corrigir, o erro some.
      await t.enterText(_campo('(11) 00000-0000'), '1197777');
      await t.pump();
      expect(find.text('O João já está nos seus contatos'), findsNothing);
    });

    testWidgets('agenda: busca, contato com dois números pergunta qual (62)', (
      t,
    ) async {
      final a = _Agenda(const [
        ContatoAgenda('Ana Lima', ['+55 11 91111-2222']),
        ContatoAgenda('Carla Souza', ['(11) 98888-1239', '(11) 3333-4444']),
        ContatoAgenda('Daniel Alves', ['11 97777-0000']),
      ]);
      agenda = a;
      await _abrir(t);
      await t.tap(find.text('Escolher da agenda'));
      await t.pumpAndSettle();
      expect(find.text('Escolher contato'), findsOneWidget);
      expect(find.text('A'), findsWidgets);
      await t.enterText(find.byType(TextField).first, 'car');
      await t.pump();
      expect(find.text('Ana Lima'), findsNothing);
      await t.tap(find.text('Carla Souza'));
      await t.pumpAndSettle();
      expect(find.text('Qual número de Carla?'), findsOneWidget);
      await t.tap(find.text('(11) 98888-1239'));
      await t.pumpAndSettle();
      expect(find.text('Carla Souza'), findsOneWidget);
      expect(find.text('(11) 98888-1239'), findsOneWidget);
      expect(a.pedidos, 1);
    });

    testWidgets('agenda negada: dá para voltar e digitar', (t) async {
      agenda = _Agenda(null);
      await _abrir(t);
      await t.tap(find.text('Escolher da agenda'));
      await t.pumpAndSettle();
      expect(find.text('Sem acesso à agenda'), findsOneWidget);
      await t.tap(find.text('Digitar o contato'));
      await t.pumpAndSettle();
      expect(find.text('Adicionar contato'), findsWidgets);
    });

    testWidgets('no 5º contato o botão some (RN-53)', (t) async {
      agenda = _Agenda(const []);
      for (var i = 1; i <= 3; i++) {
        await seguranca.adicionar(
          nome: 'C$i',
          celular: '1198888000$i',
          relacao: 'Outro',
        );
      }
      t.view.physicalSize = const Size(430, 932);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(theme: tatuTheme(), home: const ContatosConfiancaPage()),
      );
      expect(find.text('Adicionar contato'), findsNothing);
    });
  });
}
