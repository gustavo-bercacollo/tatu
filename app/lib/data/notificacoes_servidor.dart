import 'conta.dart';
import 'guardado/fila_acoes.dart';
import 'login.dart';
import 'notificacoes.dart';
import 'notificacoes_profissional.dart';

/// Issue #82: as escolhas de notificação (cliente e profissional) ficam na
/// conta, no servidor (`20261208000006_notificacoes.sql`). Antes ficavam
/// só na memória e voltavam ao padrão ao abrir o app de novo.

/// A pessoa entrou pelo servidor (fora dos testes e do modo duas telas).
bool get _noServidor => login.ativo && conta.pessoaId != null;

/// Liga o envio de cada mudança ao servidor (app de verdade). Sem
/// internet, a mudança vai quando ela voltar (issue #169).
void ligarNotificacoesNoServidor() {
  NotificacoesRepo.aoMudar = (d) => _salvar('cliente', d);
  NotificacoesProfissionalRepo.aoMudar = (d) => _salvar('profissional', d);
}

void _salvar(String modo, Map<String, Object?> dados) {
  if (!_noServidor) return;
  // As escolhas vão todas juntas: sem ter lido as da conta, mandar estas
  // apagaria as outras. A tela volta ao padrão e a pessoa é avisada.
  if (_lidasDe != conta.pessoaId) {
    Future.microtask(() {
      if (modo == 'cliente') {
        notificacoes.voltarAoPadrao();
      } else {
        notificacoesProfissional.voltarAoPadrao();
      }
      FilaAcoes.aoRecusar?.call(
        'notificacoes:$modo',
        const ErroSemConexao().mensagem,
      );
    });
    return;
  }
  filaAcoes.enviar('notificacoes:$modo', 'salvar_notificacoes', {
    'p_modo': modo,
    'p_dados': dados,
  });
}

/// A conta de quem as escolhas já vieram do servidor.
String? _lidasDe;

/// Ao entrar ou abrir o app: as escolhas guardadas na conta.
Future<void> carregarNotificacoes() async {
  if (!_noServidor) return;
  try {
    final j = await login.chamarFuncao('minhas_notificacoes');
    if (j is! Map) return;
    _lidasDe = conta.pessoaId;
    notificacoes.doServidor(j['cliente']);
    notificacoesProfissional.doServidor(j['profissional']);
  } on ErroLogin {
    // Sem internet: fica como está.
  }
}
