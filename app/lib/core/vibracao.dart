import 'package:clock/clock.dart';
import 'package:flutter/services.dart';

/// Vibrações do app que um aviso no topo pode repetir (RN-374). Quem vibra por
/// aqui não vibra de novo quando o aviso da mesma ação aparece.
class Vibracao {
  Vibracao._();

  static DateTime? _ultima;

  static void leve() => _vibrar(HapticFeedback.lightImpact);
  static void forte() => _vibrar(HapticFeedback.heavyImpact);
  static void erro() => _vibrar(HapticFeedback.errorNotification);

  static void _vibrar(Future<void> Function() como) {
    _ultima = clock.now();
    como().ignore();
  }

  /// A ação acabou de vibrar (ex.: o código certo, antes do aviso).
  static bool get agoraMesmo {
    final u = _ultima;
    if (u == null) return false;
    final passou = clock.now().difference(u);
    return !passou.isNegative && passou < const Duration(seconds: 2);
  }

  static void esquecer() => _ultima = null; // testes
}
