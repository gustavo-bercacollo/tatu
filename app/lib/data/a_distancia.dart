import 'package:flutter/foundation.dart';

import 'exemplos.dart';
import 'foto_perfil.dart';
import 'login.dart';

/// RN-316 e RN-317: quem está online à distância agora, de todo o Brasil
/// (RN-93: sem raio nem endereço). Vem do servidor (`a_distancia_agora`),
/// sempre real; sem resposta, tudo zero (nunca número inventado). Os
/// exemplos (mesmo formato do servidor) só valem nos testes e capturas.

/// Um profissional como aparece na Home à distância (RN-317): primeiro
/// nome, iniciais, nota e serviços feitos (no lugar da distância).
@immutable
class ProfissionalOnline {
  const ProfissionalOnline({
    required this.nome,
    required this.iniciais,
    this.nota,
    this.servicos = 0,
    this.foto,
  });

  factory ProfissionalOnline.doServidor(Map j) => ProfissionalOnline(
    nome: '${j['nome'] ?? ''}',
    iniciais: '${j['iniciais'] ?? ''}',
    nota: (j['nota'] as num?)?.toDouble(),
    servicos: (j['servicos'] as num?)?.toInt() ?? 0,
    foto: FotoPerfil.de(j['foto']),
  );

  final String nome;
  final String iniciais;

  /// RN-316/RN-317: foto ou avatar (do servidor); nula = as iniciais.
  final FotoPerfil? foto;

  /// Nula = ainda sem avaliação que conta na nota.
  final double? nota;
  final int servicos;
}

class ADistanciaRepo extends ChangeNotifier {
  /// Ligado pelo app de verdade (`app_real.dart`); nos testes fica
  /// desligado e nada vai ao servidor.
  static bool doServidor = false;

  Map<String, dynamic>? _geral;
  final _escolhidas = <String, Map<String, dynamic>>{};

  /// RN-355 (2): o servidor ainda não respondeu: a Home mostra o esqueleto,
  /// nunca "ninguém online".
  bool get esperando => doServidor && _dados == null;

  Map<String, dynamic>? get _dados =>
      _geral ?? (Exemplos.ligados ? _exemplo : null);

  Map<String, dynamic>? _escolhida(String profissao) =>
      _escolhidas[profissao] ??
      (Exemplos.ligados ? _exemploEscolhida(profissao) : null);

  static int _numero(Object? v) => v is num ? v.toInt() : 0;

  Map<String, dynamic>? _profissao(String p) =>
      (_dados?['profissoes'] as Map?)?[p] as Map<String, dynamic>?;

  /// RN-316: "[N] profissionais online".
  int get totalOnline => _numero(_dados?['total_online']);

  /// RN-316: "[N] profissionais atendem à distância".
  int get totalAtendem => _numero(_dados?['total_atendem']);

  /// "respondem em ~X min"; nulo = sem pedidos para medir (não mostra).
  int? get minutos => (_dados?['minutos'] as num?)?.toInt();

  /// Iniciais de alguns online (RN-316).
  List<ProfissionalOnline> get fotos => [
    for (final j in (_dados?['fotos'] as List?) ?? const [])
      ProfissionalOnline.doServidor(j as Map),
  ];

