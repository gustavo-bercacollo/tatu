import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../data/conexao.dart';
import 'estado_vazio.dart';
import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../data/guardado/guardados.dart';

/// RN-355: na primeira vez, sem nada guardado, a tela mostra blocos
/// cinza no formato do que vai chegar (nunca vazia nem só um carregando).
class BlocoEsqueleto extends StatelessWidget {
  const BlocoEsqueleto({
    super.key,
    this.largura,
    this.altura = TatuMedidas.linhaEsqueleto,
    this.redondo = false,
  });

  final double? largura;
  final double altura;
  final bool redondo;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: redondo ? altura : largura,
      height: altura,
      decoration: BoxDecoration(
        color: TatuColors.fill,
        borderRadius: redondo
            ? null
            : BorderRadius.circular(TatuMedidas.raioCaixa),
        shape: redondo ? BoxShape.circle : BoxShape.rectangle,
      ),
    );
  }
}

/// Linhas de lista (Mensagens, Atividade): foto e duas linhas de texto.
class EsqueletoLista extends StatelessWidget {
  const EsqueletoLista({super.key, this.itens = 5});

  final int itens;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Carregando',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < itens; i++)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: TatuMedidas.margem,
                vertical: TatuMedidas.entreItens,
              ),
              child: Row(
                children: [
                  const BlocoEsqueleto(
                    altura: TatuMedidas.fotoEsqueleto,
                    redondo: true,
                  ),
                  const SizedBox(width: TatuMedidas.entreItens),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FractionallySizedBox(
                          widthFactor: i.isEven ? 0.55 : 0.45,
                          child: const BlocoEsqueleto(),
                        ),
                        const SizedBox(height: TatuMedidas.entreLinhas),
                        FractionallySizedBox(
                          widthFactor: i.isEven ? 0.8 : 0.7,
                          child: const BlocoEsqueleto(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Balões do chat.
class EsqueletoChat extends StatelessWidget {
  const EsqueletoChat({super.key});

  @override
  Widget build(BuildContext context) {
    const larguras = [0.6, 0.45, 0.7, 0.5];
    return Semantics(
      label: 'Carregando',
      child: Column(
        children: [
          for (var i = 0; i < larguras.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: TatuMedidas.entreItens),
              child: Align(
                alignment: i.isOdd
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: larguras[i],
                  child: const BlocoEsqueleto(
                    altura: TatuMedidas.balaoEsqueleto,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// RN-355 (4): guardado vencido na tela, esperando o servidor: uma linha
/// fina no topo (o carregando discreto).
class CarregandoDiscreto extends StatelessWidget {
  const CarregandoDiscreto({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: guardados,
      builder: (context, _) => guardados.conferindo
          ? const SizedBox(
              height: TatuMedidas.linhaCarregando,
              child: LinearProgressIndicator(
                backgroundColor: Colors.transparent,
                color: TatuColors.textSecondary,
                semanticsLabel: 'Atualizando',
              ),
            )
          : const SizedBox.shrink(),
    );
  }
}

/// Issue #168: o servidor ainda não disse o que há aqui. Com internet, o
/// [esqueleto]; sem internet, diz que precisa dela. Nunca "não tem nada"
/// sem ter conferido.
class AindaNaoChegou extends StatelessWidget {
  const AindaNaoChegou({
    super.key,
    required this.texto,
    this.esqueleto = const EsqueletoLista(),
  });

  /// "Seus pedidos aparecem aqui quando ela voltar."
  final String texto;
  final Widget esqueleto;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: conexao,
    builder: (_, _) => conexao.semInternet
        ? EstadoVazio(
            icone: TablerIcons.wifi_off,
            titulo: 'Sem internet',
            texto: texto,
          )
        : SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: esqueleto,
          ),
  );
}
