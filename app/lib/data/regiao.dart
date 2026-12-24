import 'conexao.dart';
import 'exemplos.dart';
import 'foto_perfil.dart';
import 'login.dart';

import 'package:flutter/foundation.dart';

/// RN-272, RN-273, RN-275, RN-276 e RN-278: números da região. No app de
/// verdade vêm do servidor, sempre reais e agregados; aqui são exemplos.
/// Nunca há localização exata, descrição, endereço nem nome de cliente.

/// Um profissional ativo como o cliente sem cadastro vê (RN-273).
@immutable
class ProfissionalPerto {
  const ProfissionalPerto(
    this.nome,
    this.nota,
    this.km, {
    this.iniciais,
    this.servicos,
    this.minutos,
    this.foto,
  });

  /// RN-273: foto ou avatar (do servidor); nula = as iniciais.
  final FotoPerfil? foto;

  /// Nome completo (para as iniciais); a tela mostra só o primeiro.
  final String nome;

  /// Nula = ainda sem avaliação.
  final double? nota;

  /// Do servidor (nulas = tiradas do nome).
  final String? iniciais;

  /// RN-273: serviços feitos e minutos até chegar (card largo, 1 ativo).
  final int? servicos;
  final int? minutos;

  /// Distância arredondada.
  final double km;

  String get primeiroNome => nome.split(' ').first;
}

class RegiaoRepo extends ChangeNotifier {
  /// #249: lê de novo quem está perto (ligado em `app_real.dart`).
  void Function()? reler;

  // Fase real: sem servidor ainda, nenhum número nem nome inventado.
  String get bairro => Exemplos.ligados ? 'Botafogo' : '';
  int get totalAtivos =>
      ativosForcados ??
      (Exemplos.ligados ? 38 : _numero(_servidor?['total_ativos']));

  /// Fase 3: o que o servidor contou perto do endereço atual
  /// (`perto_de_mim`). Nulo = sem endereço com posição.
  Map<String, dynamic>? _servidor;

  static int _numero(Object? v) => v is num ? v.toInt() : 0;

  Map<String, dynamic>? _daProfissao(String servico) =>
      (_servidor?['profissoes'] as Map?)?[servico] as Map<String, dynamic>?;

  /// Fase 3: lê do servidor o que há perto do ponto (sem conta também,
  /// RN-271). Sem conexão, mantém o que tinha.
  Future<void> carregar(double lat, double lng) async {
    _confirmado = false;
    // Outro lugar: os números do anterior não valem para ele.
    if (_ponto != (lat, lng)) {
      _ponto = (lat, lng);
      _servidor = null;
    }
    final ponto = _ponto;
    if (_servidor == null && !_esperando) {
      _esperando = true;
      notifyListeners();
    }
    try {
      final j = await login.chamarPublica('perto_de_mim', {
        'p_lat': lat,
        'p_lng': lng,
      });
      if (j is! Map || ponto != _ponto) return;
      _servidor = Map<String, dynamic>.from(j);
      _confirmado = true;
      _esperando = false;
      notifyListeners();
    } on ErroLogin {
      // Sem conexão: continua com o último resultado; sem nenhum, segue
      // esperando (nunca "o Tatu não chegou aqui" sem o servidor dizer).
    }
  }

  (double, double)? _ponto;

  /// RN-313: há resposta do servidor para o lugar em uso.
  bool get respondeu =>
      _servidor != null ||
      Exemplos.ligados ||
      ativosForcados != null ||
      atendemForcados != null;

  /// RN-276: o servidor respondeu sobre o endereço de agora.
  bool _confirmado = false;

  /// RN-276: o servidor confirmou que ninguém do [servico] atende ali. Sem
  /// localização, sem internet ou sem resposta, falso.
  bool ninguemAtende(String servico) =>
      !conexao.semInternet &&
      (_confirmado || Exemplos.ligados || atendemForcados != null) &&
      atendem(servico) == 0;

  /// RN-355 (2): quem está perto vem só do servidor; até a 1ª resposta,
  /// o card mostra o esqueleto.
  bool get esperando =>
      _esperando && _servidor == null && ativosForcados == null;
  bool _esperando = false;

  /// Endereço sem posição (ou nenhum): nada contado.
  void semPosicao() {
    _confirmado = false;
    _ponto = null;
    if (_servidor == null && !_esperando) return;
    _esperando = false;
    _servidor = null;
    notifyListeners();
  }

  /// RN-313/RN-314 (testes e capturas): força quantos estão ativos e
  /// quantos atendem a região, em qualquer profissão. Nulo = os números
  /// normais.
  int? ativosForcados;
  int? atendemForcados;

  /// RN-313: quantos profissionais atendem a região (ativos ou não).
  int get atendemRegiao =>
      atendemForcados ??
      (Exemplos.ligados ? 42 : _numero(_servidor?['total_atendem']));

