import 'ajuda.dart';

/// Suporte em três níveis (RN-331): o assistente virtual responde na hora
/// e uma pessoa do Tatu assume quando a pessoa pede ("Falar com uma
/// pessoa") ou quando a resposta não resolveu ("Resolveu?" → Não, RN-333).
///
/// PROVISÓRIO: como o pagamento, por trás de uma interface falsa. O
/// assistente responde com os textos da própria Ajuda e a pessoa do Tatu
/// com um texto fixo. Depois entra a IA de verdade (com os dados do caso,
/// RN-333) e a fila do suporte.
abstract class AtendimentoSuporte {
  /// Resposta do assistente virtual a uma mensagem.
  String responder(String mensagem, ConteudoAjuda conteudo);

  /// Primeiro nome de quem do Tatu assume o caso.
  String get pessoa;

  /// O que a pessoa diz ao entrar na conversa.
  String entrada(String nomeDoCliente);
}

class SuporteSimulado implements AtendimentoSuporte {
  /// Sem resposta na Ajuda: o assistente oferece uma pessoa (RN-332: ele
  /// não decide o que não sabe).
  static const semResposta =
      'Ainda não sei responder isso. Uma pessoa do Tatu pode olhar seu '
      'caso: toque em "Falar com uma pessoa".';

  @override
  String responder(String mensagem, ConteudoAjuda conteudo) {
    final palavras = semAcento(mensagem)
        .split(RegExp(r'[^a-z0-9]+'))
        .where((p) => p.length >= 3 && !_comuns.contains(p))
        .toSet();
    if (palavras.isEmpty) return semResposta;
    final artigos = <Artigo>{
      ...conteudo.perguntas,
      for (final a in conteudo.assuntos) ...[...a.artigos, ...a.soNaBusca],
    }.where((a) => a.resumo != null || a.temTexto);
    Artigo? melhor;
    var pontos = 0;
    for (final a in artigos) {
      final texto = semAcento(
        [a.titulo, a.resumo ?? '', for (final s in a.secoes) s.$2].join(' '),
      );
      // A palavra no título vale mais.
      final titulo = semAcento(a.titulo);
      final p = palavras.fold<int>(
        0,
        (t, w) => t + (titulo.contains(w) ? 2 : (texto.contains(w) ? 1 : 0)),
      );
      if (p > pontos) {
        pontos = p;
        melhor = a;
      }
    }
    final a = melhor;
    if (a == null) return semResposta;
    return [
      a.resumo,
      if (a.secoes.isNotEmpty) a.secoes.first.$2,
    ].whereType<String>().join(' ');
  }

  /// Palavras que não dizem o assunto.
  static const _comuns = {
    'nao',
    'sim',
    'que',
    'com',
    'para',
    'uma',
    'meu',
    'minha',
    'por',
    'foi',
    'tem',
    'ele',
    'ela',
    'dos',
    'das',
    'mas',
    'sem',
    'seu',
    'sua',
    'esta',
    'isso',
    'como',
    'quando',
    'qual',
    'pra',
    'mais',
    'nem',
    'ainda',
    'ja',
  };

  @override
  String get pessoa => 'Rafael';

  @override
  String entrada(String nomeDoCliente) =>
      'Oi${nomeDoCliente.isEmpty ? '' : ', $nomeDoCliente'}! Sou o $pessoa, '
      'da equipe do Tatu. Já li a conversa.';
}

/// O atendimento em uso (trocado nos testes).
AtendimentoSuporte suporte = SuporteSimulado();
