import 'package:flutter/material.dart';

import '../../data/sugestao_servico.dart';
import 'tatu_chip.dart';

/// RN-318: espaço entre chips (na linha e entre as 2 linhas).
const espacoChips = 12.0;

/// RN-318: distribui os chips em 2 linhas de [largura], com o "Outros"
/// ([larguraOutros]) reservado no fim da 2ª. Percorre a [prioridade] e
/// põe cada nome onde couber inteiro (1ª linha, depois a 2ª); o que não
/// cabe é pulado e entra o próximo. Nunca abre 3ª linha.
///
/// [escolhido] (de "Outros", ou uma profissão que ficou de fora) entra no
/// lugar da última profissão da 2ª linha, antes do "Outros".
(List<String>, List<String>) distribuirChips({
  required List<String> prioridade,
  required double largura,
  required double Function(String) medir,
  required double larguraOutros,
  String? escolhido,
}) {
  double ocupado(List<String> linha) =>
      linha.fold(0.0, (s, n) => s + medir(n) + espacoChips);

  bool cabe(List<String> linha, String nome, {double reservado = 0}) =>
      ocupado(linha) + medir(nome) + reservado <= largura;

  final reservaOutros = larguraOutros;
  final linha1 = <String>[];
  for (final n in prioridade) {
    if (cabe(linha1, n)) linha1.add(n);
  }
  final linha2 = <String>[];
  for (final n in prioridade) {
    if (linha1.contains(n)) continue;
    if (cabe(linha2, n, reservado: espacoChips + reservaOutros)) linha2.add(n);
  }

  if (escolhido == null ||
      linha1.contains(escolhido) ||
      linha2.contains(escolhido)) {
    return (linha1, linha2);
  }
  // Entra no lugar da última profissão da 2ª linha; se ainda não couber,
  // sai mais uma do fim.
  if (linha2.isNotEmpty) linha2.removeLast();
  while (linha2.isNotEmpty &&
      !cabe(linha2, escolhido, reservado: espacoChips + reservaOutros)) {
    linha2.removeLast();
  }
  if (cabe(linha2, escolhido, reservado: espacoChips + reservaOutros)) {
    return (linha1, [...linha2, escolhido]);
  }
  // Nome comprido demais para a 2ª linha: fica no fim da 1ª.
  while (linha1.isNotEmpty && !cabe(linha1, escolhido)) {
    linha1.removeLast();
  }
  return ([...linha1, escolhido], linha2);
}

/// RN-318: os chips de serviço da Home em 2 linhas, com "Outros" no fim
/// da 2ª. Mede cada chip com o mesmo estilo do [TatuChip]; nunca diminui a
/// fonte nem corta o nome.
class ChipsDuasLinhas extends StatelessWidget {
  const ChipsDuasLinhas({
    super.key,
    required this.prioridade,
    required this.chip,
    required this.outros,
    this.escolhido,
  });

  /// Profissões na ordem de prioridade.
  final List<String> prioridade;

  /// Escolhida em "Outros" (ou sugerida) e que precisa aparecer.
  final String? escolhido;

  /// O chip de cada profissão (com ícone).
  final Widget Function(String nome) chip;

  /// O chip "Outros" (com ícone e seta).
  final Widget outros;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, limites) {
      final medidas = <String, double>{};
      double medir(String n) =>
          medidas[n] ??= TatuChip.larguraDe(context, nomeNaHome(n));
      final (linha1, linha2) = distribuirChips(
        prioridade: prioridade,
        largura: limites.maxWidth,
        medir: medir,
        larguraOutros: TatuChip.larguraDe(context, 'Outros', seletor: true),
        escolhido: escolhido,
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (linha1.isNotEmpty) ...[
            Row(
              spacing: espacoChips,
              children: [for (final n in linha1) chip(n)],
            ),
            const SizedBox(height: espacoChips),
          ],
          Row(
            spacing: espacoChips,
            children: [for (final n in linha2) chip(n), outros],
          ),
        ],
      );
    },
  );
}
