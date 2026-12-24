import 'package:clock/clock.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// RN-370: "Oi, eu sou o Tatu!" aparece uma vez neste aparelho, para quem
/// ainda não tem conta.
abstract class GuardaApresentacao {
  Future<bool> feita();
  Future<void> marcar();
}

/// No aparelho (app de verdade).
class GuardaApresentacaoPreferencias implements GuardaApresentacao {
  static const _chave = 'tatu.oi.apresentado';

  @override
  Future<bool> feita() async =>
      (await SharedPreferences.getInstance()).getBool(_chave) ?? false;

  @override
  Future<void> marcar() async =>
      (await SharedPreferences.getInstance()).setBool(_chave, true);
}

/// Não guarda nada (testes): cada abertura é a primeira.
class GuardaApresentacaoNenhuma implements GuardaApresentacao {
  @override
  Future<bool> feita() async => false;

  @override
  Future<void> marcar() async {}
}

/// Onde fica guardado (o app de verdade troca pelo aparelho).
GuardaApresentacao guardaApresentacao = GuardaApresentacaoNenhuma();

/// RN-370: o oi de quem não tem conta. Tudo aqui é lido antes da 1ª tela,
/// porque a Home decide o oi na hora.
class ApresentacaoTatu {
  /// O Tatu já se apresentou, ou já houve conta neste aparelho.
  bool feita = false;

  /// Há sessão guardada: a pessoa tem conta, mesmo que o app ainda não saiba
  /// qual. Nunca vê o oi de quem não tem.
  bool temSessao = false;

  /// Ao abrir o app, antes da 1ª tela.
  Future<void> carregar(Future<bool> Function() sessao) async {
    try {
      feita = await guardaApresentacao.feita();
    } catch (_) {
      feita = true; // sem onde ler: cumprimenta pela hora
    }
    try {
      temSessao = await sessao();
    } catch (_) {
      temSessao = true; // na dúvida, só a pergunta
    }
    if (temSessao) marcar();
  }

  void marcar() {
    if (feita) return;
    feita = true;
    guardaApresentacao.marcar().catchError((Object _) {}).ignore();
  }

  /// A pessoa saiu da conta: não é mais novidade para ela.
  void saiuDaConta() {
    temSessao = false;
    marcar();
  }

  /// O texto do oi, já com a exclamação (o "Oi, Ana" não tem).
  String get texto => feita ? saudacaoDaHora() : 'Oi, eu sou o Tatu!';
}

final apresentacaoTatu = ApresentacaoTatu();

/// Pela hora do celular: dia das 5h às 11h59, tarde das 12h às 17h59, noite
/// das 18h às 4h59.
String saudacaoDaHora() => switch (clock.now().hour) {
  >= 5 && < 12 => 'Bom dia!',
  >= 12 && < 18 => 'Boa tarde!',
  _ => 'Boa noite!',
};
