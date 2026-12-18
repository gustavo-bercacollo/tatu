import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import 'anexo_chat.dart' show abrirDocumento;
import 'esqueleto.dart';
import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import '../../data/anexos.dart';
import 'folha.dart';

/// RN-139: miniatura de um anexo do pedido. Foto mostra a imagem (ou o
/// ícone de foto); arquivo mostra o ícone e o tipo ("PDF"). Com
/// [onRemover], aparece o X para excluir.
class MiniaturaAnexo extends StatelessWidget {
  const MiniaturaAnexo({super.key, required this.anexo, this.onRemover});

  final AnexoPedido anexo;
  final VoidCallback? onRemover;

  static const tamanho = 46.0;
  static const _raio = 10.0;

  @override
  Widget build(BuildContext context) {
    final img = anexo.imagem;
    final Widget corpo = anexo.foto
        ? ClipRRect(
            borderRadius: BorderRadius.circular(_raio),
            child: img != null
                ? Image.memory(
                    img,
                    width: tamanho,
                    height: tamanho,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                  )
                : const SizedBox(
                    width: tamanho,
                    height: tamanho,
                    child: EsqueletoPreencher(),
                  ),
          )
        : Container(
            width: tamanho,
            height: tamanho,
            decoration: BoxDecoration(
              color: TatuColors.bg,
              borderRadius: BorderRadius.circular(_raio),
              border: Border.all(color: TatuColors.chevron),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(TablerIcons.file_text, size: 18),
                Text(
                  anexo.etiqueta,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: TatuColors.textSecondary,
                  ),
                ),
              ],
            ),
          );
    return SizedBox(
      width: tamanho,
      height: tamanho,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Semantics(
            label: anexo.foto ? 'Foto anexada' : 'Arquivo ${anexo.etiqueta}',
            excludeSemantics: true,
            child: corpo,
          ),
          if (onRemover != null)
            Positioned(
              right: -5,
              top: -5,
              child: Semantics(
                button: true,
                label: 'Excluir anexo',
                child: GestureDetector(
                  onTap: onRemover,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: TatuColors.action,
                      shape: BoxShape.circle,
                      border: Border.all(color: TatuColors.bg, width: 1.5),
                    ),
                    child: const Icon(
                      TablerIcons.x,
                      size: 11,
                      color: TatuColors.onAction,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// C89 · RN-139: o clipe da descrição abre "Escolher da galeria" (0) ou
/// "Arquivo (PDF, documento)" (1).
class FolhaAnexar extends StatelessWidget {
  const FolhaAnexar({super.key, required this.onEscolha});

  final ValueChanged<int> onEscolha;

  @override
  Widget build(BuildContext context) {
    Widget linha(int i, IconData icone, String texto) => InkWell(
      onTap: () => onEscolha(i),
      child: SizedBox(
        height: TatuMedidas.alturaLinha + 2,
        child: Row(
          children: [
            Icon(icone, size: 22),
            const SizedBox(width: 16),
            Expanded(child: Text(texto, style: const TextStyle(fontSize: 17))),
          ],
        ),
      ),
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          TatuMedidas.margemCadastro,
          8,
          TatuMedidas.margem,
          TatuMedidas.base + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AlcaFolha(),
            const SizedBox(height: 22),
            const Text('Anexar', style: TatuTexto.tituloFolha),
            const SizedBox(height: 14),
            linha(0, TablerIcons.photo, 'Escolher da galeria'),
            const Padding(
              padding: EdgeInsets.only(left: 38),
              child: Divider(height: 0.5, thickness: 0.5),
            ),
            linha(1, TablerIcons.file_text, 'Arquivo (PDF, documento)'),
          ],
        ),
      ),
    );
  }
}

/// P22 · RN-310: fotos e arquivos do pedido no Novo chamado. Até 3
/// miniaturas; com mais, as 2 primeiras e "+N". Um toque abre em tela
/// cheia (RN-139).
class MiniaturasPedido extends StatelessWidget {
  const MiniaturasPedido({super.key, required this.anexos});

  final List<AnexoPedido> anexos;

  static const _maximo = 3;

  @override
  Widget build(BuildContext context) {
    final mais = anexos.length > _maximo;
    final visiveis = mais ? anexos.take(_maximo - 1).toList() : anexos;
    return Row(
      children: [
        for (final (i, a) in visiveis.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          _Quadro(
            rotulo: a.foto ? 'Ver foto ${i + 1}' : 'Ver arquivo ${a.etiqueta}',
            onTap: () => verAnexos(context, anexos, i),
            child: _conteudo(a),
          ),
        ],
        if (mais) ...[
          const SizedBox(width: 8),
          _Quadro(
            rotulo: 'Ver mais ${anexos.length - visiveis.length} anexos',
            cor: TatuColors.maisAnexos,
            onTap: () => verAnexos(context, anexos, visiveis.length),
            child: Text(
              '+${anexos.length - visiveis.length}',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: TatuColors.onAction,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _conteudo(AnexoPedido a) {
    if (a.foto && a.imagem != null) {
      return Image.memory(
        a.imagem!,
        width: TatuMedidas.miniaturaChamado,
        height: TatuMedidas.miniaturaChamado,
        fit: BoxFit.cover,
        gaplessPlayback: true,
      );
    }
    if (a.foto) {
      return const SizedBox(
        width: TatuMedidas.miniaturaChamado,
        height: TatuMedidas.miniaturaChamado,
        child: EsqueletoPreencher(),
      );
    }
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(TablerIcons.file_text, size: 24),
        const SizedBox(height: 2),
        Text(a.etiqueta, style: TatuTexto.nota),
      ],
    );
  }
}

class _Quadro extends StatelessWidget {
  const _Quadro({
    required this.rotulo,
    required this.onTap,
    required this.child,
    this.cor = TatuColors.circle,
  });

  final String rotulo;
  final VoidCallback onTap;
  final Widget child;
  final Color cor;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: rotulo,
    excludeSemantics: true,
    child: Material(
      color: cor,
      borderRadius: BorderRadius.circular(TatuMedidas.raioCaixa),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox.square(
          dimension: TatuMedidas.miniaturaChamado,
          child: Center(child: child),
        ),
      ),
    ),
  );
}

/// RN-139/RN-310: anexos do pedido em tela cheia, deslizando entre eles.
Future<void> verAnexos(
  BuildContext context,
  List<AnexoPedido> anexos,
  int inicial,
) => Navigator.of(context).push(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => VerAnexosPage(anexos: anexos, inicial: inicial),
  ),
);

class VerAnexosPage extends StatefulWidget {
  const VerAnexosPage({super.key, required this.anexos, this.inicial = 0});

  final List<AnexoPedido> anexos;
  final int inicial;

  @override
  State<VerAnexosPage> createState() => _VerAnexosPageState();
}

class _VerAnexosPageState extends State<VerAnexosPage> {
  late int _atual = widget.inicial;
  late final _paginas = PageController(initialPage: widget.inicial);

  @override
  void dispose() {
    _paginas.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: TatuColors.action,
    body: SafeArea(
      child: Stack(
        children: [
          PageView(
            controller: _paginas,
            onPageChanged: (i) => setState(() => _atual = i),
            children: [
              for (final a in widget.anexos)
                Center(
                  child: a.foto && a.imagem != null
                      ? InteractiveViewer(child: Image.memory(a.imagem!))
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              a.foto
                                  ? TablerIcons.photo
                                  : TablerIcons.file_text,
                              size: 64,
                              color: TatuColors.onAction,
                            ),
                            const SizedBox(height: TatuMedidas.entreItens),
                            Text(
                              a.nome,
                              style: const TextStyle(
                                fontSize: 15,
                                color: TatuColors.onAction,
                              ),
                            ),
                            // #288: abre no leitor de PDF do aparelho.
                            if (a.caminho case final c?) ...[
                              const SizedBox(height: TatuMedidas.entreSecoes),
                              TextButton(
                                onPressed: () =>
                                    abrirDocumento(context, 'pedidos', c),
                                child: const Text(
                                  'Abrir documento',
                                  style: TextStyle(
                                    fontSize: 17,
                                    color: TatuColors.onAction,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                ),
            ],
          ),
          Positioned(
            left: TatuMedidas.margem,
            right: TatuMedidas.margem,
            top: TatuMedidas.topo,
            child: Row(
              children: [
                Semantics(
                  button: true,
                  label: 'Fechar',
                  excludeSemantics: true,
                  child: IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    style: IconButton.styleFrom(
                      backgroundColor: TatuColors.ligacaoBotao,
                    ),
                    icon: const Icon(TablerIcons.x, color: TatuColors.onAction),
                  ),
                ),
                const Spacer(),
                if (widget.anexos.length > 1)
                  Text(
                    '${_atual + 1} de ${widget.anexos.length}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: TatuColors.onAction,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
