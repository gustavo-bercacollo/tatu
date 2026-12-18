import 'package:flutter/foundation.dart';

import '../core/localizacao.dart';
import 'exemplos.dart';

import 'package:url_launcher/url_launcher.dart';

/// No celular, direto no app do Waze (o link do site podia abrir o
/// navegador antes, #264); no navegador, pelo site.
String get _waze => kIsWeb ? 'https://waze.com/ul' : 'waze://';

/// App usado em "Abrir rota".
enum AppNavegacao { perguntar, google, waze, apple }

extension AppNavegacaoTexto on AppNavegacao {
  String get nome => switch (this) {
    AppNavegacao.perguntar => 'Perguntar sempre',
    AppNavegacao.google => 'Google Maps',
    AppNavegacao.waze => 'Waze',
    AppNavegacao.apple => 'Apple Mapas',
  };

  /// Link da rota até [endereco] no app (abre no navegador se não houver).
  /// Com [lugar], vai no ponto certo (o nome da rua se repete na cidade).
  Uri link(String endereco, {Posicao? lugar}) {
    if (lugar != null) {
      final p = '${lugar.lat},${lugar.lng}';
      return Uri.parse(switch (this) {
        AppNavegacao.waze => '$_waze?ll=$p&navigate=yes',
        AppNavegacao.apple => 'https://maps.apple.com/?daddr=$p',
        _ =>
          'https://www.google.com/maps/dir/?api=1&destination=$p'
              '&travelmode=driving&dir_action=navigate',
      });
    }
    final e = Uri.encodeComponent(endereco);
    return switch (this) {
      AppNavegacao.waze => Uri.parse('$_waze?q=$e&navigate=yes'),
      AppNavegacao.apple => Uri.parse('https://maps.apple.com/?daddr=$e'),
      _ => Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$e'),
    };
  }

  /// Onde baixar o app.
  Uri get loja => switch (this) {
    AppNavegacao.waze => Uri.parse(
      'https://play.google.com/store/apps/details?id=com.waze',
    ),
    AppNavegacao.apple => Uri.parse('https://apps.apple.com/app/id915056765'),
    _ => Uri.parse(
      'https://play.google.com/store/apps/details?id=com.google.android.apps.maps',
    ),
  };
}

/// Rota e localização do profissional.
class NavegacaoRepo extends ChangeNotifier {
  NavegacaoRepo() {
    restaurar();
    // Nos exemplos, a 1ª ida até o cliente pede para ativar a localização.
    localizacaoAtiva = !Exemplos.ligados;
  }

  AppNavegacao preferido = AppNavegacao.perguntar;

  /// Apps oferecidos: o Apple Mapas só existe nos aparelhos da Apple.
  List<AppNavegacao> get opcoes => [
    AppNavegacao.google,
    AppNavegacao.waze,
    if (Exemplos.ligados ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS)
      AppNavegacao.apple,
  ];

  /// Vê no aparelho se o Waze está instalado (o Google Maps abre também
  /// pelo navegador). Antes o app dizia "não está instalado" a todos.
  Future<void> conferirInstalados() async {
    if (Exemplos.ligados) return;
    instalados = {
      ...opcoes.where((a) => a != AppNavegacao.waze),
      if (kIsWeb || await temWaze()) AppNavegacao.waze,
    };
  }

  /// Apps instalados no celular (nos exemplos: sem o Waze).
  Set<AppNavegacao> instalados = {AppNavegacao.google, AppNavegacao.apple};

  bool localizacaoAtiva = true;

  void restaurar() {
    preferido = AppNavegacao.perguntar;
    instalados = {AppNavegacao.google, AppNavegacao.apple};
    localizacaoAtiva = true;
    notifyListeners();
  }

  /// #242: confere no aparelho se a localização está liberada.
  Future<bool> conferirLocalizacao() async {
    if (!Exemplos.ligados) ativarLocalizacao(await localizacaoLiberada());
    return localizacaoAtiva;
  }

  void escolher(AppNavegacao a) {
    preferido = a;
    notifyListeners();
  }

  void ativarLocalizacao([bool ativa = true]) {
    localizacaoAtiva = ativa;
    notifyListeners();
  }
}

final navegacao = NavegacaoRepo();

/// Trocado nos testes.
Future<bool> Function() temWaze = () async {
  try {
    return await canLaunchUrl(Uri.parse('waze://'));
  } catch (_) {
    return false;
  }
};
