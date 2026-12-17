import 'login.dart';

/// #235 (camada 3): quando a IA do celular não sabe a profissão, pergunta
/// ao servidor (Claude Haiku). Só responde nomes da lista [opcoes] (o
/// catálogo). Vazio = não sabe, desligada, sem internet ou limite.
typedef PerguntarIa = Future<List<String>> Function(
  String texto, {
  required bool distancia,
  required List<String> opcoes,
});

/// Nulo nos testes (sem servidor).
PerguntarIa? perguntarIaServidor = _pelaFuncao;

/// O servidor disse que está desligada: não pergunta de novo nesta sessão.
bool _desligada = false;

Future<List<String>> _pelaFuncao(
  String texto, {
  required bool distancia,
  required List<String> opcoes,
}) async {
  if (_desligada) return const [];
  final l = login;
  if (l is! LoginEmailSupabase) return const [];
  try {
    final (_, corpo) = await l.chamarEdge('identificar-profissao', {
      'texto': texto,
      'distancia': distancia,
      'opcoes': opcoes,
    });
    if (corpo['desligada'] == true) _desligada = true;
    final lista = corpo['profissoes'];
    return lista is List
        ? [
            for (final p in lista)
              if (opcoes.contains('$p')) '$p',
          ]
        : const [];
  } catch (_) {
    return const [];
  }
}
