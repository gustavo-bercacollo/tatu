import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/avisos_chegada.dart';
import 'package:tatu/data/catalogo_servicos.dart';
import 'package:tatu/data/encontrados.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/data/servicos.dart';
import 'package:tatu/data/sugestao_servico.dart';
import 'package:tatu/shared/widgets/perto_de_voce.dart';

/// #402 (RN-161): o servidor junta pedido e profissional pelo nome igual;
/// nenhum botão, atalho ou palpite pode gravar nome fora do catálogo.
void main() {
  setUpAll(
    () => catalogoServicos.segmentos = lerCatalogo(
      File('../docs/catalogo-de-servicos.md').readAsStringSync(),
    ),
  );

  void noCatalogo(String onde, Iterable<String> nomes) {
    for (final n in nomes) {
      expect(catalogoServicos.porNome(n), isNotNull, reason: '$onde: $n');
    }
  }

  test('todos os botões e atalhos usam o nome do catálogo', () {
    noCatalogo('Home', servicosHome);
    noCatalogo('Home à distância', servicosDistanciaHome);
    noCatalogo('cadastro', profissoesPrincipais);
    noCatalogo('mais pedidos', maisPedidos);
    noCatalogo('mais pedidos à distância', maisPedidosDistancia);
    noCatalogo('mais procuradas', maisProcuradas);
    noCatalogo('costumam ser à distância', profissoesDistancia);
    noCatalogo('tecnologia', profissoesTecnologia);
  });

  test('todos os palpites da IA do celular usam o nome do catálogo', () {
    const ia = SugestaoServicoMock();
    for (final (distancia, respostas) in [
      (false, respostasLocal),
      (true, respostasDistancia),
    ]) {
      for (final r in respostas) {
        final a = ia.analisar('não sei', distancia: distancia, resposta: r);
        noCatalogo('resposta "$r"', [for (final p in a.palpites) p.servico]);
      }
    }
    expect(ia.sugerir('montar um armário'), 'Montador de móveis');
    expect(ia.sugerir('preciso de uma faxina'), 'Diarista');
  });

  test('o botão da Home só encurta o que mostra', () {
    expect([for (final s in servicosHome) nomeNaHome(s)].last, 'Montador');
    expect(nomeNaHome('Designer gráfico'), 'Designer');
    expect(nomeNaHome('Professor particular'), 'Professor');
    expect(nomeNaHome('Encanador'), 'Encanador');
    for (final s in [...servicosHome, ...servicosDistanciaHome]) {
      expect(catalogoServicos.encontrar(nomeNaHome(s))?.nome ?? s, s);
    }
  });

  test('aviso guardado com o nome antigo continua valendo', () {
    final a = AvisoChegada.deJson({
      'regiao': 'Centro',
      'profissao': 'Montador',
    });
    expect(a.profissao, 'Montador de móveis');
    expect(AvisoChegada.deJson({'regiao': 'Centro'}).profissao, isNull);
  });

  test('gênero e plural dos nomes compridos', () {
    expect(
      profissaoNoGenero('Montador de móveis', feminino: true),
      'Montadora de móveis',
    );
    expect(
      profissaoNoGenero('Professor particular', feminino: true),
      'Professora particular',
    );
    expect(
      profissaoNoGenero('Designer gráfico', feminino: true),
      'Designer gráfica',
    );
    expect(plural('Montador de móveis', 2), 'montadores de móveis');
    expect(plural('Designer gráfico', 2), 'designers gráficos');
    expect(plural('Professor particular', 2), 'professores particulares');
  });

  test('a faixa de preço acha a profissão pelo nome do catálogo', () {
    expect(estimativaDe('Designer gráfico'), r'R$ 150 a R$ 600');
    expect(estimativaDe('Professor particular'), r'R$ 60 a R$ 150');
  });
}
