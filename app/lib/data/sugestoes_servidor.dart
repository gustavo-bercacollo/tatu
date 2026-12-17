import 'arquivos_servidor.dart';
import 'conta.dart';
import 'login.dart';
import 'sugestoes_tatu.dart';

/// #231 (RN-173): a sugestão vai ao servidor e chega ao Painel do time. O
/// print sobe antes, para a pasta da pessoa (`sugestoes/<pessoa>/...`).
/// Falhou: lança [ErroLogin] e a tela avisa (nada é dado como enviado).
Future<void> enviarSugestaoAoServidor(Sugestao s) async {
  String? caminho;
  final a = arquivos;
  final eu = conta.pessoaId;
  final p = s.print;
  if (p != null && a != null && eu != null) {
    caminho = '$eu/${nomeNovo(p)}';
    await a.enviar('sugestoes', caminho, p, tipo: tipoDaImagem(p));
  }
  await login.chamarFuncao('enviar_sugestao', {
    'p_modo': s.modo.name,
    'p_tipo': switch (s.tipo) {
      TipoSugestao.ideia => 'ideia',
      TipoSugestao.algoNaoFunciona => 'algo_nao_funciona',
      TipoSugestao.outro => 'outro',
    },
    'p_texto': s.texto,
    'p_print': caminho,
    'p_versao': s.versao,
    'p_aparelho': s.aparelho,
  });
}
