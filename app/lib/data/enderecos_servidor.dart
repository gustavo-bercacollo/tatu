import 'conta.dart';
import 'enderecos.dart';
import 'guardado/guardados.dart';
import 'login.dart';

/// RN-274/RN-327: os endereços salvos e o em uso ficam na conta, no
/// servidor (`20261208000001_enderecos_e_canal_tatu.sql`). Antes ficavam
/// só na memória e sumiam ao abrir o app de novo.

/// A pessoa entrou pelo servidor (fora dos testes e do modo duas telas).
bool get _noServidor => login.ativo && conta.pessoaId != null;

/// Liga o envio de cada mudança ao servidor (app de verdade). Sem
/// internet, a mudança fica só no aparelho.
void ligarEnderecosNoServidor() {
  EnderecosRepo.aoSalvar = (e) =>
      _chamar('salvar_endereco', {'p_chave': e.id, 'p_dados': e.toJson()});
  EnderecosRepo.aoExcluir = (id) =>
      _chamar('excluir_endereco', {'p_chave': id});
  EnderecosRepo.aoUsar = (e) =>
      _chamar('usar_endereco', {'p_dados': e?.toJson()});
}

void _chamar(String funcao, Map<String, Object?> p) {
  if (!_noServidor) return;
  login.chamarFuncao(funcao, p).then((_) {}, onError: (_) {}).ignore();
}

/// Ao entrar ou abrir o app: os endereços da conta.
Future<void> carregarEnderecos() async {
  if (!_noServidor) return;
  try {
    final j = await login.chamarFuncao('meus_enderecos');
    if (j is! Map) return;
    aplicarEnderecos(j);
    // RN-355: o cofre guarda a cada mudança (Guardados).
    guardados.chegou('enderecos');
  } on ErroLogin {
    // Sem internet: fica como está.
  }
}

/// `meus_enderecos` (do servidor ou guardado) na tela.
void aplicarEnderecos(Map j) {
  final salvos = [
    for (final m in (j['salvos'] as List? ?? const [])) ?Endereco.fromJson(m),
  ];
  enderecos.doServidor(salvos, Endereco.fromJson(j['atual']));
}
