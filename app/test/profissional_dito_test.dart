import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/catalogo_servicos.dart';
import 'package:tatu/data/sugestao_servico.dart';

/// #441 (RN-256): o cliente diz o profissional e a IA vai direto nele.
void main() {
  const ia = SugestaoServicoMock();
  List<String> ler(String t, {bool distancia = false}) => [
    for (final p in ia.analisar(t, distancia: distancia).palpites) p.servico,
  ];

  setUpAll(() {
    catalogoServicos.segmentos = lerCatalogo(
      File('assets/docs/catalogo-de-servicos.md').readAsStringSync(),
    );
  });
  tearDownAll(() => catalogoServicos.segmentos = const []);

  test('toda profissão do catálogo, de vários jeitos', () {
    final erros = <String>[];
    for (final p in catalogoServicos.todas) {
      final nome = p.nome.split(' / ').first.toLowerCase();
      for (final frase in [
        nome,
        'preciso de um $nome',
        'Preciso de uma $nome urgente',
        'quero contratar um $nome para sábado',
        'oi, boa tarde, me chama um $nome por favor',
        'procurando $nome pra festa do meu filho no salão',
        'preciso de um $nome, a casa está uma bagunça',
      ]) {
        for (final distancia in [if (p.local) false, if (p.remoto) true]) {
          final r = ler(frase, distancia: distancia);
          if (r.length != 1 || r.single != p.nome) erros.add('$frase → $r');
        }
      }
    }
    expect(erros, isEmpty);
  });

  test('os casos do Gustavo, no feminino, no plural e com erro', () {
    for (final (frase, certo) in [
      ('preciso de um garçom', 'Garçom / garçonete'),
      ('Preciso de garçons para uma festa', 'Garçom / garçonete'),
      ('quero uma garçonete', 'Garçom / garçonete'),
      ('preciso de um garcon', 'Garçom / garçonete'),
      ('preciso de um garsom', 'Garçom / garçonete'),
      ('preciso de uma diarista', 'Diarista'),
      ('uma faxineira pra limpar os vidros', 'Diarista'),
      ('quero 2 diaristas amanhã', 'Diarista'),
      ('preciso de uma pintora', 'Pintor'),
      ('preciso de um marcineiro', 'Marceneiro'),
      ('chama um eletrecista', 'Eletricista'),
      ('preciso de um pintor, a parede está com mancha', 'Pintor'),
      ('marido de aluguel', 'Faz-tudo'),
      ('preciso de um professor de inglês', 'Professor de idiomas'),
      ('preciso de um técnico para a geladeira', 'Técnico de eletrodomésticos'),
    ]) {
      expect(ler(frase), [certo], reason: frase);
    }
  });

  test('citou duas: pergunta entre elas', () {
    expect(ler('preciso de um eletricista ou encanador'), [
      'Eletricista',
      'Encanador',
    ]);
  });

  test('nome solto na história não é pedido', () {
    expect(ler('o pintor quebrou o vidro da janela'), isNot(['Pintor']));
    expect(ler('não preciso de pedreiro, quero um encanador'), ['Encanador']);
    expect(ler('chamei o encanador ontem, agora preciso de um eletricista'), [
      'Eletricista',
    ]);
    expect(ler('preciso de um chuveiro novo'), isNot(['Chaveiro']));
    expect(ler('quero uma churrasqueira de tijolo'), isNot(['Churrasqueiro']));
  });

  test('só o problema: continua como antes', () {
    expect(ler('a pia da cozinha está vazando'), ['Encanador']);
    expect(ler('tomada em curto na sala'), ['Eletricista']);
  });

  test('o perigo continua vindo primeiro', () {
    final a = ia.analisar('preciso de um encanador, cheiro de gás na cozinha');
    expect(a.risco, Risco.gas);
  });
}
