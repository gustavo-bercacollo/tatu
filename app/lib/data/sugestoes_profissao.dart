import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

/// RN-162: profissão sugerida pelo profissional ("Não achei a minha").

enum StatusSugestao { emAnalise, aprovada, recusada }

abstract final class RegrasSugestao {
  /// RN-162: análise em até 2 dias úteis (exemplo).
  static const diasUteis = 2;

  static const minimoLetras = 3;
}

class SugestaoProfissao {
  SugestaoProfissao({
    required this.nome,
    required this.profissional,
    required this.em,
  });

  final String nome;

  /// Quem sugeriu.
  final String profissional;
  final DateTime em;
  StatusSugestao status = StatusSugestao.emAnalise;

  /// #233: por que foi recusada (vem do Painel do time).
  String? motivo;
}

/// #233: conversa com o servidor (ligada em `app_real.dart`; nula nos
/// testes e sem conta).
abstract class SugestoesProfissaoServidor {
  Future<void> sugerir(String nome);
  Future<List<Map<String, dynamic>>> minhas();
}

SugestoesProfissaoServidor? sugestoesProfissaoServidor;

/// Sugestões. A fila do suporte é a mesma lista (o suporte aprova e, aí,
/// a profissão entra no catálogo para todos com nova versão do `.md`).
class SugestoesProfissaoRepo extends ChangeNotifier {
  final _fila = <SugestaoProfissao>[];

  /// Fila do suporte (mais antigas primeiro).
  List<SugestaoProfissao> get filaSuporte => List.unmodifiable(_fila);

  /// RN-162: as sugestões deste profissional (aparecem no perfil dele).
  List<SugestaoProfissao> de(String profissional) => [
    for (final s in _fila)
      if (s.profissional == profissional) s,
  ];

  void restaurar() {
    _fila.clear();
    notifyListeners();
  }

  /// #233: lê as minhas do servidor (situação e motivo) no lugar das
  /// locais.
  Future<void> carregar(String profissional) async {
    final s = sugestoesProfissaoServidor;
    if (s == null) return;
    final lista = await s.minhas();
    _fila.removeWhere((x) => x.profissional == profissional);
    for (final j in lista) {
      _fila.add(
        SugestaoProfissao(
            nome: j['nome'] as String,
            profissional: profissional,
            em: DateTime.tryParse('${j['criada_em']}') ?? clock.now(),
          )
          ..status = switch (j['situacao']) {
            'aprovada' => StatusSugestao.aprovada,
            'recusada' => StatusSugestao.recusada,
            _ => StatusSugestao.emAnalise,
          }
          ..motivo = j['motivo'] as String?,
      );
    }
    notifyListeners();
  }

  /// #233: envia ao servidor e só então guarda. Falhou: lança e nada fica.
  Future<SugestaoProfissao?> sugerirNoServidor(
    String nome, {
    required String profissional,
  }) async {
    final n = nome.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (n.length < RegrasSugestao.minimoLetras) return null;
    await sugestoesProfissaoServidor?.sugerir(n);
    return sugerir(n, profissional: profissional);
  }

  /// RN-162: envia a sugestão; fica em análise. Nula se o nome for curto
  /// ou já sugerido por esta pessoa.
  SugestaoProfissao? sugerir(String nome, {required String profissional}) {
    final n = nome.trim();
    if (n.length < RegrasSugestao.minimoLetras) return null;
    if (de(profissional).any((s) => s.nome.toLowerCase() == n.toLowerCase())) {
      return null;
    }
    final s = SugestaoProfissao(
      nome: n,
      profissional: profissional,
      em: clock.now(),
    );
    _fila.add(s);
    notifyListeners();
    return s;
  }
}

/// Instância única usada pelo app enquanto não há backend.
final sugestoesProfissao = SugestoesProfissaoRepo();
