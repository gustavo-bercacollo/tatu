import 'package:flutter/foundation.dart';

import 'foto_perfil.dart';

/// O que o outro lado fez com o app aberto em outra tela: mensagem (#278),
/// valor, a caminho, chegou, cancelou… (#285).
@immutable
class MensagemChegou {
  const MensagemChegou({
    required this.nome,
    required this.texto,
    required this.doProfissional,
    this.foto,
    this.pedido,
    this.abreAtendimento = false,
    this.abreRetorno = false,
    this.abreEncerrado = false,
    this.jaNaTela,
    this.titulo,
  });

  /// No lugar do nome ("Dê notícias para a Ana", RN-103).
  final String? titulo;

  /// A novidade já está na tela? A mensagem que esperou outro aviso confere
  /// de novo antes de aparecer (RN-360).
  final bool Function()? jaNaTela;

  /// RN-367: tocar abre a página do retorno, nunca o chat.
  final bool abreRetorno;

  /// #335: tocar abre o pedido encerrado, com o valor cobrado.
  final bool abreEncerrado;

  /// Tocar abre o acompanhamento do pedido, não a conversa.
  final bool abreAtendimento;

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

/// #285: as telas do atendimento (acompanhamento, andamento, conclusão) que
/// estão abertas; cada uma diz se está na frente. Nelas a novidade já
/// aparece, sem o aviso do topo.
final telasDoAtendimento = <bool Function()>{};
bool get atendimentoNaTela => telasDoAtendimento.any((f) => f());

/// Ao abrir o app, o que chegou com ele fechado não vira aviso: só o que
/// acabou de chegar.
const avisoMensagemRecente = Duration(minutes: 2);
