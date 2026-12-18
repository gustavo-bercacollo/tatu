import 'package:file_selector/file_selector.dart';

import 'anexos.dart';
import 'arquivos_seguros.dart';

/// RN-139/RN-119: o seletor de arquivos do aparelho (PDF ou imagem). Não
/// pede permissão: a pessoa escolhe e só aquele arquivo vem para o app.
class SeletorArquivoAparelho implements SeletorArquivo {
  static const _tipos = XTypeGroup(
    label: 'PDF e imagens',
    extensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
    mimeTypes: ['application/pdf', 'image/jpeg', 'image/png', 'image/webp'],
    uniformTypeIdentifiers: ['com.adobe.pdf', 'public.image'],
  );

  @override
  Future<ArquivoEnviado?> escolher() async {
    final f = await openFile(acceptedTypeGroups: const [_tipos]);
    if (f == null) return null;
    final mb = await f.length() / (1024 * 1024);
    // Grande demais: nem carrega; quem chamou mostra o aviso.
    return ArquivoEnviado(
      f.name,
      mb: mb,
      bytes: RegrasArquivo.cabeNoChat(mb) ? await f.readAsBytes() : null,
    );
  }
}
