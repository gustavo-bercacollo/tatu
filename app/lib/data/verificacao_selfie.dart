import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;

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

/// Lado maior da selfie enviada: o bastante para comparar o rosto e bem
/// abaixo do limite de 2 MB do fornecedor (#216: a câmera de alguns
/// celulares grava fotos maiores que isso).
const ladoMaiorSelfie = 1024;

/// Reduz e regrava em JPEG. Se não der para ler, manda como veio.
Uint8List reduzirSelfie(Uint8List foto) {
  final imagem = img.decodeImage(foto);
  if (imagem == null) return foto;
  final reta = img.bakeOrientation(imagem);
  final grande = reta.width >= reta.height;
  final menor = (grande ? reta.width : reta.height) <= ladoMaiorSelfie
      ? reta
      : img.copyResize(
          reta,
          width: grande ? ladoMaiorSelfie : null,
          height: grande ? null : ladoMaiorSelfie,
        );
  return img.encodeJpg(menor, quality: 85);
}

Future<ResultadoSelfie?> _pelaFuncao(Uint8List selfie) async {
  final l = login;
  if (l is! LoginEmailSupabase) return null;
  final pequena = await compute(reduzirSelfie, selfie);
  final (status, corpo) = await l.chamarEdge('verificar-identidade', {
    'tipo': 'cpf_selfie',
    'selfie': base64Encode(pequena),
  });
  return lerResultadoSelfie(status, corpo);
}
