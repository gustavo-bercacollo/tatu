import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

/// RN-347 (tela L4): o servidor recusou uma mensagem por limite. O chat
/// mostra o cartão laranja acima da barra e deixa o enviar apagado até a
/// hora que o servidor mandou (RN-352: nunca tenta antes).
class AvisoLimiteChat extends ChangeNotifier {
  String? texto;
  DateTime? ate;
  Timer? _fim;

  /// Enviar apagado agora.
  bool get travado => ate != null && clock.now().isBefore(ate!);

  /// [ate] nulo: o aviso fica, mas não trava (ex.: 100 arquivos no chat).
  void recusou(String aviso, DateTime? liberaEm) {
    texto = aviso;
    ate = liberaEm;
    _fim?.cancel();
    if (liberaEm != null) {
      final falta = liberaEm.difference(clock.now());
      _fim = Timer(falta.isNegative ? Duration.zero : falta, limpar);
    }
    notifyListeners();
  }

  void limpar() {
    _fim?.cancel();
    _fim = null;
    if (texto == null && ate == null) return;
    texto = null;
    ate = null;
    notifyListeners();
  }
}

final avisoLimiteChat = AvisoLimiteChat();
