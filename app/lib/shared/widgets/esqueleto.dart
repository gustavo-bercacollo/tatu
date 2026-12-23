import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../data/conexao.dart';
import 'estado_vazio.dart';
import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../data/guardado/guardados.dart';

/// Issue #164: todo esqueleto tem brilho (shimmer): uma faixa clara passa
/// sobre os blocos cinza, da esquerda para a direita, sem parar. Um grupo de
/// blocos ([EsqueletoLista], [EsqueletoChat]) usa um brilho só, que passa
/// por todos juntos; um bloco solto ([BlocoEsqueleto]) traz o seu.
/// Com "reduzir movimento" ligado no celular, o brilho fica parado.
class Brilho extends StatefulWidget {
  const Brilho({
    super.key,
    required this.child,
    this.vezes,
    this.forca = 0.7,
    this.espera = Duration.zero,
    this.inicio = 0,
  });

  /// De 0 a 1: onde a passada começa. Maior que 0, a faixa já nasce perto,
  /// na mesma velocidade (código certo, RN-371). Só com uma passada.
  final double inicio;

  /// Quanto tempo depois de aparecer o brilho começa.
  final Duration espera;

  final Widget child;

  /// Quantas vezes a faixa passa (nulo = sem parar, como no esqueleto).
  final int? vezes;

  /// De 0 a 1: menor sobre fundo escuro, para o texto branco não sumir.
  final double forca;

  /// Nos testes o brilho fica parado (uma animação sem fim impede o
  /// `pumpAndSettle`); `test/flutter_test_config.dart` desliga.
  static bool animar = true;

  @override
  State<Brilho> createState() => _BrilhoState();
}

class _BrilhoState extends State<Brilho> with SingleTickerProviderStateMixin {
  late final AnimationController _controle = AnimationController(
    vsync: this,
    duration: TatuMedidas.duracaoBrilho,
  );

  /// Com [Brilho.vezes], não recomeça sozinho depois de passar.
  bool _passou = false;
  Timer? _comeco;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final mexer = Brilho.animar && !MediaQuery.disableAnimationsOf(context);
    if (mexer && !_controle.isAnimating && !_passou) {
      _passou = widget.vezes != null;
      // Com [vezes], termina com a faixa já fora da área.
      if (widget.inicio > 0) {
        _controle.forward(from: widget.inicio);
      } else if (widget.espera == Duration.zero) {
        _controle.repeat(count: widget.vezes);
      } else {
        _comeco ??= Timer(
          widget.espera,
          () => _controle.repeat(count: widget.vezes),
        );
      }
    } else if (!mexer && _controle.isAnimating) {
      _controle.stop();
    }
  }

  @override
  void dispose() {
    _comeco?.cancel();
    _controle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _SemBrilhoProprio(
      child: AnimatedBuilder(
        animation: _controle,
        child: widget.child,
        builder: (context, filho) => ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (area) => LinearGradient(
            colors: [
              const Color(0x00FFFFFF),
              Color.fromRGBO(255, 255, 255, widget.forca),
              const Color(0x00FFFFFF),
            ],
            stops: const [0.35, 0.5, 0.65],
            transform: _Deslizar(_controle.value),
          ).createShader(area),
          child: filho,
        ),
      ),
    );
  }
}

/// Anda o gradiente de fora da área, à esquerda, até fora, à direita.
class _Deslizar extends GradientTransform {
  const _Deslizar(this.posicao);

  final double posicao;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * (posicao * 2 - 1) * 1.4, 0, 0);
}

/// Dentro de um [Brilho] os blocos não trazem o seu.
class _SemBrilhoProprio extends InheritedWidget {
  const _SemBrilhoProprio({required super.child});

  static bool dentro(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_SemBrilhoProprio>() != null;

  @override
  bool updateShouldNotify(_SemBrilhoProprio old) => false;
}

/// RN-355: na primeira vez, sem nada guardado, a tela mostra blocos
/// cinza no formato do que vai chegar (nunca vazia nem só um carregando),
/// com brilho (issue #164).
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
    final bloco = Container(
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
    return _SemBrilhoProprio.dentro(context) ? bloco : Brilho(child: bloco);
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
      child: Brilho(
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
      child: Brilho(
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
      ),
    );
  }
}

/// Uma foto ou imagem que ainda não chegou: preenche o espaço que a foto vai
/// ocupar, em cinza e com brilho (issue #164). O espaço vem de quem usa.
class EsqueletoPreencher extends StatelessWidget {
  const EsqueletoPreencher({super.key, this.redondo = false});

  final bool redondo;

  @override
  Widget build(BuildContext context) => Brilho(
    child: SizedBox.expand(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: TatuColors.fill,
          shape: redondo ? BoxShape.circle : BoxShape.rectangle,
        ),
      ),
    ),
  );
}

/// Parágrafos de um texto que ainda não chegou (Termos, Política).
class EsqueletoTexto extends StatelessWidget {
  const EsqueletoTexto({super.key, this.linhas = 12});

  final int linhas;

  @override
  Widget build(BuildContext context) {
    const larguras = [1.0, 0.95, 1.0, 0.9, 0.6, 1.0, 0.97, 1.0, 0.85, 0.5];
    return Semantics(
      label: 'Carregando',
      child: Brilho(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < linhas; i++) ...[
              if (i > 0)
                SizedBox(
                  height: larguras[(i - 1) % larguras.length] < 0.7
                      ? TatuMedidas.entreSecoes
                      : TatuMedidas.entreLinhas,
                ),
              FractionallySizedBox(
                widthFactor: larguras[i % larguras.length],
                child: const BlocoEsqueleto(),
              ),
            ],
          ],
        ),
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
