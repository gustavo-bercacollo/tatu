import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../arquivos_servidor.dart';

/// RN-355 (1): fotos já vistas ficam no celular (até [teto]); as mais
/// antigas saem primeiro e a mesma foto não é baixada de novo. Nunca o
/// documento nem a selfie da verificação (RN-355 (3)).
abstract class CacheFotos {
  static const teto = 200 * 1024 * 1024;

  /// Buckets que podem ficar guardados.
  static const buckets = {'perfil', 'pedidos', 'chat'};

  Future<Uint8List?> ler(String bucket, String caminho);
  Future<void> gravar(String bucket, String caminho, Uint8List bytes);
  Future<void> apagarTudo();
}

/// Em memória (navegador e testes): some ao fechar o app.
class CacheFotosMemoria implements CacheFotos {
  CacheFotosMemoria({this.teto = CacheFotos.teto});

  final int teto;
  final _fotos = <String, Uint8List>{};

  @override
  Future<Uint8List?> ler(String bucket, String caminho) async {
    final k = '$bucket/$caminho';
    final b = _fotos.remove(k);
    if (b != null) _fotos[k] = b; // vira a mais recente
    return b;
  }

  @override
  Future<void> gravar(String bucket, String caminho, Uint8List bytes) async {
    _fotos.remove('$bucket/$caminho');
    _fotos['$bucket/$caminho'] = bytes;
    var total = _fotos.values.fold<int>(0, (s, b) => s + b.length);
    while (total > teto && _fotos.length > 1) {
      final mais = _fotos.keys.first;
      total -= _fotos.remove(mais)!.length;
    }
  }

  @override
  Future<void> apagarTudo() async => _fotos.clear();
}

/// No celular: arquivos na pasta de cache do app; a data do arquivo diz
/// quando foi vista por último.
class CacheFotosArquivos implements CacheFotos {
  Directory? _pasta;

  Future<Directory> _dir() async {
    if (_pasta case final p?) return p;
    final base = await getApplicationCacheDirectory();
    return _pasta = await Directory(
      '${base.path}${Platform.pathSeparator}tatu_fotos',
    ).create(recursive: true);
  }

  String _nome(String bucket, String caminho) =>
      '${bucket}_$caminho'.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');

  @override
  Future<Uint8List?> ler(String bucket, String caminho) async {
    try {
      final f = File(
        '${(await _dir()).path}${Platform.pathSeparator}'
        '${_nome(bucket, caminho)}',
      );
      if (!await f.exists()) return null;
      await f.setLastModified(DateTime.now());
      return await f.readAsBytes();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> gravar(String bucket, String caminho, Uint8List bytes) async {
    try {
      final d = await _dir();
      await File('${d.path}${Platform.pathSeparator}${_nome(bucket, caminho)}')
          .writeAsBytes(bytes, flush: true);
      await _aparar(d);
    } catch (_) {
      // Sem espaço: segue sem guardar.
    }
  }

  Future<void> _aparar(Directory d) async {
    final arquivos = [
      for (final e in d.listSync())
        if (e is File) (e, e.statSync()),
    ];
    var total = arquivos.fold<int>(0, (s, a) => s + a.$2.size);
    if (total <= CacheFotos.teto) return;
    arquivos.sort((a, b) => a.$2.modified.compareTo(b.$2.modified));
    for (final (f, s) in arquivos) {
      if (total <= CacheFotos.teto) break;
      total -= s.size;
      await f.delete();
    }
  }

  @override
  Future<void> apagarTudo() async {
    try {
      final d = await _dir();
      if (await d.exists()) await d.delete(recursive: true);
      _pasta = null;
    } catch (_) {}
  }
}

/// Nulo = sem cache (testes).
CacheFotos? cacheFotos;

/// Baixa pelo servidor só o que ainda não está no celular.
class ArquivosComCache implements Arquivos {
  ArquivosComCache(this._servidor, this._cache);

  final Arquivos _servidor;
  final CacheFotos _cache;

  @override
  Future<void> enviar(
    String bucket,
    String caminho,
    Uint8List bytes, {
    required String tipo,
  }) async {
    await _servidor.enviar(bucket, caminho, bytes, tipo: tipo);
    if (CacheFotos.buckets.contains(bucket)) {
      await _cache.gravar(bucket, caminho, bytes);
    }
  }

  @override
  Future<Uint8List> baixar(String bucket, String caminho) async {
    final guarda = CacheFotos.buckets.contains(bucket);
    if (guarda) {
      if (await _cache.ler(bucket, caminho) case final b?) return b;
    }
    final b = await _servidor.baixar(bucket, caminho);
    if (guarda) await _cache.gravar(bucket, caminho, b);
    return b;
  }
}

/// O cache certo para a plataforma.
CacheFotos criarCacheFotos() =>
    kIsWeb ? CacheFotosMemoria() : CacheFotosArquivos();
