import 'dart:math';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../../core/localizacao.dart';
import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../data/mapas.dart';
import 'marcador_mapa.dart';

String _cor(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// O Google Maps com a cara do mapa desenhado (`MapaFalso`): quarteirões
/// cinza, ruas brancas, praças verdes e só o nome das ruas.
final estiloMapaTatu =
    '['
    '{"elementType":"geometry","stylers":[{"color":"${_cor(TatuColors.mapaFundo)}"}]},'
    '{"elementType":"labels","stylers":[{"visibility":"off"}]},'
    '{"featureType":"landscape","elementType":"geometry","stylers":[{"color":"${_cor(TatuColors.mapaFundo)}"}]},'
    // No Android, de perto (zoom 16 para cima), a área construída sai
    // cinza-escura mesmo com cor: escondida, fica a cor do terreno.
    '{"featureType":"landscape.man_made","elementType":"geometry","stylers":[{"visibility":"off"}]},'
    '{"featureType":"administrative","elementType":"geometry","stylers":[{"visibility":"off"}]},'
    '{"featureType":"poi","stylers":[{"visibility":"off"}]},'
    '{"featureType":"poi.park","elementType":"geometry","stylers":[{"visibility":"on"},{"color":"${_cor(TatuColors.mapaVerde)}"}]},'
    '{"featureType":"transit","stylers":[{"visibility":"off"}]},'
    '{"featureType":"water","elementType":"geometry","stylers":[{"color":"${_cor(TatuColors.mapaAgua)}"}]},'
    '{"featureType":"road","elementType":"geometry","stylers":[{"color":"${_cor(TatuColors.bg)}"}]},'
    '{"featureType":"road","elementType":"labels.text","stylers":[{"visibility":"on"}]},'
    '{"featureType":"road","elementType":"labels.text.fill","stylers":[{"color":"${_cor(TatuColors.textSecondary)}"}]},'
    '{"featureType":"road","elementType":"labels.text.stroke","stylers":[{"color":"${_cor(TatuColors.bg)}"}]}'
    ']';

/// Contas do mapa (Web Mercator): onde um ponto cai na tela. O mapa não
/// gira nem inclina, então basta o centro e o zoom.
abstract final class ContaMapa {
  /// Ponto num mundo de 256 px (zoom 0).
  static Offset mundo(Posicao p) {
    final s = sin(p.lat * pi / 180).clamp(-0.9999, 0.9999);
    return Offset(
      (p.lng + 180) / 360 * 256,
      (0.5 - log((1 + s) / (1 - s)) / (4 * pi)) * 256,
    );
  }

  static Posicao doMundo(Offset m) {
    final n = pi - 2 * pi * m.dy / 256;
    return Posicao(
      180 / pi * atan((exp(n) - exp(-n)) / 2),
      m.dx / 256 * 360 - 180,
    );
  }

  static Offset naTela(Posicao p, Posicao centro, double zoom, Size tela) =>
      (mundo(p) - mundo(centro)) * pow(2, zoom).toDouble() +
      tela.center(Offset.zero);

  /// Câmera que mostra todos os [pontos] dentro de [margens].
  static (Posicao, double) enquadrar(
    List<Posicao> pontos,
    Size tela,
    EdgeInsets margens, {
    double maximo = 16.5,
  }) {
    final ms = pontos.map(mundo).toList();
    final xs = ms.map((m) => m.dx), ys = ms.map((m) => m.dy);
    final area = Rect.fromLTRB(
      xs.reduce(min),
      ys.reduce(min),
      xs.reduce(max),
      ys.reduce(max),
    );
    double cabe(double espaco, double tamanho) =>
        tamanho <= 0 ? 99 : log(max(espaco, 40) / tamanho) / ln2;
    final zoom = min(
      cabe(tela.width - margens.horizontal, area.width),
      cabe(tela.height - margens.vertical, area.height),
    ).clamp(3.0, maximo);
    final desvio = Offset(
      (margens.right - margens.left) / 2,
      (margens.bottom - margens.top) / 2,
    );
    return (
      doMundo(area.center + desvio / pow(2, zoom).toDouble()),
      zoom.toDouble(),
    );
  }
}

/// Mapa com ruas de verdade e as fotos do cliente (no endereço) e do
/// profissional (onde ele está). O enquadramento acompanha os dois; quem
/// mexer no mapa fica com ele parado por [descanso]. Sem mapa de verdade
/// (testes, sem chave) ou sem o ponto do endereço, mostra o [desenho].
class MapaRuas extends StatefulWidget {
  const MapaRuas({
    super.key,
    required this.desenho,
    required this.cliente,
    required this.fotoCliente,
    this.profissional,
    this.fotoProfissional,
    this.etiqueta,
    this.area = false,
    this.base = 0,
    this.pulso,
    this.caminho,
    this.zoomMaximo = 16.5,
    this.voltar = false,
  });

  /// Até onde aproxima (só com um ponto, é o zoom do mapa).
  final double zoomMaximo;

  /// #287: depois de andar pelo mapa, um botão volta para onde a pessoa
  /// está.
  final bool voltar;

  /// #262: o que falta da rota, do profissional ao cliente.
  final List<Posicao>? caminho;

  /// Faz os círculos da [area] pulsarem (a busca).
  final Animation<double>? pulso;

  final Widget desenho;
  final Posicao? cliente;
  final Widget fotoCliente;

  final Posicao? profissional;
  final Widget? fotoProfissional;

  /// Pílula preta em cima da foto do profissional ("6 min").
  final String? etiqueta;

  /// Círculos verdes em volta do endereço (antes de sair, RN-76).
  final bool area;

  /// Altura coberta pela folha de baixo.
  final double base;

  static const descanso = Duration(seconds: 15);

  @override
  State<MapaRuas> createState() => _MapaRuasState();
}

class _MapaRuasState extends State<MapaRuas> {
  Future<bool>? _pronto;
  GoogleMapController? _controle;
  Posicao? _centro;
  double _zoom = 16;
  Size _tela = Size.zero;
  DateTime? _mexeu;

  EdgeInsets get _margens => const EdgeInsets.fromLTRB(60, 130, 60, 50);

  List<Posicao> get _pontos => [
    widget.cliente!,
    ?widget.profissional,
    // A linha inteira cabe na tela.
    ...?widget.caminho,
  ];

  @override
  void didUpdateWidget(MapaRuas antes) {
    super.didUpdateWidget(antes);
    if (widget.cliente == null) return;
    if (antes.cliente != widget.cliente ||
        antes.profissional != widget.profissional ||
        antes.caminho?.length != widget.caminho?.length) {
      _enquadrar();
    }
  }

  /// No navegador o Google só usa zoom inteiro e arredonda para cima: um
  /// dos dois saía da tela. Para baixo, os dois sempre cabem.
  (Posicao, double) _camera(Size tela) {
    final (_, z) = ContaMapa.enquadrar(
      _pontos,
      tela,
      _margens,
      maximo: widget.zoomMaximo,
    );
    return ContaMapa.enquadrar(
      _pontos,
      tela,
      _margens,
      maximo: kIsWeb ? z.floorToDouble() : z,
    );
  }

  /// O mapa saiu de onde [_camera] o deixaria?
  bool get _longe {
    if (_centro == null || _tela.isEmpty) return false;
    final (c, z) = _camera(_tela);
    final fora = ContaMapa.naTela(c, _centro!, _zoom, _tela);
    return (fora - _tela.center(Offset.zero)).distance >
            TatuMedidas.marcadorMapa ||
        (_zoom - z).abs() > .6;
  }

  void _voltar() {
    _mexeu = null;
    _enquadrar();
  }

  void _enquadrar() {
    final m = _mexeu;
    if (_tela.isEmpty ||
        (m != null && DateTime.now().difference(m) < MapaRuas.descanso)) {
      return;
    }
    final (c, z) = _camera(_tela);
    _controle?.animateCamera(
      CameraUpdate.newLatLngZoom(LatLng(c.lat, c.lng), z),
    );
  }

  @override
  void dispose() {
    // O próprio GoogleMap fecha o controle: fechar aqui também dava erro
    // no navegador.
    _controle = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!mapas.mapaDeVerdade || widget.cliente == null) return widget.desenho;
    return FutureBuilder<bool>(
      future: _pronto ??= mapas.prepararMapa(),
      builder: (context, s) {
        if (s.data == false || s.hasError) return widget.desenho;
        return ColoredBox(
          color: TatuColors.mapaFundo,
          child: s.data != true
              ? const SizedBox.expand()
              : Padding(
                  // O mapa acaba onde a folha começa: a marca do Google
                  // precisa ficar à vista.
                  padding: EdgeInsets.only(bottom: widget.base),
                  child: LayoutBuilder(builder: _mapa),
                ),
        );
      },
    );
  }

  Widget _mapa(BuildContext context, BoxConstraints c) {
    final tela = c.biggest;
    if (tela.height < 60) return const SizedBox.expand();
    if (tela != _tela) {
      final primeira = _tela.isEmpty;
      _tela = tela;
      if (primeira || _controle == null) {
        final (p, z) = _camera(tela);
        _centro = p;
        _zoom = z;
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _enquadrar();
        });
      }
    }
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        Positioned.fill(
          child: Listener(
            onPointerDown: (_) => _mexeu = DateTime.now(),
            onPointerSignal: (_) => _mexeu = DateTime.now(),
            child: GoogleMap(
              style: estiloMapaTatu,
              initialCameraPosition: CameraPosition(
                target: LatLng(_centro!.lat, _centro!.lng),
                zoom: _zoom,
              ),
              onMapCreated: (m) {
                _controle = m;
                _enquadrar();
              },
              onCameraMove: (p) => setState(() {
                _centro = Posicao(p.target.latitude, p.target.longitude);
                _zoom = p.zoom;
              }),
              webGestureHandling: WebGestureHandling.greedy,
              webCameraControlEnabled: false,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
              compassEnabled: false,
              rotateGesturesEnabled: false,
              tiltGesturesEnabled: false,
              buildingsEnabled: false,
              indoorViewEnabled: false,
            ),
          ),
        ),
        // As fotos não seguram o toque: o dedo arrasta o mapa.
        Positioned.fill(
          child: IgnorePointer(
            child: TweenAnimationBuilder<Offset>(
              // A posição chega a cada 15 s: a foto desliza até a nova.
              tween: Tween(
                end: ContaMapa.mundo(widget.profissional ?? widget.cliente!),
              ),
              duration: const Duration(milliseconds: 1200),
              builder: (context, m, _) => _fotos(ContaMapa.doMundo(m)),
            ),
          ),
        ),
        if (widget.voltar)
          Positioned(
            right: TatuMedidas.margem,
            bottom: TatuMedidas.margem,
            child: _BotaoVoltar(visivel: _longe, onTap: _voltar),
          ),
      ],
    );
  }

  Widget _fotos(Posicao profissional) {
    Offset tela(Posicao p) => ContaMapa.naTela(p, _centro!, _zoom, _tela);
    final casa = tela(widget.cliente!);
    final foto = widget.fotoProfissional;
    var eu = tela(profissional);
    // Quase no mesmo ponto: um ao lado do outro, sem esconder ninguém.
    const lado = TatuMedidas.marcadorMapa + 4;
    if ((eu - casa).distance < lado) eu = casa - const Offset(lado, 0);
    return Stack(
      children: [
        if (widget.area)
          Positioned.fill(
            child: CustomPaint(painter: _Circulos(casa, widget.pulso)),
          ),
        if (widget.caminho case final c? when foto != null)
          Positioned.fill(
            child: CustomPaint(
              painter: _Linha([eu, for (final p in c.skip(1)) tela(p), casa]),
            ),
          ),
        MarcadorMapa(centro: casa, avatar: widget.fotoCliente),
        if (foto != null && widget.profissional != null) ...[
          if (widget.etiqueta case final t?) EtiquetaMapa(centro: eu, texto: t),
          MarcadorMapa(centro: eu, avatar: foto),
        ],
      ],
    );
  }
}

