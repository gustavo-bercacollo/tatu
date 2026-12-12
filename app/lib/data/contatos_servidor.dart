import 'guardado/guardados.dart';
import 'conta.dart';
import 'limites_servidor.dart';
import 'guardado/fila_acoes.dart';
import 'login.dart';
import 'seguranca.dart';

/// Issue #82, RN-329/RN-330: os contatos de confiança ficam na conta, no
/// servidor (`20261208000007_contatos_confianca.sql`). O servidor manda o
/// SMS (por enquanto simulado) e apaga o contato que responde SAIR.

/// A pessoa entrou pelo servidor (fora dos testes e do modo duas telas).
bool get _noServidor => login.ativo && conta.pessoaId != null;

void ligarContatosNoServidor() {
  SegurancaRepo.aoAdicionar = (nome, celular, relacao) async {
    if (!_noServidor) return null;
    final Object? j;
    try {
      j = await login.chamarFuncao('adicionar_contato', {
        'p_nome': nome,
        'p_celular': celular,
        'p_relacao': relacao,
        // RN-352: toque duplo não adiciona duas vezes.
        'p_chave': novaChave(),
      });
    } on ErroLogin catch (e) {
      // Os textos da RN-329 vêm de `mensagensDoServidor`.
      throw ErroContato(e.mensagem);
    }
    final c = ContatoConfianca.fromJson(j);
    if (c == null) throw const ErroContato('Não deu para adicionar agora.');
    return c;
  };
  SegurancaRepo.aoRemover = (id) {
    if (!_noServidor) return;
    // Issue #169: sem internet, sai quando ela voltar.
    filaAcoes.enviar('contato:$id', 'remover_contato', {'p_id': id});
  };
}

/// No Perfil: quantos são, ou nada enquanto o servidor não disse (nunca
/// "0" sem conferir, issue #168).
String? get quantosContatos =>
    guardados.pronto('contatos') ? '${seguranca.contatos.length}' : null;

/// Ao entrar ou abrir o app: os contatos da conta (quem respondeu SAIR já
/// não vem).
Future<void> carregarContatos() async {
  if (!_noServidor) return;
  try {
    final j = await login.chamarFuncao('meus_contatos');
    if (j is! List) return;
    guardados.chegou('contatos');
    seguranca.doServidor([for (final m in j) ?ContatoConfianca.fromJson(m)]);
  } on ErroLogin {
    // Sem internet: fica como está.
  }
}
