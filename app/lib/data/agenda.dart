import 'agenda_nativa.dart' if (dart.library.js_interop) 'agenda_web.dart';

/// Um contato da agenda do celular (RN-329, tela 62).
class ContatoAgenda {
  const ContatoAgenda(this.nome, this.numeros);

  final String nome;

  /// Os números como estão na agenda (com máscara, +55…).
  final List<String> numeros;
}

/// A agenda do celular. Android/iPhone: lista os contatos para a tela
/// "Escolher contato" (pede a permissão só na primeira vez; o sistema
/// lembra a resposta). Navegador: o seletor do próprio celular devolve um
/// contato já escolhido (Chrome no Android).
abstract class AgendaCelular {
  /// Dá para abrir a agenda aqui.
  bool get disponivel;

  /// O sistema mostra o seletor dele (sem a nossa lista).
  bool get seletorDoSistema => false;

  /// Todos os contatos com celular, em ordem de nome. Nulo = sem
  /// permissão.
  Future<List<ContatoAgenda>?> contatos();

  /// Seletor do sistema: o contato escolhido (nulo = cancelou).
  Future<ContatoAgenda?> escolherNoSistema() async => null;
}

/// Trocada nos testes e nas capturas.
AgendaCelular agenda = criarAgenda();
