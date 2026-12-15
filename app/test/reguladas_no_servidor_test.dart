import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/profissoes_reguladas.dart';

/// Issue #176 (RN-157): a lista de profissões reguladas que o servidor usa
/// (`profissoes_reguladas`, na migração) tem que ser a de
/// `docs/profissoes-reguladas.md`, as aceitas no Tatu. Mudou o documento
/// sem uma migração nova → este teste falha.
void main() {
  test('a lista do servidor é a do documento', () {
    final doc = lerProfissoes(
      File('assets/docs/profissoes-reguladas.md').readAsStringSync(),
    );
    final esperados = <String>{
      for (final p in doc.where((p) => p.regulada && p.permitida))
        for (final n in [p.nome, ...p.apelidos]) normalizarProfissao(n),
    };

    final sql = File(
      '../supabase/migrations/20261215000001_registro_conferido.sql',
    ).readAsStringSync();
    final bloco = sql
        .split('insert into public.profissoes_reguladas')[1]
        .split(';')[0];
    final noServidor = {
      for (final m in RegExp(r"\('([^']+)', '").allMatches(bloco)) m.group(1)!,
    };

    expect(noServidor, esperados);
  });

  test('o servidor usa a mesma regra de nome do app', () {
    // O teste do banco (supabase/tests/registro_conferido.sql) confere o
    // lado do SQL; aqui, o do app.
    expect(normalizarProfissao('Advogada'), normalizarProfissao('Advogado(a)'));
    expect(normalizarProfissao('Frete e mudança'), 'frete e mudanc');
  });
}
