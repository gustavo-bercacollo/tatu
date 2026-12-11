import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// RN-150: `docs/` é a fonte única; `assets/docs/` é a cópia que vai no
/// app (o Android não empacota arquivos de fora de `app/`). Mudou algo em
/// `docs/`? Rodar `py tool/copiar_docs.py`.
void main() {
  for (final nome in const [
    'termos-de-uso.md',
    'politica-de-privacidade.md',
    'profissoes-reguladas.md',
    'catalogo-de-servicos.md',
  ]) {
    test('assets/docs/$nome igual a docs/$nome', () {
      final fonte = File('../docs/$nome').readAsStringSync();
      final copia = File('assets/docs/$nome').readAsStringSync();
      expect(
        copia == fonte,
        isTrue,
        reason: 'Cópia velha: rode py tool/copiar_docs.py',
      );
    });
  }
}
