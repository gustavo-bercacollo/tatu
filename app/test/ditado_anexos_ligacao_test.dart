import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/anexos.dart';
import 'package:tatu/data/arquivos_seguros.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/ditado.dart';
import 'package:tatu/data/ligacao.dart';
import 'package:tatu/data/servico_profissional.dart';
import 'package:tatu/features/cliente/home_page.dart';
import 'package:tatu/features/cliente/mensagens/chat_page.dart';
import 'package:tatu/features/entrada/ligacao_page.dart';
import 'package:tatu/features/profissional/chamado/chat_profissional_page.dart';
import 'package:tatu/features/profissional/chamado/novo_chamado_page.dart';
import 'package:tatu/shared/widgets/miniatura_anexo.dart';

/// Ditado (RN-137, RN-138), anexos na descrição (RN-139) e ligação
/// (RN-140).

Future<void> _abrir(WidgetTester t, Widget tela) async {
  t.view.physicalSize = const Size(1179, 2556); // 393×852
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: tela));
  await t.pump();
}

Future<void> _carregarInter() async {
  final f = FontLoader('Inter');
  for (final p in ['400', '500', '600', '700']) {
    f.addFont(rootBundle.load('assets/fonts/Inter-$p.ttf'));
  }
  await f.load();
}

/// Fala o ditado de exemplo até o fim.
Future<void> _falar(WidgetTester t) async {
  for (var i = 0; i < 20; i++) {
    await t.pump(const Duration(milliseconds: 20));
  }
}

/// Ouve e, no meio, a pessoa nega o microfone no navegador.
class _DitadoQueNega implements Ditado {
  @override
  Future<bool> permitir() async => true;

  @override
  Stream<String> ouvir({String idioma = 'pt-BR'}) {
    final s = StreamController<String>();
    scheduleMicrotask(() => s.addError(const DitadoNegado()));
    return s.stream;
  }

  @override
  Future<void> parar() async {}
}

