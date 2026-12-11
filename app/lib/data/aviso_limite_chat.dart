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

  bool _trava = true;

  /// Enviar apagado agora.
  bool get travado => _trava && ate != null && clock.now().isBefore(ate!);

  /// [ate] nulo: o aviso fica, mas não trava (ex.: 100 arquivos no chat).
  /// [travar] falso: só o arquivo fica barrado; o texto continua livre.
  void recusou(String aviso, DateTime? liberaEm, {bool travar = true}) {
    texto = aviso;
    ate = liberaEm;
    _trava = travar;
    _fim?.cancel();
    if (liberaEm != null) {
      final falta = liberaEm.difference(clock.now());
      _fim = Timer(falta.isNegative ? Duration.zero : falta, limpar);
    }
    notifyListeners();
  }

  /// Issue #154: texto que o servidor recusou por limite. A mensagem sai da
  /// conversa e o texto volta para o campo; nunca fica "Não enviada".
  String? devolvido;

  void devolver(String texto) {
    devolvido = texto;
    notifyListeners();
  }

  /// A tela que recebeu o texto devolvido avisa que já usou.
  String? pegarDevolvido() {
    final t = devolvido;
    devolvido = null;
    return t;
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
