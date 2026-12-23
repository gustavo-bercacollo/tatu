import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import '../../data/anexos.dart';
import '../../data/meus_retornos.dart' show FotoIndo;
import '../../data/retorno.dart' show RegrasRetorno;
import '../../data/retorno_v98.dart';
import 'cartao_retorno.dart' show baixarFotoDoRetorno;
import 'miniatura_anexo.dart';

/// RN-265: as fotos de agora que a pessoa mandou enquanto o Tatu decide
/// (telas 35a a 35d e 33a). Foto enviada não se apaga: é prova.
class FotosDeAgora extends StatelessWidget {
  const FotosDeAgora({
    super.key,
    required this.enviadas,
    this.indo = const [],
    this.onCamera,
    this.onTentar,
  });

  final List<FotoRetorno> enviadas;

  /// Ainda indo para o servidor, ou que não foram.
  final List<FotoIndo> indo;
  final VoidCallback? onCamera;
  final ValueChanged<FotoIndo>? onTentar;

  static const _max = RegrasRetorno.maxFotosAgora;

  Future<void> _abrir(BuildContext context, int i) async {
    final fotos = await Future.wait([
      for (final f in enviadas)
        if (f.caminho case final c?)
          baixarFotoDoRetorno(c)
        else
          Future<Uint8List?>.value(),
    ]);
    if (!context.mounted) return;
    await verAnexos(context, [
      for (final b in fotos) AnexoPedido('foto.jpg', imagem: b),
    ], i);
  }

  @override
  Widget build(BuildContext context) {
    final falhou = indo.any((f) => f.falhou);
    final n = enviadas.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: TatuMedidas.vaoMiniaturas,
          runSpacing: TatuMedidas.vaoMiniaturas,
          children: [
            for (final (i, f) in enviadas.indexed)
              _Toque(
                rotulo: 'Ver foto ${i + 1}',
                onTap: () => _abrir(context, i),
                child: f.caminho == null
                    ? const MiniaturaAnexo(anexo: AnexoPedido('foto.jpg'))
                    : FutureBuilder<Uint8List?>(
                        future: baixarFotoDoRetorno(f.caminho!),
                        builder: (_, s) => MiniaturaAnexo(
                          anexo: AnexoPedido('foto.jpg', imagem: s.data),
                        ),
                      ),
              ),
            for (final f in indo)
              _Toque(
                key: ObjectKey(f),
                rotulo: f.falhou ? 'Tentar enviar a foto de novo' : 'Enviando',
                onTap: f.falhou && onTentar != null ? () => onTentar!(f) : null,
                child: _Indo(foto: f),
              ),
            // Uma por vez: o quadradinho volta quando a foto chega.
            if (indo.isEmpty && n < _max && onCamera != null)
              _Toque(
                rotulo: 'Mandar foto de agora',
                onTap: onCamera,
                child: Container(
                  width: MiniaturaAnexo.tamanho,
                  height: MiniaturaAnexo.tamanho,
                  decoration: BoxDecoration(
                    color: TatuColors.celula,
                    borderRadius: BorderRadius.circular(MiniaturaAnexo.raio),
                  ),
                  child: const Icon(TablerIcons.camera, size: 20),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          child: Text(
            falhou
                ? 'Não enviou. Toque na foto para tentar de novo.'
                : indo.isNotEmpty
                ? 'Enviando…'
                : '$n de $_max fotos ${n == 1 ? 'enviada' : 'enviadas'}',
            style: falhou
                ? TatuTexto.legendaFoto.copyWith(color: TatuColors.dangerTexto)
                : TatuTexto.legendaFoto,
          ),
        ),
      ],
    );
  }
}

/// A foto clareada, com o carregando ou o "tentar de novo" por cima.
class _Indo extends StatelessWidget {
  const _Indo({required this.foto});

  final FotoIndo foto;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      MiniaturaAnexo(anexo: AnexoPedido('foto.jpg', imagem: foto.imagem)),
      Container(
        width: MiniaturaAnexo.tamanho,
        height: MiniaturaAnexo.tamanho,
        decoration: BoxDecoration(
          color: TatuColors.bg.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(MiniaturaAnexo.raio),
        ),
      ),
      if (foto.falhou)
        const Icon(TablerIcons.refresh, size: 20)
      else
        const SizedBox.square(
          dimension: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2.2,
            strokeCap: StrokeCap.round,
            color: TatuColors.action,
          ),
        ),
    ],
  );
}

class _Toque extends StatelessWidget {
  const _Toque({
    super.key,
    required this.rotulo,
    required this.onTap,
    required this.child,
  });

  final String rotulo;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    label: rotulo,
    onTap: onTap,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: child,
    ),
  );
}
