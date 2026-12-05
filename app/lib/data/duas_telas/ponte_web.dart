import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'ponte.dart';

Ponte? criar() => _PonteWeb();

/// BroadcastChannel: liga janelas do mesmo navegador e endereço, sem servidor.
class _PonteWeb implements Ponte {
  _PonteWeb() {
    _canal.onmessage = (web.MessageEvent e) {
      final texto = (e.data as JSString).toDart;
      _entrada.add(jsonDecode(texto) as Recado);
    }.toJS;
  }

  final _canal = web.BroadcastChannel('tatu-duas-telas');
  final _entrada = StreamController<Recado>.broadcast();

  @override
  Stream<Recado> get recados => _entrada.stream;

  @override
  void enviar(Recado recado) => _canal.postMessage(jsonEncode(recado).toJS);
}
