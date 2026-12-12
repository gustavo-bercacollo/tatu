import 'package:shared_preferences/shared_preferences.dart';

/// Issue #165: a dica do botão "Ficar online" aparece uma vez neste
/// aparelho. Sem isto ela voltava a cada abertura do app.
abstract class GuardaDica {
  Future<bool> vista();
  Future<void> marcar();
}

/// No aparelho (app de verdade).
class GuardaDicaPreferencias implements GuardaDica {
  static const _chave = 'tatu.dica.ficar_online';

  @override
  Future<bool> vista() async =>
      (await SharedPreferences.getInstance()).getBool(_chave) ?? false;

  @override
  Future<void> marcar() async =>
      (await SharedPreferences.getInstance()).setBool(_chave, true);
}

/// Não guarda nada (testes): cada abertura é a primeira.
class GuardaDicaNenhuma implements GuardaDica {
  @override
  Future<bool> vista() async => false;

  @override
  Future<void> marcar() async {}
}

/// Onde a dica vista fica guardada (o app de verdade troca pelo aparelho).
GuardaDica guardaDica = GuardaDicaNenhuma();
