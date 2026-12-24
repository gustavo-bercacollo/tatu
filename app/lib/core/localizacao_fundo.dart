import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'localizacao.dart';

/// RN-337: localização do profissional online com o app fechado. Só no
/// app do Android, com a permissão "Permitir sempre": a posição vai a cada
/// 5 minutos e fica o aviso fixo "Você está online no Tatu". No navegador
/// e sem a permissão, nada (os chamados usam a última localização, RN-338).
/// Trocado nos testes.
abstract class LocalizacaoFundo {
  /// O aparelho consegue mandar a localização com o app fechado.
  bool get possivel;

  /// Já tem a permissão "Permitir sempre".
  Future<bool> temSempre();

  /// Pede "Permitir sempre" ao sistema. Verdadeiro se deu.
  Future<bool> pedirSempre();

  /// O pedido "Permitir sempre" já foi explicado neste aparelho (só na
  /// primeira vez que fica online).
  Future<bool> jaExplicou();
  Future<void> marcarExplicado();

  /// Manda cada posição nova (a cada 5 min, também em segundo plano).
  void ligar(void Function(Posicao p) aoMudar);
  void desligar();

  /// #261: a caminho do cliente, a posição segue com outro app aberto
  /// (Waze…). Basta a permissão "durante o uso": começa com o Tatu na
  /// tela e fica o aviso fixo. Enquanto vale, a do online espera.
  /// [noLocal]: esperando na porta (RN-253); só muda o texto do aviso.
  void ligarCaminho(void Function(Posicao p) aoMudar, {bool noLocal = false});
  void desligarCaminho();
}

/// Nos testes e capturas, nada (o app de verdade liga a do aparelho em
/// `comecarSemExemplos`).
LocalizacaoFundo localizacaoFundo = SemLocalizacaoFundo();

class SemLocalizacaoFundo implements LocalizacaoFundo {
  @override
  bool get possivel => false;
  @override
  Future<bool> temSempre() async => false;
  @override
  Future<bool> pedirSempre() async => false;
  @override
  Future<bool> jaExplicou() async => true;
  @override
  Future<void> marcarExplicado() async {}
  @override
  void ligar(void Function(Posicao p) aoMudar) {}
  @override
  void desligar() {}
  @override
  void ligarCaminho(void Function(Posicao p) aoMudar, {bool noLocal = false}) {}
  @override
  void desligarCaminho() {}
}

/// A do aparelho (geolocator).
class LocalizacaoFundoAparelho implements LocalizacaoFundo {
  static const _chave = 'tatu.explicouLocalizacaoSempre';
  static const intervalo = Duration(minutes: 5);
  static const intervaloCaminho = Duration(seconds: 10);

  StreamSubscription<Position>? _assinatura;
  void Function(Posicao p)? _online;
  void Function(Posicao p)? _caminho;
  bool _noLocal = false;
  Future<void> _fila = Future.value();

  @override
  bool get possivel =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<bool> temSempre() async {
    if (!possivel) return false;
    try {
      return await Geolocator.checkPermission() == LocationPermission.always;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> pedirSempre() async {
    if (!possivel) return false;
    try {
      var p = await Geolocator.checkPermission();
      // O Android pede primeiro "durante o uso" e depois "o tempo todo".
      if (p == LocationPermission.denied) {
        p = await Geolocator.requestPermission();
      }
      if (p == LocationPermission.whileInUse) {
        p = await Geolocator.requestPermission();
      }
      return p == LocationPermission.always;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> jaExplicou() async {
    try {
      return (await SharedPreferences.getInstance()).getBool(_chave) ?? false;
    } catch (_) {
      return true; // sem onde guardar: não insiste
    }
  }

  @override
  Future<void> marcarExplicado() async {
    try {
      await (await SharedPreferences.getInstance()).setBool(_chave, true);
    } catch (_) {
      // segue
    }
  }

  @override
  void ligar(void Function(Posicao p) aoMudar) {
    _online = aoMudar;
    _refazer();
  }

  @override
  void desligar() {
    _online = null;
    _refazer();
  }

  @override
  void ligarCaminho(void Function(Posicao p) aoMudar, {bool noLocal = false}) {
    _caminho = aoMudar;
    _noLocal = noLocal;
    _refazer();
  }

  @override
  void desligarCaminho() {
    if (_caminho == null) return;
    _caminho = null;
    _refazer();
  }

  /// O aviso fixo do Android. O Android só usa a forma do ícone pequeno: o
  /// ícone do app, que é um quadrado cheio, virava um quadrado preto (#322).
  static ForegroundNotificationConfig avisoFixo({
    required bool aCaminho,
    bool noLocal = false,
  }) => ForegroundNotificationConfig(
    notificationIcon: const AndroidResource(
      name: 'ic_aviso',
      defType: 'drawable',
    ),
    notificationTitle: noLocal
        ? 'Você está no endereço'
        : aCaminho
        ? 'Você está a caminho'
        : 'Você está online no Tatu',
    notificationText: noLocal
        ? 'O tempo de espera está contando.'
        : aCaminho
        ? 'O cliente acompanha sua chegada no mapa.'
        : 'Recebendo chamados perto de você.',
    setOngoing: true,
    enableWakeLock: true,
  );

  /// O aparelho só tem uma escuta por vez: a de agora acaba antes de
  /// começar a outra (uma de cada vez, na ordem).
  void _refazer() =>
      _fila = _fila.then((_) => _trocar()).catchError((Object _) {});

  Future<void> _trocar() async {
    await _assinatura?.cancel();
    _assinatura = null;
    final caminho = _caminho;
    final aoMudar = caminho ?? _online;
    if (!possivel || aoMudar == null) return;
    _assinatura = Geolocator.getPositionStream(
      locationSettings: AndroidSettings(
        accuracy: LocationAccuracy.high,
        forceLocationManager: soGpsDoAparelho,
        intervalDuration: caminho != null ? intervaloCaminho : intervalo,
        foregroundNotificationConfig: avisoFixo(
          aCaminho: caminho != null,
          noLocal: caminho != null && _noLocal,
        ),
      ),
    ).listen((p) => aoMudar(Posicao(p.latitude, p.longitude)), onError: (_) {});
  }
}
