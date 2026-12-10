import 'package:flutter/services.dart';

/// RN-342: limite da descrição do pedido ("O que está acontecendo?").
/// Números de exemplo (RN-247).
abstract final class RegrasDescricao {
  /// Máximo de caracteres, contando o texto do ditado (RN-137).
  static const maximo = 500;

  /// O contador aparece a partir daqui.
  static const contadorDesde = 400;

  static const textoColadoCortado =
      'Cortamos em 500 caracteres. Mande o resto no chat.';
  static const textoDitadoParou =
      'O ditado parou em 500 caracteres. Mande o resto no chat.';

  /// "100 restantes" (a partir de 400); nulo antes disso.
  static String? contador(int usados) {
    if (usados < contadorDesde) return null;
    final faltam = (maximo - usados).clamp(0, maximo);
    return faltam == 1 ? '1 restante' : '$faltam restantes';
  }

  /// Corta em [maximo] (ditado e texto vindo de fora).
  static String cortar(String texto) =>
      texto.length <= maximo ? texto : texto.substring(0, maximo);
}

/// RN-342: no limite o campo para de aceitar texto; colar algo maior entra
/// cortado e chama [aoCortar] (o aviso "Cortamos em 500 caracteres…").
class LimiteDescricao extends TextInputFormatter {
  LimiteDescricao({required this.aoCortar});

  final void Function() aoCortar;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue antes,
    TextEditingValue depois,
  ) {
    const max = RegrasDescricao.maximo;
    if (depois.text.length <= max) return depois;
    // Digitando no limite: não entra mais nada.
    if (depois.text.length - antes.text.length <= 1) return antes;
    // Colou: entra só o que cabe.
    final cabe = max - antes.text.length + _selecionado(antes);
    if (cabe <= 0) {
      aoCortar();
      return antes;
    }
    final inicio = antes.selection.isValid
        ? antes.selection.start
        : antes.text.length;
    final fim = antes.selection.isValid
        ? antes.selection.end
        : antes.text.length;
    final colado = depois.text.substring(
      inicio,
      inicio + depois.text.length - antes.text.length + (fim - inicio),
    );
    final parte = colado.substring(0, cabe.clamp(0, colado.length));
    final texto = antes.text.replaceRange(inicio, fim, parte);
    aoCortar();
    return TextEditingValue(
      text: texto,
      selection: TextSelection.collapsed(offset: inicio + parte.length),
    );
  }

  static int _selecionado(TextEditingValue v) =>
      v.selection.isValid ? v.selection.end - v.selection.start : 0;
}
