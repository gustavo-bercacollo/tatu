/// Medidas só do painel (tela grande). As do app ficam em `TatuMedidas`.
abstract final class MedidasPainel {
  static const larguraMenu = 248.0;
  static const larguraEntrar = 400.0;
  static const margemConteudo = 40.0;
  static const larguraDecisao = 380.0;
  static const alturaFoto = 380.0;
  static const larguraDialogo = 480.0;
  static const avatarLinha = 36.0;

  /// #225: botões ao lado do campo e do título (Suporte).
  static const larguraBotaoLado = 200.0;

  /// #181: botão Liberar na linha do registro.
  static const larguraBotaoMenor = 130.0;

  /// #296: fotos e conversa do caso de retorno.
  static const fotoRetorno = 180.0;
  static const alturaConversa = 420.0;

  /// #268: Dashboard.
  static const larguraDashboardInteira = 900.0; // abaixo disso, metade
  static const alturaBarra = 10.0;
  static const raioBarra = 4.0;
  static const alturaGrafico = 160.0;
  static const alturaMaiorBarra = 130.0;
  static const larguraBarraDia = 24.0;
  static const larguraData = 48.0;
}
