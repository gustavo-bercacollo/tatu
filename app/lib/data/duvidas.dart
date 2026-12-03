import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

/// RN-261: um pedido em que a IA não teve certeza. Só a descrição e a
/// profissão escolhida: sem nome, endereço nem fotos.
@immutable
class Duvida {
  const Duvida({
    required this.descricao,
    required this.profissao,
    required this.em,
  });

  final String descricao;
  final String profissao;
  final DateTime em;
}

/// Tabela para análise. Versão simulada (sem backend): fica na memória.
class DuvidasRepo {
  final _tabela = <Duvida>[];

  List<Duvida> get todas => List.unmodifiable(_tabela);

  void restaurar() => _tabela.clear();

  void guardar(String descricao, String profissao) => _tabela.add(
    Duvida(descricao: descricao.trim(), profissao: profissao, em: clock.now()),
  );
}

/// Instância única usada pelo app enquanto não há backend.
final duvidas = DuvidasRepo();
