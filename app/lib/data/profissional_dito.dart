import 'dart:math';

import 'catalogo_servicos.dart';
import 'leitura_catalogo.dart';

/// #441 (RN-256): o cliente disse qual profissional quer ("preciso de um
/// garçom", "chama uma diarista", ou só "eletricista"). Isso vence a
/// pontuação das palavras. Só o nome solto no meio da história não vale
/// ("o pintor quebrou o vidro"): precisa ser um pedido.

/// Verbos de pedir, pelo começo ("preciso", "precisando", "chamar"…).
final _pedir = RegExp(
  r'^(precis|quer|gostari|busc|procur|cham|mand|contrat|necessit|solicit|'
  r'arrum|arranj|envi|pedi|peco|indic)',
);

/// "Chamei", "mandou": já foi, não é um pedido.
final _passado = RegExp(r'(ei|ou|aram|eram|iram)$');

bool _ePedido(String w) => _pedir.hasMatch(w) && !_passado.hasMatch(w);

/// "O pintor quebrou…", "meu encanador sumiu": conta uma história.
const _conhecido = {'o', 'a', 'os', 'as', 'meu', 'minha', 'esse', 'essa'};

/// Palavras que cabem entre o pedido e o nome ("quero contratar um bom…").
const _enfeites = {
  'algum', 'alguma', 'alguem', 'profissional', 'profissionais', 'servico', //
  'servicos', 'trabalho', 'ajuda', 'urgente', 'urgencia', 'urgentemente',
  'rapido', 'logo', 'hoje', 'amanha', 'agora', 'bom', 'boa', 'otimo', 'otima',
  'favor', 'gentileza', 'por', 'uma', 'uns', 'umas', 'dois', 'duas', 'tres',
  'para', 'pra', 'mim', 'aqui', 'casa', 'minha', 'meu', 'que', 'seja', 'com',
  'ola', 'oi', 'dia', 'tarde', 'noite', 'moco', 'moca', 'so', 'apenas',
  'somente', 'tem', 'disponivel', 'mais', 'outro', 'outra', 'ou', 'tambem',
};

/// Terminação de quem faz ("pedreiro", "contador", "diarista"), para não
/// confundir com a atividade ("pintura", "chave").
final _quemFaz = RegExp(r'(eir|dor|sor|tor|ist|er)$');

/// Sem plural nem gênero: "garçons" e "garçom", "pintora" e "pintor".
String _base(String w) {
  var p = w;
  if (p.length > 4 && p.endsWith('s')) p = p.substring(0, p.length - 1);
  if (p.length > 5 && p.endsWith('ore')) p = p.substring(0, p.length - 1);
  if (p.length > 4 && RegExp(r'[ao]$').hasMatch(p)) {
    p = p.substring(0, p.length - 1);
  }
  return p.endsWith('m') ? '${p.substring(0, p.length - 1)}n' : p;
}

List<String> _palavras(String s) => [
  for (final w in semAcento(s).split(RegExp(r'[^a-z0-9]+')))
    if (w.isNotEmpty) w,
];

class _Termo {
  _Termo(this.palavras, {required this.quemFaz, this.generico = false});
  final List<String> palavras;

  /// Falso: atividade ("limpeza"); só vale se for o pedido inteiro.
  final bool quemFaz;

  /// Só o começo do nome ("professor", "técnico"): várias profissões.
  final bool generico;
  final Set<String> profissoes = {};

  late final List<String> bases = [for (final p in palavras) _base(p)];
}

class _Nomes {
  _Nomes(this.termos, this.conhecidas);

  /// Os mais compridos primeiro ("designer de interiores" antes de
  /// "designer").
  final List<_Termo> termos;

  /// Toda palavra do catálogo: "chuveiro" não é "chaveiro" mal escrito, e
  /// "churrasqueira" é a coisa, não quem assa.
  final Set<String> conhecidas;
}

final _cache = <bool, (Object, _Nomes)>{};

_Nomes _nomes(
  List<(String, List<ProfissaoCatalogo>)> segmentos,
  bool distancia,
) {
  if (_cache[distancia] case (final de, final nomes)
      when identical(de, segmentos)) {
    return nomes;
  }
  final termos = <String, _Termo>{};
  void por(String texto, String nome, {bool? quemFaz, bool generico = false}) {
    final p = _palavras(texto);
    if (p.isEmpty) return;
    final chave = '$generico ${p.map(_base).join(' ')}';
    final faz = quemFaz ?? p.any((w) => _quemFaz.hasMatch(_base(w)));
    termos
        .putIfAbsent(chave, () => _Termo(p, quemFaz: faz, generico: generico))
        .profissoes
        .add(nome);
  }

  final conhecidas = <String>{};
  for (final (_, profissoes) in segmentos) {
    for (final p in profissoes) {
      conhecidas.addAll([
        for (final t in [p.nome, ...p.sinonimos, ...p.especialidades])
          ..._palavras(t),
      ]);
      if (distancia ? !p.remoto : !p.local) continue;
      por(p.nome, p.nome, quemFaz: true);
      // "Garçom / garçonete", "Manicure e pedicure".
      final partes = p.nome.split(
        p.nome.contains(' de ') ? ' / ' : RegExp(r' / | e '),
      );
      if (partes.length > 1) {
        for (final x in partes) {
          por(x, p.nome, quemFaz: true);
        }
      }
      for (final s in p.sinonimos) {
        por(s, p.nome);
      }
      final nome = _palavras(p.nome);
      if (nome.length > 1 &&
          (_quemFaz.hasMatch(_base(nome.first)) || nome.first == 'tecnico')) {
        por(nome.first, p.nome, quemFaz: true, generico: true);
      }
    }
  }
  final lista = termos.values.toList()
    ..sort((a, b) {
      final n = b.palavras.length.compareTo(a.palavras.length);
      return n != 0 ? n : (a.generico ? 1 : 0) - (b.generico ? 1 : 0);
    });
  final nomes = _Nomes(lista, conhecidas);
  _cache[distancia] = (segmentos, nomes);
  return nomes;
}

