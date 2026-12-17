import 'login.dart';
import 'sugestoes_profissao.dart';

/// #233 (RN-162): profissão sugerida vai ao Painel do time.
class SugestoesProfissaoSupabase implements SugestoesProfissaoServidor {
  @override
  Future<void> sugerir(String nome) =>
      login.chamarFuncao('sugerir_profissao', {'p_nome': nome});

  @override
  Future<List<Map<String, dynamic>>> minhas() async {
    final r = await login.chamarFuncao('minhas_sugestoes_profissao');
    return [
      for (final j in (r as List? ?? const []))
        Map<String, dynamic>.from(j as Map),
    ];
  }
}
