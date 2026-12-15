import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'esqueleto.dart';

import '../../core/theme/tatu_colors.dart';
import '../../data/foto_perfil.dart';
import 'avatar_usuario.dart' show AvatarImagem;

/// Iniciais de um nome (até duas), ex.: "Ana Martins" → "AM".
String iniciaisDe(String nome) => nome
    .trim()
    .split(RegExp(r'\s+'))
    .take(2)
    .map((p) => p.isEmpty ? '' : p[0].toUpperCase())
    .join();

/// Avatar redondo de outra pessoa: a foto dela ([foto], RN-05), o avatar
/// pronto que ela escolheu ou, sem nenhum, as iniciais em cinza. Enquanto
/// a foto baixa (ou se não der), ficam o avatar ou as iniciais.
class AvatarIniciais extends StatelessWidget {
  const AvatarIniciais({
    super.key,
    required this.nome,
    this.tamanho = 36,
    this.iniciais,
    this.foto,
  });

  final String nome;
  final double tamanho;

  /// Já prontas (do servidor, que manda só o primeiro nome, RN-317);
  /// nulo = tiradas do [nome].
  final String? iniciais;

  /// Foto ou avatar da pessoa (do servidor); nulo = só as iniciais.
  final FotoPerfil? foto;

  @override
  Widget build(BuildContext context) {
    final f = foto;
    final reserva = f?.avatarPronto == null
        ? _Iniciais(texto: iniciais ?? iniciaisDe(nome), tamanho: tamanho)
        : AvatarImagem(imagem: AssetImage(f!.avatarPronto!), tamanho: tamanho);
    final caminho = f?.caminho;
    if (caminho == null) return reserva;
    return _FotoBaixada(
      key: ValueKey(caminho),
      caminho: caminho,
      tamanho: tamanho,
      reserva: reserva,
    );
  }
}

class _Iniciais extends StatelessWidget {
  const _Iniciais({required this.texto, required this.tamanho});

  final String texto;
  final double tamanho;

  @override
  Widget build(BuildContext context) => Container(
    width: tamanho,
    height: tamanho,
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      color: TatuColors.circle,
      shape: BoxShape.circle,
    ),
    child: Text(
      texto,
      style: TextStyle(fontSize: tamanho * 0.34, fontWeight: FontWeight.w600),
    ),
  );
}

/// A foto do Storage; até chegar, a [reserva].
class _FotoBaixada extends StatefulWidget {
  const _FotoBaixada({
    super.key,
    required this.caminho,
    required this.tamanho,
    required this.reserva,
  });

  final String caminho;
  final double tamanho;
  final Widget reserva;

  @override
  State<_FotoBaixada> createState() => _FotoBaixadaState();
}

class _FotoBaixadaState extends State<_FotoBaixada> {
  late final Future<Uint8List?> _foto = baixarFotoDePerfil(widget.caminho);

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: _foto,
    builder: (context, s) {
      final bytes = s.data;
      // Issue #164: enquanto baixa, círculo cinza com brilho (não as
      // iniciais, que trocariam pela foto de repente).
      if (s.connectionState != ConnectionState.done) {
        return SizedBox(
          width: widget.tamanho,
          height: widget.tamanho,
          child: const EsqueletoPreencher(redondo: true),
        );
      }
      if (bytes == null) return widget.reserva;
      return AvatarImagem(imagem: MemoryImage(bytes), tamanho: widget.tamanho);
    },
  );
}
