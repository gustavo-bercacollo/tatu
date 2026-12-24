/// #112: partes do app que a 1ª versão guarda para depois
/// (`docs/roteiro.md`, "Fica para depois"). A chave vem da configuração do
/// servidor (RN-247), então liga sem versão nova do app.
abstract final class Partes {
  /// RN-144: "Tornar [nome] fixa". Desligada, some só a entrada: quem já
  /// tem um plano continua vendo e cuidando dele.
  static bool planoFixo = false;

  static void aplicarDoServidor(Map<String, Object?> c) {
    final v = c['parte_plano_fixo'];
    if (v is num) planoFixo = v > 0;
  }

  static void restaurar() => planoFixo = false;
}
