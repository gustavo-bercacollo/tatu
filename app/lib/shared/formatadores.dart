import 'package:flutter/services.dart';

/// Formata só dígitos num molde, ex.: '#### #### #### ####' ou '###.###.###-##'.
/// Use depois de `FilteringTextInputFormatter.digitsOnly`.
class MascaraFormatter extends TextInputFormatter {
  MascaraFormatter(this.molde);

  final String molde;

  int get maxDigitos => '#'.allMatches(molde).length;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final d = newValue.text.length > maxDigitos
        ? newValue.text.substring(0, maxDigitos)
        : newValue.text;
    final b = StringBuffer();
    var i = 0;
    for (final ch in molde.split('')) {
      if (i >= d.length) break;
      if (ch == '#') {
        b.write(d[i++]);
      } else {
        b.write(ch);
      }
    }
    final texto = b.toString();
    return TextEditingValue(
      text: texto,
      selection: TextSelection.collapsed(offset: texto.length),
    );
  }
}

String soDigitos(String s) => s.replaceAll(RegExp(r'\D'), '');

/// Molde do celular brasileiro com DDD: (11) 98888-7777.
const moldeCelular = '(##) #####-####';

/// Formata 11 dígitos como 123.456.789-09.
String formatarCpf(String digitos) => MascaraFormatter('###.###.###-##')
    .formatEditUpdate(
      TextEditingValue.empty,
      TextEditingValue(text: soDigitos(digitos)),
    )
    .text;

/// Formata 11 dígitos como (11) 98888-7777.
String formatarCelular(String digitos) => MascaraFormatter(moldeCelular)
    .formatEditUpdate(
      TextEditingValue.empty,
      TextEditingValue(text: soDigitos(digitos)),
    )
    .text;

/// E-mail com cara de válido (algo@algo.algo).
bool emailValido(String e) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e.trim());

/// 150 → "R$ 150,00"; 1234.5 → "R$ 1.234,50".
String reais(num valor) {
  final centavos = (valor * 100).round();
  final inteiro = (centavos ~/ 100).toString();
  final b = StringBuffer();
  for (var i = 0; i < inteiro.length; i++) {
    if (i > 0 && (inteiro.length - i) % 3 == 0) b.write('.');
    b.write(inteiro[i]);
  }
  final cent = (centavos % 100).toString().padLeft(2, '0');
  return 'R\$ $b,$cent';
}

/// Digitação de reais inteiros: "150" vira "R$ 150".
class ReaisFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var d = soDigitos(newValue.text);
    if (d.length > 5) d = d.substring(0, 5);
    final n = int.tryParse(d) ?? 0;
    final texto = n == 0 ? '' : 'R\$ $n';
    return TextEditingValue(
      text: texto,
      selection: TextSelection.collapsed(offset: texto.length),
    );
  }
}

/// "R$ 1.200,00" → 1200 (texto sem número → 0).
double lerReais(String s) {
  final limpo = s.replaceAll(RegExp(r'[^0-9,]'), '').replaceAll(',', '.');
  return double.tryParse(limpo) ?? 0;
}

/// 40 → "R$ 40" (sem centavos quando o valor é redondo).
String reaisInteiros(num v) => v == v.roundToDouble()
    ? reais(v).replaceFirst(RegExp(r',00$'), '')
    : reais(v);

/// RN-169: tempo de serviço. Até 59 → "25 min"; depois, "1 h 05 min"
/// (hora cheia: "2 h").
String duracaoTrabalho(int minutos) {
  if (minutos < 60) return '$minutos min';
  final h = minutos ~/ 60;
  final m = minutos % 60;
  return m == 0 ? '$h h' : '$h h ${m.toString().padLeft(2, '0')} min';
}

/// Palavras que ficam minúsculas no meio do nome ("João da Silva").
const _ligacoesNome = {'da', 'das', 'de', 'do', 'dos', 'e', 'di', 'du'};

/// Nome sem CAIXA ALTA: cada palavra toda em maiúsculas (2 letras ou
/// mais) vira só com a inicial maiúscula ("MARIA DA SILVA" → "Maria da
/// Silva"). O resto fica como a pessoa escreveu ("McDonald", "Ana").
/// Espaços repetidos viram um só. [sobrenome]: campo só do sobrenome, em
/// que "DA SILVA" vira "da Silva".
String nomeProprio(String nome, {bool sobrenome = false}) {
  final palavras = nome.trim().split(RegExp(r'\s+'));
  return [
    for (final (i, p) in palavras.indexed)
      _semCaixaAlta(p, primeira: i == 0 && !sobrenome),
  ].join(' ');
}

String _semCaixaAlta(String p, {required bool primeira}) {
  final letras = p.replaceAll(RegExp(r'[^\p{L}]', unicode: true), '');
  if (letras.isEmpty || letras != letras.toUpperCase()) return p;
  final minuscula = p.toLowerCase();
  if (!primeira && _ligacoesNome.contains(minuscula)) return minuscula;
  // Uma letra só fica como está ("José A Souza").
  if (letras.length < 2) return p;
  // Inicial maiúscula também depois de hífen e apóstrofo ("Ana-Clara",
  // "D'Ávila").
  return minuscula.replaceAllMapped(
    RegExp(r"(^|[-'’])(\p{L})", unicode: true),
    (m) => '${m[1]}${m[2]!.toUpperCase()}',
  );
}

/// Enquanto digita: a palavra em CAIXA ALTA vira "Maria" assim que a
/// pessoa termina a palavra (espaço). A última palavra é convertida ao
/// salvar, com [nomeProprio].
class NomeSemCaixaAltaFormatter extends TextInputFormatter {
  NomeSemCaixaAltaFormatter({this.sobrenome = false});

  /// Campo só do sobrenome ("DA " vira "da ").
  final bool sobrenome;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final t = newValue.text;
    if (!t.endsWith(' ') || t.length <= oldValue.text.length) return newValue;
    final partes = t.split(' ');
    final novo = [
      for (final (i, p) in partes.indexed)
        p.isEmpty ? p : _semCaixaAlta(p, primeira: i == 0 && !sobrenome),
    ].join(' ');
    if (novo == t) return newValue;
    return TextEditingValue(
      text: novo,
      selection: TextSelection.collapsed(offset: novo.length),
    );
  }
}

/// "1990-04-12" (servidor) → "12/04/1990"; vazio se não houver data.
String dataBr(String? iso) {
  final p = iso?.split('-');
  return p == null || p.length != 3 ? '' : '${p[2]}/${p[1]}/${p[0]}';
}
