import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import 'anexos.dart';
import 'duas_telas/lado_cliente.dart';
import 'foto_perfil.dart';
import 'limites.dart';
import 'prazos.dart';

/// O que é preciso para reabrir a tela "Encontramos…" (RN-307) ou buscar
/// de novo (RN-309).
class PedidoEscolha {
  const PedidoEscolha({
    required this.servico,
    required this.endereco,
    required this.descricao,
    required this.distancia,
    required this.indice,
    required this.inicio,
    required this.trocas,
    required this.nome,
    required this.feminino,
    this.anexos = const [],
    this.foto,
  });

  /// RN-05/RN-307: foto ou avatar de quem aceitou (faixa do Início).
  final FotoPerfil? foto;

  /// RN-139: fotos e arquivos do pedido.
  final List<AnexoPedido> anexos;

  final String servico;
  final String endereco;
  final String descricao;
  final bool distancia;

  /// Posição na fila de encontrados e onde ela começou.
  final int indice;
  final int inicio;

  /// RN-239: trocas já usadas neste pedido.
  final int trocas;

  /// Quem aceitou ("Luiza Souza").
  final String nome;
  final bool feminino;

  String get primeiroNome => nome.split(' ').first;

  /// "a Luiza" / "o Carlos".
  String get artigoNome => '${feminino ? 'a' : 'o'} $primeiroNome';

  /// RN-309: "Buscar de novo" ainda cabe nas 3 trocas?
  bool get podeBuscarDeNovo => trocas < Limites.trocasPorPedido;
}

/// RN-306 a RN-309: alguém aceitou e o cliente tem 3 minutos para
/// escolher (RN-21), mesmo com a tela fechada. Sem timer próprio: as telas
/// que mostram o relógio chamam [conferir] a cada segundo (assim nada fica
/// rodando quando nenhuma tela olha).
class EscolhaCliente extends ChangeNotifier {
  PedidoEscolha? pedido;
  DateTime? _fim;

  /// RN-308: o tempo acabou e o pedido ficou salvo.
  bool tempoAcabou = false;

  /// RN-307: esperando a escolha (faixa preta no Início).
  bool get escolhendo => pedido != null && !tempoAcabou;

  Duration get restante {
    final fim = _fim;
    if (fim == null) return Duration.zero;
    final r = fim.difference(clock.now());
    return r.isNegative ? Duration.zero : r;
  }

  double get fracao =>
      restante.inMilliseconds / Prazos.escolhaCliente.inMilliseconds;

  /// A tela "Encontramos…" abriu. Devolve falso quando é a mesma escolha
  /// reaberta pela faixa (o relógio continua de onde estava). [restante]:
  /// quanto falta, contado no servidor (RN-343; nulo = 3 minutos cheios).
  bool comecar(PedidoEscolha p, {Duration? restante}) {
    final atual = pedido;
    if (escolhendo &&
        atual != null &&
        atual.indice == p.indice &&
        atual.servico == p.servico) {
      return false;
    }
    pedido = p;
    tempoAcabou = false;
    _fim = clock.now().add(restante ?? Prazos.escolhaCliente);
    notifyListeners();
    return true;
  }

  /// RN-308/RN-343: o app abriu com o pedido já pausado no servidor.
  void pausar(PedidoEscolha p) {
    pedido = p;
    tempoAcabou = true;
    _fim = null;
    notifyListeners();
  }

  /// Chamado a cada segundo por quem mostra o relógio.
  void conferir() {
    if (escolhendo && restante == Duration.zero) acabou();
  }

  /// RN-308: o profissional é liberado (RN-305) e o pedido fica pausado
  /// (no servidor, até "Buscar de novo" ou "Cancelar pedido").
  void acabou() {
    if (!escolhendo) return;
    tempoAcabou = true;
    _fim = null;
    ladoCliente.tempoAcabou();
    notifyListeners();
  }

  /// Aceitou, trocou, buscou de novo ou cancelou: a escolha terminou.
  void limpar() {
    if (pedido == null) return;
    pedido = null;
    tempoAcabou = false;
    _fim = null;
    notifyListeners();
  }
}

final escolhaCliente = EscolhaCliente();

/// "2:41".
String relogioEscolha(Duration d) {
  final s = (d.inMilliseconds / 1000).ceil();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}
