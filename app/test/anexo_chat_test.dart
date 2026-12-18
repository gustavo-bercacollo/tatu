import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/anexo_chat.dart';
import 'package:tatu/data/anexos.dart';
import 'package:tatu/data/arquivos_seguros.dart';
import 'package:tatu/data/arquivos_servidor.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/conversas_profissional.dart';
import 'package:tatu/data/conversas_servidor.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/features/cliente/mensagens/chat_page.dart';
import 'package:tatu/features/profissional/chamado/chat_profissional_page.dart';
import 'package:tatu/features/profissional/servico/rota.dart';
import 'package:tatu/shared/widgets/anexo_chat.dart';

/// #288 (RN-119, RN-139): foto e documento de verdade.
class _Servidor implements Login {
  final chamadas = <(String, Map<String, Object?>)>[];
  bool recusar = false;

  @override
  bool get ativo => true;

  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async {
    if (recusar) throw ErroLogin(mensagensDoServidor['chat_bloqueado']!);
    chamadas.add((nome, dados));
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Storage implements Arquivos {
  final tipos = <String, String>{};

  @override
  Future<void> enviar(
    String bucket,
    String caminho,
    Uint8List bytes, {
    required String tipo,
  }) async => tipos['$bucket/$caminho'] = tipo;

  @override
  Future<Uint8List> baixar(String bucket, String caminho) async =>
      throw const ErroLogin('sem');
}

final _pdf = Uint8List.fromList('%PDF-1.4 teste'.codeUnits);

Map<String, Object?> _linha({required bool souCliente, String? anexo}) => {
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
    'bairro': 'Centro',
    'situacao': 'concluido',
    'concluido_em': '2026-12-06T15:00:00Z',
    'visita_centavos': 4000,
    'servico_centavos': 15000,
  },
  'mensagens': [
    {
      'texto': anexo == null ? 'Oi' : '',
      'anexo': anexo,
      'minha': false,
      'criada_em': '2026-12-06T16:00:00Z',
    },
  ],
  'nao_lidas': 0,
};

void main() {
  late Login original;
  late _Servidor servidor;
  late _Storage storage;

  setUp(() {
    original = login;
    login = servidor = _Servidor();
    arquivos = storage = _Storage();
    conversas.limpar();
    conversasProfissional.limpar();
    seletorArquivo = SeletorArquivoMock(
      ArquivoEnviado('Orçamento 1.pdf', mb: .2, bytes: _pdf),
    );
  });
  tearDown(() {
    login = original;
    arquivos = null;
    linkDoArquivo = null;
    conversas.restaurar();
    conversasProfissional.restaurar();
    seletorArquivo = SeletorArquivoMock();
  });

  test('o nome do documento vai no caminho, sem acento nem espaço', () {
    final a = AnexoChat.novo('p1', 'Orçamento do banheiro.pdf', _pdf);
    expect(a.caminho, matches(r'^p1/\d+-\w+-Orcamento_do_banheiro\.pdf$'));
    expect(a.nome, 'Orcamento do banheiro.pdf');
    expect(a.foto, isFalse);
    expect(resumoDaMensagem(a.texto), 'Documento: Orcamento do banheiro.pdf');
    expect(resumoDaMensagem(const AnexoChat('p1/1-a.jpg').texto), 'Foto');
    expect(resumoDaMensagem('Oi'), 'Oi');
    expect(tipoDoArquivo(_pdf), 'application/pdf');
  });

  test('a lista do servidor traz o documento para os dois lados', () {
    const caminho = 'p1/1-abc-nota.pdf';
    conversas.doServidor([
      conversaDoServidor(_linha(souCliente: true, anexo: caminho))!,
    ]);
    expect(conversas.conversas.single.mensagens.last.anexo?.caminho, caminho);
    expect(conversas.conversas.single.ultima, 'Documento: nota.pdf');
    conversasProfissional.doServidor([
      conversaDoServidor(_linha(souCliente: false, anexo: caminho))!,
    ]);
    expect(
      conversasProfissional.conversas.single.ultima,
      'Documento: nota.pdf',
    );
  });

  test('RN-351: até 10 MB por arquivo do pedido', () async {
    final a = AnexosPedido();
    expect(
      await a.adicionar(const ArquivoEnviado('a.pdf', mb: 11)),
      ResultadoAnexo.grandeDemais,
    );
    expect(
      await a.adicionar(ArquivoEnviado('a.pdf', bytes: _pdf)),
      ResultadoAnexo.anexado,
    );
    // Vai junto com o pedido, com o conteúdo.
    expect(AnexoPedido.deRecado(a.itens.single.paraRecado()).imagem, _pdf);
  });

  Future<void> tela(WidgetTester t, Widget w) async {
    await t.pumpWidget(MaterialApp(home: w));
    await t.pump(const Duration(milliseconds: 400));
  }

  Future<void> mandarPdf(WidgetTester t) async {
    await t.tap(find.bySemanticsLabel(RegExp('[Ff]oto|[Aa]nexar')).last);
    await t.pumpAndSettle();
    await t.tap(find.text('Documento (PDF)'));
    await t.pumpAndSettle();
  }

  void chegou() {
    expect(storage.tipos.values.single, 'application/pdf');
    final (nome, dados) = servidor.chamadas.firstWhere(
      (c) => c.$1 == 'enviar_foto',
    );
    expect(nome, 'enviar_foto');
    expect(dados['p_pedido'], 'p1');
    expect('chat/${dados['p_caminho']}', storage.tipos.keys.single);
  }

  testWidgets('cliente manda um PDF pelo chat', (t) async {
    conversas.doServidor([conversaDoServidor(_linha(souCliente: true))!]);
    await tela(t, ChatPage(conversa: conversas.conversas.single));
    await mandarPdf(t);
    chegou();
    expect(find.text('Orcamento 1.pdf'), findsOneWidget);
    // Tocar abre por um link temporário.
    final abertos = <Uri>[];
    final antes = abrirLink;
    abrirLink = (u) async {
      abertos.add(u);
      return true;
    };
    addTearDown(() => abrirLink = antes);
    linkDoArquivo = (b, c) async => 'https://x/$b/$c';
    await t.tap(find.byType(BalaoAnexo));
    await t.pumpAndSettle();
    expect(abertos.single.toString(), startsWith('https://x/chat/p1/'));
  });

  testWidgets('recusado pelo servidor: sai da conversa e diz o motivo', (
    t,
  ) async {
    conversas.doServidor([conversaDoServidor(_linha(souCliente: true))!]);
    await tela(t, ChatPage(conversa: conversas.conversas.single));
    servidor.recusar = true;
    await mandarPdf(t);
    expect(find.byType(BalaoAnexo), findsNothing);
    expect(find.text('Esta conversa está só para leitura.'), findsOneWidget);
  });

  testWidgets('profissional manda um PDF pelo chat', (t) async {
    conversasProfissional.doServidor([
      conversaDoServidor(_linha(souCliente: false))!,
    ]);
    final c = conversasProfissional.conversas.single;
    await tela(
      t,
      ChatProfissionalPage(
        chamado: c.chamado,
        concluidoPor: c.concluidaPor,
        concluidoEm: c.concluidaEm,
        escolheuVoce: false,
        servidor: c,
      ),
    );
    await mandarPdf(t);
    chegou();
    expect(find.text('Orcamento 1.pdf'), findsOneWidget);
    expect(c.ultima, 'Documento: Orcamento 1.pdf');
  });
}
