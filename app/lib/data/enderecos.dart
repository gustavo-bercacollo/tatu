import 'package:flutter/foundation.dart';

import '../core/localizacao.dart';
import 'exemplos.dart';
import 'mapas.dart';

enum TipoEndereco {
  casa('Casa'),
  trabalho('Trabalho'),
  outro('Outro');

  const TipoEndereco(this.rotulo);
  final String rotulo;
}

@immutable
class Endereco {
  const Endereco({
    required this.id,
    required this.nome,
    required this.tipo,
    required this.rua,
    required this.bairro,
    this.complemento = '',
    this.lat,
    this.lng,
  });

  final String id;

  /// Fase 3: posição no mapa (para saber quem está perto). Nula nos
  /// endereços de exemplo.
  final double? lat;
  final double? lng;
  final String nome;
  final TipoEndereco tipo;

  /// Rua e número, ex.: Rua Bruno Lobo, 29.
  final String rua;
  final String bairro;
  final String complemento;

  Endereco copyWith({
    String? nome,
    TipoEndereco? tipo,
    String? rua,
    String? bairro,
    String? complemento,
  }) => Endereco(
    id: id,
    nome: nome ?? this.nome,
    tipo: tipo ?? this.tipo,
    rua: rua ?? this.rua,
    bairro: bairro ?? this.bairro,
    complemento: complemento ?? this.complemento,
    lat: lat,
    lng: lng,
  );
}

/// Resultado da busca de endereço.
@immutable
class ResultadoEndereco {
  const ResultadoEndereco(
    this.rua,
    this.bairro,
    this.cidade, {
    this.idMapa,
    this.lat,
    this.lng,
  });
  final String rua;
  final String bairro;
  final String cidade;

  /// Fase 3: id do lugar no serviço de mapas e a posição (nula até
  /// pedir os detalhes do lugar).
  final String? idMapa;
  final double? lat;
  final double? lng;
}

/// Endereços do cliente. Versão simulada (sem backend): dados em memória,
/// busca numa lista fixa e localização atual fixa.
class EnderecosRepo extends ChangeNotifier {
  EnderecosRepo() {
    restaurar();
  }

  late List<Endereco> _salvos;
  Endereco? _atual;

  /// Simula a permissão de localização do celular.
  bool localizacaoPermitida = true;

  List<Endereco> get salvos => List.unmodifiable(_salvos);

  /// Endereço em uso no pedido (mostrado no topo da Home). Nulo = a
  /// pessoa ainda não escolheu nenhum (app novo, sem exemplos).
  Endereco? get atual => _atual;

  static const localAtual = ResultadoEndereco(
    'Rua Bruno Lobo, 29',
    'Centro',
    'São Paulo',
  );

  /// Volta aos dados de exemplo (usado nos testes).
  void restaurar() {
    _salvos = const [
      Endereco(
        id: 'casa',
        nome: 'Casa',
        tipo: TipoEndereco.casa,
        rua: 'Rua Bruno Lobo, 29',
        bairro: 'Centro',
        complemento: 'Apto 4',
      ),
      Endereco(
        id: 'trabalho',
        nome: 'Trabalho',
        tipo: TipoEndereco.trabalho,
        rua: 'Av. Paulista, 1000',
        bairro: 'Bela Vista',
        complemento: '12º andar',
      ),
    ].toList();
    _atual = _salvos.first;
    localizacaoPermitida = true;
    notifyListeners();
  }

  /// Fase 3: pelo serviço de mapas (Google no app de verdade).
  Future<List<ResultadoEndereco>> buscar(String texto) => mapas.buscar(texto);

  void usar(Endereco e) {
    _atual = e;
    notifyListeners();
  }

  /// Usa a localização atual; `false` se a permissão estiver negada.
  /// Fase 3: no app de verdade, o GPS do aparelho e o endereço dele pelo
  /// serviço de mapas (sem endereço, "Localização atual").
  Future<bool> usarLocalizacao() async {
    if (!localizacaoPermitida) return false;
    if (!Exemplos.ligados) {
      final p = await pegarPosicao();
      if (p == null) return false;
      final r = await mapas.enderecoDe(p.lat, p.lng);
      _atual = Endereco(
        id: 'local',
        nome: 'Localização atual',
        tipo: TipoEndereco.outro,
        rua: r?.rua ?? 'Localização atual',
        bairro: r?.bairro ?? '',
        lat: p.lat,
        lng: p.lng,
      );
      notifyListeners();
      return true;
    }
    final salvo = _salvos.where((e) => e.rua == localAtual.rua);
    _atual = salvo.isNotEmpty
        ? salvo.first
        : Endereco(
            id: 'local',
            nome: 'Localização atual',
            tipo: TipoEndereco.outro,
            rua: localAtual.rua,
            bairro: localAtual.bairro,
          );
    notifyListeners();
    return true;
  }

  /// Salva um endereço novo. Casa e Trabalho substituem o anterior do mesmo tipo.
  Endereco salvarNovo({
    required ResultadoEndereco resultado,
    required String complemento,
    required TipoEndereco tipo,
  }) {
    final existente = tipo == TipoEndereco.outro
        ? null
        : _salvos.where((e) => e.tipo == tipo).firstOrNull;
    final novo = Endereco(
      id: existente?.id ?? 'end-${DateTime.now().microsecondsSinceEpoch}',
      nome: tipo.rotulo,
      tipo: tipo,
      rua: resultado.rua,
      bairro: resultado.bairro,
      complemento: complemento.trim(),
      lat: resultado.lat,
      lng: resultado.lng,
    );
    if (existente != null) {
      _salvos[_salvos.indexOf(existente)] = novo;
    } else {
      _salvos.add(novo);
    }
    _atual = novo;
    notifyListeners();
    return novo;
  }

  void atualizar(Endereco e) {
    final i = _salvos.indexWhere((x) => x.id == e.id);
    if (i < 0) return;
    _salvos[i] = e;
    if (_atual?.id == e.id) _atual = e;
    notifyListeners();
  }

  /// Fase real: sem nenhum endereço até a pessoa escolher.
  void limpar() {
    _salvos = [];
    _atual = null;
    notifyListeners();
  }

  void excluir(String id) {
    _salvos.removeWhere((e) => e.id == id);
    // Excluiu o endereço em uso: passa a usar o primeiro que sobrou.
    if (_atual?.id == id) _atual = _salvos.firstOrNull;
    notifyListeners();
  }
}

/// Instância única usada pelo app enquanto não há backend.
final enderecos = EnderecosRepo();
