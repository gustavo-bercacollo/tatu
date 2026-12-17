import 'login.dart';

/// #225 (RN-331 a RN-334): o suporte de verdade. "Falar com uma pessoa"
/// abre um caso no servidor, que chega ao Painel do time; a resposta da
/// pessoa do Tatu volta pela mesma conversa. Nulo ([canalSuporte]) = sem
/// servidor (testes, demonstração): segue a conversa simulada.
class MensagemSuporte {
  const MensagemSuporte({
    required this.id,
    required this.de,
    required this.texto,
    this.autor,
  });

  factory MensagemSuporte.deJson(Map<String, Object?> j) => MensagemSuporte(
    id: (j['id'] as num?)?.toInt() ?? 0,
    de: j['de'] as String? ?? 'nota',
    texto: j['texto'] as String? ?? '',
    autor: j['autor'] as String?,
  );

  final int id;

  /// pessoa (quem pediu ajuda), time, assistente ou nota.
  final String de;
  final String texto;

  /// Primeiro nome de quem do Tatu respondeu.
  final String? autor;
}

class CasoSuporte {
  const CasoSuporte({
    required this.id,
    required this.encerrado,
    required this.mensagens,
  });

  factory CasoSuporte.deJson(Map<String, Object?> j) => CasoSuporte(
    id: j['id'] as String? ?? '',
    encerrado: j['situacao'] == 'encerrado',
    mensagens: lerMensagensSuporte(j['mensagens']),
  );

  final String id;
  final bool encerrado;
  final List<MensagemSuporte> mensagens;

  /// Quem do Tatu respondeu por último (nulo = ainda ninguém).
  String? get atendente {
    for (final m in mensagens.reversed) {
      if (m.de == 'time') return m.autor ?? 'Tatu';
    }
    return null;
  }
}

List<MensagemSuporte> lerMensagensSuporte(Object? lista) => [
  for (final m in (lista as List?) ?? const [])
    MensagemSuporte.deJson((m as Map).cast<String, Object?>()),
];

abstract class CanalSuporte {
  /// O caso aberto deste modo (para continuar a conversa), ou nulo.
  Future<CasoSuporte?> meuCaso(String modo);

  /// "Falar com uma pessoa": leva o que já foi conversado.
  Future<CasoSuporte> abrir({
    required String modo,
    required String assunto,
    String? pedido,
    required List<(String, String)> historico,
  });

  Future<CasoSuporte?> enviar(String caso, String texto);
  Future<CasoSuporte?> conversa(String caso);
}

CanalSuporte? canalSuporte;

Map<String, Object?> _mapa(Object? r) =>
    r is Map ? r.cast<String, Object?>() : const {};

class CanalSuporteSupabase implements CanalSuporte {
  CanalSuporteSupabase(this._login);

  final Login _login;

  @override
  Future<CasoSuporte?> meuCaso(String modo) async {
    final r = await _login.chamarFuncao('suporte_meu_caso', {'p_modo': modo});
    return r is Map ? CasoSuporte.deJson(_mapa(r)) : null;
  }

  @override
  Future<CasoSuporte> abrir({
    required String modo,
    required String assunto,
    String? pedido,
    required List<(String, String)> historico,
  }) async {
    final r = await _login.chamarFuncao('suporte_abrir', {
      'p_modo': modo,
      'p_assunto': assunto,
      'p_pedido': pedido,
      'p_historico': [
        for (final (de, texto) in historico) {'de': de, 'texto': texto},
      ],
    });
    return CasoSuporte.deJson(_mapa(r));
  }

  @override
  Future<CasoSuporte?> enviar(String caso, String texto) async {
    final r = await _login.chamarFuncao('suporte_enviar', {
      'p_caso': caso,
      'p_texto': texto,
    });
    return CasoSuporte(
      id: caso,
      encerrado: false,
      mensagens: lerMensagensSuporte(r),
    );
  }

  @override
  Future<CasoSuporte?> conversa(String caso) async {
    final r = _mapa(
      await _login.chamarFuncao('suporte_conversa', {'p_caso': caso}),
    );
    if (r.isEmpty) return null;
    return CasoSuporte.deJson({...r, 'id': caso});
  }
}
