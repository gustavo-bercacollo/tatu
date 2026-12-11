import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'widgets/sugestoes_corretor.dart';

/// RN-354: correção ao digitar. Um jeito só de configurar os campos:
/// texto livre ganha só o sublinhado vermelho do corretor do celular
/// (tocar na palavra mostra as sugestões no estilo do Tatu) e a faixa de
/// sugestões do teclado; o teclado nunca troca a palavra sozinho. Dado (nome, e-mail,
/// código, CPF, valor, busca…) fica sem sublinhado. O sublinhado nunca
/// impede enviar, e o texto não sai do aparelho para ser corrigido.
class CampoTexto {
  const CampoTexto._({
    required this.corrige,
    required this.maiusculas,
    this.teclado,
  });

  /// Frase livre: descrição, chat, "Sobre você", avaliação, denúncia…
  static const livre = CampoTexto._(
    corrige: true,
    maiusculas: TextCapitalization.sentences,
  );

  /// Dado sem correção (código, CPF, valor, busca, complemento…).
  static const dado = CampoTexto._(
    corrige: false,
    maiusculas: TextCapitalization.none,
  );

  /// Nome e sobrenome: cada palavra com maiúscula.
  static const nome = CampoTexto._(
    corrige: false,
    maiusculas: TextCapitalization.words,
  );

  /// E-mail: sem maiúscula, teclado de e-mail.
  static const email = CampoTexto._(
    corrige: false,
    maiusculas: TextCapitalization.none,
    teclado: TextInputType.emailAddress,
  );

  /// Texto livre: corrige ao digitar.
  final bool corrige;
  final TextCapitalization maiusculas;
  final TextInputType? teclado;

  /// Decisão do Gustavo (11/12/2026): o teclado nunca corrige por cima de
  /// quem digita, nem no texto livre; a faixa de sugestões do teclado fica
  /// no texto livre.
  bool get autocorrige => false;
  bool get sugestoes => corrige;

  /// Corretor do sistema só no celular (Android e iOS). No navegador fica o
  /// padrão do navegador. Trocado nos testes.
  static bool Function() temCorretor = () =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// O serviço vai explícito: sem ele, no Android 12+ o Flutter só liga o
  /// corretor quando o do celular é o do Gboard (Samsung e outros ficavam
  /// sem sublinhado). Assim vale o corretor que o celular tiver.
  static final _corretor = SpellCheckConfiguration(
    spellCheckService: DefaultSpellCheckService(),
    misspelledTextStyle: estiloPalavraErrada,
    spellCheckSuggestionsToolbarBuilder: SugestoesCorretor.construir,
  );

  SpellCheckConfiguration? get correcao =>
      corrige && temCorretor() ? _corretor : null;
}
