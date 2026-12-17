import 'dart:math';

import 'catalogo_servicos.dart';

/// #235: a IA do celular lê a descrição contra o catálogo inteiro
/// (nome, sinônimos e especialidades de cada profissão; RN-161), sem
/// internet e sem custo. Devolve as profissões mais prováveis com a nota.

/// Minúsculas e sem acento.
String semAcento(String s) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const para = 'aaaaaeeeeiiiiooooouuuuc';
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    final i = de.indexOf(ch);
    b.write(i < 0 ? ch : para[i]);
  }
  return b.toString();
}

/// Palavras que não dizem nada sobre o serviço.
const _vazias = {
  'para',
  'pra',
  'pro',
  'com',
  'sem',
  'que',
  'uma',
  'umas',
  'uns',
  'meu',
  'minha',
  'meus',
  'minhas',
  'seu',
  'sua',
  'esta',
  'esse',
  'essa',
  'isso',
  'isto',
  'aqui',
  'casa',
  'tem',
  'ter',
  'tenho',
  'preciso',
  'precisa',
  'quero',
  'queria',
  'gostaria',
  'alguem',
  'muito',
  'mais',
  'menos',
  'tudo',
  'nada',
  'onde',
  'como',
  'quando',
  'porque',
  'por',
  'pelo',
  'pela',
  'dos',
  'das',
  'nos',
  'nas',
  'num',
  'numa',
  'ele',
  'ela',
  'eles',
  'elas',
  'voce',
  'estou',
  'estao',
  'ficou',
  'fica',
  'deu',
  'dar',
  'fazer',
  'faz',
  'feito',
  'servico',
  'servicos',
  'problema',
  'urgente',
  'hoje',
  'agora',
  'ainda',
  'tambem',
  'todo',
  'toda',
  'todos',
  'todas',
  'bem',
  'mal',
  'sim',
  'nao',
  'ja',
  'so',
  'outro',
  'outra',
  'novo',
  'nova',
  'geral',
  'tipo',
  'coisa',
  'coisas',
  'parte',
  'lado',
  'dia',
  'dias',
  'vez',
  'vezes',
  'ate',
  'depois',
  'antes',
  'sobre',
  'entre',
  'qual',
  'quais',
  'algum',
  'alguma',
  'cada',
  'pode',
  'poder',
  'consegue',
  'ajuda',
  'ajudar',
  // Cômodos dizem onde é, não quem resolve ("torneira da cozinha").
  'cozinha', 'sala', 'quarto', 'quartos', 'quintal', 'varanda', 'garagem',
  'corredor', 'lavanderia', 'escritorio', 'apartamento', 'apto',
};

/// Palavras curtas que importam ("painel de TV", "ar-condicionado").
const _curtas = {'tv', 'ar'};

/// "vazando", "vazamento" e "vazou" viram "vaz…": o começo da palavra
/// (5 letras; palavras curtas ficam inteiras), sem o plural.
String raiz(String palavra) {
  var p = palavra;
  if (p.length > 4 && p.endsWith('s')) p = p.substring(0, p.length - 1);
  return p.length > 5 ? p.substring(0, 5) : p;
}

/// As raízes das palavras que importam no texto.
Set<String> raizes(String texto) => {
  for (final w in semAcento(texto).split(RegExp(r'[^a-z0-9]+')))
    if ((w.length >= 3 || _curtas.contains(w)) && !_vazias.contains(w)) raiz(w),
};

class _Indice {
  _Indice(this.profissoes, this.pesos);
  final List<ProfissaoCatalogo> profissoes;

  /// Raiz → (índice da profissão → peso).
  final Map<String, Map<int, double>> pesos;
}

_Indice? _cache;
Object? _cacheDe;

_Indice _indice(List<(String, List<ProfissaoCatalogo>)> segmentos) {
  if (_cache != null && identical(_cacheDe, segmentos)) return _cache!;
  final todas = [for (final s in segmentos) ...s.$2];
  final pesos = <String, Map<int, double>>{};
  void por(int i, String texto, double peso) {
    for (final r in raizes(texto)) {
      final m = pesos.putIfAbsent(r, () => {});
      m[i] = max(m[i] ?? 0, peso);
    }
  }

  for (final (i, p) in todas.indexed) {
    por(i, p.nome, 3);
    for (final s in p.sinonimos) {
      por(i, s, 2.5);
    }
    for (final e in p.especialidades) {
      por(i, e, 1.5);
    }
  }
  // Raiz que aparece em muitas profissões ("instalação", "conserto")
  // pesa menos.
  final n = todas.length;
  for (final m in pesos.values) {
    final idf = log((n + 1) / (m.length + 0.5)) / log(n + 1);
    m.updateAll((_, v) => v * idf);
  }
  _cacheDe = segmentos;
  return _cache = _Indice(todas, pesos);
}

