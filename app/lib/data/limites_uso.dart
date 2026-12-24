import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import 'limites.dart';
import 'limites_servidor.dart';

/// RN-248: limites contra robôs e teste de cartão. No backend, o servidor
/// conta por número, por aparelho e por conta; aqui, o protótipo conta no
/// próprio aparelho.
class LimitesUsoRepo extends ChangeNotifier {
  /// Envios do código de acesso, por número ou e-mail.
  final _codigos = <String, List<DateTime>>{};

  /// Envios do código deste aparelho (qualquer número).
  final _codigosAparelho = <DateTime>[];

  /// Cartões recusados na conta.
  final _cartoesRecusados = <DateTime>[];

  /// Pedidos novos da conta.
  final _pedidos = <DateTime>[];

  /// RN-248: até quando não dá para pedir outro código para [destino]
  /// (nulo = pode). Vale o limite de 15 minutos e o do dia, por número e
  /// por aparelho.
  DateTime? codigoLiberadoEm(String destino, {DateTime? agora}) {
    final hoje = agora ?? clock.now();
    DateTime? libera;
    for (final lista in [
      _codigos[destino] ?? const <DateTime>[],
      _codigosAparelho,
    ]) {
      final janela = lista
          .where((d) => hoje.difference(d) < Limites.janelaCodigos)
          .toList();
      if (janela.length >= Limites.codigosPorJanela) {
        final l = janela.first.add(Limites.janelaCodigos);
        if (libera == null || l.isAfter(libera)) libera = l;
      }
      // RN-344: "no dia" vai de 00:00 a 23:59 de Brasília; libera à
      // meia-noite.
      final inicio = inicioDoDiaBrasilia(hoje);
      final dia = lista.where((d) => !d.isBefore(inicio)).toList();
      if (dia.length >= Limites.codigosPorDia) {
        final l = inicio.add(const Duration(days: 1));
        if (libera == null || l.isAfter(libera)) libera = l;
      }
    }
    return libera;
  }

  /// RN-248: manda o código (devolve falso se passou do limite).
  bool enviarCodigo(String destino, {DateTime? agora}) {
    final hoje = agora ?? clock.now();
    if (codigoLiberadoEm(destino, agora: hoje) != null) return false;
    (_codigos[destino] ??= []).add(hoje);
    _codigosAparelho.add(hoje);
    notifyListeners();
    return true;
  }

  /// O servidor recusou e nenhum código saiu: o último envio não conta.
  void desfazerEnvio(String destino) {
    final daqui = _codigos[destino];
    if (daqui == null || daqui.isEmpty) return;
    _codigosAparelho.remove(daqui.removeLast());
    notifyListeners();
  }

  /// RN-345: códigos errados seguidos, por e-mail ou número.
  final _errosCodigo = <String, int>{};
  final _codigoBloqueado = <String, DateTime>{};

  String _chave(String destino) => destino.trim().toLowerCase();

  /// RN-02/RN-345: o servidor recusou o código. O 5º erro seguido bloqueia
  /// por 15 minutos; depois disso a contagem recomeça.
  void codigoErrado(String destino) {
    final c = _chave(destino);
    final erros = (_errosCodigo[c] ?? 0) + 1;
    if (erros >= Limites.codigosErrados) {
      _errosCodigo.remove(c);
      _codigoBloqueado[c] = clock.now().add(Limites.esperaCodigosErrados);
    } else {
      _errosCodigo[c] = erros;
    }
  }

  /// Acertou: a contagem volta a zero.
  void codigoCerto(String destino) => _errosCodigo.remove(_chave(destino));

  /// Até quando [destino] não pode tentar outro código (nulo = pode).
  DateTime? codigoBloqueadoAte(String destino) {
    final ate = _codigoBloqueado[_chave(destino)];
    return ate != null && clock.now().isBefore(ate) ? ate : null;
  }

  /// RN-248: o banco recusou um cartão desta conta.
  void cartaoRecusado({DateTime? agora}) {
    _cartoesRecusados.add(agora ?? clock.now());
    notifyListeners();
  }

  /// RN-248: com 3 cartões recusados em 24 horas, só Pix até o dia
  /// seguinte. Devolve até quando (nulo = cartão liberado).
  DateTime? soPixAte({DateTime? agora}) {
    final hoje = agora ?? clock.now();
    final recentes = _cartoesRecusados
        .where((d) => hoje.difference(d) < Limites.janelaCartoes)
        .toList();
    if (recentes.length < Limites.cartoesRecusados) return null;
    final ultimo = recentes.last;
    return DateTime(ultimo.year, ultimo.month, ultimo.day + 1);
  }

  bool get soPix => soPixAte() != null;

  /// RN-248: até quando não dá para fazer pedido novo (nulo = pode).
  DateTime? pedidoLiberadoEm({DateTime? agora}) {
    final hoje = agora ?? clock.now();
    final hora = _pedidos
        .where((d) => hoje.difference(d) < const Duration(hours: 1))
        .toList();
    if (hora.length < Limites.pedidosPorHora) return null;
    return hora.first.add(const Duration(hours: 1));
  }

  /// RN-248: conta um pedido novo (devolve falso se passou do limite).
  bool registrarPedido({DateTime? agora}) {
    final hoje = agora ?? clock.now();
    if (pedidoLiberadoEm(agora: hoje) != null) return false;
    _pedidos.add(hoje);
    return true;
  }

  /// RN-274: erros de CPF e data (3 bloqueiam por 15 minutos).
  final _errosCpf = <DateTime>[];

  void erroCpf({DateTime? agora}) => _errosCpf.add(agora ?? clock.now());

  bool get cpfBloqueado {
    final hoje = clock.now();
    return _errosCpf
            .where((d) => hoje.difference(d) < const Duration(minutes: 15))
            .length >=
        3;
  }

  void restaurar() {
    _errosCpf.clear();
    _errosCodigo.clear();
    _codigoBloqueado.clear();
    _codigos.clear();
    _codigosAparelho.clear();
    _cartoesRecusados.clear();
    _pedidos.clear();
    notifyListeners();
  }
}

/// Instância única usada pelo app enquanto não há backend.
final limitesUso = LimitesUsoRepo();
