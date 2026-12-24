import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/documentos_legais.dart';
import 'package:tatu/data/consulta_cpf.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/avaliacoes_profissional.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/features/profissional/cadastro/servicos_page.dart';
import 'package:tatu/shared/widgets/barrinhas_cadastro.dart';
import 'package:tatu/data/verificacao_selfie.dart';
import 'package:tatu/features/profissional/cadastro/pix_page.dart';
import 'package:tatu/features/profissional/cadastro/selfie_page.dart';
import 'package:tatu/features/profissional/cadastro/verificacao_page.dart';
import 'package:tatu/features/profissional/home/home_profissional_page.dart';
import 'package:tatu/features/profissional/perfil/perfil_profissional_page.dart';

Future<void> _abrir(WidgetTester t, Widget tela) async {
  t.view.physicalSize = const Size(430, 1100);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: tela));
}

Future<void> _tocar(WidgetTester t, String texto) async {
  await t.ensureVisible(find.text(texto).last);
  await t.tap(find.text(texto).last);
  await t.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // RN-150: os documentos já lidos (o cadastro registra as versões).
    await documentosLegais.carregarTodos();
  });
  // RN-111: consulta de CPF sem espera nos testes.
  consultaCpf = ConsultaCpfMock(demora: Duration.zero);
  CameraVerificacaoPage.cameraAoVivo = false;
  setUp(profissional.restaurar);
  // #200: sem servidor, a selfie segue para "em análise".
  setUp(() => conferirSelfie = (_) async => null);

  testWidgets('Cadastro completo: serviços → região → dados → selfie', (
    t,
  ) async {
    // RN-277: 3 barrinhas, e em qual parte a pessoa está.
    void barra(double parte, int passo) {
      final b = t.widget<BarrinhasCadastro>(
        find.byType(BarrinhasCadastro).last,
      );
      expect(b.parte, closeTo(parte, 0.01));
      expect(find.bySemanticsLabel('Passo $passo de 3'), findsOneWidget);
      expect(find.textContaining(RegExp(r'^Passo \d')), findsNothing);
    }

    await _abrir(t, const ServicosProfissionalPage());
    // Serviços: dois, escolhidos uma vez só.
    expect(find.text('Quais serviços\nvocê faz?'), findsOneWidget);
    expect(find.text('Escolha até 3.'), findsOneWidget);
    barra(1 / 3, 1);
    await t.tap(find.text('Encanador'));
    await t.tap(find.text('Eletricista'));
    await t.pump();
    expect(find.text('2 selecionados'), findsOneWidget);
    await _tocar(t, 'Continuar');
    // A região: só informação, ainda na 1ª barrinha.
    expect(find.text('Trabalhe\nperto de casa'), findsOneWidget);
    barra(2 / 3, 1);
    await _tocar(t, 'Cadastrar');
    expect(find.text('Suas especialidades'), findsOneWidget);
    barra(1, 1);
    expect(find.text('Encanador · 1 de 2'), findsOneWidget);
    // RN-07: a lista vem do catálogo (até 15 por profissão).
    expect(find.text('Torneiras e misturadores'), findsOneWidget);
    expect(find.text('Quadro de luz'), findsNothing);
    for (final e in [
      'Vazamentos',
      'Desentupimento',
      'Caça-vazamento',
      'Ralos',
    ]) {
      await t.tap(find.text(e));
    }
    await t.pump();
    expect(find.text('3 de 3 escolhidas'), findsOneWidget);
    await _tocar(t, 'Próximo: Eletricista');
    // RN-97: Encanador e Eletricista só atendem no local (catálogo "L"):
    // o modo já fica salvo e a pergunta não aparece.
    expect(find.text('Como você atende?'), findsNothing);
    await t.tap(find.text('Quadro de luz'));
    await t.pump();
    await _tocar(t, 'Continuar');
    // RN-277: sem a revisão "Suas profissões".
    expect(find.text('Suas profissões'), findsNothing);

    expect(find.text('Seus dados'), findsOneWidget);
    barra(1.5, 2);
    final campos = find.byType(TextField);
    await t.enterText(campos.at(0), 'Luiza Vilela');
    await t.enterText(campos.at(1), '11111111111'); // CPF inválido
    await t.pump();
    expect(find.text('CPF inválido. Confira os números.'), findsOneWidget);
    await t.enterText(campos.at(1), '12345678909');
    // #200: a data de nascimento vai junto (a selfie usa CPF e data).
    await t.enterText(campos.at(2), '14031990');
    await t.enterText(campos.at(3), '11977776666');
    await t.pump();
    await _tocar(t, 'Continuar');

    // Código por SMS.
    barra(2, 2);
    await t.enterText(find.byType(TextField).last, '482719');
    await t.pumpAndSettle();
    // RN-277: sem o Pix e sem escolher os serviços de novo.
    expect(find.text('Onde você quer receber?'), findsNothing);
    expect(find.text('Quais serviços\nvocê faz?'), findsNothing);
    barra(2.5, 3);

    // Câmera de verdade (aqui, trocada por uma foto pronta).
    final bytes = File('assets/avatares/avatar-2.png').readAsBytesSync();
    profissional.tirarFoto = ({required bool frontal}) async => bytes;
    // #200: só a selfie (V2); nenhum documento no caminho normal.
    expect(find.text('Agora uma selfie'), findsOneWidget);
    expect(find.textContaining('Você não envia nenhum documento'), findsOne);
    await _tocar(t, 'Tirar selfie');
    expect(find.text('Agora, uma selfie'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Tirar foto'));
    await t.pump();
    await t.pump();
    expect(find.text('Ficou boa?'), findsOneWidget);
    await _tocar(t, 'Usar esta foto');
    // RN-150: "Antes de enviar": só envia com a caixa marcada.
    expect(find.text('Antes de enviar'), findsOneWidget);
    barra(3, 3);
    expect(
      t
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Enviar para análise'),
          )
          .onPressed,
      isNull,
    );
    await t.tap(find.bySemanticsLabel(RegExp('^Li e concordo')).first);
    await t.pump();
    await _tocar(t, 'Enviar para análise');
    expect(profissional.fotoFrente, isNull);
    expect(profissional.selfie, isNotNull);
    expect(find.text('Recebemos seus dados'), findsOneWidget);
    expect(profissional.verificacao, Verificacao.emAnalise);
    expect(profissional.temPix, isFalse);
    expect(profissional.profissoes.length, 2);

    // Ativar avisos → aprovação simulada.
    await t.tap(find.text('Ativar avisos'));
    await t.pump(const Duration(seconds: 4));
    await t.pumpAndSettle();
    expect(find.text('Cadastro aprovado!'), findsOneWidget);
    await _tocar(t, 'Começar');
    expect(find.text('Pronta para começar?'), findsNothing);
    expect(find.text('Pronto para começar?'), findsOneWidget);
    await _tocar(t, 'Entendi');
    expect(find.text('Você está offline'), findsOneWidget);
  });

  group('Plano B com documento (#201)', () {
    final foto = File('assets/avatares/avatar-2.png').readAsBytesSync();

    testWidgets('sem foto na base: V7 com a selfie já feita', (t) async {
      conferirSelfie = (_) async =>
          const ResultadoSelfie(SituacaoSelfie.planoB);
      await _abrir(t, ConferindoSelfiePage(selfie: foto));
      await t.pump();
      await t.pumpAndSettle();
      expect(find.text('Precisamos do seu documento'), findsOneWidget);
      expect(find.text('Frente do RG ou da CNH'), findsOneWidget);
      expect(find.text('já feita'), findsOneWidget);
      expect(find.text('Tirar foto do documento'), findsOneWidget);
    });

    Future<void> conferirDoc(WidgetTester t, ResultadoSelfie r) async {
      profissional.fotoFrente = foto;
      profissional.fotoVerso = foto;
      conferirDocumento = (_, _, _) async => r;
      await _abrir(t, ConferindoSelfiePage(selfie: foto, documento: true));
      await t.pump();
      await t.pumpAndSettle();
    }

    testWidgets('documento confere: cadastro aprovado', (t) async {
      await conferirDoc(t, const ResultadoSelfie(SituacaoSelfie.aprovado));
      expect(find.text('Cadastro aprovado!'), findsOneWidget);
    });

    testWidgets('documento ilegível: V7 de novo com o motivo', (t) async {
      await conferirDoc(
        t,
        const ResultadoSelfie(
          SituacaoSelfie.tenteDeNovo,
          motivo: MotivoSelfie.documentoIlegivel,
        ),
      );
      expect(find.text('Precisamos do seu documento'), findsOneWidget);
      expect(
        find.textContaining('Não deu para ler o documento'),
        findsOneWidget,
      );
    });

    testWidgets('documento de outra pessoa: avisa (RN-328)', (t) async {
      await conferirDoc(
        t,
        const ResultadoSelfie(
          SituacaoSelfie.tenteDeNovo,
          motivo: MotivoSelfie.outraPessoa,
        ),
      );
      expect(find.textContaining('é de outra pessoa'), findsOneWidget);
    });

    testWidgets('dúvida: em análise (nunca recusa sozinho)', (t) async {
      await conferirDoc(t, const ResultadoSelfie(SituacaoSelfie.analise));
      expect(find.text('Recebemos seus dados'), findsOneWidget);
    });

    test('lê os motivos do documento', () {
      expect(
        lerResultadoSelfie(200, {
          'situacao': 'recusado_corrigivel',
          'motivo': 'documento_vencido',
        }).motivo,
        MotivoSelfie.documentoVencido,
      );
    });
  });

  group('Selfie com a foto do governo (#200)', () {
    final selfie = File('assets/avatares/avatar-2.png').readAsBytesSync();

    Future<void> conferir(WidgetTester t, ResultadoSelfie? r) async {
      conferirSelfie = (_) async => r;
      await _abrir(t, ConferindoSelfiePage(selfie: selfie));
      await t.pump();
      await t.pump();
      await t.pumpAndSettle();
    }

    testWidgets('bateu: cadastro aprovado', (t) async {
      await conferir(t, const ResultadoSelfie(SituacaoSelfie.aprovado));
      expect(find.text('Cadastro aprovado!'), findsOneWidget);
      expect(profissional.verificacao, Verificacao.aprovada);
    });

    testWidgets('selfie ruim: dica e tentativa (V6)', (t) async {
      await conferir(
        t,
        const ResultadoSelfie(
          SituacaoSelfie.tenteDeNovo,
          motivo: MotivoSelfie.poucaLuz,
          tentativa: 1,
        ),
      );
      expect(find.text('A selfie não ficou boa'), findsOneWidget);
      expect(find.textContaining('Pouca luz'), findsOneWidget);
      expect(find.text('Tentativa 1 de 3'), findsOneWidget);
      expect(find.text('Tirar de novo'), findsOneWidget);
    });

    testWidgets('dúvida: em análise (nunca recusa sozinho)', (t) async {
      await conferir(t, const ResultadoSelfie(SituacaoSelfie.analise));
      expect(find.text('Recebemos seus dados'), findsOneWidget);
      expect(profissional.verificacao, Verificacao.emAnalise);
    });

    testWidgets('falha do servidor: não aprova; tenta de novo', (t) async {
      await conferir(t, const ResultadoSelfie(SituacaoSelfie.erro));
      expect(find.text('Não deu para conferir'), findsOneWidget);
      expect(profissional.verificacao, isNot(Verificacao.aprovada));
      conferirSelfie = (_) async =>
          const ResultadoSelfie(SituacaoSelfie.aprovado);
      await _tocar(t, 'Tentar de novo');
      await t.pumpAndSettle();
      expect(find.text('Cadastro aprovado!'), findsOneWidget);
    });

    test('lê a resposta do servidor', () {
      expect(
        lerResultadoSelfie(200, {'situacao': 'aprovado'}).situacao,
        SituacaoSelfie.aprovado,
      );
      final ruim = lerResultadoSelfie(200, {
        'situacao': 'recusado_corrigivel',
        'motivo': 'sem_rosto',
        'tentativa': 2,
      });
      expect(ruim.situacao, SituacaoSelfie.tenteDeNovo);
      expect(ruim.motivo, MotivoSelfie.semRosto);
      expect(ruim.tentativa, 2);
      expect(
        lerResultadoSelfie(200, {
          'situacao': 'duvida',
          'plano_b': true,
        }).situacao,
        SituacaoSelfie.planoB,
      );
      expect(
        lerResultadoSelfie(200, {'situacao': 'duvida'}).situacao,
        SituacaoSelfie.analise,
      );
      expect(lerResultadoSelfie(429, {}).situacao, SituacaoSelfie.limite);
      expect(lerResultadoSelfie(503, {}).situacao, SituacaoSelfie.erro);
    });
  });

  testWidgets('Câmera: desistir não avança; dá para tirar outra', (t) async {
    final bytes = File('assets/avatares/avatar-2.png').readAsBytesSync();
    var vezes = 0;
    profissional.tirarFoto = ({required bool frontal}) async {
      vezes++;
      return vezes == 1 ? null : bytes; // na 1ª vez a pessoa desiste
    };
    await _abrir(t, const CameraVerificacaoPage(etapa: EtapaFoto.frente));
    await t.tap(find.bySemanticsLabel('Tirar foto'));
    await t.pump();
    await t.pump();
    expect(find.text('Usar esta foto'), findsNothing);
    await t.tap(find.bySemanticsLabel('Tirar foto'));
    await t.pump();
    await t.pump();
    expect(find.text('Usar esta foto'), findsOneWidget);
    await t.tap(find.text('Tirar outra'));
    await t.pump();
    await t.pump();
    expect(vezes, 3);
  });

  testWidgets('Pix: chave em nome de outra pessoa', (t) async {
    profissional.salvarDados(
      nome: 'Luiza Vilela',
      cpf: '12345678909',
      celular: '11977776666',
    );
    await _abrir(t, const PixPage());
    await t.tap(find.text('Celular'));
    await t.pump();
    await t.enterText(find.byType(TextField), '11988887777');
    await t.pump();
    await t.tap(find.text('Salvar e continuar'));
    await t.pump(const Duration(seconds: 2));
    expect(find.textContaining('no nome de outra pessoa'), findsOneWidget);

    expect(profissional.temPix, isFalse);
  });

  testWidgets('Home: sem Pix mostra o lembrete; fica online e offline', (
    t,
  ) async {
    profissional.demo(comPix: false);
    await _abrir(t, const HomeProfissionalPage());
    expect(find.text('Cadastre onde receber'), findsOneWidget);
    await _tocar(t, 'Ficar online');
    expect(find.text('Você está online'), findsOneWidget);
    expect(find.text('Online'), findsOneWidget);
    await _tocar(t, 'Ficar offline');
    expect(find.text('Você está offline'), findsOneWidget);
  });

  testWidgets('Perfil: trocar para cliente estando online pergunta antes', (
    t,
  ) async {
    profissional
      ..demo()
      ..ficarOnline(true);
    await _abrir(t, const PerfilProfissionalPage());
    await _tocar(t, 'Trocar para modo cliente');
    expect(find.text('Ficar offline e trocar?'), findsOneWidget);
    await _tocar(t, 'Continuar online');
    expect(profissional.online, isTrue);
    await _tocar(t, 'Região de atendimento');
    expect(find.text('10 km'), findsOneWidget);
    await _tocar(t, 'Salvar');
    expect(find.text('Região salva'), findsOneWidget);
    await t.pump(const Duration(seconds: 4));
  });

  testWidgets('Perfil: foto ou avatar, igual ao cliente', (t) async {
    profissional.demo();
    avaliacoesProfissional.limpar();
    addTearDown(avaliacoesProfissional.restaurar);
    await _abrir(t, const PerfilProfissionalPage());
    expect(find.text('Luiza Vilela'), findsOneWidget);
    // Issue #171: sem avaliações de verdade, nenhum número inventado.
    expect(find.text('Novo no Tatu'), findsOneWidget);
    expect(find.textContaining('29 serviços'), findsNothing);
    await t.tap(find.bySemanticsLabel(RegExp('Foto do perfil')));
    await t.pumpAndSettle();
    expect(find.text('Tirar foto'), findsOneWidget);
    expect(find.text('Escolher da galeria'), findsOneWidget);
    expect(find.text('Escolher um avatar'), findsOneWidget);
  });
}
