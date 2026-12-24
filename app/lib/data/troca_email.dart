import 'package:clock/clock.dart';

/// A troca de e-mail já pedida (RN-373): para onde, e de quem falta o
/// código. Fica na memória para quem fecha o pop-up no meio e abre de novo
/// continuar de onde parou, sem gastar outro envio.
class TrocaDeEmail {
  TrocaDeEmail({required this.de, required this.para}) : falta = de ?? para;

  /// O código vale isto a partir do envio (igual ao servidor).
  static const validade = Duration(minutes: 10);

  static TrocaDeEmail? _aberta;

  /// O e-mail da conta quando pediu (nulo = conta sem e-mail).
  final String? de;
  final String para;

  /// O e-mail de quem falta conferir o código.
  String falta;
  DateTime _enviado = clock.now();

  void enviouOutro() => _enviado = clock.now();

  /// A que ainda vale para a conta com o e-mail [atual].
  static TrocaDeEmail? aberta(String? atual) {
    final t = _aberta;
    if (t == null || t.de != atual) return null;
    return clock.now().difference(t._enviado) < validade ? t : null;
  }

  static TrocaDeEmail abrir({required String? de, required String para}) =>
      _aberta = TrocaDeEmail(de: de, para: para);

  static void encerrar() => _aberta = null;
}
