import 'dart:math' as math;

/// Domínios que a maioria usa (RN-373): só estes viram sugestão.
const _conhecidos = [
  'gmail.com',
  'hotmail.com',
  'outlook.com',
  'icloud.com',
  'yahoo.com',
  'yahoo.com.br',
  'live.com',
  'uol.com.br',
  'bol.com.br',
  'terra.com.br',
];

/// Existem de verdade e se parecem com os de cima: nunca são erro.
const _tambemExistem = {
  'mail.com',
  'email.com',
  'ymail.com',
  'gmx.com',
  'msn.com',
  'me.com',
  'aol.com',
  'live.com.br',
  'hotmail.com.br',
  'outlook.com.br',
  'yahoo.com.ar',
  'yahoo.com.mx',
};

/// "ana@gmailcom" → "ana@gmail.com" (RN-373). Só para domínio conhecido
/// com o ponto faltando ou até 2 letras de diferença; nulo = nada a sugerir.
/// É tudo no celular.
String? sugestaoDeEmail(String email) {
  final e = email.trim();
  final arroba = e.indexOf('@');
  if (arroba < 1 || arroba != e.lastIndexOf('@') || e.contains(' ')) {
    return null;
  }
  final dominio = e.substring(arroba + 1).toLowerCase();
  if (dominio.isEmpty ||
      _conhecidos.contains(dominio) ||
      _tambemExistem.contains(dominio)) {
    return null;
  }
  String? melhor;
  var menor = 3;
  for (final c in _conhecidos) {
    // Nome curto ("uol", "live"): com 2 letras trocadas já é outro domínio.
    final maximo = c.split('.').first.length <= 4 ? 1 : 2;
    final d = c.replaceAll('.', '') == dominio.replaceAll('.', '')
        ? 0
        : _diferenca(dominio, c);
    if (d <= maximo && d < menor) {
      menor = d;
      melhor = c;
    }
  }
  return melhor == null ? null : '${e.substring(0, arroba)}@$melhor';
}

/// Letras a mais, a menos, trocadas ou invertidas entre [a] e [b].
int _diferenca(String a, String b) {
  final t = List.generate(
    a.length + 1,
    (i) => List.generate(b.length + 1, (j) => i == 0 ? j : (j == 0 ? i : 0)),
  );
  for (var i = 1; i <= a.length; i++) {
    for (var j = 1; j <= b.length; j++) {
      final igual = a[i - 1] == b[j - 1] ? 0 : 1;
      t[i][j] = math.min(
        math.min(t[i - 1][j] + 1, t[i][j - 1] + 1),
        t[i - 1][j - 1] + igual,
      );
      if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]) {
        t[i][j] = math.min(t[i][j], t[i - 2][j - 2] + 1);
      }
    }
  }
  return t[a.length][b.length];
}