  /// RN-314: quantos do [servico] atendem a região (ativos ou não).
  int atendem(String servico) =>
      atendemForcados ??
      (Exemplos.ligados
          ? ativos(servico) + 4
          : _numero(_daProfissao(servico)?['atendem']));

  /// RN-314: nomes de alguns que atendem (para as iniciais). Do servidor
  /// só vêm números (RN-272).
  List<String> quemAtende(String servico) =>
      !Exemplos.ligados || atendem(servico) == 0
      ? const []
      : _fotos.take(3).toList();
  final minutos = 15;

  /// Profissionais cujas fotos aparecem no card (RN-272): nome e
  /// iniciais. Do servidor vêm o primeiro nome e as iniciais de até 5
  /// ativos no raio; nos exemplos, as iniciais saem do nome.
  List<(String, String?, FotoPerfil?)> get fotos => Exemplos.ligados
      ? [for (final n in _fotos) (n, null, null)]
      : [
          for (final f in (_servidor?['fotos'] as List?) ?? const [])
            if (f is Map)
              (
                '${f['nome'] ?? ''}',
                f['iniciais'] as String?,
                FotoPerfil.de(f['foto']),
              ),
        ];
  static const _fotos = [
    'Luiza Souza',
    'Rafael Lima',
    'Julia Costa',
    'Marcos Alves',
    'Pedro Dias',
  ];

  /// Quantos há de cada profissão, para o resumo do card.
  List<(String, int)> get resumo => Exemplos.ligados
      ? const [('Eletricista', 12), ('Encanador', 8), ('Diarista', 9)]
      : _comAtivosNoServidor.take(3).toList();
  int get outrasProfissoes =>
      Exemplos.ligados ? 9 : (_comAtivosNoServidor.length - 3).clamp(0, 999);

  /// Fase 3: profissões com gente ativa perto, da que tem mais.
  List<(String, int)> get _comAtivosNoServidor {
    final p = (_servidor?['profissoes'] as Map?) ?? const {};
    return [
      for (final MapEntry(:key, :value) in p.entries)
        if (_numero((value as Map)['ativos']) > 0)
          (key as String, _numero(value['ativos'])),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
  }

  /// "chegam em ~N min": o mais rápido entre os ativos perto.
  int get minutosAgora {
    if (Exemplos.ligados) return minutos;
    final p = (_servidor?['profissoes'] as Map?) ?? const {};
    final m = [
      for (final v in p.values)
        if ((v as Map)['minutos'] is num) (v['minutos'] as num).toInt(),
    ];
    return m.isEmpty ? minutos : m.reduce((a, b) => a < b ? a : b);
  }

  /// RN-273: exemplos com 1 e 2 ativos (card largo e dois lado a lado).
  static const _poucos = {'Serralheiro': 2, 'Impermeabilizador': 1};
  static const _contagem = {'Eletricista': 12, 'Encanador': 8, 'Diarista': 9};

  int ativos(String servico) =>
      ativosForcados ??
      (Exemplos.ligados
          ? _poucos[servico] ?? _contagem[servico] ?? 5
          : _numero(_daProfissao(servico)?['ativos']));

  /// RN-97: online à distância, em qualquer cidade.
  int ativosDistancia(String servico) =>
      ativosForcados ??
      (Exemplos.ligados
          ? ativos(servico)
          : _numero(_daProfissao(servico)?['distancia']));

  int minutosDe(String servico) => !Exemplos.ligados
      ? _numero(_daProfissao(servico)?['minutos'] ?? minutos)
      : servico == 'Encanador'
      ? 12
      : minutos;

  /// RN-273: até 3 ativos do [servico], do mais perto ao mais longe.
  List<ProfissionalPerto> perto(String servico) => !Exemplos.ligados
      ? [
          for (final f
              in (_daProfissao(servico)?['perto'] as List?) ?? const [])
            if (f is Map)
              ProfissionalPerto(
                '${f['nome'] ?? ''}',
                (f['nota'] as num?)?.toDouble(),
                (f['km'] as num?)?.toDouble() ?? 0,
                iniciais: f['iniciais'] as String?,
                servicos: (f['servicos'] as num?)?.toInt(),
                minutos: (f['minutos'] as num?)?.toInt(),
                foto: FotoPerfil.de(f['foto']),
              ),
        ]
      : const [
          ProfissionalPerto('Luiza Souza', 4.9, 1.2, servicos: 214, minutos: 8),
          ProfissionalPerto('Rafael Lima', 4.8, 2, servicos: 96, minutos: 10),
          ProfissionalPerto('Marcos Alves', 5, 2.4, servicos: 58, minutos: 11),
        ].take(ativos(servico)).toList();

  void restaurar() {
    ativosForcados = null;
    atendemForcados = null;
    _servidor = null;
    _ponto = null;
    _confirmado = false;
    _esperando = false;
  }
}

final regiao = RegiaoRepo();
