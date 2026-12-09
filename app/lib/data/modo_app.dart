import 'package:shared_preferences/shared_preferences.dart';

/// Modo em que o app está: pedindo serviço ou trabalhando.
enum ModoApp { cliente, profissional }

/// Pedido do Gustavo (08/12/2026): o app lembra o último modo usado neste
/// aparelho e reabre nele (o profissional como ficou, RN-10). Sem modo salvo,
/// "Como você quer usar o Tatu?" aparece uma vez.
abstract class GuardaModo {
  Future<ModoApp?> ler();
  Future<void> gravar(ModoApp modo);
}

/// No aparelho (app de verdade).
class GuardaModoPreferencias implements GuardaModo {
  static const _chave = 'tatu.modo';

  @override
  Future<ModoApp?> ler() async {
    final v = (await SharedPreferences.getInstance()).getString(_chave);
    return ModoApp.values.where((m) => m.name == v).firstOrNull;
  }

  @override
  Future<void> gravar(ModoApp modo) async =>
      (await SharedPreferences.getInstance()).setString(_chave, modo.name);
}

/// Só em memória (testes).
class GuardaModoMemoria implements GuardaModo {
  ModoApp? modo;

  @override
  Future<ModoApp?> ler() async => modo;

  @override
  Future<void> gravar(ModoApp m) async => modo = m;
}

/// Onde o modo fica guardado (o app de verdade troca pelo do aparelho).
GuardaModo guardaModo = GuardaModoMemoria();

/// Chamado ao abrir a Home de cada modo: esse passa a ser o último usado.
void lembrarModo(ModoApp modo) => guardaModo.gravar(modo).ignore();
