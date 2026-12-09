import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'agenda.dart';

/// Navegador: o seletor de contatos do próprio celular (Contact Picker,
/// Chrome no Android). No computador e no iPhone não existe.
AgendaCelular criarAgenda() => _AgendaWeb();

@JS('navigator')
external JSObject get _navegador;

class _AgendaWeb extends AgendaCelular {
  JSObject? get _contatos => _navegador.has('contacts')
      ? _navegador.getProperty<JSObject?>('contacts'.toJS)
      : null;

  @override
  bool get disponivel => _contatos?.has('select') ?? false;

  @override
  bool get seletorDoSistema => true;

  @override
  Future<List<ContatoAgenda>?> contatos() async => const [];

  @override
  Future<ContatoAgenda?> escolherNoSistema() async {
    final c = _contatos;
    if (c == null) return null;
    try {
      final r = await c
          .callMethod<JSPromise<JSAny?>>(
            'select'.toJS,
            ['name', 'tel'].jsify(),
            {'multiple': false}.jsify(),
          )
          .toDart;
      final lista = r.dartify();
      if (lista is! List || lista.isEmpty || lista.first is! Map) return null;
      final m = lista.first as Map;
      final nomes = (m['name'] as List?)?.whereType<String>().toList() ?? [];
      final tels = (m['tel'] as List?)?.whereType<String>().toList() ?? [];
      if (tels.isEmpty) return null;
      return ContatoAgenda(nomes.isEmpty ? '' : nomes.first.trim(), tels);
    } catch (_) {
      // Cancelou ou o navegador recusou.
      return null;
    }
  }
}
