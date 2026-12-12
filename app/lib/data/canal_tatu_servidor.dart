import 'guardado/guardados.dart';
import 'canal_tatu.dart';
import 'conta.dart';
import 'login.dart';

/// RN-115 a RN-117: as mensagens do Tatu ficam no servidor
/// (`20261208000001_enderecos_e_canal_tatu.sql`): as boas-vindas de cada
/// perfil, as novidades para todos e até quando a pessoa leu. Antes
/// ficavam só na memória e zeravam ao abrir o app.

/// A pessoa entrou pelo servidor (fora dos testes e do modo duas telas).
bool get _noServidor => login.ativo && conta.pessoaId != null;

/// Liga o envio das boas-vindas e da leitura ao servidor (app de verdade).
void ligarCanalTatuNoServidor() {
  CanalTatu.aoComecar = (c, m) => _chamar('receber_boas_vindas', {
    'p_perfil': c.perfil,
    'p_conteudo': m.toJson(),
  });
  CanalTatu.aoLer = (c) => _chamar('ler_canal_tatu', {'p_perfil': c.perfil});
}

void _chamar(String funcao, Map<String, Object?> p) {
  if (!_noServidor) return;
  login.chamarFuncao(funcao, p).then((_) {}, onError: (_) {}).ignore();
}

/// Ao entrar ou abrir o app: o canal de cada perfil. Depois, quem já tem
/// cadastro e ainda não tem as boas-vindas passa a ter (RN-116).
Future<void> carregarCanalTatu({String? cliente, String? profissional}) async {
  final tudo = <String, Object?>{};
  if (_noServidor) {
    try {
      for (final c in [canalTatu.cliente, canalTatu.profissional]) {
        final j = await login.chamarFuncao('meu_canal_tatu', {
          'p_perfil': c.perfil,
        });
        if (j is! Map) continue;
        aplicarCanalTatu(c, j);
        tudo[c.perfil] = j;
      }
    } on ErroLogin {
      // Sem internet: fica como está. Sem saber o que há no servidor, não
      // cria boas-vindas de novo (issue #168).
      return;
    }
  }
  canalTatu.garantirBoasVindas(cliente: cliente, profissional: profissional);
  // RN-355: as mensagens do Tatu também abrem na hora e sem internet.
  if (tudo.isNotEmpty) guardados.chegou('canal', tudo);
}

/// `meu_canal_tatu` (do servidor ou guardado) no canal [c].
void aplicarCanalTatu(CanalTatu c, Map j) {
  final lido = j['lido_em'];
  c.doServidor([
    for (final m in (j['mensagens'] as List? ?? const [])) ?_mensagem(m),
  ], lido is String ? DateTime.parse(lido).toLocal() : null);
}

/// Uma linha de `meu_canal_tatu`: o conteúdo, com a chave e a hora do
/// servidor. Conteúdo estranho = ignorada.
MensagemTatu? _mensagem(Object? m) {
  if (m is! Map || m['conteudo'] is! Map) return null;
  try {
    return MensagemTatu.fromJson({
      ...(m['conteudo'] as Map).cast<String, dynamic>(),
      'id': m['chave'],
      'em': m['em'],
    });
  } on Object {
    return null;
  }
}
