/// Fora do navegador (testes, Android): sem o Maps JavaScript.
/// No navegador vale `mapas_js_web.dart`.
library;

Future<bool> carregarMapsJs(String chave) async => false;

/// Partes do endereço de uma posição: (tipos, nome) de cada parte.
Future<List<(List<String>, String)>?> partesDaPosicao(
  double lat,
  double lng,
) async => null;
