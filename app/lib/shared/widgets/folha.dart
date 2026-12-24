import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_theme.dart';
import '../../core/theme/tatu_texto.dart';
import 'lista_agrupada.dart';
import 'nota_icone.dart';

/// Alça cinza no topo das folhas. Issue #161: arrastar a alça leva a
/// folha junto com o dedo e, soltando embaixo, fecha — mesmo quando ela
/// fica dentro de uma lista que rola (a lista não "rouba" o arraste).
class AlcaFolha extends StatefulWidget {
  const AlcaFolha({super.key});

  /// Quanto além do desenho (5 px) o dedo ainda pega a alça.
  static const areaExtra = 16.0;

  @override
  State<AlcaFolha> createState() => _AlcaFolhaState();
}

class _AlcaFolhaState extends State<AlcaFolha> {
  late final _arraste = VerticalDragGestureRecognizer(debugOwner: this)
    ..onStart = _comecou
    ..onUpdate = _moveu
    ..onEnd = _soltou;

  /// A folha em volta (nulo fora de uma folha ou se ela não fecha
  /// arrastando). Faz o mesmo que o arraste do próprio Flutter.
  BottomSheet? get _folha {
    final f = context.findAncestorWidgetOfExactType<BottomSheet>();
    if (f == null || !f.enableDrag || f.animationController == null) {
      return null;
    }
    return f;
  }

  double get _alturaFolha =>
      context
          .findAncestorStateOfType<State<BottomSheet>>()
          ?.context
          .size
          ?.height ??
      MediaQuery.sizeOf(context).height;

  bool _fechando(BottomSheet f) =>
      f.animationController!.status == AnimationStatus.reverse;

  void _comecou(DragStartDetails d) {
    final f = _folha;
    // Faz a folha seguir o dedo sem a curva da animação.
    if (f != null && !_fechando(f)) f.onDragStart?.call(d);
  }

  void _moveu(DragUpdateDetails d) {
    final f = _folha;
    if (f == null || _fechando(f)) return;
    f.animationController!.value -= (d.primaryDelta ?? 0) / _alturaFolha;
  }

  void _soltou(DragEndDetails d) {
    final f = _folha;
    if (f == null || _fechando(f)) return;
    final a = f.animationController!;
    final v = d.velocity.pixelsPerSecond.dy;
    var fecha = false;
    if (v > 700) {
      if (a.value > 0) a.fling(velocity: -v / _alturaFolha);
      fecha = true;
    } else if (a.value < 0.5) {
      if (a.value > 0) a.fling(velocity: -1);
      fecha = true;
    } else {
      a.forward();
    }
    f.onDragEnd?.call(d, isClosing: fecha);
    if (fecha) f.onClosing();
  }

  @override
  void dispose() {
    _arraste.dispose();
    super.dispose();
  }

  // A área maior fica por fora: qualquer caixa em volta dela limitaria o
  // toque ao desenho de 5 px.
  @override
  Widget build(BuildContext context) => _AreaDaAlca(
    extra: AlcaFolha.areaExtra,
    aoTocar: _arraste.addPointer,
    child: Semantics(
      label: 'Arrastar para fechar',
      child: Center(
        child: Container(
          width: 36,
          height: 5,
          decoration: BoxDecoration(
            color: TatuColors.fillStrong,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ),
    ),
  );
}

/// Issue #161: folha cujo conteúdo rola. A alça fica fixa no topo, fora da
/// lista, para o dedo nela sempre arrastar a folha (e não rolar a lista).
/// [padding] é o da lista; o topo dele vai acima da alça e [espacoAlca]
/// fica entre a alça e o conteúdo.
class FolhaComLista extends StatelessWidget {
  const FolhaComLista({
    super.key,
    required this.padding,
    required this.children,
    this.espacoAlca = TatuMedidas.entreSecoes,
  });

  final EdgeInsets padding;
  final double espacoAlca;
  final List<Widget> children;

  /// Altura do desenho da alça.
  static const _alca = 5.0;

  // A alça vem por último na pilha: o toque é dela antes de ser da lista,
  // também logo abaixo do desenho.
  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        top: padding.top + _alca,
        child: ListView(
          padding: padding.copyWith(top: espacoAlca),
          children: children,
        ),
      ),
      Positioned(top: padding.top, left: 0, right: 0, child: const AlcaFolha()),
    ],
  );
}

