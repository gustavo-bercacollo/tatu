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
    this.cidade = '',
    this.lat,
    this.lng,
  });

  /// Do servidor (`meus_enderecos`); campo estranho = nulo.
  static Endereco? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'], rua = j['rua'];
    if (id is! String || rua is! String) return null;
    String txt(String k) => j[k] is String ? j[k] as String : '';
    double? num_(String k) => j[k] is num ? (j[k] as num).toDouble() : null;
    return Endereco(
      id: id,
      nome: txt('nome'),
      tipo:
          TipoEndereco.values.where((t) => t.name == j['tipo']).firstOrNull ??
          TipoEndereco.outro,
      rua: rua,
      bairro: txt('bairro'),
      complemento: txt('complemento'),
      cidade: txt('cidade'),
      lat: num_('lat'),
      lng: num_('lng'),
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'nome': nome,
    'tipo': tipo.name,
    'rua': rua,
    'bairro': bairro,
    'complemento': complemento,
    'cidade': cidade,
    'lat': lat,
    'lng': lng,
  };

  final String id;

  /// RN-274: "Vila Mariana · São Paulo" embaixo da rua.
  final String cidade;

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
    cidade: cidade,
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

/// Endereços do cliente. Nos testes, dados em memória, busca numa lista
/// fixa e localização atual fixa. No app de verdade, salvos e o em uso
/// vão para a conta no servidor (`enderecos_servidor.dart`).
class EnderecosRepo extends ChangeNotifier {
  EnderecosRepo() {
    restaurar();
  }

  /// Avisos ao servidor (nulos nos testes): salvou/editou, excluiu e
  /// trocou o endereço em uso.
  static void Function(Endereco e)? aoSalvar;
  static void Function(String id)? aoExcluir;
  static void Function(Endereco? e)? aoUsar;

  /// Troca o endereço em uso e avisa o servidor.
  void _usar(Endereco? e) {
    _automatico = false;
    _atual = e;
    aoUsar?.call(e);
  }

  /// Ao entrar ou abrir o app: o que a conta tem no servidor.
  void doServidor(List<Endereco> salvos, Endereco? atual) {
    _salvos = [...salvos];
    // #407: o lugar lido sozinho cede para os endereços da conta.
    if (_automatico && (atual != null || _salvos.isNotEmpty)) {
      _automatico = false;
      _atual = null;
    }
    _atual = atual ?? _atual ?? _salvos.firstOrNull;
    notifyListeners();
  }

  late List<Endereco> _salvos;
  Endereco? _atual;

  /// Simula a permissão de localização do celular.
  bool localizacaoPermitida = true;

  List<Endereco> get salvos => List.unmodifiable(_salvos);

  /// Endereço em uso no pedido (mostrado no topo da Home). Nulo = a
  /// pessoa ainda não escolheu nenhum (app novo, sem exemplos).
  Endereco? get atual => _atual;

  /// #407: o endereço em uso foi lido sozinho pela Home (ninguém escolheu):
  /// não vai para a conta nem fica guardado; a próxima abertura lê de novo.
  bool _automatico = false;
  Endereco? get escolhido => _automatico ? null : _atual;

  /// #407: o lugar que a Home achou, sem a pessoa escolher.
  void usarAutomatico(Endereco e) {
    _atual = e;
    _automatico = true;
    notifyListeners();
  }

  /// O ponto do endereço em uso (nulo = sem posição).
  Posicao? get pontoAtual => switch (_atual) {
    Endereco(:final lat?, :final lng?) => Posicao(lat, lng),
    _ => null,
  };

