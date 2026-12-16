/// RN-19 e RN-356: etapas da busca no local e região do profissional.
/// Os números vêm da configuração do servidor (`configuracoes_publicas`);
/// sem internet, valem os das regras (2, 5, 10 e 20 km, 30 s cada).
abstract final class RaioBusca {
  /// Etapas da busca, da mais perto à mais longe (km). Também são as
  /// opções de região do profissional.
  static List<int> etapas = const [2, 5, 10, 20];

  /// Tempo de cada etapa.
  static Duration porEtapa = const Duration(seconds: 30);

  /// O maior raio (km): padrão da região.
  static int get maior => etapas.last;

  /// Tempo da busca até a última etapa.
  static Duration get duracao => porEtapa * etapas.length;

  /// RN-356: escolha fora das opções vai para a opção acima (3 → 5 km;
  /// 15 → 20 km); acima da maior, a maior.
  static int opcaoValida(int km) =>
      etapas.firstWhere((e) => e >= km, orElse: () => maior);

  static void aplicarDoServidor(Map<String, Object?> c) {
    final novas = <int>[];
    for (var n = 1; c['raio_etapa_${n}_km'] is num; n++) {
      final v = (c['raio_etapa_${n}_km'] as num).toInt();
      if (v > 0) novas.add(v);
    }
    if (novas.isNotEmpty) etapas = List.unmodifiable(novas..sort());
    final s = c['raio_etapa_segundos'];
    if (s is num && s > 0) porEtapa = Duration(seconds: s.toInt());
  }

  static void restaurar() {
    etapas = const [2, 5, 10, 20];
    porEtapa = const Duration(seconds: 30);
  }
}