/// Pega o toque num retângulo maior que o desenho, sem mudar o espaço que
/// a alça ocupa na tela.
class _AreaDaAlca extends SingleChildRenderObjectWidget {
  const _AreaDaAlca({required this.extra, required this.aoTocar, super.child});

  final double extra;
  final void Function(PointerDownEvent) aoTocar;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderAreaDaAlca(extra, aoTocar);

  @override
  void updateRenderObject(BuildContext context, _RenderAreaDaAlca r) => r
    ..extra = extra
    ..aoTocar = aoTocar;
}

class _RenderAreaDaAlca extends RenderProxyBox {
  _RenderAreaDaAlca(this.extra, this.aoTocar);

  double extra;
  void Function(PointerDownEvent) aoTocar;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!(Offset.zero & size).inflate(extra).contains(position)) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }

  @override
  void handleEvent(PointerEvent event, HitTestEntry entry) {
    if (event is PointerDownEvent) aoTocar(event);
  }
}

/// Abre uma folha (bottom sheet) com o visual padrão do Tatu.
Future<T?> mostrarFolha<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  double? alturaRelativa,
  Color fundo = TatuColors.bg,
  bool fechavel = true,
  bool? tocarForaFecha,
}) {
  return showModalBottomSheet<T>(
    context: context,
    // [fechavel] falso: só fecha pelos botões (sem arrastar nem tocar fora).
    // [tocarForaFecha] falso: arrastando fecha, tocando fora não.
    isDismissible: tocarForaFecha ?? fechavel,
    enableDrag: fechavel,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: fundo,
    barrierColor: TatuColors.scrim,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(TatuMedidas.raioFolha),
      ),
    ),
    builder: (ctx) {
      final folha = alturaRelativa == null
          ? builder(ctx)
          : FractionallySizedBox(
              heightFactor: alturaRelativa,
              child: builder(ctx),
            );
      return fechavel ? folha : PopScope(canPop: false, child: folha);
    },
  );
}

/// Folha de confirmação: ícone opcional, título, texto e dois botões.
/// Devolve `true` se a pessoa escolheu [confirmar].
/// - [perigo]: o botão de confirmar fica vermelho claro (ex.: remover).
/// - [destacarCancelar]: a opção segura vira o botão principal (preto) e a
///   de confirmar fica embaixo, cinza (ex.: "Manter ligado" / "Desligar").
/// - [icone]: círculo no topo; [iconeAviso] usa o laranja de atenção.
Future<bool> confirmar(
  BuildContext context, {
  required String titulo,
  required String texto,
  required String confirmar,
  String? cancelar = 'Cancelar',
  bool perigo = false,
  bool destacarCancelar = false,
  IconData? icone,
  bool iconeAviso = true,
  bool esquerda = false,
  String? nota,
  String? aviso,
}) async =>
    await perguntar(
      context,
      titulo: titulo,
      texto: texto,
      confirmar: confirmar,
      cancelar: cancelar,
      perigo: perigo,
      destacarCancelar: destacarCancelar,
      icone: icone,
      iconeAviso: iconeAviso,
      esquerda: esquerda,
      nota: nota,
      aviso: aviso,
    ) ??
    false;

/// Folha só de aviso, com um botão ("Entendi").
Future<void> avisar(
  BuildContext context, {
  required String titulo,
  required String texto,
  String botao = 'Entendi',
  IconData? icone,
}) => confirmar(
  context,
  titulo: titulo,
  texto: texto,
  confirmar: botao,
  cancelar: null,
  icone: icone,
);

