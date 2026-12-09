import 'package:flutter_contacts/flutter_contacts.dart';

import 'agenda.dart';

/// Android e iPhone: a agenda pelo `flutter_contacts` (só leitura).
AgendaCelular criarAgenda() => _AgendaNativa();

class _AgendaNativa extends AgendaCelular {
  @override
  bool get disponivel => true;

  @override
  Future<List<ContatoAgenda>?> contatos() async {
    final s = await FlutterContacts.permissions.request(PermissionType.read);
    if (s != PermissionStatus.granted && s != PermissionStatus.limited) {
      return null;
    }
    final todos = await FlutterContacts.getAll(
      properties: {ContactProperty.name, ContactProperty.phone},
    );
    return [
      for (final c in todos)
        if ((c.displayName ?? '').trim().isNotEmpty && c.phones.isNotEmpty)
          ContatoAgenda(c.displayName!.trim(), [
            for (final p in c.phones) p.number,
          ]),
    ]..sort((a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));
  }
}
