import 'dart:async';

import 'package:flutter/foundation.dart';

import '../login.dart';
import 'guardados.dart';

/// Issue #169: ações que já mudaram a tela e precisam chegar ao servidor
/// (ficar offline, cancelar a busca, endereços, notificações…). Sem
/// internet, ficam no cofre e saem sozinhas quando ela volta, também depois
/// de reabrir o app. Só entra aqui o que pode ser repetido sem efeito em
/// dobro.
class FilaAcoes extends ChangeNotifier {
  /// De quanto em quanto tempo tenta de novo.
  static Duration intervalo = const Duration(seconds: 5);

  /// A ação não saiu agora (sem internet) e vai depois.
  static void Function(String alvo)? aoEsperar;

  /// O servidor recusou: a tela precisa voltar a mostrar o que vale.
  static void Function(String alvo, String mensagem)? aoRecusar;

  static const online = 'online';

  /// RN-11: "Receber chamados de" (issue #170).
  static const chamadosDe = 'chamados_de';
  static String cancelar(String pedido) => 'cancelar:$pedido';
  static String desistir(String pedido) => 'desistir:$pedido';

  /// #334: "Sair agora" (RN-55).
  static String sair(String pedido) => 'sair:$pedido';

  /// #335: encerrou o atendimento sem concluir.
  static String encerrar(String pedido) => 'encerrar:$pedido';

  final _itens = <_Acao>[];
  Timer? _timer;
  Future<bool>? _tentando;

  bool get vazia => _itens.isEmpty;

  /// [alvo] ainda não chegou ao servidor.
  bool tem(String alvo) => _itens.any((a) => a.alvo == alvo);

  /// [alvo] já falhou por falta de internet e espera ela voltar.
  bool esperando(String alvo) =>
      _itens.any((a) => a.alvo == alvo && a.esperando);

  /// Manda [funcao]. No mesmo [alvo] só a última vale (ex.: salvar e depois
  /// excluir o mesmo endereço).
  void enviar(String alvo, String funcao, Map<String, Object?> dados) {
    _itens
      ..removeWhere((a) => a.alvo == alvo)
      ..add(_Acao(alvo, funcao, dados));
    _guardar();
    notifyListeners();
    tentar().ignore();
  }

  /// Manda o que está na fila, na ordem; para no primeiro sem internet.
  /// Verdadeiro = não sobrou nada. Chamadas juntas esperam a mesma vez.
  Future<bool> tentar() {
    if (_itens.isEmpty) return Future.value(true);
    return _tentando ??= _mandar().whenComplete(() {
      _tentando = null;
      _agendar();
    });
  }

  Future<bool> _mandar() async {
    while (_itens.isNotEmpty) {
      final a = _itens.first;
      String? recusa;
      try {
        await login.chamarFuncao(a.funcao, a.dados);
      } on ErroSemConexao {
        final novas = [
          for (final x in _itens)
            if (!x.esperando) x,
        ];
        for (final x in novas) {
          x.esperando = true;
        }
        if (novas.isNotEmpty) {
          notifyListeners();
          for (final x in novas) {
            aoEsperar?.call(x.alvo);
          }
        }
        return false;
      } on ErroLogin catch (e) {
        recusa = e.mensagem;
      }
      // Trocada por outra mais nova (ou saiu da conta) durante a resposta:
      // o resultado desta não vale mais.
      if (!_itens.remove(a)) continue;
      _guardar();
      notifyListeners();
      if (recusa != null) aoRecusar?.call(a.alvo, recusa);
    }
    return true;
  }

  void _agendar() {
    _timer?.cancel();
    if (_itens.isEmpty) return;
    _timer = Timer(intervalo, () => tentar().ignore());
  }

  /// Uma gravação por vez: a mais nova nunca é trocada por uma antiga (uma
  /// ação já feita não pode voltar ao reabrir o app).
  Future<void> _gravando = Future.value();
  int _conta = 0;

  void _guardar() {
    final cofre = guardados.cofre;
    if (cofre == null) return;
    final lista = [for (final a in _itens) a.toJson()];
    final conta = _conta;
    _gravando = _gravando.then((_) async {
      if (conta != _conta) return;
      try {
        await cofre.guardar('acoes', lista);
      } catch (_) {
        // Sem cofre: a fila segue na memória.
      }
    });
  }

  /// Ao abrir o app: o que ficou guardado volta, antes de a tela mostrar o
  /// resto.
  Future<void> retomar() async {
    final g = await guardados.cofre?.ler('acoes');
    if (g?.valor case final List l) {
      for (final x in l) {
        if (_Acao.deJson(x) case final a? when !tem(a.alvo)) _itens.add(a);
      }
    }
    _agendar();
    notifyListeners();
  }

  /// Sair da conta: a fila é da conta.
  void esquecer() {
    _timer?.cancel();
    _conta++;
    _itens.clear();
    notifyListeners();
  }
}

class _Acao {
  _Acao(this.alvo, this.funcao, this.dados, {this.esperando = false});

  final String alvo;
  final String funcao;
  final Map<String, Object?> dados;
  bool esperando;

  Map<String, Object?> toJson() => {
    'alvo': alvo,
    'funcao': funcao,
    'dados': dados,
  };

  static _Acao? deJson(Object? j) {
    if (j is! Map) return null;
    final alvo = j['alvo'], funcao = j['funcao'], dados = j['dados'];
    if (alvo is! String || funcao is! String || dados is! Map) return null;
    return _Acao(
      alvo,
      funcao,
      Map<String, Object?>.from(dados),
      esperando: true,
    );
  }
}

final filaAcoes = FilaAcoes();
