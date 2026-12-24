import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Um ponto no mapa (graus).
@immutable
class Posicao {
  const Posicao(this.lat, this.lng, {this.precisao = 0});
  final double lat;
  final double lng;

  /// Raio de erro em metros (0 = não se sabe).
  final double precisao;

  /// #407: só a localização aproximada: serve para saber quem está perto,
  /// não para dizer a rua.
  bool get aproximada => precisao > 100;

  @override
  bool operator ==(Object other) =>
      other is Posicao && other.lat == lat && other.lng == lng;

  @override
  int get hashCode => Object.hash(lat, lng);
}

/// Posição do aparelho pelo GPS (no navegador, a localização do
/// navegador; precisa de HTTPS). Nulo se a pessoa negar ou não der.
/// Trocado nos testes.
Future<Posicao?> Function() pegarPosicao = _gps;

/// #407: a leitura que o app faz sozinho: no Android, sem o aviso "Precisão
/// de local" do Google (ele só cabe quando a pessoa toca em "Usar
/// localização atual"). Nos testes, vale a [pegarPosicao] trocada.
Future<Posicao?> pegarPosicaoSemAviso() =>
    identical(pegarPosicao, _gps) ? _gps(semAviso: true) : pegarPosicao();

Future<Posicao?> _gps({bool semAviso = false}) async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      semLocalizacao.value = true;
      return null;
    }
    var permissao = await Geolocator.checkPermission();
    if (permissao == LocationPermission.denied) {
      permissao = await Geolocator.requestPermission();
    }
    if (permissao == LocationPermission.denied ||
        permissao == LocationPermission.deniedForever) {
      semLocalizacao.value = true;
      return null;
    }
    semLocalizacao.value = false;
    final p = await _ler(semAviso);
    return ultimaPosicao.value = Posicao(
      p.latitude,
      p.longitude,
      precisao: p.accuracy,
    );
  } catch (_) {
    return null;
  }
}

/// A última posição lida (o mapa do Início do profissional).
final ultimaPosicao = ValueNotifier<Posicao?>(null);

/// #275: o aparelho está com a localização desligada ou sem permissão
/// para o Tatu (o Início do profissional online avisa).
final semLocalizacao = ValueNotifier<bool>(false);

/// #242: a pessoa recusou a "Precisão de local" do Google. Sem isto, o
/// aviso do Google voltava a cada leitura (15 s); o GPS do próprio
/// aparelho funciona sem ela. Fica guardado no celular.
bool soGpsDoAparelho = false;
const _chaveSoGps = 'tatu.soGpsDoAparelho';
bool _leuEscolha = false;

Future<void> _lerEscolha() async {
  if (_leuEscolha) return;
  _leuEscolha = true;
  try {
    final g = await SharedPreferences.getInstance();
    soGpsDoAparelho = g.getBool(_chaveSoGps) ?? false;
  } catch (_) {
    // sem onde guardar: vale só enquanto o app está aberto
  }
}

/// Até quando a última posição conhecida ainda vale.
const _recente = Duration(minutes: 5);

/// Duas telas pedindo juntas usam a mesma leitura (um aviso só).
Future<Position>? _lendo;

Future<Position> _ler(bool semAviso) =>
    _lendo ??= _lerAgora(semAviso).whenComplete(() => _lendo = null);

bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

const _limite = Duration(seconds: 20);

Future<Position> _lerAgora(bool semAviso) async {
  if (!_android) {
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: _limite,
      ),
    );
  }
  await _lerEscolha();
  if (!soGpsDoAparelho && !semAviso) {
    try {
      return await _lerPeloGoogle();
    } on TimeoutException {
      // Não respondeu ao aviso (ou o Google não achou o lugar): nesta
      // abertura do app, segue só com o GPS, sem mostrar o aviso de novo.
      soGpsDoAparelho = true;
    } on LocationServiceDisabledException {
      // Recusou: já ficou guardado.
    }
  }
  try {
    return await Geolocator.getCurrentPosition(
      locationSettings: AndroidSettings(
        accuracy: LocationAccuracy.high,
        forceLocationManager: true,
        timeLimit: _limite,
      ),
    );
  } on TimeoutException {
    final u = await Geolocator.getLastKnownPosition();
    if (u == null || DateTime.now().difference(u.timestamp) > _recente) {
      rethrow;
    }
    return u;
  }
}

/// Pelo serviço do Google (mais rápido, mas pode mostrar o aviso dele). A
/// recusa fica guardada mesmo se a pessoa demorar para responder.
Future<Position> _lerPeloGoogle() {
  final leitura = Geolocator.getCurrentPosition(
    locationSettings: AndroidSettings(accuracy: LocationAccuracy.high),
  );
  leitura.then(
    (_) {},
    onError: (Object e) {
      if (e is! LocationServiceDisabledException) return;
      soGpsDoAparelho = true;
      SharedPreferences.getInstance()
          .then((g) => g.setBool(_chaveSoGps, true))
          .ignore();
    },
  );
  return leitura.timeout(_limite);
}

/// O aparelho deixa ler a localização agora (ligada e com permissão), sem
/// pedir nada. Trocado nos testes.
Future<bool> Function() localizacaoLiberada = _liberada;

Future<bool> _liberada() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return false;
    final p = await Geolocator.checkPermission();
    return p == LocationPermission.always || p == LocationPermission.whileInUse;
  } catch (_) {
    return true; // não deu para conferir: não atrapalha
  }
}

/// #407: o que o aparelho deixa agora, sem pedir nada.
enum EstadoLocalizacao { liberada, podePerguntar, desligada, negada }

/// Trocado nos testes.
Future<EstadoLocalizacao> Function() estadoLocalizacao = _estado;

Future<EstadoLocalizacao> _estado() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return EstadoLocalizacao.desligada;
    }
    return switch (await Geolocator.checkPermission()) {
      LocationPermission.always ||
      LocationPermission.whileInUse => EstadoLocalizacao.liberada,
      LocationPermission.deniedForever => EstadoLocalizacao.negada,
      _ => EstadoLocalizacao.podePerguntar,
    };
  } catch (_) {
    return EstadoLocalizacao.negada;
  }
}

/// #407: mostra o aviso do celular. Trocado nos testes.
Future<bool> Function() perguntarLocalizacao = _perguntar;

Future<bool> _perguntar() async {
  try {
    final p = await Geolocator.requestPermission();
    return p == LocationPermission.always || p == LocationPermission.whileInUse;
  } catch (_) {
    return false;
  }
}

/// Pede a permissão; se o sistema não pergunta mais, abre os Ajustes
/// certos (a localização do aparelho ou as permissões do app).
Future<void> liberarLocalizacao() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      if (!kIsWeb) await Geolocator.openLocationSettings();
      return;
    }
    final p = await Geolocator.requestPermission();
    if (p == LocationPermission.deniedForever && !kIsWeb) {
      await Geolocator.openAppSettings();
    }
  } catch (_) {
    // segue: a tela confere de novo ao voltar
  }
}

/// Lê a posição só se já pode (nunca pede nada). Para os mapas.
Future<void> conhecerPosicao() async {
  final pode = await localizacaoLiberada();
  semLocalizacao.value = !pode;
  if (pode) await pegarPosicao();
}
