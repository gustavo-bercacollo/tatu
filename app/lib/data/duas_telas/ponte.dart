// MODO DE TESTE "duas telas" (docs/arquitetura.md, seção 9). Provisório: no app de
// verdade quem leva os recados entre cliente e profissional é o servidor.
import 'dart:async';

import 'ponte_nenhuma.dart'
    if (dart.library.js_interop) 'ponte_web.dart'
    as impl;

typedef Recado = Map<String, dynamic>;

/// Leva recados para a outra janela (quem envia não recebe o próprio).
abstract class Ponte {
  Stream<Recado> get recados;
  void enviar(Recado recado);
}

/// Nulo = demonstração normal (o outro lado é simulado).
Ponte? ponte;

/// Só no navegador; fora dele devolve nulo.
Ponte? criarPonte() => impl.criar();

/// Duas pontas ligadas em memória, para os testes.
class PonteMemoria implements Ponte {
  final _entrada = StreamController<Recado>.broadcast(sync: true);
  PonteMemoria? _outra;
  final enviados = <Recado>[];

  static (PonteMemoria, PonteMemoria) par() {
    final a = PonteMemoria(), b = PonteMemoria();
    a._outra = b;
    b._outra = a;
    return (a, b);
  }

  @override
  Stream<Recado> get recados => _entrada.stream;

  @override
  void enviar(Recado recado) {
    enviados.add(recado);
    _outra?._entrada.add(recado);
  }
}