  /// Quantos online de cada profissão, da que tem mais.
  List<(String, int)> get _comOnline {
    final p = (_dados?['profissoes'] as Map?) ?? const {};
    return [
      for (final MapEntry(:key, :value) in p.entries)
        if (_numero((value as Map)['online']) > 0)
          (key as String, _numero(value['online'])),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
  }

  /// "Designer 18 · Professor 12 · Programador 9" (RN-316).
  List<(String, int)> get resumo => _comOnline.take(3).toList();

  /// O "+N" do resumo: online das outras profissões.
  int get outros => _comOnline.skip(3).fold(0, (s, e) => s + e.$2);

  /// RN-317: quantos do [profissao] estão online / atendem à distância.
  int online(String profissao) => _numero(_profissao(profissao)?['online']);
  int atendem(String profissao) => _numero(_profissao(profissao)?['atendem']);

  /// "respondem em ~X min" da profissão; nulo = sem medida.
  int? minutosDe(String profissao) =>
      (_escolhida(profissao)?['minutos'] as num?)?.toInt();

  /// Até 3 online, os mais bem avaliados primeiro (RN-317, RN-94).
  List<ProfissionalOnline> destaques(String profissao) => [
    for (final j in (_escolhida(profissao)?['destaques'] as List?) ?? const [])
      ProfissionalOnline.doServidor(j as Map),
  ];

  /// Ninguém online: iniciais de alguns que atendem (RN-317).
  List<ProfissionalOnline> nomes(String profissao) => [
    for (final j in (_escolhida(profissao)?['nomes'] as List?) ?? const [])
      ProfissionalOnline.doServidor(j as Map),
  ];

  /// Lê o resumo geral (sem conta também, RN-271). Sem conexão, mantém o
  /// que tinha.
  Future<void> carregar() async {
    if (!doServidor) return;
    try {
      final j = await login.chamarPublica('a_distancia_agora');
      if (j is Map) receber(Map<String, dynamic>.from(j));
    } on ErroLogin {
      // Sem conexão: continua com o último resultado.
    }
  }

  /// Lê a profissão escolhida (RN-317): contagens e os destaques.
  Future<void> carregarProfissao(String profissao) async {
    if (!doServidor) return;
    try {
      final j = await login.chamarPublica('a_distancia_agora', {
        'p_profissao': profissao,
      });
      if (j is Map) receber(Map<String, dynamic>.from(j), profissao: profissao);
    } on ErroLogin {
      // Sem conexão: continua com o último resultado.
    }
  }

  /// A resposta do servidor (também usada nos testes para cada estado).
  void receber(Map<String, dynamic> j, {String? profissao}) {
    _geral = j;
    if (profissao != null && j['escolhida'] is Map) {
      _escolhidas[profissao] = Map<String, dynamic>.from(j['escolhida'] as Map);
    }
    notifyListeners();
  }

  void restaurar() {
    _geral = null;
    _escolhidas.clear();
  }

  // Exemplos (telas 30 e 32), no formato do servidor.
  static const _exemplo = <String, dynamic>{
    'total_online': 54,
    'total_atendem': 210,
    'minutos': 10,
    'fotos': [
      {'nome': 'Camila', 'iniciais': 'CM'},
      {'nome': 'Diego', 'iniciais': 'DR'},
      {'nome': 'Bruna', 'iniciais': 'BT'},
      {'nome': 'Fábio', 'iniciais': 'FA'},
      {'nome': 'Gabriel', 'iniciais': 'GL'},
    ],
    'profissoes': {
      'Designer gráfico': {'online': 18, 'atendem': 43},
      'Professor particular': {'online': 12, 'atendem': 50},
      'Programador': {'online': 9, 'atendem': 38},
      'Editor de vídeo': {'online': 6, 'atendem': 20},
      'Advogado': {'online': 5, 'atendem': 30},
      'Tradutor': {'online': 4, 'atendem': 29},
    },
  };

  static Map<String, dynamic> _exemploEscolhida(String profissao) => {
    'minutos': 10,
    'destaques': const [
      {'nome': 'Camila', 'iniciais': 'CM', 'nota': 4.9, 'servicos': 86},
      {'nome': 'Diego', 'iniciais': 'DR', 'nota': 4.8, 'servicos': 140},
      {'nome': 'Bruna', 'iniciais': 'BT', 'nota': 5.0, 'servicos': 37},
    ],
    'nomes': const [
      {'nome': 'Camila', 'iniciais': 'CM'},
      {'nome': 'Diego', 'iniciais': 'DR'},
      {'nome': 'Bruna', 'iniciais': 'BT'},
    ],
  };
}

final aDistancia = ADistanciaRepo();
