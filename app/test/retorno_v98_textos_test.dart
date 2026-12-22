import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/retorno.dart' show OpcaoHorario, PeriodoDia;
import 'package:tatu/data/retorno_v98.dart';

import 'retorno_v98_exemplos.dart';

/// #296 / RN-369: os textos do app são os das telas aprovadas. Para cada
/// SVG de `design/`, tudo o que o app escreve está na tela e tudo o que a
/// tela escreve (fora o que é do celular) está no app.

String _limpo(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

/// O texto da tela, sem o que fica atrás de um pop-up.
List<String> _tela(String pasta, String nome) =>
    RegExp(r'<text[^>]*>([^<]*)</text>')
        .allMatches(File('../design/$pasta/$nome.svg').readAsStringSync())
        .map((m) => _limpo(m[1]!))
        .where((t) => t.isNotEmpty)
        .toList();

const _doCelular = {
  '9:41', 'Início', 'Atividade', 'Mensagens', 'Ganhos', 'Em andamento', //
  'Concluídos', 'Retorno', 'O que aconteceu', 'LS', 'AP', 'Antes', 'Agora',
};

void main() {
  for (final MapEntry(:key, value: ex) in exemplos.entries) {
    final tela = key.replaceAll(' (pro)', '');
    test('RN-369: ${ex.cliente ? 'cliente' : 'profissional'} $tela', () {
      final r = Retorno.de(ex.json)!;
      final pagina = tela.contains('pagina');
      final f = frasesDoRetorno(r, ex.agora, minutos: 12);
      final linhas = historicoDoRetorno(r);
      final nosso = [
        f.titulo,
        f.texto,
        ?f.responda,
        if (pagina) ...[?f.nota, ?f.legal],
        for (final b in [
          ...f.botoes,
          if (pagina) ...[...f.naPagina, ...f.embaixo],
        ])
          b.texto,
        if (pagina) ...[
          ...etapasDoRetorno(r).nomes,
          for (final (t, em) in linhas) ...[t, quandoFoi(em, ex.agora)],
          r.souCliente ? r.profissao : 'Cliente',
        ] else
          r.estado == EstadoRetorno.dinheiroPedido
              ? 'Dinheiro de volta'
              : 'Retorno · sem custo',
        r.outroNome,
        if (r.codigo != null) ...r.codigo!.split(''),
        if (pagina && r.estado != EstadoRetorno.resolvido ||
            f.mostrarProblema) ...[
          r.motivo,
          '“${r.descricao}”',
        ],
        if (r.seloVoltou) ...[
          'Voltou e resolveu',
          'Agora aparece no seu perfil.',
        ],
        if (pagina && r.estado == EstadoRetorno.conferindo && r.souCliente)
          quandoFoi(r.fotoPronto!.em, ex.agora),
      ].map(_limpo).where((t) => t.isNotEmpty).toList();

      var resto = ' ${_tela(ex.pasta, tela).join(' ')} ';
      // As frases maiores primeiro: "Retorno" não come "Retorno marcado".
      for (final t in [...nosso]..sort((a, b) => b.length - a.length)) {
        expect(resto, contains(' $t '), reason: 'na tela não tem: "$t"');
        resto = resto.replaceFirst(' $t ', '  ');
      }
      for (final t in [..._doCelular]..sort((a, b) => b.length - a.length)) {
        resto = resto.replaceAll(' $t ', '  ').replaceAll(' $t ', '  ');
      }
      expect(_limpo(resto), '', reason: 'a tela tem e o app não');

      // A bolinha está no lugar da tela (RN-363).
      final m = RegExp(
        r'class="ball" transform="translate\(([\d.]+),',
      ).firstMatch(File('../design/${ex.pasta}/$tela.svg').readAsStringSync());
      final (x0, largura) = pagina ? (53.0, 287.0) : (50.0, 293.0);
      final e = etapasDoRetorno(r);
      expect(
        x0 + largura * e.posicao / (e.nomes.length - 1),
        closeTo(double.parse(m![1]!), 0.6),
      );
      // Ponto vermelho (RN-367), só nas telas da Atividade.
      if (!pagina) {
        expect(
          f.minhaVez,
          File('../design/${ex.pasta}/$tela.svg')
              .readAsStringSync()
              .contains('cy="780" r="5.5" fill="#FF3B30"'),
        );
      }
    });
  }

  test('todas as telas de card e página do retorno têm exemplo', () {
    for (final pasta in [pastaCliente, pastaProfissional]) {
      final telas = Directory('../design/$pasta')
          .listSync()
          .map((f) => f.uri.pathSegments.last)
          .where((n) => n.endsWith('.svg'))
          .map((n) => n.replaceAll('.svg', ''))
          // Fora: pop-ups, pedido, Concluídos, avisos e chat (PRs 4 e 5).
          .where((n) => RegExp(r'^\d+-(atividade|pagina)-').hasMatch(n))
          .where((n) => n != '38-pagina-historico-aberto');
      for (final t in telas) {
        expect(
          exemplos.entries.where(
            (e) =>
                e.key.replaceAll(' (pro)', '') == t && e.value.pasta == pasta,
          ),
          isNotEmpty,
          reason: '$pasta/$t',
        );
      }
    }
  });

  // RN-188: sem saldo para cobrir, nunca "voltam para você".
  test('sem saldo, nenhum estado promete dinheiro', () {
    final promessa = RegExp(
      r'(voltam para|estão voltando|dinheiro volta|vão para)',
    );
    for (final MapEntry(key: tela, value: ex) in exemplos.entries) {
      final r = Retorno.de({...ex.json, 'cobre': false})!;
      final f = frasesDoRetorno(r, ex.agora);
      final metade = r.decisao == DecisaoRetorno.naoDaParaSaber;
      for (final t in [f.titulo, f.texto, f.nota ?? '']) {
        // "Devolvido" com falta só existe com saldo: sem ele, é tatu_paga.
        if (!ex.cliente && r.estado == EstadoRetorno.devolvido) continue;
        if (!ex.cliente && metade) continue;
        expect(t, isNot(matches(promessa)), reason: tela);
      }
    }
  });

  // RN-36: volta pelo mesmo meio do pagamento.
  test('quem pagou com Pix recebe no Pix', () {
    const cartao = 'O dinheiro volta no cartão em até 7 dias.';
    var telas = 0;
    for (final MapEntry(key: tela, value: ex) in exemplos.entries) {
      String texto(String? forma) => frasesDoRetorno(
        Retorno.de({...ex.json, 'forma_pagamento': forma})!,
        ex.agora,
      ).texto;
      final antes = texto('cartao');
      expect(texto(null), antes, reason: tela);
      if (antes.contains(cartao)) telas++;
      expect(
        texto('pix'),
        antes.replaceAll(cartao, 'O dinheiro volta no seu Pix em até 7 dias.'),
        reason: tela,
      );
    }
    expect(telas, greaterThan(1));
  });

  test('sem saldo, devolveu ou tem defeito: o Tatu paga outro', () {
    FrasesRetorno f(String tela, [Map<String, Object?> j = const {}]) {
      final ex = exemplos[tela]!;
      return frasesDoRetorno(
        Retorno.de({...ex.json, 'cobre': false, ...j})!,
        ex.agora,
      );
    }

    const pago = {'situacao': 'tatu_paga'};
    var c = f('45-pagina-ela-devolveu', pago);
    expect(c.titulo, 'O Tatu paga outro eletricista');
    expect(
      c.texto,
      'A Luiza devolveu. Chame outra pessoa e o Tatu paga até R\$ 150.',
    );
    c = f('37-pagina-decisao-tem-defeito');
    expect(c.titulo, 'O Tatu paga outro eletricista');
    expect(c.texto, contains('o Tatu paga até R\$ 150'));
    expect(c.botoes.single.acao, AcaoRetorno.chamarOutro);
    // O profissional sabe que fica devendo.
    for (final p in [
      f('42-pagina-voce-devolveu', pago),
      f('35-pagina-decisao-tem-defeito'),
    ]) {
      expect(p.texto, contains('Você fica devendo até R\$ 150'));
    }
  });

  test('o código nunca chega ao profissional nem aparece nos textos', () {
    for (final ex in exemplos.values.where((e) => !e.cliente)) {
      expect(Retorno.de(ex.json)!.codigo, isNull);
    }
    final r = Retorno.de(exemplos['18-atividade-a-caminho']!.json)!;
    final f = frasesDoRetorno(r, terca, minutos: 12);
    expect('${f.titulo}${f.texto}', isNot(contains(r.codigo!)));
  });

  test('sem saber o gênero, usa só o nome; sem tempo, não inventa', () {
    final r = Retorno.de({
      ...exemplos['18-atividade-a-caminho']!.json,
      'outro_genero': null,
      'outro_nome': 'Ariel Lima',
    })!;
    final f = frasesDoRetorno(r, terca);
    expect(f.titulo, 'Ariel está a caminho');
    expect(f.texto, 'Na porta, passe este código:');
    final homem = Retorno.de({
      ...exemplos['19-atividade-atrasada']!.json,
      'outro_genero': 'homem',
      'outro_nome': 'João Reis',
    })!;
    expect(frasesDoRetorno(homem, terca).titulo, 'O João está atrasado');
  });

  test('"Vou esperar" some depois de tocar', () {
    final ex = exemplos['19-atividade-atrasada']!;
    final f = frasesDoRetorno(
      Retorno.de({...ex.json, 'vai_esperar': true})!,
      ex.agora,
    );
    expect(f.botoes.map((b) => b.acao), [AcaoRetorno.queroDinheiro]);
    expect(f.minhaVez, isFalse);
  });

  test('voltar outro dia: uma vez só (RN-365)', () {
    final ex = exemplos['16-atividade-maos-a-obra']!;
    final f = frasesDoRetorno(
      Retorno.de({...ex.json, 'volta_extra': true})!,
      ex.agora,
    );
    expect(f.botoes.map((b) => b.acao), [AcaoRetorno.terminei]);
  });

  test('ninguém atende: conta os 10 minutos e só depois libera (RN-364)', () {
    final ex = exemplos['15-atividade-codigo']!;
    final r = Retorno.de(ex.json)!;
    BotaoRetorno em(int min) => frasesDoRetorno(
      r,
      r.esperaAte!.subtract(Duration(minutes: min)),
    ).botoes.single;
    expect(em(3).texto, 'Ninguém atende? Encerre em 3 min');
    expect(em(3).estilo, EstiloBotaoRetorno.linkCinza);
    expect(em(0).texto, 'Ninguém atende?');
    expect(em(0).estilo, EstiloBotaoRetorno.link);
  });

  test('estado que este app não conhece não quebra', () {
    final j = exemplos['13-atividade-marcado']!.json;
    expect(Retorno.de({...j, 'situacao': 'novo'}), isNull);
    expect(Retorno.de(null), isNull);
    expect(Retorno.de({...j, 'eventos': 'x', 'fotos': null}), isNotNull);
  });

  group('RN-213: horários', () {
    final agora = DateTime(2026, 11, 10, 14, 30); // terça
    OpcaoHorario o(int dia, PeriodoDia p) =>
        OpcaoHorario(DateTime(2026, 11, dia), p);

    test('hoje, só da próxima hora cheia em diante', () {
      expect(horasLivres(o(10, PeriodoDia.manha), agora), isEmpty);
      expect(horasLivres(o(10, PeriodoDia.tarde), agora), [15, 16, 17]);
      expect(
        horasLivres(o(10, PeriodoDia.tarde), DateTime(2026, 11, 10, 17)),
        isEmpty,
      );
      expect(horariosLivres(agora), hasLength(20));
      expect(horariosLivres(DateTime(2026, 11, 10, 7)), hasLength(21));
      expect(horariosLivres(agora).last, o(16, PeriodoDia.noite));
    });

    test('resumo da linha "Escolher horários"', () {
      expect(resumoHorarios([], agora), ('Escolher horários', ''));
      expect(resumoHorarios([o(11, PeriodoDia.manha)], agora), (
        '1 horário',
        'Amanhã de manhã',
      ));
      expect(
        resumoHorarios([
          o(11, PeriodoDia.manha),
          o(12, PeriodoDia.tarde),
        ], agora),
        ('2 horários', 'Amanhã de manhã, quinta à tarde'),
      );
      expect(
        resumoHorarios([
          o(10, PeriodoDia.noite),
          for (var d = 11; d < 15; d++) o(d, PeriodoDia.manha),
        ], agora),
        ('5 horários', 'Hoje à noite e mais 4'),
      );
      expect(resumoHorarios(horariosLivres(agora), agora), (
        'Qualquer horário',
        'Nos próximos 7 dias',
      ));
    });
  });
}
