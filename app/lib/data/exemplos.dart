/// Fase real (desde 05/12/2026): o app abre sem dados de exemplo e sem
/// simulações (ninguém aceita sozinho, nenhum Pix "paga" sozinho). Cada
/// parte passa a usar o servidor (Supabase) na sua fase; parte que ainda
/// não tem servidor fica vazia, nunca com dado inventado.
///
/// Os exemplos continuam só nos testes automáticos e nas capturas do
/// fluxograma: [ligados] começa verdadeiro e `main()` desliga.
abstract final class Exemplos {
  static bool ligados = true;
}
