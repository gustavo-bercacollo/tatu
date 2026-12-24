/// #333 (RN-52): alerta silencioso no Painel do time.
class AlertaPainel {
  const AlertaPainel({
    required this.id,
    required this.nome,
    required this.modo,
    required this.criadoEm,
    this.celular,
    this.outroNome,
    this.outroCelular,
    this.profissao,
    this.endereco,
    this.encerradoEm,
    this.lat,
    this.lng,
    this.posicaoEm,
    this.saida = false,
  });

  factory AlertaPainel.deJson(Map<String, dynamic> j) => AlertaPainel(
    id: j['id'] as String,
    nome: j['nome'] as String? ?? 'Sem nome',
    modo: j['modo'] as String? ?? 'cliente',
    criadoEm: DateTime.parse(j['criado_em'] as String).toLocal(),
    celular: j['celular'] as String?,
    outroNome: j['outro_nome'] as String?,
    outroCelular: j['outro_celular'] as String?,
    profissao: j['profissao'] as String?,
    endereco: j['endereco'] as String?,
    encerradoEm: _data(j['encerrado_em']),
    lat: (j['latitude'] as num?)?.toDouble(),
    lng: (j['longitude'] as num?)?.toDouble(),
    posicaoEm: _data(j['posicao_em']),
    saida: j['tipo'] == 'saida',
  );

  static DateTime? _data(Object? v) =>
      v is String ? DateTime.tryParse(v)?.toLocal() : null;

  final String id, nome, modo;

  /// #334 (RN-55): usou "Sair agora"; não é alerta silencioso.
  final bool saida;
  final DateTime criadoEm;
  final String? celular, outroNome, outroCelular, profissao, endereco;

  /// A pessoa disse que está bem, ou o atendimento acabou no app.
  final DateTime? encerradoEm;
  final double? lat, lng;
  final DateTime? posicaoEm;

  /// O ponto no Google Maps (nulo sem posição).
  Uri? get mapa => lat == null || lng == null
      ? null
      : Uri.https('www.google.com', '/maps/search/', {
          'api': '1',
          'query': '$lat,$lng',
        });
}