/// Uma letra trocada, a mais ou a menos ("marcineiro", "eletrecista").
bool _quaseIgual(String a, String b) {
  if (min(a.length, b.length) < 6 || a[0] != b[0]) return false;
  if ((a.length - b.length).abs() > 1) return false;
  var i = 0;
  while (i < a.length && i < b.length && a[i] == b[i]) {
    i++;
  }
  final ra = a.substring(i), rb = b.substring(i);
  if (ra.isEmpty || rb.isEmpty) return true;
  return ra.substring(1) == rb.substring(1) ||
      ra.substring(1) == rb ||
      ra == rb.substring(1);
}

/// As profissões que o cliente pediu pelo nome, na ordem do texto. Vazio =
/// não pediu nenhuma (vale a leitura normal). Mais de uma: citou duas
/// ("eletricista ou encanador") ou disse só "professor", "técnico".
List<String> profissionaisDitos(
  String texto, {
  required List<(String, List<ProfissaoCatalogo>)> segmentos,
  bool distancia = false,
}) {
  final nomes = _nomes(segmentos, distancia);
  final ditos = <String>{};
  for (final frase in semAcento(texto).split(RegExp(r'[.,;:!?\n]+'))) {
    final w = _palavras(frase);

    bool enfeite(String x) =>
        x.length <= 2 || _enfeites.contains(x) || int.tryParse(x) != null;

    bool casa(_Termo t, int i, {required bool quase}) {
      if (i + t.palavras.length > w.length) return false;
      if (quase && t.palavras.length > 1) return false;
      for (var k = 0; k < t.palavras.length; k++) {
        final p = w[i + k];
        if (p == t.palavras[k]) continue;
        final novo = !nomes.conhecidas.contains(p);
        if (quase) {
          if (!novo || !_quaseIgual(_base(p), t.bases[k])) return false;
        } else if (_base(p) != t.bases[k] ||
            (!novo &&
                p.endsWith('a') &&
                !t.palavras[k].endsWith('a') &&
                !nomes.termos.any((x) => x.palavras.contains(p)))) {
          return false;
        }
      }
      return true;
    }

    _Termo? em(int i) {
      for (final quase in const [false, true]) {
        for (final t in nomes.termos) {
          if (casa(t, i, quase: quase)) return t;
        }
      }
      return null;
    }

    // Vale do começo da frase ou depois de um pedido, só com enfeites no
    // caminho. "Não preciso de…" desliga até o próximo pedido.
    var pedindo = true, verbo = false;
    for (var i = 0; i < w.length;) {
      final t = em(i);
      if (t != null) {
        final fim = i + t.palavras.length;
        final resto = [...w.take(i), ...w.skip(fim)];
        final inteiro = resto.every((x) => enfeite(x) || _ePedido(x));
        final historia = !verbo && i > 0 && _conhecido.contains(w[i - 1]);
        if (pedindo && (!historia || inteiro) && (t.quemFaz || inteiro)) {
          if (t.generico && t.profissoes.length > 1) {
            ditos.addAll(_escolherGenerico(t, texto, segmentos, distancia));
          } else {
            ditos.addAll(t.profissoes);
          }
          i = fim;
          continue;
        }
      }
      if (_ePedido(w[i])) {
        verbo = true;
        pedindo = i == 0 || !const {'nao', 'nem', 'sem'}.contains(w[i - 1]);
      } else if (!enfeite(w[i])) {
        pedindo = verbo = false;
      }
      i++;
    }
  }
  return ditos.take(3).toList();
}

/// "Professor de inglês", "técnico pra geladeira": o resto do texto escolhe
/// entre as que começam assim.
List<String> _escolherGenerico(
  _Termo t,
  String texto,
  List<(String, List<ProfissaoCatalogo>)> segmentos,
  bool distancia,
) {
  final notas = [
    for (final n in notasDoCatalogo(
      texto,
      segmentos: segmentos,
      distancia: distancia,
    ))
      if (t.profissoes.contains(n.$1)) n,
  ];
  return decidir(notas);
}
