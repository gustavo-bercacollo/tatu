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
enum MotivoSelfie {
  poucaLuz,
  semRosto,
  variosRostos,

  /// Plano B (#201): o documento não deu para ler.
  documentoIlegivel,

  /// Plano B: o documento está vencido.
  documentoVencido,

  /// Plano B (RN-328): o documento é de outra pessoa.
  outraPessoa,
}

/// O motivo é do documento (o plano B pede outra foto dele).
bool motivoDoDocumento(MotivoSelfie m) =>
    m == MotivoSelfie.documentoIlegivel ||
    m == MotivoSelfie.documentoVencido ||
    m == MotivoSelfie.outraPessoa;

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
    'documento_ilegivel' => MotivoSelfie.documentoIlegivel,
    'documento_vencido' => MotivoSelfie.documentoVencido,
    'outra_pessoa' => MotivoSelfie.outraPessoa,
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

/// Plano B: o documento precisa de mais detalhe para ler os dados.
const ladoMaiorDocumento = 1600;

/// Reduz e regrava em JPEG. Se não der para ler, manda como veio.
Uint8List reduzirSelfie(Uint8List foto) => _reduzir(foto, ladoMaiorSelfie);

Uint8List reduzirDocumento(Uint8List foto) =>
    _reduzir(foto, ladoMaiorDocumento);

Uint8List _reduzir(Uint8List foto, int ladoMaiorSelfie) {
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

/// #201 (RN-357): plano B. A base oficial não tem foto da pessoa: o
/// documento (frente e verso) e a selfie vão ao servidor, que confere o
/// documento, se o CPF é o da conta e se o rosto é o mesmo.
typedef ConferirDocumento = Future<ResultadoSelfie?> Function(
  Uint8List frente,
  Uint8List? verso,
  Uint8List selfie,
);

ConferirDocumento conferirDocumento = _documentoPelaFuncao;

Future<ResultadoSelfie?> _documentoPelaFuncao(
  Uint8List frente,
  Uint8List? verso,
  Uint8List selfie,
) async {
  final l = login;
  if (l is! LoginEmailSupabase) return null;
  final f = await compute(reduzirDocumento, frente);
  final v = verso == null ? null : await compute(reduzirDocumento, verso);
  final s = await compute(reduzirSelfie, selfie);
  final (status, corpo) = await l.chamarEdge('verificar-identidade', {
    'tipo': 'documento_selfie',
    'frente': base64Encode(f),
    if (v != null) 'verso': base64Encode(v),
    'selfie': base64Encode(s),
  });
  return lerResultadoSelfie(status, corpo);
}

/// #203 (RN-59): a própria conta já tem a identidade conferida (selfie ou
/// documento aprovados)? Nulo = sem servidor ou sem resposta.
Future<bool?> identidadeVerificadaNoServidor() async {
  final l = login;
  if (!l.ativo) return null;
  try {
    return await l.chamarFuncao('minha_identidade_verificada') == true;
  } catch (_) {
    return null;
  }
}
