import 'limites.dart';
import 'login.dart';
import 'partes.dart';
import 'raio_busca.dart';

/// RN-247: lê os limites do chat, as etapas da busca (RN-19), o teto do
/// deslocamento (RN-250) e as partes escondidas (#112) da configuração do servidor (a tabela
/// `configuracoes`). Sem internet, valem os exemplos das regras.
Future<void> carregarConfiguracoes() async {
  try {
    final j = await login.chamarPublica('configuracoes_publicas');
    if (j is Map) {
      final c = j.cast<String, Object?>();
      Limites.aplicarDoServidor(c);
      RaioBusca.aplicarDoServidor(c);
      Partes.aplicarDoServidor(c);
    }
  } on ErroLogin {
    // Fica com os números das regras.
  }
}