  /// RN-274/RN-327: a rua achada pelo GPS (nula = ainda não leu ou o
  /// GPS não achou a rua).
  ResultadoEndereco? gps;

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
        cidade: 'São Paulo',
      ),
      Endereco(
        id: 'trabalho',
        nome: 'Trabalho',
        tipo: TipoEndereco.trabalho,
        rua: 'Av. Paulista, 1000',
        bairro: 'Bela Vista',
        complemento: '12º andar',
        cidade: 'São Paulo',
      ),
    ].toList();
    _atual = _salvos.first;
    _automatico = false;
    gps = null;
    localizacaoPermitida = true;
    notifyListeners();
  }

  /// Fase 3: pelo serviço de mapas (Google no app de verdade).
  Future<List<ResultadoEndereco>> buscar(String texto) => mapas.buscar(texto);

  void usar(Endereco e) {
    _usar(e);
    notifyListeners();
  }

  /// RN-327: lê a rua do GPS (para "Usar localização atual") sem trocar
  /// o endereço em uso. Nulo = sem permissão ou sem posição. Quem pede
  /// junto usa a mesma leitura (o Google cobra por busca de rua).
  /// [sozinho] = o app lê por conta própria, sem nenhum aviso (#407).
  Future<({double lat, double lng, ResultadoEndereco? rua})?> lerGps({
    bool sozinho = false,
  }) async {
    if (_lendoGps case final outra?) {
      final g = await outra;
      if (g != null || sozinho) return g;
    }
    return _lendoGps ??= _lerGps(sozinho).whenComplete(() => _lendoGps = null);
  }

  Future<({double lat, double lng, ResultadoEndereco? rua})?>? _lendoGps;

  Future<({double lat, double lng, ResultadoEndereco? rua})?> _lerGps(
    bool sozinho,
  ) async {
    if (!localizacaoPermitida) return null;
    if (Exemplos.ligados) {
      gps = localAtual;
      notifyListeners();
      return (lat: 0.0, lng: 0.0, rua: localAtual);
    }
    final p = await (sozinho ? pegarPosicaoSemAviso() : pegarPosicao());
    if (p == null) return null;
    var r = await mapas.enderecoDe(p.lat, p.lng);
    // #407: com a localização aproximada, a rua pode estar errada: fica só
    // o bairro, e a pessoa confirma o endereço.
    if (r != null && p.aproximada) {
      r = ResultadoEndereco('', r.bairro, r.cidade, lat: p.lat, lng: p.lng);
    }
    gps = r;
    notifyListeners();
    return (lat: p.lat, lng: p.lng, rua: r);
  }

  /// Usa a localização atual; `false` se a permissão estiver negada.
  /// Fase 3: no app de verdade, o GPS do aparelho e o endereço dele pelo
  /// serviço de mapas. RN-274: nunca "Localização atual" no lugar da rua;
  /// sem rua, ela fica vazia e o cadastro pede "Confirme o endereço".
  Future<bool> usarLocalizacao({bool sozinho = false}) async {
    if (!localizacaoPermitida) return false;
    if (!Exemplos.ligados) {
      final g = await lerGps(sozinho: sozinho);
      if (g == null) return false;
      final r = g.rua;
      _usar(
        Endereco(
          id: 'local',
          nome: 'Localização atual',
          tipo: TipoEndereco.outro,
          rua: r?.rua ?? '',
          bairro: r?.bairro ?? '',
          cidade: r?.cidade ?? '',
          lat: g.lat,
          lng: g.lng,
        ),
      );
      notifyListeners();
      return true;
    }
    gps = localAtual;
    final salvo = _salvos.where((e) => e.rua == localAtual.rua);
    _atual = salvo.isNotEmpty
        ? salvo.first
        : Endereco(
            id: 'local',
            nome: 'Localização atual',
            tipo: TipoEndereco.outro,
            rua: localAtual.rua,
            bairro: localAtual.bairro,
            cidade: localAtual.cidade,
          );
    notifyListeners();
    return true;
  }

  /// RN-327: usa um resultado da busca (já com a posição), sem salvar.
  /// Se for um endereço salvo, usa o salvo (com o complemento dele).
  void usarResultado(ResultadoEndereco r) {
    final salvo = _salvos.where((e) => e.rua == r.rua).firstOrNull;
    _usar(
      salvo ??
          Endereco(
            id: 'busca-${r.idMapa ?? r.rua}',
            nome: r.rua,
            tipo: TipoEndereco.outro,
            rua: r.rua,
            bairro: r.bairro,
            cidade: r.cidade,
            lat: r.lat,
            lng: r.lng,
          ),
    );
    notifyListeners();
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
      cidade: resultado.cidade,
      lat: resultado.lat,
      lng: resultado.lng,
    );
    if (existente != null) {
      _salvos[_salvos.indexOf(existente)] = novo;
    } else {
      _salvos.add(novo);
    }
    aoSalvar?.call(novo);
    _usar(novo);
    notifyListeners();
    return novo;
  }

  void atualizar(Endereco e) {
    final i = _salvos.indexWhere((x) => x.id == e.id);
    if (i < 0) return;
    _salvos[i] = e;
    aoSalvar?.call(e);
    if (_atual?.id == e.id) _usar(e);
    notifyListeners();
  }

  /// Fase real: sem nenhum endereço até a pessoa escolher.
  void limpar() {
    _salvos = [];
    _atual = null;
    _automatico = false;
    gps = null;
    notifyListeners();
  }

  void excluir(String id) {
    _salvos.removeWhere((e) => e.id == id);
    aoExcluir?.call(id);
    // Excluiu o endereço em uso: passa a usar o primeiro que sobrou.
    if (_atual?.id == id) _usar(_salvos.firstOrNull);
    notifyListeners();
  }
}

/// Instância única usada pelo app.
final enderecos = EnderecosRepo();
