import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tatu/data/limites_servidor.dart';
import 'package:tatu/data/limites_uso.dart';
import 'package:tatu/data/login.dart';

/// RN-344 a RN-353 (docs/seguranca/limites-de-uso.md, seção 8, parte do
/// app): o aviso de limite do servidor vira o texto das regras, com a hora
/// de Brasília em que libera.
void main() {
  // 17:35 UTC = 14:35 em Brasília.
  final libera = DateTime.utc(2026, 12, 10, 17, 35);

  String corpo429(String codigo, [DateTime? quando]) => jsonEncode({
    'code': 'PT429',
    'message': codigo,
    'details': jsonEncode({'libera_em': quando?.toIso8601String()}),
  });

  group('texto do aviso', () {
    test('cada código tem o texto das regras, com a hora de Brasília', () {
      expect(
        textoLimite('muitos_codigos', libera),
        'Muitos códigos pedidos. Peça outro às 14:35. O último código que '
        'enviamos ainda vale.',
      );
      expect(
        textoLimite('muitas_trocas_online', libera),
        'Você ligou e desligou muitas vezes. Tente de novo às 14:35.',
      );
      expect(
        textoLimite('pedidos_abertos', null),
        'Você já tem 3 pedidos abertos. Termine ou cancele um deles para '
        'fazer outro pedido.',
      );
      expect(
        textoLimite('muitas_acoes', libera),
        'Muitas ações seguidas. Tente em 1 minuto.',
      );
    });

    test('todos os códigos do servidor têm texto', () {
      for (final c in [
        'muitas_acoes',
        'muitos_pedidos',
        'pedidos_abertos',
        'muitas_mensagens',
        'mensagens_do_dia',
        'muitos_arquivos',
        'arquivos_do_chat',
        'arquivos_do_dia',
        'muitos_contatos',
        'muitos_enderecos',
        'muitas_trocas_online',
        'muitas_alteracoes_cadastro',
        'muitos_envios_verificacao',
        'muitas_fotos_perfil',
        'muitas_tentativas_cpf',
        'consultas_cpf',
        'muitos_codigos',
      ]) {
        expect(textosLimite[c], isNotNull, reason: c);
      }
    });

    test('código desconhecido vira o aviso geral', () {
      expect(
        textoLimite('outro', null),
        'Muitas ações seguidas. Tente em 1 minuto.',
      );
    });

    test('sem hora, nunca mostra "às [hora]"', () {
      expect(
        textoLimite('muitos_enderecos', null),
        'Muitos endereços salvos seguidos. Tente de novo mais tarde.',
      );
    });

    test('lê código e hora da resposta 429', () {
      final (codigo, quando) = lerLimite(corpo429('muitos_pedidos', libera));
      expect(codigo, 'muitos_pedidos');
      expect(quando, libera);
    });
  });

  group('dia de Brasília', () {
    test('o dia começa à meia-noite de Brasília (03:00 UTC)', () {
      expect(
        inicioDoDiaBrasilia(DateTime.utc(2026, 12, 11, 2, 0)),
        DateTime.utc(2026, 12, 10, 3),
      );
      expect(
        inicioDoDiaBrasilia(DateTime.utc(2026, 12, 11, 4, 0)),
        DateTime.utc(2026, 12, 11, 3),
      );
    });

    test('10 códigos no dia liberam à meia-noite, não 24 h depois', () {
      final r = LimitesUsoRepo();
      // 10 envios espaçados (o limite de 15 min não pega), começando às
      // 08:00 de Brasília.
      var t = DateTime.utc(2026, 12, 10, 11);
      for (var i = 0; i < 10; i++) {
        expect(r.enviarCodigo('a@b.com', agora: t), isTrue);
        t = t.add(const Duration(minutes: 20));
      }
      expect(
        r.codigoLiberadoEm('a@b.com', agora: t),
        DateTime.utc(2026, 12, 11, 3),
      );
      // Depois da meia-noite de Brasília, libera.
      expect(
        r.codigoLiberadoEm('a@b.com', agora: DateTime.utc(2026, 12, 11, 3, 1)),
        isNull,
      );
    });
  });

  group('chave única (RN-352)', () {
    test('uuid v4, uma diferente por toque', () {
      final a = novaChave();
      final b = novaChave();
      expect(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ).hasMatch(a),
        isTrue,
      );
      expect(a, isNot(b));
    });
  });

  group('resposta 429 do servidor', () {
    test('função do banco: vira ErroLimite com código e hora', () async {
      final l = LoginEmailSupabase(
        cliente: MockClient((r) async {
          if (r.url.path.endsWith('/verify')) {
            return http.Response(
              jsonEncode({'access_token': 'a', 'refresh_token': 'r'}),
              200,
            );
          }
          return http.Response(corpo429('muitas_mensagens', libera), 429);
        }),
      );
      l.token = 'a';
      await expectLater(
        l.chamarFuncao('enviar_mensagem', {'p_texto': 'oi'}),
        throwsA(
          isA<ErroLimite>()
              .having((e) => e.codigo, 'codigo', 'muitas_mensagens')
              .having((e) => e.liberaEm, 'liberaEm', libera)
              .having(
                (e) => e.mensagem,
                'mensagem',
                'Muitas mensagens seguidas. Espere alguns segundos para '
                    'mandar a próxima.',
              ),
        ),
      );
    });

    test('função aberta (sem conta): limite geral', () async {
      final l = LoginEmailSupabase(
        cliente: MockClient(
          (r) async => http.Response(corpo429('muitas_acoes'), 429),
        ),
      );
      await expectLater(
        l.chamarPublica('perto_de_mim', {}),
        throwsA(
          isA<ErroLimite>().having(
            (e) => e.mensagem,
            'mensagem',
            'Muitas ações seguidas. Tente em 1 minuto.',
          ),
        ),
      );
    });

    test('código por e-mail (gancho): "Peça outro às [hora]"', () async {
      final l = LoginEmailSupabase(
        cliente: MockClient(
          (r) async => http.Response(
            jsonEncode({
              'code': 429,
              'msg': 'muitos_codigos ${libera.toIso8601String()}',
            }),
            429,
          ),
        ),
      );
      await expectLater(
        l.enviarCodigo('a@b.com'),
        throwsA(
          isA<ErroLimite>().having(
            (e) => e.mensagem,
            'mensagem',
            contains('Peça outro às 14:35'),
          ),
        ),
      );
    });
  });
}
