// Issue #175: etapas da busca (RN-19), região do profissional (RN-356) e
// teto do deslocamento (RN-250) vindos da configuração do servidor.
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/deslocamento.dart';
import 'package:tatu/data/limites.dart';
import 'package:tatu/data/raio_busca.dart';

void main() {
  test('sem servidor: 2, 5, 10 e 20 km, 30 s cada', () {
    expect(RaioBusca.etapas, [2, 5, 10, 20]);
    expect(RaioBusca.maior, 20);
    expect(RaioBusca.duracao, const Duration(seconds: 120));
  });

  test('região fora das opções vai para a de cima', () {
    expect(RaioBusca.opcaoValida(2), 2);
    expect(RaioBusca.opcaoValida(3), 5);
    expect(RaioBusca.opcaoValida(15), 20);
    expect(RaioBusca.opcaoValida(50), 20);
  });

  test('o servidor muda as etapas, o tempo e o teto', () {
    final c = <String, Object?>{
      'raio_etapa_1_km': 3,
      'raio_etapa_2_km': 8,
      'raio_etapa_3_km': 15,
      'raio_etapa_segundos': 20,
      'deslocamento_teto_centavos': 3000,
    };
    RaioBusca.aplicarDoServidor(c);
    Limites.aplicarDoServidor(c);
    expect(RaioBusca.etapas, [3, 8, 15]);
    expect(RaioBusca.porEtapa, const Duration(seconds: 20));
    expect(RaioBusca.opcaoValida(10), 15);
    expect(RegrasDeslocamento.taxa(40), 30);
  });

  test('configuração sem as etapas não muda nada', () {
    RaioBusca.aplicarDoServidor({'limite_mensagens_minuto': 20});
    expect(RaioBusca.etapas, [2, 5, 10, 20]);
  });
}