/// #287: volta o mapa para onde a pessoa está; some quando já está lá.
class _BotaoVoltar extends StatelessWidget {
  const _BotaoVoltar({required this.visivel, required this.onTap});

  final bool visivel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 200),
    child: !visivel
        ? const SizedBox.shrink()
        // No navegador, o toque não pode cair no mapa.
        : PointerInterceptor(
            child: Semantics(
              button: true,
              label: 'Voltar para onde estou',
              child: Material(
                color: TatuColors.bg,
                shape: const CircleBorder(),
                elevation: 2,
                shadowColor: TatuColors.sombra,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onTap,
                  child: const SizedBox.square(
                    dimension: TatuMedidas.alturaBusca,
                    child: Icon(TablerIcons.current_location, size: 24),
                  ),
                ),
              ),
            ),
          ),
  );
}

/// A rota, embaixo das fotos.
class _Linha extends CustomPainter {
  _Linha(this.pontos);

  final List<Offset> pontos;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()..addPolygon(pontos, false),
    Paint()
      ..color = TatuColors.action
      ..style = PaintingStyle.stroke
      ..strokeWidth = TatuMedidas.linhaRota
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round,
  );

  @override
  bool shouldRepaint(_Linha old) => true;
}

class _Circulos extends CustomPainter {
  _Circulos(this.centro, this.pulso) : super(repaint: pulso);

