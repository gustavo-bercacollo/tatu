import 'package:flutter/widgets.dart';

/// RN-279 a RN-281: Dicas por perfil. O conteúdo fica em
/// `dicas_profissional.dart` e `dicas_cliente.dart`; as telas só mostram.
/// RN-279: nenhum código de regra aparece na tela.

/// Qual desenho o artigo usa.
enum IlustracaoTipo {
  aceita,
  fotos,
  visita,
  valor,
  cresceu,
  garantido,
  espera,
  fora,
  deNovo,
  fixo,
  // Cliente (RN-281).
  descreva,
  perfil,
  pedirDeNovo,
  combinado,
  cancelar,
  codigo,
  peloApp,
  mulheres,
  algoErrado,
  garantia,
}

@immutable
class ArtigoDica {
  const ArtigoDica({
    required this.id,
    required this.titulo,
    required this.resumo,
    required this.dicas,
    required this.ilustracao,
  });

  final String id;
  final String titulo;
  final String resumo;
  final List<String> dicas;
  final IlustracaoTipo ilustracao;
}

@immutable
class SecaoDicas {
  const SecaoDicas({
    required this.nome,
    required this.frase,
    required this.icone,
    required this.artigos,
  });

  final String nome;
  final String frase;
  final IconData icone;
  final List<ArtigoDica> artigos;
}

/// "Isso ajudou?": uma resposta por pessoa e por artigo. No app de verdade
/// a contagem fica no servidor; aqui, na memória.
class VotosDicas extends ChangeNotifier {
  final _votos = <String, Map<String, bool>>{};

  bool? votoDe(String pessoa, String artigo) => _votos[artigo]?[pessoa];

  /// Devolve falso se a pessoa já tinha respondido.
  bool votar(String pessoa, String artigo, bool ajudou) {
    final doArtigo = _votos.putIfAbsent(artigo, () => {});
    if (doArtigo.containsKey(pessoa)) return false;
    doArtigo[pessoa] = ajudou;
    notifyListeners();
    return true;
  }

  int contagem(String artigo, {required bool ajudou}) =>
      _votos[artigo]?.values.where((v) => v == ajudou).length ?? 0;

  void restaurar() => _votos.clear();
}

final votosDicas = VotosDicas();
