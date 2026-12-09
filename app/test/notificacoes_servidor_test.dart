import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/notificacoes.dart';
import 'package:tatu/data/notificacoes_profissional.dart';

/// Issue #82: as escolhas de notificação ficam na conta, no servidor
/// (`20261208000006_notificacoes.sql`).
void main() {
  group('cliente', () {
    final enviados = <Map<String, Object?>>[];
    setUp(() {
      enviados.clear();
      NotificacoesRepo.aoMudar = enviados.add;
    });
    tearDown(() => NotificacoesRepo.aoMudar = null);

    test('cada mudança vai ao servidor', () {
      final r = NotificacoesRepo();
      r.definir('novidades', true);
      expect(enviados, hasLength(1));
      expect((enviados.last['avisos'] as Map)['novidades'], isTrue);
      r.definir('mensagens', false);
      r.ativarTodas();
      expect(enviados, hasLength(3));
      expect((enviados.last['avisos'] as Map).values, everyElement(isTrue));
    });

    test(
      'ao entrar, as escolhas da conta voltam; o desconhecido fica de fora',
      () {
        final r = NotificacoesRepo();
        r.doServidor({
          'avisos': {'mensagens': false, 'novidades': true, 'inventado': true},
        });
        expect(r.ligado('mensagens'), isFalse);
        expect(r.ligado('novidades'), isTrue);
        expect(r.ligado('inventado'), isFalse);
        // Vir do servidor não manda de volta.
        expect(enviados, isEmpty);
        // Dado estranho não estraga nada.
        r.doServidor({
          'avisos': {'aceitou': 'sim'},
        });
        r.doServidor(null);
        expect(r.ligado('aceitou'), isTrue);
      },
    );

    test('sair da conta volta ao padrão e mantém a permissão do celular', () {
      final r = NotificacoesRepo()..negarNoCelular();
      r.doServidor({
        'avisos': {'novidades': true},
      });
      r.voltarAoPadrao();
      expect(r.permitidoNoCelular, isFalse);
      r.permitidoNoCelular = true;
      expect(r.ligado('novidades'), isFalse);
      expect(r.ligado('aceitou'), isTrue);
    });
  });

  group('profissional', () {
    final enviados = <Map<String, Object?>>[];
    setUp(() {
      enviados.clear();
      NotificacoesProfissionalRepo.aoMudar = enviados.add;
    });
    tearDown(() => NotificacoesProfissionalRepo.aoMudar = null);

    test('avisos, som e vibração vão ao servidor', () {
      final r = NotificacoesProfissionalRepo();
      r.definir('resumo', true);
      r.escolherSom(SomChamado.sino);
      r.definirVibrar(false);
      expect(enviados, hasLength(3));
      expect(enviados.last['som'], 'sino');
      expect(enviados.last['vibrar'], isFalse);
      expect((enviados.last['avisos'] as Map)['resumo'], isTrue);
    });

    test('ao entrar, avisos, som e vibração voltam', () {
      final r = NotificacoesProfissionalRepo();
      r.doServidor({
        'avisos': {'novo': false},
        'som': 'buzina',
        'vibrar': false,
      });
      expect(r.ligado('novo'), isFalse);
      expect(r.som, SomChamado.buzina);
      expect(r.vibrar, isFalse);
      expect(enviados, isEmpty);
      // Som desconhecido: fica o que estava.
      r.doServidor({'som': 'trombone'});
      expect(r.som, SomChamado.buzina);
      r.voltarAoPadrao();
      expect(r.som, SomChamado.alerta);
      expect(r.vibrar, isTrue);
      expect(r.ligado('novo'), isTrue);
    });
  });
}