  final Offset centro;
  final Animation<double>? pulso;

  @override
  void paint(Canvas canvas, Size size) {
    final mais = 12 * (pulso?.value ?? 0);
    for (final (r, a) in [(170.0, .10), (115.0, .14), (60.0, .22)]) {
      canvas.drawCircle(
        centro,
        r + mais,
        Paint()..color = TatuColors.online.withValues(alpha: a),
      );
    }
  }

  @override
  bool shouldRepaint(_Circulos old) => old.centro != centro;
}

/// Avisa a altura do filho (a folha que cobre a base do mapa).
class MedirAltura extends StatefulWidget {
  const MedirAltura({super.key, required this.aoMudar, required this.child});

  final ValueChanged<double> aoMudar;
  final Widget child;

  @override
  State<MedirAltura> createState() => _MedirAlturaState();
}

class _MedirAlturaState extends State<MedirAltura> {
  double? _ultima;

  void _medir(Duration _) {
    if (!mounted) return;
    final h = context.size?.height;
    if (h == null || h == _ultima) return;
    _ultima = h;
    widget.aoMudar(h);
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback(_medir);
    return NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (_) {
        WidgetsBinding.instance.addPostFrameCallback(_medir);
        return true;
      },
      child: SizeChangedLayoutNotifier(child: widget.child),
    );
  }
}
