import 'dart:async';

import '../core/localizacao.dart';
import 'conta.dart';
import 'guardado/fila_acoes.dart';
import 'login.dart';
import 'seguranca.dart';

/// Issue #333, RN-51/RN-52: o alerta silencioso no servidor
/// (`20261223000003_alerta_silencioso.sql`). O time recebe e-mail e vê no
/// Painel, com a posição enquanto o app estiver aberto. Os contatos de
/// confiança ainda não recebem nada (SMS, #134).
abstract final class AlertaServidor {
  /// De quanto em quanto tempo a posição vai, com o alerta ativo.
  static Duration intervaloPosicao = const Duration(seconds: 15);

  static final _relogios = <String, Timer>{};

  static void ligar() {
    SegurancaRepo.aoAlertar = _acionar;
    SegurancaRepo.aoAlertaSair = _mandarPosicoes;
    SegurancaRepo.aoEncerrarAlerta = _encerrar;
    SegurancaRepo.aoSair = _sair;
    SegurancaRepo.saidaEsperando = (cliente, pedido) =>
        filaAcoes.esperando(_alvoSaida(cliente, pedido));
  }

  static Future<String?> _acionar(bool cliente, String? pedido) async {
    if (!login.ativo || conta.pessoaId == null) return null;
    try {
      final id = await login.chamarFuncao('acionar_alerta', {
        'p_modo': cliente ? 'cliente' : 'profissional',
        'p_pedido': pedido,
      });
      return id is String ? id : null;
    } catch (_) {
      // Qualquer falha é "não saiu": o app nunca diz que avisou sem saber.
      return null;
    }
  }

  static String _alvoSaida(bool cliente, String? pedido) =>
      FilaAcoes.sair(pedido ?? (cliente ? 'cliente' : 'profissional'));

  /// #334, RN-55 (`20261224000002_sair_do_atendimento.sql`). Pela fila:
  /// quem sai por segurança não pode depender da internet daquela hora.
  static void _sair(bool cliente, String? pedido) {
    filaAcoes.enviar(_alvoSaida(cliente, pedido), 'sair_do_atendimento', {
      'p_modo': cliente ? 'cliente' : 'profissional',
      'p_pedido': pedido,
    });
  }

  static void _encerrar(String id) {
    _relogios.remove(id)?.cancel();
    // Issue #169: sem internet, sai quando ela voltar.
    filaAcoes.enviar('alerta:$id', 'encerrar_alerta', {'p_id': id});
  }

  static void _mandarPosicoes(String id) {
    if (_relogios.containsKey(id)) return;
    _relogios[id] = Timer.periodic(
      intervaloPosicao,
      (_) => _posicao(id).ignore(),
    );
    _posicao(id).ignore();
  }

  static Future<void> _posicao(String id) async {
    if (!seguranca.alertaVale(id)) {
      _relogios.remove(id)?.cancel();
      return;
    }
    // O alerta é silencioso: nunca pede permissão na tela.
    if (!await localizacaoLiberada()) return;
    final p = await pegarPosicao();
    if (p == null || !seguranca.alertaVale(id)) return;
    try {
      final vale = await login.chamarFuncao('posicao_do_alerta', {
        'p_id': id,
        'p_lat': p.lat,
        'p_lng': p.lng,
      });
      // O time já tratou, ou passou do tempo.
      if (vale == false) {
        _relogios.remove(id)?.cancel();
        seguranca.alertaAcabou(id);
      }
    } on ErroLogin {
      // Tenta de novo na próxima vez.
    }
  }

  /// Ao abrir o app: o alerta que continua valendo volta para a tela.
  static Future<void> carregar() async {
    if (!login.ativo || conta.pessoaId == null) return;
    try {
      final l = await login.chamarFuncao('meus_alertas');
      if (l is! List) return;
      for (final a in l) {
        if (a case {'id': final String id, 'modo': final String modo}) {
          // Encerrado aqui, ainda na fila para o servidor.
          if (filaAcoes.tem('alerta:$id')) continue;
          seguranca.retomarAlerta(id, cliente: modo == 'cliente');
        }
      }
    } on ErroLogin {
      // Sem internet: fica como está.
    }
  }
}
