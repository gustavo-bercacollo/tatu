import 'package:clock/clock.dart';

import 'login.dart';

import 'package:flutter/foundation.dart';

/// RN-103: o que acontece com o sinal se o cliente cancelar agora um
/// pedido à distância. Quem decide é o servidor
/// (`private.cancelar_distancia_agora`); o app só mostra.
@immutable
class CancelarDistancia {
  const CancelarDistancia({
    required this.sinal,
    required this.sinalVolta,
    this.voltaAte,
    this.prazoPassou = false,
  });

  /// Zero = valor sem sinal: cancela sem custo.
  final double sinal;

  /// Verdadeiro = o sinal volta para o cliente (ou não há sinal).
  final bool sinalVolta;

  /// Até quando ainda volta (os primeiros minutos), no relógio deste
  /// aparelho.
  final DateTime? voltaAte;

  /// RN-105: passou o prazo do valor sem entrega: dá para pedir o sinal de
  /// volta em vez de cancelar.
  final bool prazoPassou;

  bool get perde => sinal > 0 && !sinalVolta;

  /// Lê o `distancia` de `conversa_do_pedido`. Nulo = não dá mais para
  /// cancelar (já chegou uma entrega, terminou…).
  static CancelarDistancia? de(Object? distancia) {
    if (distancia is! Map) return null;
    final c = distancia['cancelar'];
    if (c is! Map) return null;
    DateTime? hora(Object? v) => v is String ? DateTime.tryParse(v) : null;
    final agora = hora(distancia['agora']);
    final ate = hora(c['volta_ate']);
    final prazo = hora(distancia['prazo_em']);
    return CancelarDistancia(
      sinal: ((c['sinal_centavos'] as num?) ?? 0) / 100,
      sinalVolta: c['sinal_volta'] == true,
      // O relógio do celular pode estar errado: vale quanto falta.
      voltaAte: agora == null || ate == null
          ? null
          : clock.now().add(ate.difference(agora)),
      prazoPassou: agora != null && prazo != null && prazo.isBefore(agora),
    );
  }
}

/// O sinal mudou de destino enquanto a pessoa lia a folha: o servidor não
/// cancelou, e a folha mostra de novo.
class SinalMudou implements Exception {
  const SinalMudou();
}

/// Fala com o servidor (trocado nos testes).
CancelamentoNoServidor cancelamentoDistancia = const CancelamentoNoServidor();

class CancelamentoNoServidor {
  const CancelamentoNoServidor();

  Future<CancelarDistancia?> ver(String pedido) async {
    final j = await login.chamarFuncao('conversa_do_pedido', {
      'p_pedido': pedido,
      // Só interessa a situação, não as mensagens.
      'p_desde': '9999-12-31T00:00:00Z',
    });
    return CancelarDistancia.de(j is Map ? j['distancia'] : null);
  }

  /// [sinalVolta]: o que a folha mostrou à pessoa.
  Future<void> cancelar(
    String pedido, {
    required bool sinalVolta,
    String? motivo,
  }) async {
    try {
      await login.chamarFuncao('cancelar_distancia', {
        'p_pedido': pedido,
        'p_sinal_volta': sinalVolta,
        'p_motivo': motivo,
      });
    } on ErroLogin catch (e) {
      if (e.mensagem == mensagensDoServidor['sinal_mudou']) {
        throw const SinalMudou();
      }
      rethrow;
    }
  }
}
