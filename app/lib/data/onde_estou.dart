import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/localizacao.dart';
import 'enderecos.dart';
import 'mapas.dart';
import 'regiao.dart';

/// RN-271: o app pergunta a localização sozinho uma vez neste aparelho.
abstract class GuardaPergunta {
  Future<bool> feita();
  Future<void> marcar();
}

/// No aparelho (app de verdade).
class GuardaPerguntaPreferencias implements GuardaPergunta {
  static const _chave = 'tatu.localizacao.perguntou';

  @override
  Future<bool> feita() async =>
      (await SharedPreferences.getInstance()).getBool(_chave) ?? false;

  @override
  Future<void> marcar() async =>
      (await SharedPreferences.getInstance()).setBool(_chave, true);
}

/// Só na memória (testes).
class GuardaPerguntaMemoria implements GuardaPergunta {
  bool perguntou = false;

  @override
  Future<bool> feita() async => perguntou;

  @override
  Future<void> marcar() async => perguntou = true;
}

/// O que o cartão "perto de você" sabe do lugar (RN-313).
enum Lugar {
  /// Perguntando, lendo a localização ou esperando o servidor.
  procurando,

  /// Não permitiu, localização desligada ou não achou a tempo.
  desconhecido,

  /// O servidor respondeu para um lugar.
  conhecido,
}

/// Onde a pessoa está, para a Home sem endereço em uso (#407, RN-271).
/// RN-278: a posição fica só na memória; nunca vai para registro, painel de
/// erros nem medição.
class OndeEstou extends ChangeNotifier {
  /// Ligado no app de verdade; nos testes, quem precisa liga.
  bool ligado = false;

  GuardaPergunta guarda = GuardaPerguntaMemoria();

  /// Quanto o esqueleto espera antes de "Onde você está?".
  static const limite = Duration(seconds: 10);

  bool _procurando = false;
  bool _tentou = false;
  bool _desistiu = false;
  Timer? _espera;

  /// O lugar achado nesta abertura: a rua é buscada uma vez só.
  Endereco? _achado;

  Lugar get lugar {
    if (regiao.respondeu) return Lugar.conhecido;
    if (enderecos.pontoAtual != null) return Lugar.procurando;
    return ligado && enderecos.atual == null && !_desistiu
        ? Lugar.procurando
        : Lugar.desconhecido;
  }

  void _mudar(bool desistiu) {
    _espera?.cancel();
    if (_desistiu == desistiu) return;
    _desistiu = desistiu;
    notifyListeners();
  }

  void _contarLimite() {
    _espera?.cancel();
    _espera = Timer(limite, () => _mudar(true));
  }

  /// A Home ainda espera os endereços da conta: também tem limite.
  void esperar() {
    if (!ligado || _tentou || _desistiu || (_espera?.isActive ?? false)) return;
    _contarLimite();
  }

  /// A Home sem endereço em uso: pergunta (uma vez por aparelho) e lê.
  Future<void> procurar() async {
    if (!ligado || _procurando || enderecos.atual != null) return;
    if (_achado case final a?) return enderecos.usarAutomatico(a);
    if (_tentou) return;
    await _ler(podeLer);
  }

  /// Voltou para o app: se a pessoa liberou nos Ajustes, lê sem perguntar.
  Future<void> voltou() async {
    if (!ligado || !_tentou || _procurando || _achado != null) return;
    if (enderecos.atual != null) return;
    if (await estadoLocalizacao() != EstadoLocalizacao.liberada) return;
    if (_procurando) return;
    await _ler(() async => true);
  }

  Future<void> _ler(Future<bool> Function() pode) async {
    _procurando = _tentou = true;
    // Enquanto o aviso do celular está aberto, o tempo não conta.
    _espera?.cancel();
    try {
      if (!await pode()) return _mudar(true);
      _contarLimite();
      final g = await enderecos.lerGps(sozinho: true);
      if (g == null) return _mudar(true);
      _espera?.cancel();
      final r = g.rua;
      // Sem número, a rua não vale como endereço: o pedido confirma.
      final completa = r != null && temNumero(r.rua);
      final a = _achado = Endereco(
        id: 'aqui',
        nome: 'Localização atual',
        tipo: TipoEndereco.outro,
        rua: completa ? r.rua : '',
        bairro: r?.bairro ?? '',
        cidade: r?.cidade ?? '',
        lat: g.lat,
        lng: g.lng,
      );
      // Escolheu um endereço enquanto lia: vale o dela.
      if (enderecos.atual == null) enderecos.usarAutomatico(a);
    } catch (_) {
      _mudar(true);
    } finally {
      _procurando = false;
    }
  }

  /// O app pode ler sozinho? Já liberada: sim, sem perguntar. Senão,
  /// pergunta uma vez neste aparelho; depois, só quando a pessoa toca em
  /// "Usar localização atual".
  Future<bool> podeLer() async {
    if (!ligado) return true;
    switch (await estadoLocalizacao()) {
      case EstadoLocalizacao.liberada:
        return true;
      case EstadoLocalizacao.desligada || EstadoLocalizacao.negada:
        return false;
      case EstadoLocalizacao.podePerguntar:
        try {
          if (await guarda.feita()) return false;
          await guarda.marcar();
        } catch (_) {
          return false; // sem onde guardar, perguntaria toda vez
        }
        return perguntarLocalizacao();
    }
  }

  /// Usado nos testes.
  void restaurar() {
    _espera?.cancel();
    ligado = _procurando = _tentou = _desistiu = false;
    _achado = null;
    guarda = GuardaPerguntaMemoria();
  }
}

final ondeEstou = OndeEstou();
