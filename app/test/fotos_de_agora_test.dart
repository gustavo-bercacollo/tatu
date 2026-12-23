import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/arquivos_servidor.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/meus_retornos.dart';
import 'package:tatu/data/retorno_v98.dart';
import 'package:tatu/features/entrada/camera_prova_page.dart';
import 'package:tatu/features/entrada/retorno_ligado.dart';
import 'package:tatu/shared/widgets/cartao_retorno.dart';
import 'package:tatu/shared/widgets/miniatura_anexo.dart';

import 'retorno_v98_exemplos.dart';

/// RN-265: fotos de agora enquanto o Tatu decide (telas 35a a 35d e 33a).
/// O servidor de mentira faz como o de verdade: guarda o caminho, não
/// repete e recusa a 6ª.
class _Servidor implements Login {
  _Servidor(this.json);

  final Map<String, Object?> json;
  final chamadas = <Map<String, Object?>>[];

  /// Grava, mas a resposta se perde.
  bool perderResposta = false;
  bool semInternet = false;

  List<Map<String, Object?>> get fotos =>
      json['fotos_agora']! as List<Map<String, Object?>>;

  Map<String, Object?> _copia() => {
    ...json,
    'fotos_agora': [...fotos],
  };

  @override
  bool get ativo => true;
  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async {
    if (semInternet) throw const ErroSemConexao();
    if (nome == 'ver_retornos') return [_copia()];
    if (nome != 'agir_no_retorno') return null;
    chamadas.add(dados);
    final c = ((dados['p_dados']! as Map)['fotos'] as List).single as String;
    if (!fotos.any((f) => f['caminho'] == c)) {
      if (fotos.length >= 5) throw const ErroLogin('fotos_invalidas');
      fotos.add(_foto(c, json['sou_cliente'] == true));
    }
    if (perderResposta) {
      perderResposta = false;
      throw const ErroSemConexao();
    }
    return _copia();
  }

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
  Future<bool> retomar() async => true;
  @override
  Future<void> sair() async {}
}

Map<String, Object?> _foto(String caminho, bool doCliente) => {
  'caminho': caminho,
  'em': '2026-12-17T12:00:00Z',
  'do_cliente': doCliente,
};

class _Arquivos implements Arquivos {
  final enviados = <String>[];
  Completer<void>? espera;
  bool semInternet = false;

  @override
  Future<void> enviar(
    String bucket,
    String caminho,
    Uint8List bytes, {
    required String tipo,
  }) async {
    await espera?.future;
    if (semInternet) throw const ErroSemConexao();
    // Como o Storage: não deixa criar de novo com o mesmo nome.
    if (enviados.contains(caminho)) throw const ErroLogin('já existe');
    enviados.add(caminho);
  }

  @override
  Future<Uint8List> baixar(String bucket, String caminho) async => _png;
}

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

late _Servidor _s;
late _Arquivos _a;

/// A página aberta pelo número do pedido, com [antes] fotos já mandadas.
Future<Retorno> _abrir(
  WidgetTester t, {
  String tela = '35-pagina-tatu-decide',
  int antes = 0,
  Size tamanho = const Size(393, 852),
  double letra = 1,
  Map<String, Object?> mais = const {},
}) async {
  final ex = exemplos[tela]!;
  _s = _Servidor({
    ...ex.json,
    'agora': ex.agora.toUtc().toIso8601String(),
    'fotos_agora': <Map<String, Object?>>[],
    ...mais,
  });
  for (var i = 0; i < antes; i++) {
    _s.fotos.add(_foto('x/$i.jpg', ex.json['sou_cliente'] == true));
  }
  _a = _Arquivos();
  final loginAntes = login;
  login = _s;
  arquivos = _a;
  conta.pessoaId = 'eu';
  addTearDown(() {
    login = loginAntes;
    arquivos = null;
    conta.pessoaId = null;
    meusRetornos.limpar();
    esquecerFotosDoRetorno();
  });
  await meusRetornos.carregar();
  t.view.physicalSize = tamanho;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final r = meusRetornos.todos.single;
  await _pagina(t, r, letra);
  return r;
}

Future<void> _pagina(WidgetTester t, Retorno r, [double letra = 1]) async {
  await t.pumpWidget(
    MaterialApp(
      theme: tatuTheme(),
      builder: (context, w) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(letra)),
        child: w!,
      ),
      home: RetornoLigadoPage(pedido: r.pedidoId),
    ),
  );
  await t.pump();
}

Finder get _camera => find.bySemanticsLabel('Mandar foto de agora');
Finder get _minis => find.byType(MiniaturaAnexo);

