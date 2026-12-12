import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/som/som_mensagem.dart';
import 'atendimento_profissional.dart';
import 'duas_telas/ponte.dart';
import 'prazos.dart';
import 'servico_profissional.dart';

/// RN-302 a RN-305: o profissional aceitou o chamado e espera o cliente
/// escolher (os 3 minutos da RN-21). O chat só abre quando o cliente
/// escolhe; quem abre é a Home do profissional (sempre embaixo da pilha).
class EsperaCliente extends ChangeNotifier {
  /// PROTÓTIPO, sem a janela do cliente (modo duas telas): o cliente
  /// escolhe sozinho depois deste tempo. Nulo nos testes (escolhe à mão).
  static Duration? escolheEm = const Duration(seconds: 6);

  ChamadoNovo? chamado;

  /// Id do chamado no modo duas telas.
  String? idRemoto;

  /// RN-304: o cliente escolheu; a Home abre o chat e limpa.
  ChamadoNovo? escolhido;

  /// RN-305: "A [cliente] escolheu outro profissional." (nome do cliente).
  /// Some com o X ou no próximo chamado.
  ChamadoNovo? escolheuOutroDe;

  /// Issue #169: o aceite não chegou ao servidor (sem internet). Some com o
  /// X ou no próximo chamado.
  ChamadoNovo? semInternetDe;

  DateTime? _fim;
  Timer? _relogio;
  Timer? _simulada;
  StreamSubscription<Recado>? _recados;

  bool get aguardando => chamado != null;

  Duration get restante {
    final fim = _fim;
    if (fim == null) return Duration.zero;
    final r = fim.difference(clock.now());
    return r.isNegative ? Duration.zero : r;
  }

  /// Fração do relógio que falta (1 → 0).
  double get fracao =>
      restante.inMilliseconds / Prazos.escolhaCliente.inMilliseconds;

  /// Aceitou o chamado: começa a contar.
  void comecar(ChamadoNovo c, {String? idRemoto}) {
    _parar();
    chamado = c;
    this.idRemoto = idRemoto;
    escolhido = null;
    escolheuOutroDe = null;
    semInternetDe = null;
    _fim = clock.now().add(Prazos.escolhaCliente);
    _relogio = Timer.periodic(const Duration(seconds: 1), (_) {
      // RN-305: o tempo acabou = escolheu outro.
      if (restante == Duration.zero) return escolheuOutro();
      notifyListeners();
    });
    if (ponte case final p? when idRemoto != null) {
      _recados = p.recados.listen((r) {
        if (r['id'] != this.idRemoto) return;
        if (r['tipo'] == 'escolheu') escolheu();
        if (r['tipo'] == 'sem_internet') aceiteNaoChegou();
        // RN-305/RN-308: escolheu outro ou o tempo dela acabou.
        if (r['tipo'] == 'escolheu_outro' || r['tipo'] == 'tempo_acabou') {
          escolheuOutro();
        }
      });
    } else if (escolheEm case final d?) {
      _simulada = Timer(d, escolheu);
    }
    notifyListeners();
  }

  /// RN-304: som de mensagem, vibração e o chat abre sozinho.
  void escolheu() {
    final c = chamado;
    if (c == null) return;
    _parar();
    escolhido = c;
    // Só agora o atendimento começa (combinar o valor no chat).
    atendimentoProfissional.aceitar(c);
    SomMensagem.tocar();
    HapticFeedback.vibrate();
    notifyListeners();
  }

  /// RN-305: escolheu outro, recusou ou o tempo acabou. Continua online e
  /// não conta como recusa, cancelamento nem abandono.
  void escolheuOutro() {
    final c = chamado;
    if (c == null) return;
    _parar();
    escolheuOutroDe = c;
    notifyListeners();
  }

  /// Issue #169: sem internet, o aceite não valeu: a espera acaba e a Home
  /// diz por quê.
  void aceiteNaoChegou() {
    final c = chamado;
    if (c == null) return;
    _parar();
    semInternetDe = c;
    notifyListeners();
  }

  /// RN-302: desistir na espera não tem penalidade; o pedido segue para
  /// outro profissional.
  void desistir() {
    final id = idRemoto;
    if (chamado == null) return;
    _parar();
    if (id != null) ponte?.enviar({'tipo': 'desistiu', 'id': id});
    notifyListeners();
  }

  void fecharAviso() {
    escolheuOutroDe = null;
    semInternetDe = null;
    notifyListeners();
  }

  /// A Home abriu o chat.
  ChamadoNovo? pegarEscolhido() {
    final c = escolhido;
    escolhido = null;
    return c;
  }

  void _parar() {
    _relogio?.cancel();
    _simulada?.cancel();
    _recados?.cancel();
    _relogio = _simulada = _recados = null;
    chamado = null;
    _fim = null;
  }

  void restaurar() {
    _parar();
    idRemoto = null;
    escolhido = null;
    escolheuOutroDe = null;
    semInternetDe = null;
    notifyListeners();
  }
}

final esperaCliente = EsperaCliente();

/// "2:41".
String relogioEspera(Duration d) {
  final s = (d.inMilliseconds / 1000).ceil();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}
