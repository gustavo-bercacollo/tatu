import 'dart:convert';
import 'dart:typed_data';

import 'login.dart';

/// #200 (RN-357): selfie do profissional comparada com a foto que o
/// governo já tem da pessoa (CNH ou RG), pelo servidor (função
/// `verificar-identidade`). CPF e data vêm da conta (RN-09).
enum SituacaoSelfie {
  /// Bateu: cadastro segue.
  aprovado,

  /// A selfie não serviu (luz, rosto): tira de novo (V6).
  tenteDeNovo,

  /// Uma pessoa do Tatu revisa (V8).
  analise,

  /// A base oficial não tem foto da pessoa: documento (plano B, #201).
  planoB,

  /// Muitas tentativas hoje.
  limite,

  /// Falha do servidor ou do fornecedor: nunca aprova.
  erro,
}

/// Por que a selfie não serviu (dica da V6).
enum MotivoSelfie { poucaLuz, semRosto, variosRostos }

class ResultadoSelfie {
  const ResultadoSelfie(
    this.situacao, {
    this.motivo = MotivoSelfie.poucaLuz,
    this.tentativa = 1,
  });

  final SituacaoSelfie situacao;
  final MotivoSelfie motivo;

  /// Quantas selfies já foram tentadas (a V6 mostra "Tentativa 1 de 3").
  final int tentativa;
}

/// Tentativas antes de uma pessoa revisar (igual ao servidor).
const tentativasSelfie = 3;

/// Lê a resposta da função (código HTTP + JSON).
ResultadoSelfie lerResultadoSelfie(int status, Map<String, Object?> corpo) {
  if (status == 429) return const ResultadoSelfie(SituacaoSelfie.limite);
  if (status != 200) return const ResultadoSelfie(SituacaoSelfie.erro);
  final tentativa = (corpo['tentativa'] as num?)?.toInt() ?? 1;
  final motivo = switch (corpo['motivo']) {
    'sem_rosto' => MotivoSelfie.semRosto,
    'varios_rostos' => MotivoSelfie.variosRostos,
    _ => MotivoSelfie.poucaLuz,
  };
  return switch (corpo['situacao']) {
    'aprovado' => const ResultadoSelfie(SituacaoSelfie.aprovado),
    'recusado_corrigivel' => ResultadoSelfie(
      SituacaoSelfie.tenteDeNovo,
      motivo: motivo,
      tentativa: tentativa,
    ),
    'duvida' when corpo['plano_b'] == true => const ResultadoSelfie(
      SituacaoSelfie.planoB,
    ),
    'duvida' => const ResultadoSelfie(SituacaoSelfie.analise),
    _ => const ResultadoSelfie(SituacaoSelfie.erro),
  };
}

/// Manda a selfie ao servidor. Nulo = o app não está ligado ao servidor
/// (testes, demonstração): segue como antes.
typedef ConferirSelfie = Future<ResultadoSelfie?> Function(Uint8List selfie);

ConferirSelfie conferirSelfie = _pelaFuncao;

Future<ResultadoSelfie?> _pelaFuncao(Uint8List selfie) async {
  final l = login;
  if (l is! LoginEmailSupabase) return null;
  final (status, corpo) = await l.chamarEdge('verificar-identidade', {
    'tipo': 'cpf_selfie',
    'selfie': base64Encode(selfie),
  });
  return lerResultadoSelfie(status, corpo);
}
