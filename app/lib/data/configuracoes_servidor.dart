import 'limites.dart';
import 'login.dart';

/// RN-247: lê os limites do chat da configuração do servidor (a tabela
/// `configuracoes`). Sem internet, valem os exemplos das regras.
Future<void> carregarConfiguracoes() async {
  try {
    final j = await login.chamarPublica('configuracoes_publicas');
    if (j is Map) Limites.aplicarDoServidor(j.cast<String, Object?>());
  } on ErroLogin {
    // Fica com os números das regras.
  }
}
