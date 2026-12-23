import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

/// RN-372: até onde a minha mensagem foi.
enum EstadoEnvio {
  /// O servidor aceitou.
  enviada,

  /// O app da outra pessoa recebeu.
  chegou,

  /// A outra pessoa viu, com a conversa aberta na tela.
  lida;

  /// Para o leitor de tela: "Consegue vir hoje?, 14:31, lida".
  String get falado => name;
}

/// O canal ao vivo (`ao_vivo_servidor.dart`); trocado nos testes.
abstract class RedeAoVivo {
  /// As conversas para ouvir agora e se nelas eu sou o cliente. As outras
  /// são desligadas.
  void ouvir(Map<String, bool> conversas);

  /// 'digitando' ou 'parou', de um celular para o outro. Nunca leva texto.
  void mandar(String conversa, String evento, {required bool souCliente});
}

/// RN-372: "digitando…" e até onde a outra pessoa recebeu e leu, por
/// conversa (o número dela no servidor). Só mostra: as mensagens continuam
/// vindo pelas consultas, então sem o ao vivo nada se perde.
class AoVivo extends ChangeNotifier {
  /// Sem sinal novo por este tempo, o "digitando…" some.
  static const some = Duration(seconds: 5);

  /// O sinal sai no máximo uma vez a cada este tempo.
  static const entreSinais = Duration(seconds: 3);

  RedeAoVivo? rede;

  /// Chamado quando uma tela de conversa abre, fecha ou volta para a
  /// frente: os canais e a leitura são conferidos.
  VoidCallback? aoMudarTela;
  void telaMudou() => aoMudarTela?.call();

  // ------------------------------------------------------------------
  // App na tela

  bool _segundoPlano = false;

  /// App fora da tela: nada vira "lida" e o canal desliga.
  bool get segundoPlano => _segundoPlano;
  set segundoPlano(bool v) {
    if (_segundoPlano == v) return;
    _segundoPlano = v;
    if (v) _meuSinal.keys.toList().forEach(pareiDeEscrever);
    notifyListeners();
  }

  // ------------------------------------------------------------------
  // A outra pessoa escreve

  final _digitando = <String, Timer>{};
  final _ocupou = <String, DateTime>{};

  bool digitando(String? conversa) => _digitando.containsKey(conversa);

  /// Sinal que chegou da outra pessoa.
  void sinal(String conversa, String evento) {
    switch (evento) {
      case 'digitando':
        final novo = !digitando(conversa);
        _digitando[conversa]?.cancel();
        _digitando[conversa] = Timer(some, () => _sumir(conversa));
        if (novo) notifyListeners();
      case 'parou':
        _sumir(conversa);
    }
  }

  bool _sumir(String? conversa) {
    final t = _digitando.remove(conversa);
    if (t == null) return false;
    t.cancel();
    notifyListeners();
    return true;
  }

  /// A mensagem chegou: ela ocupa o lugar dos pontinhos.
  void chegouMensagem(String? conversa) {
    if (conversa != null && _sumir(conversa)) {
      _ocupou[conversa] = clock.now();
    }
  }

  /// A última mensagem acabou de ocupar o lugar dos pontinhos?
  bool ocupouOLugar(String? conversa) {
    final em = _ocupou[conversa];
    return em != null &&
        clock.now().difference(em) < const Duration(milliseconds: 300);
  }

  // ------------------------------------------------------------------
  // Eu escrevo

  final _meuSinal = <String, (DateTime, bool)>{};

  /// Digitei (ou ditei) alguma coisa.
  void escrevi(String? conversa, {required bool souCliente}) {
    if (conversa == null || _segundoPlano) return;
    final agora = clock.now();
    final antes = _meuSinal[conversa];
    if (antes != null && agora.difference(antes.$1) < entreSinais) return;
    _meuSinal[conversa] = (agora, souCliente);
    rede?.mandar(conversa, 'digitando', souCliente: souCliente);
  }

  /// Apaguei tudo ou saí da conversa.
  void pareiDeEscrever(String? conversa) {
    final antes = _meuSinal.remove(conversa);
    if (conversa == null || antes == null) return;
    rede?.mandar(conversa, 'parou', souCliente: antes.$2);
  }

  /// Enviei: a mensagem que chega é que tira os pontinhos do outro lado,
  /// para ocupar o lugar deles sem piscar.
  void enviei(String? conversa) => _meuSinal.remove(conversa);

  // ------------------------------------------------------------------
  // Chegou e lida

  final _recebida = <String, DateTime>{};
  final _lida = <String, DateTime>{};
  final _doPedido = <String, String>{};

  /// O número da conversa de um pedido (o pedido novo só sabe o dele).
  String? conversaDo(String? pedido) => _doPedido[pedido];

  /// O que o servidor disse; as horas nunca andam para trás.
  void atualizar(
    String conversa, {
    String? pedido,
    DateTime? recebida,
    DateTime? lida,
  }) {
    if (pedido != null) _doPedido[pedido] = conversa;
    bool maior(Map<String, DateTime> m, DateTime? v) {
      final antes = m[conversa];
      if (v == null || (antes != null && !v.isAfter(antes))) return false;
      m[conversa] = v;
      return true;
    }

    final a = maior(_recebida, recebida);
    final b = maior(_lida, lida);
    if (a || b) notifyListeners();
  }

  /// O risquinho da minha mensagem gravada em [gravada] (nulo = o servidor
  /// ainda não aceitou: só a hora).
  EstadoEnvio? estado(String? conversa, DateTime? gravada) {
    if (gravada == null) return null;
    bool ate(DateTime? v) => v != null && !gravada.isAfter(v);
    if (ate(_lida[conversa])) return EstadoEnvio.lida;
    if (ate(_recebida[conversa])) return EstadoEnvio.chegou;
    return EstadoEnvio.enviada;
  }

  /// Saiu da conta.
  void limpar() {
    for (final t in _digitando.values) {
      t.cancel();
    }
    _digitando.clear();
    _ocupou.clear();
    _meuSinal.clear();
    _recebida.clear();
    _lida.clear();
    _doPedido.clear();
    notifyListeners();
  }
}

final aoVivo = AoVivo();

/// O mesmo, para quem já tem um campo chamado `aoVivo`.
AoVivo get aoVivoAgora => aoVivo;

/// Uma mensagem com a hora, para o chat do profissional (que guarda só
/// texto e lado).
class MensagemComHora {
  MensagemComHora(this.texto, this.minha, this.em, {this.gravada = true});

  final String texto;
  final bool minha;

  /// Hora do servidor; enquanto [gravada] é falso, a hora do aparelho.
  DateTime em;
  bool gravada;
}

/// A hora de cada mensagem da conversa [locais] ((texto, minha)), casando
/// com o [registro] do fim para o começo. O que não casa (marcas do chat,
/// mensagem denunciada) fica sem hora.
List<MensagemComHora?> comHoras(
  List<(String, bool)> locais,
  List<MensagemComHora> registro,
) {
  final r = List<MensagemComHora?>.filled(locais.length, null);
  var ate = registro.length - 1;
  for (var i = locais.length - 1; i >= 0 && ate >= 0; i--) {
    final (texto, minha) = locais[i];
    for (var j = ate; j >= 0; j--) {
      if (registro[j].minha == minha && registro[j].texto == texto) {
        r[i] = registro[j];
        ate = j - 1;
        break;
      }
    }
  }
  return r;
}