void main() {
  late DitadoMock mock;
  late LigacaoMock tel;
  setUpAll(_carregarInter);
  setUp(() {
    conversas.restaurar();
    segurancaConteudo.restaurar();
    moderacao = ModeracaoArquivoMock();
    seletorArquivo = SeletorArquivoMock();
    ditado = mock = DitadoMock(
      frase: 'Pode vir agora, o registro fica embaixo da pia.',
      passo: const Duration(milliseconds: 10),
    );
    ligacao = tel = LigacaoMock();
  });

  group('RN-140: ligação só durante o atendimento', () {
    test('regra: do valor confirmado até a conclusão', () {
      expect(
        RegrasLigacao.disponivel(valorConfirmado: false, concluido: false),
        isFalse,
      );
      expect(
        RegrasLigacao.disponivel(valorConfirmado: true, concluido: false),
        isTrue,
      );
      expect(
        RegrasLigacao.disponivel(valorConfirmado: true, concluido: true),
        isFalse,
      );
    });

    testWidgets('indisponível antes da confirmação e depois da conclusão', (
      t,
    ) async {
      RegrasLigacao.existe = true;
      addTearDown(() => RegrasLigacao.existe = false);
      final c = conversas.conversas.first;
      await _abrir(t, ChatPage(conversa: c));
      // Antes de confirmar: sem telefone no topo nem no menu.
      expect(find.bySemanticsLabel('Ligar pelo Tatu'), findsNothing);
      await t.tap(find.bySemanticsLabel(RegExp('^Opções da conversa')));
      await t.pumpAndSettle();
      expect(find.textContaining('Ligar'), findsNothing);
      await t.tapAt(const Offset(10, 10));
      await t.pumpAndSettle();

      // Confirmou: aparece o telefone e o balão.
      conversas.confirmarValor(c);
      await t.pump();
      expect(find.bySemanticsLabel('Ligar pelo Tatu'), findsOneWidget);
      expect(find.text('Agora dá para ligar pelo Tatu.'), findsOneWidget);
      // O balão some sozinho depois de 3 s.
      await t.pump(const Duration(seconds: 3));
      await t.pump();
      expect(find.text('Agora dá para ligar pelo Tatu.'), findsNothing);

      // A ligação mostra só o nome, nunca o número.
      await t.tap(find.bySemanticsLabel('Ligar pelo Tatu'));
      await t.pumpAndSettle();
      expect(find.byType(LigacaoPage), findsOneWidget);
      expect(find.text('Luiza Souza'), findsOneWidget);
      expect(find.text('Seu número não aparece'), findsOneWidget);
      expect(tel.chamadas, ['Luiza Souza']);
      await t.tap(find.bySemanticsLabel('Desligar'));
      await t.pumpAndSettle();
      expect(find.text('Agora dá para ligar pelo Tatu.'), findsNothing);

      // Concluiu: o telefone some.
      conversas.concluirServico(c);
      await t.pump();
      expect(find.bySemanticsLabel('Ligar pelo Tatu'), findsNothing);
      expect(c.podeLigar, isFalse);
    });

    for (final largura in [320.0, 393.0]) {
      testWidgets('#338: sem ligação de verdade, só avisa ($largura)', (
        t,
      ) async {
        t.view.physicalSize = Size(largura, 852);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final c = conversas.conversas.first;
        await t.pumpWidget(
          MaterialApp(
            theme: tatuTheme(),
            home: ChatPage(conversa: c),
          ),
        );
        conversas.confirmarValor(c);
        await t.pump();
        // O botão continua; o balão "Agora dá para ligar" não promete.
        expect(find.bySemanticsLabel('Ligar pelo Tatu'), findsOneWidget);
        expect(find.text('Agora dá para ligar pelo Tatu.'), findsNothing);
        await t.tap(find.bySemanticsLabel('Ligar pelo Tatu'));
        await t.pump();
        expect(find.text('Ligação não disponível no momento'), findsOneWidget);
        expect(find.byType(LigacaoPage), findsNothing);
        expect(tel.chamadas, isEmpty);
        await t.pump(const Duration(seconds: 10));
      });
    }

    testWidgets('profissional: sem telefone antes do valor combinado', (
      t,
    ) async {
      await _abrir(t, const ChatProfissionalPage());
      expect(find.bySemanticsLabel('Ligar pelo Tatu'), findsNothing);
    });
  });

  group('RN-139: anexos na descrição', () {
    test('6º anexo bloqueado', () async {
      final a = AnexosPedido();
      for (var i = 1; i <= RegrasAnexo.maxPorPedido; i++) {
        expect(
          await a.adicionar(ArquivoEnviado('foto$i.jpg')),
          ResultadoAnexo.anexado,
        );
      }
      expect(a.cheio, isTrue);
      expect(
        await a.adicionar(const ArquivoEnviado('foto6.jpg')),
        ResultadoAnexo.limite,
      );
      expect(a.itens, hasLength(RegrasAnexo.maxPorPedido));
    });

    test('.apk bloqueado; vírus barrado (RN-119/RN-120)', () async {
      final a = AnexosPedido();
      expect(
        await a.adicionar(const ArquivoEnviado('app.apk')),
        ResultadoAnexo.tipoNaoPermitido,
      );
      expect(
        await a.adicionar(const ArquivoEnviado('virus.pdf')),
        ResultadoAnexo.barrado,
      );
      expect(a.itens, isEmpty);
    });

    testWidgets('.apk pelo clipe não vira anexo', (t) async {
      seletorArquivo = SeletorArquivoMock(const ArquivoEnviado('app.apk'));
      await _abrir(t, const HomeClientePage());
      await t.tap(find.bySemanticsLabel('Anexar'));
      await t.pumpAndSettle();
      await t.tap(find.text('Arquivo (PDF, documento)'));
      await t.pumpAndSettle();
      expect(find.text('Vão só fotos e PDF.'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^Arquivo ')), findsNothing);
    });

    testWidgets('PDF vira miniatura com o tipo', (t) async {
      await _abrir(t, const HomeClientePage());
      await t.tap(find.bySemanticsLabel('Anexar'));
      await t.pumpAndSettle();
      await t.tap(find.text('Arquivo (PDF, documento)'));
      await t.pumpAndSettle();
      expect(find.text('PDF'), findsOneWidget);
    });

    testWidgets('o profissional vê os anexos no Novo chamado', (t) async {
      await _abrir(
        t,
        const NovoChamadoPage(
          chamado: ChamadoNovo(
            anexos: [AnexoPedido('foto.jpg'), AnexoPedido('orcamento.pdf')],
          ),
        ),
      );
      expect(find.bySemanticsLabel('Ver foto 1'), findsOneWidget);
      expect(find.bySemanticsLabel('Ver arquivo PDF'), findsOneWidget);
      // RN-310: um toque abre em tela cheia.
      await t.tap(find.bySemanticsLabel('Ver arquivo PDF'));
      await t.pumpAndSettle();
      expect(find.byType(VerAnexosPage), findsOneWidget);
      expect(find.text('2 de 2'), findsOneWidget);
      expect(find.text('orcamento.pdf'), findsOneWidget);
      await t.tap(find.bySemanticsLabel('Fechar'));
      await t.pumpAndSettle();
      expect(find.byType(VerAnexosPage), findsNothing);
    });

    testWidgets('RN-310: mais de 3 anexos: 2 miniaturas e "+N"', (t) async {
      await _abrir(
        t,
        const NovoChamadoPage(
          chamado: ChamadoNovo(
            anexos: [
              AnexoPedido('1.jpg'),
              AnexoPedido('2.jpg'),
              AnexoPedido('3.jpg'),
              AnexoPedido('4.jpg'),
              AnexoPedido('5.jpg'),
            ],
          ),
        ),
      );
      expect(find.text('+3'), findsOneWidget);
      expect(find.bySemanticsLabel('Ver foto 3'), findsNothing);
      await t.tap(find.text('+3'));
      await t.pumpAndSettle();
      expect(find.text('3 de 5'), findsOneWidget);
      // O tempo acaba com a foto aberta: a foto fecha junto (aqui o
      // chamado é a 1ª tela, então ele fica).
      await t.pump(const Duration(seconds: 91));
      await t.pumpAndSettle();
      expect(find.byType(VerAnexosPage), findsNothing);
    });

    test('RN-310: descrição e fotos chegam inteiras no pedido', () {
      final fotos = [
        AnexoPedido('a.jpg', imagem: Uint8List.fromList([1, 2, 3])),
        AnexoPedido('b.jpg', imagem: Uint8List.fromList([4, 5])),
      ];
      // O recado passa por JSON (como entre as duas janelas).
      final recado = jsonDecode(
        jsonEncode({
          'tipo': 'chamado',
          'servico': 'Encanador',
          'descricao': 'O cano da pia está vazando. Já fechei o registro.',
          'cliente': 'Ana Martins',
          'endereco': 'Rua das Flores, 120',
          'bairro': 'Pinheiros',
          'anexos': [for (final a in fotos) a.paraRecado()],
          'nota': 4.8,
          'pedidos': 12,
          'urgente': true,
        }),
      ) as Map<String, dynamic>;
      final c = ChamadoNovo.deRecado(recado);
      expect(c.titulo, 'O cano da pia está vazando');
      expect(c.descricao, 'O cano da pia está vazando. Já fechei o registro.');
      expect(c.anexos.map((a) => a.nome), ['a.jpg', 'b.jpg']);
      expect(c.anexos.first.imagem, [1, 2, 3]);
      expect(c.bairro, 'Pinheiros');
      expect(c.pedidosCliente, 12);
      expect(c.primeiroNome, 'Ana');
      // Sem descrição: o título é a profissão e a descrição fica vazia.
      final vazio = ChamadoNovo.deRecado({...recado, 'descricao': ''});
      expect(vazio.titulo, 'Encanador');
      expect(vazio.descricao, '');
    });
  });

  group('RN-137/RN-138: ditado', () {
    testWidgets('chat: ditado não gera áudio, vai como texto', (t) async {
      final c = conversas.conversas.first;
      final antes = c.mensagens.length;
      await _abrir(t, ChatPage(conversa: c));
      await t.tap(find.bySemanticsLabel('Ditar'));
      await t.pump();
      expect(find.textContaining('Ouvindo'), findsOneWidget);
      await _falar(t);
      await t.tap(find.bySemanticsLabel('Parar ditado'));
      await t.pumpAndSettle();
      expect(find.text('Ditado · confira antes de enviar'), findsOneWidget);
      await t.tap(find.bySemanticsLabel('Enviar mensagem'));
      await t.pumpAndSettle();

      expect(c.mensagens, hasLength(antes + 1));
      final m = c.mensagens.last;
      expect(m.texto, mock.frase);
      expect(m.minha, isTrue);
      // Nada além do texto: nem foto, nem arquivo, nem áudio.
      expect(m.foto, isFalse);
      expect(m.arquivo, isNull);
      expect(m.especial, isFalse);
      expect(find.text('Ditado · confira antes de enviar'), findsNothing);
    });

    testWidgets('permissão do microfone só no primeiro toque', (t) async {
      await _abrir(t, ChatPage(conversa: conversas.conversas.first));
      for (var i = 0; i < 2; i++) {
        await t.tap(find.bySemanticsLabel('Ditar'));
        await t.pump();
        await t.tap(find.bySemanticsLabel('Parar ditado'));
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextField), '');
        await t.pump();
      }
      expect(mock.perguntas, 1);
    });

    testWidgets('microfone negado: avisa e não ouve', (t) async {
      mock.permitido = false;
      await _abrir(t, ChatPage(conversa: conversas.conversas.first));
      await t.tap(find.bySemanticsLabel('Ditar'));
      await t.pump();
      expect(find.textContaining('Ouvindo'), findsNothing);
      expect(
        find.text('Permita o microfone nas configurações para ditar.'),
        findsOneWidget,
      );
    });

    testWidgets('Home: texto vai para a descrição e sugere o serviço', (
      t,
    ) async {
      mock.frase = 'Minha pia da cozinha tá vazando embaixo.';
      await _abrir(t, const HomeClientePage());
      await t.tap(find.bySemanticsLabel('Ditar'));
      await t.pump();
      expect(find.textContaining('Gravando'), findsOneWidget);
      await _falar(t);
      await t.tap(find.bySemanticsLabel('Usar o texto'));
      await t.pumpAndSettle();
      expect(
        find.text('Minha pia da cozinha tá vazando embaixo.'),
        findsOneWidget,
      );
      expect(find.text('Transcrito do áudio · confira'), findsOneWidget);
      expect(find.text('Chamar encanador'), findsOneWidget);
      // Editou: já conferiu.
      await t.enterText(find.byType(TextField), 'Pia vazando embaixo.');
      await t.pump();
      expect(find.text('Transcrito do áudio · confira'), findsNothing);
    });
    testWidgets('celular sem ditado: avisa, sem frase inventada', (t) async {
      ditado = const DitadoIndisponivel();
      await _abrir(t, const HomeClientePage());
      await t.tap(find.bySemanticsLabel('Ditar'));
      await t.pump();
      expect(find.textContaining('Gravando'), findsNothing);
      expect(
        find.text('Este celular não faz ditado. Escreva o que precisa.'),
        findsOneWidget,
      );
    });

    testWidgets('negou o microfone durante a escuta: para e avisa', (t) async {
      ditado = _DitadoQueNega();
      await _abrir(t, ChatPage(conversa: conversas.conversas.first));
      await t.tap(find.bySemanticsLabel('Ditar'));
      await t.pump();
      await t.pump();
      expect(find.textContaining('Ouvindo'), findsNothing);
      expect(
        find.text('Permita o microfone nas configurações para ditar.'),
        findsOneWidget,
      );
    });

    test('escutas seguidas viram um texto só', () {
      expect(juntarDitado('Minha pia', ' tá vazando'), 'Minha pia tá vazando');
      expect(juntarDitado('', 'oi'), 'oi');
      expect(juntarDitado(' ', ''), '');
    });
  });
}
