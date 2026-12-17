import 'dart:async';

import 'package:flutter/foundation.dart';

/// Issue #166, RN-355 (5): o único lugar que sabe se o app consegue falar
/// com o servidor. Usado pela faixa do topo, pelas conversas e pelas Homes.
class Conexao extends ChangeNotifier {
  /// De quanto em quanto tempo confere se a internet voltou.
  static Duration intervalo = const Duration(seconds: 5);

  /// Pergunta ao servidor se ele responde (app de verdade). Nulo nos testes:
  /// uma falha já vale.
  static Future<bool> Function()? provar;

  bool _sem = false;
  bool _fechada = false;
  int _nasConversas = 0;
  Timer? _timer;
  Future<void>? _conferindo;
  Completer<void>? _volta;

  bool get semInternet => _sem;

  /// A faixa do topo aparece: sem internet, a pessoa não fechou e a
  /// conversa aberta não mostra a dela.
  bool get mostrarFaixa => _sem && !_fechada && _nasConversas == 0;

  /// O servidor respondeu.
  void chegou() => definir(false);

  /// Um pedido não chegou ao servidor. Pode ser só aquele: confere antes de
  /// dizer que está sem internet.
  void falhou() {
    if (_sem) return;
    if (provar == null) return definir(true);
    conferir().ignore();
  }

  /// Pergunta agora ao servidor. Chamadas juntas esperam a mesma resposta.
  Future<void> conferir() =>
      _conferindo ??= _conferir().whenComplete(() => _conferindo = null);

  Future<void> _conferir() async {
    final p = provar;
    if (p != null) definir(!await p());
  }

  void definir(bool sem) {
    if (_sem == sem) return;
    _sem = sem;
    _fechada = false;
    _timer?.cancel();
    if (sem) {
      if (provar != null) {
        _timer = Timer.periodic(intervalo, (_) => conferir().ignore());
      }
    } else {
      _volta?.complete();
      _volta = null;
    }
    notifyListeners();
  }

  /// Termina na próxima vez que a internet voltar.
  Future<void> quandoVoltar() => (_volta ??= Completer<void>()).future;

  /// O × da faixa: só aparece de novo se a internet cair outra vez.
  void fechar() {
    _fechada = true;
    notifyListeners();
  }

  /// A faixa da conversa apareceu (+1) ou saiu (-1).
  void faixaNaConversa(int quantas) {
    _nasConversas += quantas;
    // Chamado enquanto a tela é montada: avisa depois.
    scheduleMicrotask(notifyListeners);
  }
}

final conexao = Conexao();
