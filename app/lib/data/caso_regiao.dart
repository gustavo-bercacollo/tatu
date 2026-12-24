import 'profissional.dart';
import 'regiao.dart';

/// RN-276: como está a região para uma profissão, da melhor situação para
/// a última. O caso "ganhos" (valor por mês) é da #405 e ainda não existe.
enum CasoRegiao {
  /// O servidor confirmou que ninguém atende ali.
  concorrenciaZero,

  /// Todo o resto, também sem localização ou sem resposta do servidor.
  pertoDeCasa,

  /// A profissão só atende à distância no catálogo.
  distancia;

  static CasoRegiao de(String profissao) {
    if (modoUnico(profissao) == ModoAtendimento.distancia) return distancia;
    return regiao.ninguemAtende(profissao) ? concorrenciaZero : pertoDeCasa;
  }
}

/// As profissões de cada caso, na ordem do enum; dentro do caso, na ordem
/// em que foram escolhidas.
List<(CasoRegiao, List<String>)> casosDaRegiao(List<String> profissoes) {
  final de = {for (final p in profissoes) p: CasoRegiao.de(p)};
  return [
    for (final c in CasoRegiao.values)
      if (de.containsValue(c))
        (
          c,
          [
            for (final p in profissoes)
              if (de[p] == c) p,
          ],
        ),
  ];
}
