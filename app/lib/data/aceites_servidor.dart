import 'aceites.dart';
import 'conta.dart';
import 'login.dart';

/// RN-150/RN-151: o aceite dos Termos e da Política fica na conta, no
/// servidor (`20261206000003_aceites.sql`). Antes ficava só na memória e a
/// folha "Atualizamos os Termos de uso" voltava a cada vez que o app abria.

/// A pessoa entrou pelo servidor (fora dos testes e do modo duas telas).
bool get _noServidor => login.ativo && conta.pessoaId != null;

/// RN-151: termina quando a sessão guardada voltou (com os aceites). A
/// Home espera isto antes de conferir se falta aceitar uma versão nova.
Future<void>? aceitesProntos;

/// Liga o envio de cada aceite ao servidor (app de verdade).
void ligarAceitesNoServidor() =>
    AceitesRepo.aoRegistrar = (a) => enviarAceite(a).ignore();

/// Manda um aceite. Sem internet, fica só no aparelho (pede de novo na
/// próxima vez que o app abrir).
Future<void> enviarAceite(Aceite a) async {
  if (!_noServidor) return;
  try {
    await login.chamarFuncao('registrar_aceite', {
      'p_tipo': a.tipo.name,
      'p_versao_termos': a.versaoTermos,
      'p_versao_politica': a.versaoPolitica,
    });
  } on ErroLogin {
    // segue
  }
}

/// Ao entrar ou abrir o app: os aceites que a conta já fez. Esperar antes
/// de abrir a Home, senão a folha de aceite aparece à toa. Falso = não deu
/// para ler (sem internet).
Future<bool> carregarAceites() async {
  if (!_noServidor) return true;
  try {
    final j = await login.chamarFuncao('meus_aceites');
    if (j is! List) return true;
    final dono = conta.chaveDoAceite;
    aceites.doServidor(dono, [
      for (final m in j.cast<Map>())
        Aceite(
          conta: dono,
          tipo: TipoAceite.values.byName(m['tipo'] as String),
          versaoTermos: m['versao_termos'] as String,
          versaoPolitica: m['versao_politica'] as String,
          em: DateTime.parse(m['em'] as String).toLocal(),
        ),
    ]);
    return true;
  } on ErroLogin {
    // Sem internet: fica como está.
    return false;
  }
}