/// Como [confirmar], mas devolve `null` se a pessoa fechar a folha sem
/// escolher (para quando "cancelar" também é uma ação, ex.: "Ver pedido").
/// [esquerda] alinha ícone e textos à esquerda; [nota] é uma linha pequena
/// abaixo do texto (ex.: "Você cadastra quando quiser, em Perfil.").
Future<bool?> perguntar(
  BuildContext context, {
  required String titulo,
  required String texto,
  required String confirmar,
  String? cancelar = 'Cancelar',
  bool perigo = false,
  bool destacarCancelar = false,
  IconData? icone,
  bool iconeAviso = true,
  bool esquerda = false,
  String? nota,
  String? aviso,
  String? voltar,
}) async {
  final alinhar = esquerda ? TextAlign.left : TextAlign.center;
  return mostrarFolha<bool>(
    context,
    builder: (ctx) {
      final botaoConfirmar = FilledButton(
        style: perigo
            ? tatuBotaoPerigo()
            : destacarCancelar
            ? tatuBotaoSecundario()
            : null,
        onPressed: () => Navigator.of(ctx).pop(true),
        child: Text(confirmar),
      );
      final botaoCancelar = FilledButton(
        style: destacarCancelar ? null : tatuBotaoSecundario(),
        onPressed: () => Navigator.of(ctx).pop(false),
        child: Text(cancelar ?? ''),
      );
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            TatuMedidas.margem,
            10,
            TatuMedidas.margem,
            TatuMedidas.base,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AlcaFolha(),
              const SizedBox(height: 26),
              if (icone != null) ...[
                Align(
                  alignment: esquerda ? Alignment.centerLeft : Alignment.center,
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: iconeAviso
                          ? TatuColors.warningSoft
                          : TatuColors.fill,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      icone,
                      size: 26,
                      color: iconeAviso
                          ? TatuColors.warningTexto
                          : TatuColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Text(titulo, textAlign: alinhar, style: TatuTexto.tituloFolha),
              const SizedBox(height: 8),
              Text(texto, textAlign: alinhar, style: TatuTexto.corpo),
              if (nota != null) ...[
                const SizedBox(height: 10),
                Text(nota, textAlign: alinhar, style: TatuTexto.nota),
              ],
              const SizedBox(height: TatuMedidas.entreSecoes),
              if (aviso != null) ...[
                CaixaAviso(aviso),
                const SizedBox(height: TatuMedidas.entreItens + 4),
              ],
              if (cancelar == null)
                botaoConfirmar
              else ...[
                if (destacarCancelar) botaoCancelar else botaoConfirmar,
                const SizedBox(height: 10),
                if (destacarCancelar) botaoConfirmar else botaoCancelar,
              ],
              // Terceira saída, em texto: fecha sem escolher (devolve null).
              if (voltar != null) ...[
                const SizedBox(height: 4),
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  style: TextButton.styleFrom(
                    foregroundColor: TatuColors.textSecondary,
                    textStyle: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: Text(voltar),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

/// Folha com uma lista de opções (ícone + texto) e "Cancelar".
class FolhaOpcoes extends StatelessWidget {
  const FolhaOpcoes({super.key, required this.itens, this.fechar = 'Cancelar'});

  final List<ItemLista> itens;

  /// Botão cinza embaixo ("Cancelar" ou "Fechar").
  final String fechar;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          TatuMedidas.margem,
          10,
          TatuMedidas.margem,
          TatuMedidas.base,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AlcaFolha(),
            const SizedBox(height: TatuMedidas.entreSecoes),
            GrupoLista(fundo: TatuColors.fill, itens: itens),
            const SizedBox(height: TatuMedidas.entreSecoes),
            FilledButton(
              style: tatuBotaoSecundario(),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(fechar),
            ),
          ],
        ),
      ),
    );
  }
}
