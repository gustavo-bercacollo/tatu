import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'ditado.dart';

/// RN-137/RN-138: ditado de verdade, com o reconhecimento de fala do
/// próprio aparelho (Android e iPhone; no link, o do navegador). Sem
/// custo e sem chave. O Tatu não guarda nem envia áudio: só o texto
/// volta.
class DitadoAparelho implements Ditado {
  final _fala = SpeechToText();

  /// O aparelho não tem reconhecimento de fala (o microfone avisa).
  bool semReconhecimento = false;

  StreamController<String>? _saida;
  String _idioma = 'pt-BR';

  /// O texto das escutas anteriores: o aparelho para sozinho depois de
  /// um silêncio; a escuta recomeça e o texto continua.
  String _antes = '';
  String _agora = '';
  bool _ouvindo = false;

  @override
  Future<bool> permitir() async {
    // Na primeira vez o aparelho pergunta pelo microfone.
    final ok = await _fala.initialize(onError: _erro, onStatus: _situacao);
    if (!ok) semReconhecimento = await _fala.hasPermission;
    return ok;
  }

  @override
  Stream<String> ouvir({String idioma = 'pt-BR'}) {
    _saida?.close();
    _idioma = idioma;
    _antes = '';
    _agora = '';
    _ouvindo = true;
    final saida = _saida = StreamController<String>();
    _escutar();
    return saida.stream;
  }

  void _escutar() {
    if (!_ouvindo) return;
    _fala
        .listen(
          onResult: (r) {
            _agora = r.recognizedWords;
            _saida?.add(juntarDitado(_antes, _agora));
          },
          listenOptions: SpeechListenOptions(
            localeId: kIsWeb ? _idioma : _idioma.replaceAll('-', '_'),
            listenMode: ListenMode.dictation,
            partialResults: true,
            cancelOnError: true,
            listenFor: const Duration(minutes: 1),
            pauseFor: const Duration(seconds: 5),
          ),
        )
        .catchError((Object _) => _falhou(const DitadoFalhou()));
  }

  void _situacao(String s) {
    if (!_ouvindo) return;
    if (s == SpeechToText.doneStatus || s == SpeechToText.notListeningStatus) {
      // Parou sozinho (silêncio): continua até a pessoa tocar em parar.
      _antes = juntarDitado(_antes, _agora);
      _agora = '';
      Future<void>.delayed(const Duration(milliseconds: 200), () {
        if (_ouvindo && !_fala.isListening) _escutar();
      });
    }
  }

  void _erro(SpeechRecognitionError e) {
    if (!_ouvindo) return;
    final m = e.errorMsg;
    if (m.contains('permission') || m == 'not-allowed') {
      _falhou(const DitadoNegado());
    } else if (e.permanent &&
        !m.contains('no_match') &&
        !m.contains('speech_timeout') &&
        m != 'no-speech') {
      _falhou(const DitadoFalhou());
    }
    // Silêncio ou sem fala: a escuta recomeça sozinha.
  }

  void _falhou(Object erro) {
    _ouvindo = false;
    _saida?.addError(erro);
  }

  @override
  Future<void> parar() async {
    _ouvindo = false;
    await _fala.stop();
    unawaited(_saida?.close());
    _saida = null;
  }
}
