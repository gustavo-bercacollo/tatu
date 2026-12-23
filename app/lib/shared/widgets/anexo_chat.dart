import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../data/ao_vivo.dart';

import '../../data/anexo_chat.dart';
import '../../data/anexos.dart';
import '../../data/arquivos_seguros.dart';
import '../../data/arquivos_servidor.dart';
import '../../data/login.dart';
import '../../data/perfil.dart';
import '../../features/profissional/servico/rota.dart' show abrirLink;
import 'chat.dart';
import 'folha.dart';
import 'lista_agrupada.dart';
import 'miniatura_anexo.dart';

/// Abre o documento no leitor do aparelho, por um link de poucos minutos.
Future<void> abrirDocumento(
  BuildContext context,
  String bucket,
  String caminho,
) async {
  final aviso = ScaffoldMessenger.of(context);
  try {
    final link = await linkDoArquivo?.call(bucket, caminho);
    if (link != null && await abrirLink(Uri.parse(link))) return;
  } on ErroLogin {
    // avisa embaixo
  }
  aviso
    ..hideCurrentSnackBar()
    ..showSnackBar(
      const SnackBar(
        content: Text('Não deu para abrir o documento. Tente de novo.'),
      ),
    );
}

/// RN-119 (#288): foto ou documento na conversa, dos dois lados.
class BalaoAnexo extends StatefulWidget {
  const BalaoAnexo({
    super.key,
    required this.anexo,
    this.minha = false,
    this.hora,
    this.estado,
  });

  /// RN-372: a hora e o risquinho da minha mensagem.
  final String? hora;
  final EstadoEnvio? estado;

  final AnexoChat anexo;
  final bool minha;

  @override
  State<BalaoAnexo> createState() => _BalaoAnexoState();
}

class _BalaoAnexoState extends State<BalaoAnexo> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void didUpdateWidget(BalaoAnexo antes) {
    super.didUpdateWidget(antes);
    if (antes.anexo.caminho == widget.anexo.caminho) return;
    _bytes = null;
    _carregar();
  }

  Future<void> _carregar() async {
    final a = widget.anexo;
    _bytes = anexosSubindo.value[a.caminho];
    if (!a.foto || _bytes != null) return;
    try {
      final b = await arquivos?.baixar('chat', a.caminho);
      if (mounted && a.caminho == widget.anexo.caminho) {
        setState(() => _bytes = b);
      }
    } on ErroLogin {
      // Sem internet: fica o ícone; tocar tenta de novo.
    }
  }

  void _tocar() {
    final a = widget.anexo;
    if (!a.foto) return abrirDocumento(context, 'chat', a.caminho).ignore();
    final b = _bytes;
    if (b == null) return _carregar().ignore();
    verAnexos(context, [AnexoPedido('foto.jpg', imagem: b)], 0).ignore();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: anexosSubindo,
    builder: (context, subindo, _) {
      final a = widget.anexo;
      final enviando = subindo.containsKey(a.caminho);
      return Semantics(
        button: true,
        label: a.foto ? 'Ver foto' : 'Abrir ${a.nome}',
        child: GestureDetector(
          onTap: enviando ? null : _tocar,
          child: a.foto
              ? BalaoChat(
                  foto: true,
                  imagem: _bytes,
                  minha: widget.minha,
                  enviando: enviando,
                  hora: widget.hora,
                  estado: enviando ? null : widget.estado,
                )
              : BalaoArquivo(
                  nome: a.nome,
                  detalhe: enviando ? 'Enviando…' : 'PDF · Toque para abrir',
                  minha: widget.minha,
                  hora: widget.hora,
                  estado: enviando ? null : widget.estado,
                ),
        ),
      );
    },
  );
}

/// O que a pessoa escolheu para mandar no chat.
Future<ArquivoEnviado?> escolherAnexoDoChat(BuildContext context) async {
  final origem = await mostrarFolha<Object>(
    context,
    builder: (ctx) => FolhaOpcoes(
      itens: [
        for (final (icone, texto, valor) in const [
          (TablerIcons.camera, 'Tirar foto', OrigemFoto.camera),
          (TablerIcons.photo, 'Escolher da galeria', OrigemFoto.galeria),
          (TablerIcons.file_text, 'Documento (PDF)', 'documento'),
        ])
          ItemLista(
            icone: icone,
            texto: texto,
            seta: false,
            onTap: () => Navigator.of(ctx).pop(valor),
          ),
      ],
    ),
  );
  if (origem == null) return null;
  if (origem is! OrigemFoto) return seletorArquivo.escolher();
  final imagem = await perfil.pedirImagem(origem);
  if (imagem == null) return null;
  return ArquivoEnviado(
    'foto.jpg',
    mb: imagem.length / (1024 * 1024),
    bytes: imagem,
  );
}

/// Por que o arquivo não foi (nulo = foi, ou outra tela explica).
String? avisoDoEnvio(ResultadoEnvio r) => switch (r) {
  ResultadoEnvio.tipoNaoPermitido => 'No chat vão só fotos e PDF.',
  ResultadoEnvio.grandeDemais =>
    'Arquivo grande demais para o chat '
        '(até ${RegrasArquivo.limiteChatMb} MB).',
  _ => null,
};
