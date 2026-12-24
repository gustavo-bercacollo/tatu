import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// RN-315: "Avisar quando chegar": a região e a profissão (nula = qualquer
/// uma, da Home sem cobertura, RN-313).
@immutable
class AvisoChegada {
  const AvisoChegada({required this.regiao, this.profissao});

  factory AvisoChegada.deJson(Map<String, dynamic> j) => AvisoChegada(
    regiao: j['regiao'] as String,
    // #402: avisos antigos guardaram o nome curto do botão ("Montador").
    profissao: switch (j['profissao']) {
      'Montador' => 'Montador de móveis',
      'Limpeza' => 'Diarista',
      'Designer' => 'Designer gráfico',
      'Professor' => 'Professor particular',
      final Object? p => p as String?,
    },
  );

  /// PROVISÓRIO: o bairro do endereço até o endereço ter cidade (RN-315
  /// pede a cidade).
  final String regiao;
  final String? profissao;

  Map<String, Object?> toJson() => {'regiao': regiao, 'profissao': profissao};

  @override
  bool operator ==(Object other) =>
      other is AvisoChegada &&
      other.regiao == regiao &&
      other.profissao == profissao;

  @override
  int get hashCode => Object.hash(regiao, profissao);
}

/// RN-315: os avisos pedidos neste aparelho.
///
/// PENDENTE: com conta, guardar também na conta (servidor); a notificação
/// quando o primeiro profissional começar a atender ali (Fase 8,
/// notificações) e o total por cidade e profissão para recrutar.
class AvisosChegadaRepo extends ChangeNotifier {
  static const _chave = 'tatu.avisos_chegada';

  /// No app de verdade, grava no aparelho (`comecarSemExemplos`); nos
  /// testes, só em memória.
  static bool salvarNoAparelho = false;

  final _avisos = <AvisoChegada>{};

  Set<AvisoChegada> get avisos => Set.unmodifiable(_avisos);

  bool pediu({required String regiao, String? profissao}) =>
      _avisos.contains(AvisoChegada(regiao: regiao, profissao: profissao));

  Future<void> pedir({required String regiao, String? profissao}) async {
    if (!_avisos.add(AvisoChegada(regiao: regiao, profissao: profissao))) {
      return;
    }
    notifyListeners();
    if (!salvarNoAparelho) return;
    final p = await SharedPreferences.getInstance();
    await p.setString(
      _chave,
      jsonEncode([for (final a in _avisos) a.toJson()]),
    );
  }

  /// Ao abrir o app: os avisos já pedidos neste aparelho.
  Future<void> carregar() async {
    if (!salvarNoAparelho) return;
    final texto = (await SharedPreferences.getInstance()).getString(_chave);
    if (texto == null) return;
    _avisos.addAll([
      for (final j in jsonDecode(texto) as List)
        AvisoChegada.deJson(j as Map<String, dynamic>),
    ]);
    notifyListeners();
  }

  void restaurar() {
    _avisos.clear();
    notifyListeners();
  }
}

final avisosChegada = AvisosChegadaRepo();
