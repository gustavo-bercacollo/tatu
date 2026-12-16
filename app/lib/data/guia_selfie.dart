import 'dart:ui';

/// #200: o que dizer enquanto a pessoa enquadra a selfie (mais perto, mais
/// longe, centralizar). Só a regra; quem acha o rosto na imagem é a câmera
/// (detecção de rosto no celular, nada sai do aparelho).
enum DicaSelfie {
  semRosto('Coloque o rosto dentro do oval'),
  variosRostos('Só você na foto'),
  maisPerto('Chegue mais perto'),
  maisLonge('Afaste um pouco o celular'),
  centralize('Centralize o rosto no oval'),
  olheDeFrente('Olhe de frente para a câmera'),
  ok('Perfeito. Fique parado e toque no botão');

  const DicaSelfie(this.texto);

  final String texto;
}

/// Medidas do enquadramento (fração da largura da imagem em pé).
abstract final class RegrasGuiaSelfie {
  /// Rosto menor que isso: longe demais.
  static const rostoMinimo = 0.38;

  /// Rosto maior que isso: perto demais (corta o queixo ou a testa).
  static const rostoMaximo = 0.72;

  /// Centro do rosto pode sair do centro até essa fração.
  static const foraDoCentro = 0.14;

  /// Cabeça virada mais que isso (graus): pede para olhar de frente.
  static const giroMaximo = 15.0;
}

/// [rostos]: caixas dos rostos na imagem em pé, de largura [largura] e
/// altura [altura]. [giro]: quanto a cabeça está virada (graus), se souber.
DicaSelfie dicaDoEnquadramento({
  required List<Rect> rostos,
  required double largura,
  required double altura,
  double? giro,
}) {
  if (rostos.isEmpty || largura <= 0 || altura <= 0) {
    return DicaSelfie.semRosto;
  }
  if (rostos.length > 1) return DicaSelfie.variosRostos;
  final r = rostos.single;
  final tamanho = r.width / largura;
  if (tamanho < RegrasGuiaSelfie.rostoMinimo) return DicaSelfie.maisPerto;
  if (tamanho > RegrasGuiaSelfie.rostoMaximo) return DicaSelfie.maisLonge;
  final dx = (r.center.dx / largura - 0.5).abs();
  final dy = (r.center.dy / altura - 0.5).abs();
  if (dx > RegrasGuiaSelfie.foraDoCentro ||
      dy > RegrasGuiaSelfie.foraDoCentro) {
    return DicaSelfie.centralize;
  }
  if (giro != null && giro.abs() > RegrasGuiaSelfie.giroMaximo) {
    return DicaSelfie.olheDeFrente;
  }
  return DicaSelfie.ok;
}
