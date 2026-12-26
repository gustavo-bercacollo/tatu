import 'package:file_selector/file_selector.dart';

import 'anexos.dart';
import 'arquivos_seguros.dart';

/// RN-139/RN-119: o seletor de arquivos do aparelho (PDF ou imagem). Não
/// pede permissão: a pessoa escolhe e só aquele arquivo vem para o app.
class SeletorArquivoAparelho implements SeletorArquivo {
  const SeletorArquivoAparelho({this.entrega = false});

  /// RN-125: entrega à distância (vídeo e Office também, arquivo maior).
  final bool entrega;

  static const _daEntrega = XTypeGroup(
    label: 'Foto, vídeo, PDF e Office',
    extensions: [
      'pdf', 'jpg', 'jpeg', 'png', 'webp', 'heic', //
      'mp4', 'mov', 'docx', 'xlsx', 'pptx',
    ],
    mimeTypes: [
      'application/pdf',
      'image/jpeg',
      'image/png',
      'image/webp',
      'image/heic',
      'video/mp4',
      'video/quicktime',
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    ],
    uniformTypeIdentifiers: [
      'com.adobe.pdf',
      'public.image',
      'public.movie',
      'org.openxmlformats.wordprocessingml.document',
      'org.openxmlformats.spreadsheetml.sheet',
      'org.openxmlformats.presentationml.presentation',
    ],
  );

  static const _tipos = XTypeGroup(
    label: 'PDF e imagens',
    extensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
    mimeTypes: ['application/pdf', 'image/jpeg', 'image/png', 'image/webp'],
    uniformTypeIdentifiers: ['com.adobe.pdf', 'public.image'],
  );

  @override
  Future<ArquivoEnviado?> escolher() async {
    final f = await openFile(
      acceptedTypeGroups: [entrega ? _daEntrega : _tipos],
    );
    if (f == null) return null;
    final mb = await f.length() / (1024 * 1024);
    // Grande demais: nem carrega; quem chamou mostra o aviso.
    return ArquivoEnviado(
      f.name,
      mb: mb,
      bytes:
          (entrega
              ? RegrasArquivo.cabeNaEntregaAgora(mb)
              : RegrasArquivo.cabeNoChat(mb))
          ? await f.readAsBytes()
          : null,
    );
  }
}
