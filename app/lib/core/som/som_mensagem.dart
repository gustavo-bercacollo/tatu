import 'som.dart';

/// Som de mensagem nova (madeira), quando a pessoa está no app mas fora
/// daquela conversa. Dentro da conversa, a mensagem só aparece.
class SomMensagem {
  static const arquivo = 'sons/mensagem.wav';

  /// Trocado nos testes (sem som de verdade).
  static void Function() tocar = () => tocarSom(arquivo);
}
