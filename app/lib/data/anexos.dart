import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'arquivos_seguros.dart';

/// RN-139: anexos da descrição do pedido.
abstract final class RegrasAnexo {
  /// Até quantos anexos (fotos + arquivos) por pedido. Exemplo.
  static const maxPorPedido = 5;

  /// RN-351: tamanho de cada foto ou arquivo do pedido.
  static const limiteMb = 10;
}

/// Foto ou arquivo anexado à descrição do pedido.
@immutable
class AnexoPedido {
  const AnexoPedido(this.nome, {this.imagem, this.caminho});

  /// Onde o documento está no servidor (para o profissional abrir).
  final String? caminho;

  final String nome;

  /// Bytes da foto ou do arquivo (nulo: exemplo, ou documento recebido,
  /// que abre pelo [caminho]).
  final Uint8List? imagem;

  bool get foto => tipoDe(nome) == TipoArquivo.imagem;

  /// "PDF", para a miniatura do arquivo.
  String get etiqueta => extensaoDe(nome).toUpperCase();

  /// RN-310: vai junto com o pedido (modo duas telas; depois, backend).
  Map<String, Object?> paraRecado() => {
    'nome': nome,
    if (imagem case final i?) 'imagem': base64Encode(i),
    'caminho': ?caminho,
  };

  factory AnexoPedido.deRecado(Map<String, dynamic> r) => AnexoPedido(
    r['nome'] as String,
    imagem: switch (r['imagem']) {
      final String b => base64Decode(b),
      _ => null,
    },
    caminho: r['caminho'] as String?,
  );
}

/// O que aconteceu ao tentar anexar.
enum ResultadoAnexo {
  anexado,

  /// RN-139: já tem [RegrasAnexo.maxPorPedido].
  limite,

  /// RN-119: tipo que não vale no chat (ex.: .apk).
  tipoNaoPermitido,

  /// RN-119: maior que o limite do chat.
  grandeDemais,

  /// RN-120: barrado pela moderação (vírus, nudez).
  barrado,

  /// RN-122: conta suspensa ou banida.
  contaSuspensa,
}

/// RN-139: escolher um arquivo do celular (PDF, documento). No app de
/// verdade, `SeletorArquivoAparelho`; nos testes, um arquivo de exemplo.
abstract class SeletorArquivo {
  Future<ArquivoEnviado?> escolher();
}

class SeletorArquivoMock implements SeletorArquivo {
  SeletorArquivoMock([this.arquivo = const ArquivoEnviado('orcamento.pdf')]);

  /// O que o "celular" devolve (os testes trocam).
  ArquivoEnviado? arquivo;

  @override
  Future<ArquivoEnviado?> escolher() async => arquivo;
}

/// Trocado nos testes.
SeletorArquivo seletorArquivo = SeletorArquivoMock();

/// RN-125: o arquivo de uma entrega à distância.
SeletorArquivo seletorEntrega = SeletorArquivoMock(
  const ArquivoEnviado('entrega.pdf'),
);

/// Anexos do pedido que está sendo descrito na Home.
class AnexosPedido extends ChangeNotifier {
  final _itens = <AnexoPedido>[];

  List<AnexoPedido> get itens => List.unmodifiable(_itens);
  bool get cheio => _itens.length >= RegrasAnexo.maxPorPedido;

  /// RN-139: mesmos tipos e verificações do chat (RN-119 a RN-122).
  Future<ResultadoAnexo> adicionar(
    ArquivoEnviado arquivo, {
    Uint8List? imagem,
  }) async {
    if (cheio) return ResultadoAnexo.limite;
    if (arquivo.mb > RegrasAnexo.limiteMb) return ResultadoAnexo.grandeDemais;
    final r = await segurancaConteudo.enviarNoChat(arquivo);
    // Pode ter enchido enquanto esperava a moderação.
    if (r == ResultadoEnvio.entregue && cheio) return ResultadoAnexo.limite;
    final resultado = switch (r) {
      ResultadoEnvio.entregue => ResultadoAnexo.anexado,
      ResultadoEnvio.tipoNaoPermitido => ResultadoAnexo.tipoNaoPermitido,
      ResultadoEnvio.grandeDemais => ResultadoAnexo.grandeDemais,
      ResultadoEnvio.barrado => ResultadoAnexo.barrado,
      ResultadoEnvio.contaSuspensa ||
      ResultadoEnvio.contaBanida => ResultadoAnexo.contaSuspensa,
    };
    if (resultado == ResultadoAnexo.anexado) {
      _itens.add(AnexoPedido(arquivo.nome, imagem: imagem ?? arquivo.bytes));
      notifyListeners();
    }
    return resultado;
  }

  void remover(int i) {
    _itens.removeAt(i);
    notifyListeners();
  }

  void limpar() {
    _itens.clear();
    notifyListeners();
  }
}