/// Profissões com nota, da maior para a menor. [distancia]: só as que
/// atendem à distância; senão, só as do local (RN-92).
List<(String, double)> notasDoCatalogo(
  String texto, {
  required List<(String, List<ProfissaoCatalogo>)> segmentos,
  bool distancia = false,
}) {
  if (segmentos.isEmpty) return const [];
  final ind = _indice(segmentos);
  final notas = <int, double>{};
  for (final r in raizes(texto)) {
    ind.pesos[r]?.forEach((i, v) => notas[i] = (notas[i] ?? 0) + v);
  }
  // Palavra igual (não só o começo) vale um pouco mais: "máquina" não é
  // "maquiador".
  final palavras = {
    for (final w in semAcento(texto).split(RegExp(r'[^a-z0-9]+')))
      if (w.length >= 3) w,
  };
  notas.updateAll((i, v) {
    final p = semAcento(
      [
        ind.profissoes[i].nome,
        ...ind.profissoes[i].sinonimos,
        ...ind.profissoes[i].especialidades,
      ].join(' '),
    ).split(RegExp(r'[^a-z0-9]+')).toSet();
    final iguais = palavras.where(p.contains).length;
    return v * (iguais > 0 ? 1.0 + 0.25 * iguais : 0.7);
  });
  final lista = [
    for (final MapEntry(:key, :value) in notas.entries)
      if (distancia ? ind.profissoes[key].remoto : ind.profissoes[key].local)
        (ind.profissoes[key].nome, value),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  return lista;
}

/// Decisão sobre as notas: certeza (uma ganha com folga), dúvida (2 ou 3
/// perto) ou nada (nota baixa demais).
abstract final class RegrasLeitura {
  /// Nota mínima para palpitar.
  static const minimo = 1.2;

  /// A primeira precisa de 1,6× a segunda para ser certeza.
  static const folga = 1.6;

  /// Na dúvida, entram as que têm pelo menos 60% da primeira.
  static const perto = 0.6;
}

List<String> decidir(List<(String, double)> notas) {
  if (notas.isEmpty || notas.first.$2 < RegrasLeitura.minimo) return const [];
  final primeira = notas.first.$2;
  if (notas.length == 1 || primeira >= notas[1].$2 * RegrasLeitura.folga) {
    return [notas.first.$1];
  }
  return [
    for (final (nome, nota) in notas.take(3))
      if (nota >= primeira * RegrasLeitura.perto) nome,
  ];
}

/// #235 (camada 2): texto sem sentido ("dkfsjofdsjf dsifjosdfj", só
/// números, vazio) não vai para a IA do servidor, que custa.
bool semSentido(String texto) {
  final palavras = semAcento(texto)
      .split(RegExp(r'[^a-z]+'))
      .where((w) => w.isNotEmpty)
      .toList();
  if (palavras.length < 3) return true;
  var boas = 0;
  for (final w in palavras) {
    if (_pareceReal(w)) boas++;
  }
  return boas < max(2, (palavras.length * 0.6).ceil());
}

bool _pareceReal(String w) {
  if (w.length == 1) return 'aeo'.contains(w);
  // Letra repetida 3 vezes seguidas ("aaaa", "kkkk").
  if (RegExp(r'(.)\1\1').hasMatch(w)) return false;
  // Pedaço repetido ("asdasd", "qweqwe") ou letras vizinhas no teclado.
  if (RegExp(r'^(.{2,3})\1+$').hasMatch(w)) return false;
  if (RegExp(r'qwe|wer|asd|sdf|dfg|fgh|ghj|hjk|jkl|zxc|xcv|cvb|vbn')
      .hasMatch(w)) {
    return false;
  }
  final vogais = RegExp(r'[aeiou]').allMatches(w).length;
  if (vogais == 0) return false;
  // Português quase nunca tem 4 consoantes seguidas.
  if (RegExp(r'[^aeiou]{4,}').hasMatch(w)) return false;
  // Palavras longas com poucas vogais ("dkfsjofdsjf").
  if (w.length >= 6 && vogais / w.length < 0.3) return false;
  return true;
}
