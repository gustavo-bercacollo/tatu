import 'package:flutter/foundation.dart';

import 'foto_perfil.dart';

/// Mensagem que chegou com o app aberto em outra tela (#278).
@immutable
class MensagemChegou {
  const MensagemChegou({
    required this.nome,
    required this.texto,
    required this.doProfissional,
    this.foto,
    this.pedido,
  });

  /// Quem mandou.
  final String nome;
  final String texto;
  final FotoPerfil? foto;

  /// Pedido da conversa (para abrir ao tocar).
  final String? pedido;

  /// Chegou para o modo profissional desta conta.
  final bool doProfissional;
}

/// #278: o aviso do topo. Só a última mensagem aparece.
class AvisoMensagem extends ChangeNotifier {
  MensagemChegou? _atual;
  MensagemChegou? get atual => _atual;

  void chegou(MensagemChegou m) {
    _atual = m;
    notifyListeners();
  }

  void fechar() {
    if (_atual == null) return;
    _atual = null;
    notifyListeners();
  }
}

final avisoMensagem = AvisoMensagem();

/// Ao abrir o app, o que chegou com ele fechado não vira aviso: só o que
/// acabou de chegar.
const avisoMensagemRecente = Duration(minutes: 2);
