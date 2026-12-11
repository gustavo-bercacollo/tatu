import 'package:clock/clock.dart';

import 'aviso_limite_chat.dart';
import 'limites.dart';
import 'limites_servidor.dart';

/// RN-347: o app conta o que a própria pessoa mandou em cada conversa e
/// bloqueia ANTES de enviar: a mensagem (ou o arquivo) que passaria do
/// limite nunca entra na conversa nem chega ao servidor. O servidor segue
/// como reserva (outro aparelho, relógio diferente, limite do dia).
class LimiteChat {
  static const _janelaMensagens = Duration(seconds: 60);
  static const _janelaArquivos = Duration(minutes: 10);

  final _mensagens = <String, List<DateTime>>{};
  final _arquivos = <String, List<DateTime>>{};
  final _totalArquivos = <String, int>{};

  List<DateTime> _recentes(
    Map<String, List<DateTime>> m,
    String chave,
    Duration janela,
  ) {
    final agora = clock.now();
    final l = m.putIfAbsent(chave, () => []);
    l.removeWhere((t) => !t.add(janela).isAfter(agora));
    return l;
  }

  /// Verdadeiro e já conta a mensagem; falso: mostra o cartão amarelo e
  /// trava o enviar até a mais antiga das últimas 60 s completar 60 s.
  bool podeEnviarMensagem(String chave) {
    final l = _recentes(_mensagens, chave, _janelaMensagens);
    if (Limites.mensagensPorMinuto > 0 &&
        l.length >= Limites.mensagensPorMinuto) {
      avisoLimiteChat.recusou(
        textoLimite('muitas_mensagens', null),
        l.first.add(_janelaMensagens),
      );
      return false;
    }
    l.add(clock.now());
    return true;
  }

  /// Igual para foto e arquivo: 10 a cada 10 minutos e 100 por pedido. O
  /// aviso não trava o campo de mensagem (só o arquivo fica barrado).
  bool podeEnviarArquivo(String chave) {
    if ((_totalArquivos[chave] ?? 0) >= Limites.arquivosPorChat) {
      avisoLimiteChat.recusou(
        textoLimite('arquivos_do_chat', null),
        null,
        travar: false,
      );
      return false;
    }
    final l = _recentes(_arquivos, chave, _janelaArquivos);
    if (l.length >= Limites.arquivosPor10Min) {
      final libera = l.first.add(_janelaArquivos);
      avisoLimiteChat.recusou(
        textoLimite('muitos_arquivos', libera),
        libera,
        travar: false,
      );
      return false;
    }
    l.add(clock.now());
    _totalArquivos[chave] = (_totalArquivos[chave] ?? 0) + 1;
    return true;
  }

  void restaurar() {
    _mensagens.clear();
    _arquivos.clear();
    _totalArquivos.clear();
  }
}

final limiteChat = LimiteChat();
