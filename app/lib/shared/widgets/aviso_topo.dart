import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import '../../core/vibracao.dart';
import '../../data/aviso_mensagem.dart';
import 'avatar_iniciais.dart';

/// Aviso escuro fixo sobre a tela (ex.: "Você chegou perto da Ana",
/// "A Luiza ainda não saiu"): ícone, título branco e texto cinza.
class AvisoEscuro extends StatelessWidget {
  const AvisoEscuro({
    super.key,
    required this.icone,
    required this.titulo,
    required this.texto,
  });

  final Widget icone;
  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
    decoration: BoxDecoration(
      color: TatuColors.avisoEscuro,
      borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
      boxShadow: const [
        BoxShadow(
          color: TatuColors.sombra,
          blurRadius: 14,
          offset: Offset(0, 6),
        ),
      ],
    ),
    child: Row(
      children: [
        icone,
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: TatuColors.onAction,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                texto,
                style: const TextStyle(
                  fontSize: 13,
                  color: TatuColors.avisoEscuroTexto,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// O que aconteceu (RN-374): decide a cor e o desenho do ícone, a vibração e
/// o que o leitor de tela diz primeiro.
enum TipoAvisoTopo {
  certo('Certo', TatuColors.online),
  erro('Erro', TatuColors.danger),
  cancelado('Cancelado', TatuColors.textSecondary),
  info('Aviso', TatuColors.textSecondary);

  const TipoAvisoTopo(this.nome, this.cor);

  final String nome;
  final Color cor;
}

/// Aviso rápido no topo da tela, para cliente e profissional (RN-374): uma
/// pílula branca que some sozinha, ao tocar ou ao arrastar para cima. Fica
/// por cima de pop-up e continua na tela seguinte.
///
/// [texto] só quando diz algo que o título não diz. [seguranca]: aviso do
/// alerta silencioso, que nenhum outro tira antes do tempo dele.
void mostrarAvisoTopo(
  BuildContext context, {
  required TipoAvisoTopo tipo,
  required String titulo,
  String texto = '',
  Duration? duracao,
  bool seguranca = false,
}) {
  final aviso = _Aviso(
    tipo: tipo,
    titulo: titulo,
    texto: texto,
    duracao: duracao ?? tempoDoAviso(tipo, titulo, texto),
    seguranca: seguranca,
  );
  final area = _AreaAvisosState._ativa;
  if (area != null) return area._mostrar(aviso);
  // Tela solta, sem o `ComAvisoMensagem` do app (testes): a área entra no
  // Overlay e sai quando não há mais aviso.
  late final OverlayEntry entrada;
  entrada = OverlayEntry(
    builder: (_) => AreaAvisos._solta(aviso, () => entrada.remove()),
  );
  Overlay.of(context, rootOverlay: true).insert(entrada);
}

/// RN-374: mais tempo para textos maiores e para erros.
Duration tempoDoAviso(TipoAvisoTopo tipo, String titulo, String texto) {
  final letras = titulo.characters.length + texto.characters.length;
  final ms = (1500 + 50 * letras).clamp(
    tipo == TipoAvisoTopo.erro ? 4000 : 2500,
    7000,
  );
  return Duration(milliseconds: ms);
}

class _Aviso {
  _Aviso({
    required TipoAvisoTopo this.tipo,
    required this.titulo,
    required this.texto,
    required this.duracao,
    this.seguranca = false,
  }) : mensagem = null;

  /// RN-360: a novidade de outra pessoa, com a foto dela.
  _Aviso.mensagem(MensagemChegou m)
    : tipo = null,
      mensagem = m,
      titulo = m.titulo ?? m.nome,
      texto = m.texto,
      duracao = AreaAvisos.tempoMensagem,
      seguranca = false;

  final TipoAvisoTopo? tipo;
  final MensagemChegou? mensagem;
  final String titulo;
  final String texto;
  final Duration duracao;
  final bool seguranca;

  String get falado => tipo == null
      ? '$titulo: $texto'
      : [tipo!.nome, titulo, if (texto.isNotEmpty) texto].join('. ');
}

/// Onde a pílula aparece: um aviso por vez (RN-374). O novo troca o conteúdo
/// do atual; a mensagem (RN-360) espera a vez, e ninguém tira o do alerta.
class AreaAvisos extends StatefulWidget {
  const AreaAvisos({super.key, required this.aoAbrir})
    : _primeiro = null,
      _aoEsvaziar = null;

  const AreaAvisos._solta(this._primeiro, this._aoEsvaziar) : aoAbrir = null;

  /// Tocar na mensagem. Nulo = esta área não mostra mensagens.
  final void Function(MensagemChegou m)? aoAbrir;
  final _Aviso? _primeiro;
  final VoidCallback? _aoEsvaziar;

  /// Movimento da pílula. `false` nos testes: aparece e some na hora.
  static bool animar = true;

  static const tempoMensagem = Duration(seconds: 5);

  /// A pílula na tela (testes).
  static const chavePilula = Key('pilula-aviso');

  @override
  State<AreaAvisos> createState() => _AreaAvisosState();
}

class _AreaAvisosState extends State<AreaAvisos> with TickerProviderStateMixin {
  static _AreaAvisosState? _ativa;

  static const _tempoEntrada = Duration(milliseconds: 420);
  static const _tempoSaida = Duration(milliseconds: 240);
  static const _tempoTroca = Duration(milliseconds: 200);
  static const _tempoReduzido = Duration(milliseconds: 150);

  /// O ícone começa a ser desenhado aos 220 ms e termina aos 500.
  static const _tempoIcone = Duration(milliseconds: 500);
  static const _inicioIcone = 220 / 500;

  late final _entrada = AnimationController(vsync: this);
  late final _saida = AnimationController(vsync: this);
  late final _icone = AnimationController(vsync: this, duration: _tempoIcone);

  _Aviso? _atual;
  final _fila = <_Aviso>[];
  Timer? _timer;
  bool _saindo = false;
  bool _reduz = false;
  double _arrastou = 0;

  bool get _escuta => widget.aoAbrir != null;

  @override
  void initState() {
    super.initState();
    _ativa = this;
    if (_escuta) avisoMensagem.addListener(_mudouMensagem);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final primeiro = widget._primeiro;
    if (_atual == null && primeiro != null) _entrar(primeiro);
  }

  @override
  void dispose() {
    if (_ativa == this) _ativa = null;
    if (_escuta) avisoMensagem.removeListener(_mudouMensagem);
    _timer?.cancel();
    _entrada.dispose();
    _saida.dispose();
    _icone.dispose();
    super.dispose();
  }

  void _mostrar(_Aviso a) {
    final atual = _atual;
    if (atual == null) return _entrar(a);
    if (_saindo || atual.seguranca) {
      // Espera a vez. Só o último espera, menos o do alerta, que não se perde.
      if (_fila.isNotEmpty && !_fila.last.seguranca) _fila.removeLast();
      _fila.add(a);
      return;
    }
    _trocar(a);
    if (atual.mensagem != null) avisoMensagem.fechar();
  }

  void _mudouMensagem() {
    final m = avisoMensagem.atual;
    final atual = _atual;
    if (m == null) {
      if (atual?.mensagem != null) _sair();
    } else if (atual == null) {
      _entrar(_Aviso.mensagem(m));
    } else if (atual.mensagem != null && !_saindo) {
      _trocar(_Aviso.mensagem(m));
    }
    // Senão, espera o aviso atual terminar.
  }

  void _entrar(_Aviso a) {
    _reduz = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _saindo = false;
    _saida.value = 0;
    if (AreaAvisos.animar) {
      _entrada.duration = _reduz ? _tempoReduzido : _tempoEntrada;
      _entrada.forward(from: 0);
      _reduz ? _icone.value = 1 : _icone.forward(from: 0);
    } else {
      _entrada.value = _icone.value = 1;
    }
    _por(a);
  }

  void _trocar(_Aviso a) {
    if (AreaAvisos.animar && !_reduz) _icone.forward(from: _inicioIcone);
    _por(a);
  }

  void _por(_Aviso a) {
    setState(() => _atual = a);
    // Com leitor de tela, o dobro do tempo.
    final leitor = MediaQuery.maybeAccessibleNavigationOf(context) ?? false;
    _timer?.cancel();
    _timer = Timer(a.duracao * (leitor ? 2 : 1), _fechar);
    // Não repete a vibração que a própria ação acabou de dar.
    if (Vibracao.agoraMesmo) return;
    if (a.tipo == TipoAvisoTopo.certo) Vibracao.leve();
    if (a.tipo == TipoAvisoTopo.erro) Vibracao.erro();
  }

  void _fechar() {
    if (_atual?.mensagem != null && avisoMensagem.atual != null) {
      avisoMensagem.fechar(); // avisa [_mudouMensagem], que tira a pílula
    } else {
      _sair();
    }
  }

  Future<void> _sair() async {
    if (_saindo || _atual == null) return;
    _saindo = true;
    _timer?.cancel();
    if (AreaAvisos.animar) {
      _saida.duration = _reduz ? _tempoReduzido : _tempoSaida;
      await _saida.forward(from: 0);
    }
    if (mounted) _proximo();
  }

  void _proximo() {
    if (_fila.isNotEmpty) return _entrar(_fila.removeAt(0));
    final m = _escuta ? avisoMensagem.atual : null;
    // RN-360: enquanto esperava, a pessoa pode ter aberto a conversa.
    if (m != null && !(m.jaNaTela?.call() ?? false)) {
      return _entrar(_Aviso.mensagem(m));
    }
    setState(() {
      _atual = null;
      _saindo = false;
    });
    if (m != null) avisoMensagem.fechar();
    if (widget._aoEsvaziar case final esvaziou?) {
      if (_ativa == this) _ativa = null;
      esvaziou();
    }
  }

  void _tocou() {
    final m = _atual?.mensagem;
    if (_saindo) return;
    _fechar();
    if (m != null) widget.aoAbrir?.call(m);
  }

  /// Leve balanço no fim da descida.
  static double _balanco(double p) {
    final q = p - 1;
    return 1 + 2.15 * q * q * q + 1.15 * q * q;
  }

  Widget _mover(BuildContext context, Widget? filho) {
    final s = _saida.value;
    if (_reduz) return Opacity(opacity: _entrada.value * (1 - s), child: filho);
    final e = _balanco(_entrada.value);
    final sai = s * s * s;
    final aparece =
        _entrada.value *
        _tempoEntrada.inMilliseconds /
        TatuMedidas.aparecePilula.inMilliseconds;
    return Transform.translate(
      offset: Offset(0, -TatuMedidas.descidaPilula * (1 - e + sai)),
      child: Transform.scale(
        scale: 0.9 + 0.1 * e,
        child: Opacity(
          opacity: aparece.clamp(0.0, 1.0) * (1 - sai),
          child: filho,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final a = _atual;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: a == null
          ? const SizedBox.shrink()
          : SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  TatuMedidas.margem,
                  TatuMedidas.topoPilula,
                  TatuMedidas.margem,
                  0,
                ),
                child: Center(
                  heightFactor: 1,
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_entrada, _saida]),
                    builder: _mover,
                    child: Semantics(
                      container: true,
                      liveRegion: true,
                      button: a.mensagem != null,
                      label: a.falado,
                      excludeSemantics: true,
                      onTap: _tocou,
                      onDismiss: _fechar,
                      child: GestureDetector(
                        onTap: _tocou,
                        onVerticalDragStart: (_) => _arrastou = 0,
                        onVerticalDragUpdate: (d) => _arrastou += d.delta.dy,
                        onVerticalDragEnd: (_) {
                          if (_arrastou < 0) _fechar();
                        },
                        child: _Pilula(
                          aviso: a,
                          icone: _icone,
                          troca: AreaAvisos.animar
                              ? (_reduz ? _tempoReduzido : _tempoTroca)
                              : Duration.zero,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

/// A pílula branca: ícone ou foto, título e texto. Trocar o aviso troca o
/// conteúdo e a largura acompanha.
class _Pilula extends StatelessWidget {
  const _Pilula({
    required this.aviso,
    required this.icone,
    required this.troca,
  });

  final _Aviso aviso;
  final Animation<double> icone;
  final Duration troca;

  /// O antigo some por cima do novo enquanto a largura acompanha.
  Widget _trocando(Widget conteudo) => AnimatedSize(
    duration: troca,
    curve: Curves.easeOut,
    alignment: Alignment.centerLeft, // nada sai da pílula ao crescer
    child: AnimatedSwitcher(
      duration: troca,
      layoutBuilder: (novo, antigos) => Stack(
        children: [
          for (final antigo in antigos)
            Positioned.fill(
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.centerLeft,
                  maxWidth: TatuMedidas.larguraPilula,
                  maxHeight: double.infinity,
                  child: antigo,
                ),
              ),
            ),
          ?novo,
        ],
      ),
      child: conteudo,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final conteudo = _Conteudo(
      key: ObjectKey(aviso),
      aviso: aviso,
      icone: icone,
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: TatuMedidas.larguraPilula),
      child: Material(
        type: MaterialType.transparency,
        child: DecoratedBox(
          key: AreaAvisos.chavePilula,
          decoration: BoxDecoration(
            color: TatuColors.bg,
            borderRadius: BorderRadius.circular(TatuMedidas.raioPilula),
            border: Border.all(color: TatuColors.contornoPilula, width: 0.5),
            boxShadow: const [
              BoxShadow(
                color: TatuColors.sombraPilula,
                blurRadius: TatuMedidas.desfoquePilula,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 20, 11),
            child: troca == Duration.zero ? conteudo : _trocando(conteudo),
          ),
        ),
      ),
    );
  }
}

class _Conteudo extends StatelessWidget {
  const _Conteudo({super.key, required this.aviso, required this.icone});

  final _Aviso aviso;
  final Animation<double> icone;

  @override
  Widget build(BuildContext context) {
    final m = aviso.mensagem;
    // Com a letra aumentada no celular, o aviso cresce em vez de cortar.
    final letraMaior = MediaQuery.textScalerOf(context).scale(1) > 1;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (m != null)
          AvatarIniciais(
            nome: m.nome,
            foto: m.foto,
            tamanho: TatuMedidas.fotoPilula,
          )
        else
          IconeAviso(tipo: aviso.tipo!, desenho: icone),
        const SizedBox(width: TatuMedidas.vaoPilula),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                aviso.titulo,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textWidthBasis: TextWidthBasis.longestLine,
                style: TatuTexto.tituloAviso,
              ),
              if (aviso.texto.isNotEmpty) ...[
                const SizedBox(height: 1),
                Text(
                  aviso.texto,
                  // O aviso com título próprio aparece inteiro (RN-103).
                  maxLines: m?.titulo != null
                      ? 5
                      : m != null
                      ? 2
                      : letraMaior
                      ? null
                      : 3,
                  overflow: m != null || !letraMaior
                      ? TextOverflow.ellipsis
                      : null,
                  textWidthBasis: TextWidthBasis.longestLine,
                  style: TatuTexto.textoAviso,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// O círculo colorido com o ✓, o ! ou o i, desenhado conforme [desenho].
class IconeAviso extends StatelessWidget {
  const IconeAviso({super.key, required this.tipo, required this.desenho});

  final TipoAvisoTopo tipo;
  final Animation<double> desenho;

  @override
  Widget build(BuildContext context) => Container(
    width: TatuMedidas.iconePilula,
    height: TatuMedidas.iconePilula,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: tipo.cor, shape: BoxShape.circle),
    child: CustomPaint(
      size: const Size.square(TatuMedidas.glifoPilula),
      painter: _Traco(
        tipo,
        CurvedAnimation(
          parent: desenho,
          curve: const Interval(
            _AreaAvisosState._inicioIcone,
            1,
            curve: Curves.easeOut,
          ),
        ),
      ),
    ),
  );
}

/// Os traços dos ícones Tabler `check`, `exclamation_mark` e `info_small`,
/// como nos desenhos (o ícone de fonte não dá para desenhar aos poucos).
class _Traco extends CustomPainter {
  _Traco(this.tipo, this.anda) : super(repaint: anda);

  final TipoAvisoTopo tipo;
  final Animation<double> anda;

  @override
  void paint(Canvas canvas, Size size) {
    final p = anda.value;
    if (p <= 0) return;
    canvas.scale(size.width / 24);
    final lapis = Paint()
      ..color = TatuColors.onAction
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final traco = Path();
    Offset? ponto;
    switch (tipo) {
      case TipoAvisoTopo.certo || TipoAvisoTopo.cancelado:
        traco
          ..moveTo(5, 12)
          ..lineTo(10, 17)
          ..lineTo(20, 7);
      case TipoAvisoTopo.erro:
        traco
          ..moveTo(12, 6)
          ..lineTo(12, 13);
        ponto = const Offset(12, 17.5);
      case TipoAvisoTopo.info:
        traco
          ..moveTo(12, 11)
          ..lineTo(12, 17.5);
        ponto = const Offset(12, 6.5);
    }
    // O pontinho do ! e do i entra no fim.
    final linha = ponto == null ? p : (p / 0.7).clamp(0.0, 1.0);
    for (final m in traco.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * linha), lapis);
    }
    if (ponto != null && p > 0.7) {
      canvas.drawCircle(
        ponto,
        1.5 * (p - 0.7) / 0.3,
        Paint()..color = TatuColors.onAction,
      );
    }
  }

  @override
  bool shouldRepaint(_Traco antes) => antes.tipo != tipo || antes.anda != anda;
}
