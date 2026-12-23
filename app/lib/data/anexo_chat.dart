import 'package:flutter/foundation.dart';

import 'arquivos_servidor.dart';
import 'arquivos_seguros.dart';
import 'conversas_servidor.dart' show mensagemGravada;
import 'login.dart';

/// RN-119 (#288): foto ou documento do chat. Na conversa, é uma mensagem
/// cujo texto é esta marca com o caminho do arquivo no servidor.
@immutable
class AnexoChat {
  const AnexoChat(this.caminho);

  static const _marca = '\u0001anexo:';

  /// Nulo = a mensagem não é um anexo.
  static AnexoChat? de(String? texto) =>
      texto == null || !texto.startsWith(_marca)
      ? null
      : AnexoChat(texto.substring(_marca.length));

  /// A mensagem como veio do servidor: com anexo, vira a marca.
  static String textoDe(Map m) => switch (m['anexo']) {
    final String c when c.isNotEmpty => AnexoChat(c).texto,
    _ => m['texto'] as String? ?? '',
  };

  /// Novo arquivo do pedido: o nome vai no fim do caminho (só letras
  /// simples, que é o que o Storage aceita).
  factory AnexoChat.novo(String pedido, String nome, Uint8List bytes) {
    final unico = nomeNovo(bytes);
    if (tipoDe(nome) == TipoArquivo.imagem) return AnexoChat('$pedido/$unico');
    final ponto = unico.lastIndexOf('.');
    return AnexoChat(
      '$pedido/${unico.substring(0, ponto)}-${nomeSimples(nome)}',
    );
  }

  final String caminho;

  String get texto => '$_marca$caminho';

  bool get foto => tipoDe(caminho) == TipoArquivo.imagem;

  /// "orcamento banheiro.pdf".
  String get nome {
    final partes = caminho.split('/').last.split('-');
    return partes.length < 3
        ? 'documento.${extensaoDe(caminho)}'
        : partes.sublist(2).join('-').replaceAll('_', ' ');
  }
}

/// Sem acento, espaço ou símbolo: "Orçamento 1.pdf" → "Orcamento_1.pdf".
String nomeSimples(String nome) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüçñÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ';
  const para = 'aaaaaeeeeiiiiooooouuuucnAAAAAEEEEIIIIOOOOOUUUUCN';
  final s = [
    for (final c in nome.split('')) de.contains(c) ? para[de.indexOf(c)] : c,
  ].join().replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '_');
  return s.length <= 80 ? s : s.substring(s.length - 80);
}

/// O que aparece na lista de conversas e no aviso do topo.
String resumoDaMensagem(String texto) => switch (AnexoChat.de(texto)) {
  null => texto,
  AnexoChat(foto: true) => 'Foto',
  final a => 'Documento: ${a.nome}',
};

/// O que está subindo agora (já aparece na conversa, com "Enviando…").
final anexosSubindo = ValueNotifier<Map<String, Uint8List>>(const {});

/// Manda [a] e só então avisa a conversa. Lança [ErroLogin].
Future<void> enviarAnexoNoChat(
  AnexoChat a,
  Uint8List bytes, {
  required String pedido,
}) async {
  final guarda = arquivos;
  anexosSubindo.value = {...anexosSubindo.value, a.caminho: bytes};
  try {
    if (guarda == null) return;
    await guarda.enviar('chat', a.caminho, bytes, tipo: tipoDoArquivo(bytes));
    final r = await login.chamarFuncao('enviar_foto', {
      'p_pedido': pedido,
      'p_caminho': a.caminho,
    });
    mensagemGravada(pedido, a.texto, r);
  } finally {
    anexosSubindo.value = {...anexosSubindo.value}..remove(a.caminho);
  }
}

/// Link de poucos minutos para abrir um documento fora do app. Quem pode
/// pedir é decidido no servidor. Nulo nos testes e sem servidor.
Future<String> Function(String bucket, String caminho)? linkDoArquivo;
