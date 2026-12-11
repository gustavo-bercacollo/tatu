import 'package:flutter/foundation.dart';

import 'arquivos_servidor.dart';
import 'perfil.dart';

/// RN-05: a foto ou o avatar pronto de outra pessoa (quem aceitou, a
/// cliente do chamado, a outra pessoa da conversa). O servidor só manda
/// para quem pode ver (`20261210000001_foto_do_outro.sql`).
@immutable
class FotoPerfil {
  const FotoPerfil({this.caminho, this.avatar});

  /// Do servidor: `{'caminho': ..., 'avatar': ...}`; nulo = sem nenhum.
  static FotoPerfil? de(Object? j) {
    if (j is! Map) return null;
    final f = FotoPerfil(
      caminho: j['caminho'] as String?,
      avatar: j['avatar'] as String?,
    );
    return f.caminho == null && f.avatarPronto == null ? null : f;
  }

  /// Caminho da foto no bucket 'perfil'.
  final String? caminho;

  /// Avatar pronto (caminho do asset).
  final String? avatar;

  /// Só um dos avatares do app (nunca um asset qualquer vindo de fora).
  String? get avatarPronto => avataresProntos.contains(avatar) ? avatar : null;

  /// Para os recados (modo duas telas e chamados).
  Map<String, String?> get json => {'caminho': caminho, 'avatar': avatar};

  @override
  bool operator ==(Object other) =>
      other is FotoPerfil && other.caminho == caminho && other.avatar == avatar;

  @override
  int get hashCode => Object.hash(caminho, avatar);
}

/// Fotos já baixadas, por caminho (cada uma baixa uma vez só por sessão).
final _fotos = <String, Future<Uint8List?>>{};

/// A foto do Storage; nulo = sem servidor, sem internet ou sem permissão
/// (fica o avatar ou as iniciais). Falhou? Tenta de novo da próxima vez.
Future<Uint8List?> baixarFotoDePerfil(String caminho) {
  final a = arquivos;
  if (a == null) return SynchronousFuture(null);
  return _fotos.putIfAbsent(caminho, () async {
    try {
      return await a.baixar('perfil', caminho);
    } catch (_) {
      _fotos.remove(caminho);
      return null;
    }
  });
}

/// Ao sair da conta: as fotos de outras pessoas não ficam no aparelho.
void esquecerFotosDePerfil() => _fotos.clear();
