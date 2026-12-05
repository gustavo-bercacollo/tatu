/// Números dos valores combinados que ainda são exemplo (ver "Decisões em
/// aberto" em docs/regras-de-negocio.md). Mudou um, muda só aqui.
abstract final class RegrasValor {
  /// RN-89: nenhum valor fica aberto mais que isso. Passou, o app pede
  /// para concluir ou dividir o trabalho em partes.
  static const validade = Duration(days: 7);

  /// RN-229: validade do valor enviado (exemplos; mude só aqui): chamado
  /// imediato e novo valor durante o serviço…
  static const validadeImediata = Duration(minutes: 30);

  /// …e serviço agendado, à distância e plano fixo.
  static const validadeAgendada = Duration(hours: 24);

  /// RN-229: a validade de um valor.
  static Duration validadeDo({bool distancia = false, bool agendado = false}) =>
      distancia || agendado ? validadeAgendada : validadeImediata;

  /// RN-91: parcelamento no cartão a partir deste total…
  static const parcelarAPartirDe = 300.0;

  /// …em até tantas vezes.
  static const maxParcelas = 6;

  /// Opções de parcelas (folha "Pagamento", RN-312): à vista, 2x, 3x e o
  /// máximo.
  static List<int> get opcoesParcelas => {1, 2, 3, maxParcelas}.toList();

  /// RN-91: o total pode ser parcelado?
  static bool podeParcelar(double total) => total >= parcelarAPartirDe;

  /// RN-89: o valor combinado em [combinadoEm] já passou da validade?
  static bool vencido(DateTime combinadoEm, DateTime agora) =>
      agora.difference(combinadoEm) > validade;
}
