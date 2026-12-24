import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

/// RN-32/RN-240: novo valor no meio do serviço (#417). Quem manda na
/// situação é o servidor; aqui só chega a cópia dela.
enum SituacaoNovoValor { pendente, confirmada, recusada, expirada }

/// Um novo valor mandado durante o serviço: o total novo, com a visita que
/// já estava combinada.
@immutable
class NovoValor {
  const NovoValor({
    required this.id,
    required this.visita,
    required this.servico,
    required this.valeAte,
    this.pedido,
    this.situacao = SituacaoNovoValor.pendente,
  });

  final String id;
  final String? pedido;
  final double visita;
  final double servico;

  /// RN-229: vale 30 minutos.
  final DateTime valeAte;
  final SituacaoNovoValor situacao;

  double get total => visita + servico;

  /// Ainda espera a resposta do cliente.
  bool get esperando =>
      situacao == SituacaoNovoValor.pendente && valeAte.isAfter(clock.now());

  /// Do recado 'novo_valor'. Nulo = situação que não aparece (trocado por
  /// outro valor confirmado).
  static NovoValor? doRecado(Map r) {
    final s = SituacaoNovoValor.values.asNameMap()[r['situacao']];
    final ate = DateTime.tryParse(r['vale_ate'] as String? ?? '');
    if (s == null || ate == null) return null;
    return NovoValor(
      id: r['id'] as String,
      pedido: r['pedido'] as String?,
      visita: (r['visita'] as num).toDouble(),
      servico: (r['servico'] as num).toDouble(),
      valeAte: ate.toLocal(),
      situacao: s,
    );
  }
}

/// App de verdade: o profissional manda o novo valor do serviço (sem a
/// visita). Nulo nos testes: fica só no aparelho.
Future<void> Function(double servico)? enviarNovoValorNoServidor;

/// App de verdade: o cliente confirma ou recusa. Nulo nos testes.
Future<void> Function(String id, {required bool aceito})?
responderNovoValorNoServidor;