void main() {
  setUp(() => CameraProvaPage.aoVivo = false);

  testWidgets('sem foto, o botão; tocar abre a câmera', (t) async {
    await _abrir(t);
    expect(_minis, findsNothing);
    await t.tap(find.widgetWithText(FilledButton, 'Mandar foto de agora'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(CameraProvaPage), findsOneWidget);
  });

  testWidgets('a foto aparece na hora e continua ao sair e voltar', (t) async {
    final r = await _abrir(t);
    _a.espera = Completer();
    unawaited(meusRetornos.mandarFotoDeAgora(r, _png));
    await t.pump();
    expect(_minis, findsOneWidget);
    expect(find.text('Enviando…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Mandar foto de agora'), findsNothing);
    // Saiu e voltou com a foto ainda indo.
    await t.pumpWidget(const SizedBox());
    await _pagina(t, r);
    expect(find.text('Enviando…'), findsOneWidget);
    _a.espera!.complete();
    await t.pump();
    await t.pump();
    expect(find.text('1 de 5 fotos enviada'), findsOneWidget);
    expect(_minis, findsOneWidget);
    expect(_camera, findsOneWidget);
    // De novo do servidor (app fechado e aberto).
    meusRetornos.limpar();
    esquecerFotosDoRetorno();
    await meusRetornos.carregar();
    await _pagina(t, r);
    expect(find.text('1 de 5 fotos enviada'), findsOneWidget);
  });

  testWidgets('com 5 o quadradinho some', (t) async {
    final r = await _abrir(t, antes: 4);
    expect(find.text('4 de 5 fotos enviadas'), findsOneWidget);
    expect(_camera, findsOneWidget);
    await meusRetornos.mandarFotoDeAgora(r, _png);
    await t.pump();
    expect(find.text('5 de 5 fotos enviadas'), findsOneWidget);
    expect(_minis, findsNWidgets(5));
    expect(_camera, findsNothing);
  });

  testWidgets('sem internet: avisa, e tocar na foto manda sem duplicar', (
    t,
  ) async {
    final r = await _abrir(t, antes: 2);
    _a.semInternet = true;
    await meusRetornos.mandarFotoDeAgora(r, _png);
    await t.pump();
    const aviso = 'Não enviou. Toque na foto para tentar de novo.';
    expect(find.text(aviso), findsOneWidget);
    expect(find.byIcon(TablerIcons.refresh), findsOneWidget);
    expect(_s.fotos, hasLength(2));
    _a.semInternet = false;
    await t.tap(find.bySemanticsLabel('Tentar enviar a foto de novo'));
    await t.pump();
    await t.pump();
    expect(find.text(aviso), findsNothing);
    expect(find.text('3 de 5 fotos enviadas'), findsOneWidget);
    expect(_a.enviados, hasLength(1));
  });

  testWidgets('subiu, mas a resposta se perdeu: não duplica', (t) async {
    final r = await _abrir(t);
    _s.perderResposta = true;
    await meusRetornos.mandarFotoDeAgora(r, _png);
    await t.pump();
    final f = meusRetornos.fotosIndo(r).single;
    expect(f.falhou, isTrue);
    await meusRetornos.tentarFotoDeNovo(r, f);
    await t.pump();
    expect(_s.fotos, hasLength(1));
    expect(_a.enviados, hasLength(1));
    expect(_minis, findsOneWidget);
    expect(find.text('1 de 5 fotos enviada'), findsOneWidget);
  });

  testWidgets('a consulta mostra que já chegou: some da fila', (t) async {
    final r = await _abrir(t);
    _s.perderResposta = true;
    await meusRetornos.mandarFotoDeAgora(r, _png);
    await meusRetornos.carregar();
    await t.pump();
    expect(find.text('1 de 5 fotos enviada'), findsOneWidget);
    expect(_minis, findsOneWidget);
  });

  testWidgets('tocar na foto enviada abre em tela cheia', (t) async {
    await _abrir(t, antes: 2);
    await t.tap(find.bySemanticsLabel('Ver foto 2'));
    await t.pump();
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(VerAnexosPage), findsOneWidget);
    expect(find.text('2 de 2'), findsOneWidget);
    // É prova: sem o X de excluir.
    expect(find.bySemanticsLabel('Excluir anexo'), findsNothing);
  });

  testWidgets('a foto do outro nunca aparece', (t) async {
    final r = await _abrir(t);
    // Servidor antigo, que ainda mandava as dos dois.
    _s.fotos.add(_foto('x/outro.jpg', !r.souCliente));
    await meusRetornos.carregar();
    await t.pump();
    expect(_minis, findsNothing);
    expect(find.text('Mandar foto de agora'), findsOneWidget);
  });

  testWidgets('profissional: igual, menos para quem já explicou (RN-267)', (
    t,
  ) async {
    final r = await _abrir(t, tela: '33-pagina-tatu-decide', antes: 2);
    expect(find.text('2 de 5 fotos enviadas'), findsOneWidget);
    expect(r.fotosAgora, hasLength(2));
    await _abrir(t, tela: '34-pagina-voce-nao-concordou');
    expect(find.text('Mandar foto de agora'), findsNothing);
  });

  testWidgets('decidido: as fotos de agora saem da página', (t) async {
    final r = await _abrir(t, antes: 1);
    _a.semInternet = true;
    await meusRetornos.mandarFotoDeAgora(r, _png);
    _s.json['situacao'] = 'decidido';
    await meusRetornos.carregar();
    await t.pump();
    expect(_minis, findsNothing);
    expect(meusRetornos.fotosIndo(r), isEmpty);
  });

  testWidgets('320 de largura e letra 1,3: 5 fotos quebram a linha', (t) async {
    await _abrir(t, antes: 5, tamanho: const Size(320, 700), letra: 1.3);
    expect(t.takeException(), isNull);
    expect(
      t.getTopLeft(_minis.last).dy,
      greaterThan(t.getTopLeft(_minis.first).dy),
    );
  });
}
