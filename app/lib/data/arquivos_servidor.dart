import 'dart:math';
import 'dart:typed_data';

import 'login.dart';

/// Fase 5: fotos e arquivos no Storage do Supabase
/// (`20261205000010_arquivos.sql`). Tudo privado; quem pode enviar e ver
/// cada pasta é decidido no servidor.
abstract class Arquivos {
  Future<void> enviar(
    String bucket,
    String caminho,
    Uint8List bytes, {
    required String tipo,
  });

  Future<Uint8List> baixar(String bucket, String caminho);
}

/// O de verdade: pelo login do Supabase (a sessão vai junto).
class ArquivosSupabase implements Arquivos {
  ArquivosSupabase(this._login);

  final LoginEmailSupabase _login;

  @override
  Future<void> enviar(
    String bucket,
    String caminho,
    Uint8List bytes, {
    required String tipo,
  }) => _login.enviarArquivo(bucket, caminho, bytes, tipo: tipo);

  @override
  Future<Uint8List> baixar(String bucket, String caminho) =>
      _login.baixarArquivo(bucket, caminho);
}

/// Nulo = sem servidor (testes e modo duas telas): as fotos ficam só no
/// aparelho.
Arquivos? arquivos;

/// Tipo da imagem pelos primeiros bytes ("image/jpeg" se não souber).
String tipoDaImagem(Uint8List b) {
  if (b.length > 3 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E) {
    return 'image/png';
  }
  if (b.length > 11 &&
      b[0] == 0x52 &&
      b[1] == 0x49 &&
      b[8] == 0x57 &&
      b[9] == 0x45) {
    return 'image/webp';
  }
  return 'image/jpeg';
}

/// O tipo também do PDF ("%PDF" no começo).
String tipoDoArquivo(Uint8List b) =>
    b.length > 4 && b[0] == 0x25 && b[1] == 0x50 && b[2] == 0x44 && b[3] == 0x46
    ? 'application/pdf'
    : tipoDaImagem(b);

/// Extensão do arquivo para o tipo.
String extensaoDoTipo(String tipo) => switch (tipo) {
  'image/png' => 'png',
  'image/webp' => 'webp',
  'application/pdf' => 'pdf',
  _ => 'jpg',
};

/// RN-125: o tipo do arquivo de uma entrega à distância, pela extensão (os
/// que o servidor aceita). Nulo = não vai.
String? tipoAceitoNaEntrega(String nome) => switch (nome
    .toLowerCase()
    .split('.')
    .last) {
  'jpg' || 'jpeg' => 'image/jpeg',
  'png' => 'image/png',
  'webp' => 'image/webp',
  'heic' => 'image/heic',
  'mp4' || 'm4v' => 'video/mp4',
  'mov' => 'video/quicktime',
  'pdf' => 'application/pdf',
  'docx' =>
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'xlsx' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'pptx' =>
    'application/vnd.openxmlformats-officedocument.presentationml.presentation',
  _ => null,
};

String tipoDaEntrega(String nome, Uint8List bytes) =>
    tipoAceitoNaEntrega(nome) ?? tipoDoArquivo(bytes);

final _sorteio = Random.secure();

/// Nome único para não sobrescrever (o servidor só deixa criar).
String nomeNovo(Uint8List bytes) {
  final id = List.generate(
    12,
    (_) => _sorteio.nextInt(36).toRadixString(36),
  ).join();
  return '${DateTime.now().millisecondsSinceEpoch}-$id.'
      '${extensaoDoTipo(tipoDoArquivo(bytes))}';
}
