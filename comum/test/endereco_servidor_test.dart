import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tatu_comum/servidor/login.dart';

/// #106: o endereço do servidor vem do build e só está escrito em um lugar.
void main() {
  test('#106: nenhum outro arquivo tem o endereço do servidor', () {
    final escrito = RegExp(r'[a-z0-9]{20}\.supabase\.co|sb_publishable_');
    final achados = <String>{};
    for (final pasta in ['../app/lib', '../comum/lib', '../painel/lib']) {
      final arquivos = Directory(pasta)
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));
      expect(arquivos, isNotEmpty, reason: pasta);
      for (final f in arquivos) {
        if (escrito.hasMatch(f.readAsStringSync())) {
          achados.add(f.path.replaceAll(r'\', '/'));
        }
      }
    }
    expect(achados, {'../comum/lib/servidor/login.dart'});
  });

  test('#106: o canal ao vivo usa o mesmo servidor do app', () {
    expect(
      LoginEmailSupabase.enderecoAoVivo,
      '${LoginEmailSupabase.endereco.replaceFirst('https:', 'wss:')}'
      '/realtime/v1',
    );
  });

  test('#106: sem nada no build, vale o servidor de hoje', () {
    expect(
      LoginEmailSupabase.endereco,
      'https://qtnbnzkitctrywskjlcj.supabase.co',
    );
    expect(LoginEmailSupabase.chavePublica, startsWith('sb_publishable_'));
  }, skip: const bool.hasEnvironment('SUPABASE_URL'));

  test('#106: com outro servidor no build, a chave de hoje não vai junto', () {
    expect(
      LoginEmailSupabase.endereco,
      const String.fromEnvironment('SUPABASE_URL'),
    );
    expect(
      LoginEmailSupabase.chavePublica,
      const String.fromEnvironment('SUPABASE_CHAVE'),
    );
  }, skip: !const bool.hasEnvironment('SUPABASE_URL'));
}
