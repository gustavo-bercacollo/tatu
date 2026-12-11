import 'dart:async';

import '../aviso_limite_chat.dart';
import '../conversas.dart';
import '../login.dart';
import 'guardados.dart';

/// RN-355 (5): mensagem escrita sem internet fica "Enviando…" e sai
/// sozinha quando a internet volta, com a mesma chave única (RN-352): o
/// servidor nunca cria duas. A fila fica no cofre e volta ao abrir o app.
class FilaMensagens {
  /// De quanto em quanto tempo tenta de novo.
  static Duration intervalo = const Duration(seconds: 5);

  final _itens = <Map<String, String>>[];
  Timer? _timer;
  bool _tentando = false;

  int get tamanho => _itens.length;

  /// Não chegou ao servidor: entra na fila (a mesma chave nunca entra
  /// duas vezes).
  void esperar({
    required String pedido,
    required String texto,
    required String chave,
  }) {
    if (_itens.any((i) => i['chave'] == chave)) return;
    _itens.add({'pedido': pedido, 'texto': texto, 'chave': chave});
    conversas.marcarEnvio(texto, EnvioMensagem.enviando);
    conversas.definirSemInternet(true);
    _guardar();
    _agendar();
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
          conversas.marcarEnvio(i['texto']!, EnvioMensagem.enviada);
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
        _itens.removeAt(0);
        _guardar();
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
        }
      }
    }
    _agendar();
  }

  /// Sair da conta: a fila é da conta.
  void esquecer() {
    _timer?.cancel();
    _itens.clear();
  }
}

final filaMensagens = FilaMensagens();
