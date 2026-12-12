import 'dart:async';

import 'package:flutter/foundation.dart';

import '../aviso_limite_chat.dart';
import '../conversas.dart';
import '../login.dart';
import 'guardados.dart';

/// RN-355 (5): mensagem escrita sem internet fica "Enviando…" e sai
/// sozinha quando a internet volta, com a mesma chave única (RN-352): o
/// servidor nunca cria duas. A fila fica no cofre e volta ao abrir o app.
class FilaMensagens extends ChangeNotifier {
  /// De quanto em quanto tempo tenta de novo.
  static Duration intervalo = const Duration(seconds: 5);

  final _itens = <Map<String, String>>[];

  /// Chaves que voltaram do celular ao abrir o app e ainda não foram
  /// postas de volta na conversa.
  final _voltaram = <String>{};
  Timer? _timer;
  bool _tentando = false;

  int get tamanho => _itens.length;

  /// Issue #119: textos ainda na fila da conversa do [pedido], na ordem.
  List<String> pendentes(String? pedido) => [
    for (final i in _itens)
      if (pedido == null || i['pedido'] == pedido) i['texto']!,
  ];

  /// Issue #119: textos que voltaram ao reabrir o app e faltam na conversa
  /// do [pedido]. Cada um sai daqui uma vez só: nunca aparece repetido.
  List<String> tirarVoltaram(String pedido) => [
    for (final i in _itens)
      if (i['pedido'] == pedido && _voltaram.remove(i['chave'])) i['texto']!,
  ];

  /// Não chegou ao servidor: entra na fila (a mesma chave nunca entra
  /// duas vezes).
  void esperar({
    required String pedido,
    required String texto,
    required String chave,
  }) {
    if (_itens.any((i) => i['chave'] == chave)) return;
    _itens.add({'pedido': pedido, 'texto': texto, 'chave': chave});
    conversas.marcarEnvio(texto, EnvioMensagem.enviando, pedido: pedido);
    conversas.definirSemInternet(true);
    _guardar();
    _agendar();
    notifyListeners();
  }

  void _agendar() {
    _timer?.cancel();
    if (_itens.isEmpty) return;
    _timer = Timer(intervalo, () => tentar().ignore());
  }

  /// Manda o que está na fila, na ordem; para no primeiro sem internet.
  Future<void> tentar() async {
    if (_tentando) return;
    _tentando = true;
    try {
      while (_itens.isNotEmpty) {
        final i = _itens.first;
        try {
          await login.chamarFuncao('enviar_mensagem', {
            'p_pedido': i['pedido'],
            'p_texto': i['texto'],
            'p_chave': i['chave'],
          });
          conversas.marcarEnvio(
            i['texto']!,
            EnvioMensagem.enviada,
            pedido: i['pedido'],
          );
          avisoLimiteChat.limpar();
        } on ErroSemConexao {
          return;
        } on ErroLogin catch (e) {
          // O servidor recusou (ex.: limite): sai da fila como recusada.
          if (e is ErroLimite) {
            conversas.removerRecusada(i['texto']!);
            avisoLimiteChat
              ..recusou(e.mensagem, e.liberaEm)
              ..devolver(i['texto']!);
          } else {
            conversas.marcarRecusada(i['texto']!);
          }
        }
        // Saiu da conta enquanto esperava a resposta: a fila já era outra.
        if (!_itens.remove(i)) return;
        _voltaram.remove(i['chave']);
        _guardar();
        notifyListeners();
      }
      conversas.definirSemInternet(false);
    } finally {
      _tentando = false;
      _agendar();
    }
  }

  void _guardar() => guardados.cofre?.guardar('fila', _itens).ignore();

  /// Ao abrir o app: a fila que ficou guardada volta e tenta sair.
  Future<void> retomar() async {
    final g = await guardados.cofre?.ler('fila');
    if (g?.valor case final List l) {
      for (final x in l) {
        if (x is Map &&
            x['pedido'] is String &&
            x['texto'] is String &&
            x['chave'] is String &&
            !_itens.any((i) => i['chave'] == x['chave'])) {
          _itens.add({
            'pedido': x['pedido'] as String,
            'texto': x['texto'] as String,
            'chave': x['chave'] as String,
          });
          _voltaram.add(x['chave'] as String);
        }
      }
    }
    _agendar();
    notifyListeners();
  }

  /// Sair da conta: a fila é da conta.
  void esquecer() {
    _timer?.cancel();
    _itens.clear();
    _voltaram.clear();
    notifyListeners();
  }
}

/// Issue #119: índices das minhas mensagens ((texto, minha)) que ainda estão
/// na [fila] ("Enviando…"): as últimas com o mesmo texto.
Set<int> enviandoNoFim(List<(String, bool)> mensagens, List<String> fila) {
  final resta = [...fila];
  final marcadas = <int>{};
  for (var i = mensagens.length - 1; i >= 0 && resta.isNotEmpty; i--) {
    final (texto, minha) = mensagens[i];
    if (minha && resta.remove(texto)) marcadas.add(i);
  }
  return marcadas;
}

final filaMensagens = FilaMensagens();
