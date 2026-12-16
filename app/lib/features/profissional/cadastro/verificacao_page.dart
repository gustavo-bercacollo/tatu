import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../data/canal_tatu.dart';
import '../../../data/guia_selfie.dart';
import '../../../data/login.dart';
import '../../../data/modo_app.dart';
import '../../../data/profissional.dart';
import '../../../shared/widgets/nota_icone.dart';
import '../../../data/seguranca.dart';
import '../../cliente/verificar_identidade_page.dart';
import 'resultado_page.dart';
import 'aceite_page.dart';
import 'selfie_page.dart';

/// Passo 4 (#200, RN-277): só a selfie, comparada com a foto que o
/// governo já tem (V2). Documento só no plano B (#201).
class VerificacaoIntroPage extends StatelessWidget {
  const VerificacaoIntroPage({super.key});

  @override
  Widget build(BuildContext context) => const AntesDaSelfiePage();
}

enum EtapaFoto { frente, verso, selfie }

/// P13/P14 · Fotos da verificação (só câmera, sem galeria).
/// A câmera abre ao vivo dentro do quadro: a de trás para o documento
/// (frente e verso) e a da frente para a selfie. A câmera fica aberta
/// entre as fotos, para ninguém esperar ela ligar de novo.
/// Sem câmera ao vivo (navegador sem permissão, testes), o botão abre a
/// câmera do celular.
/// Com [refazendo], tira só esta foto e volta para "Em análise".
/// Com [cliente], é a verificação do cliente (documento → selfie, visual
/// com cantos verdes) e termina em "Identidade verificada".
class CameraVerificacaoPage extends StatefulWidget {
  const CameraVerificacaoPage({
    super.key,
    required this.etapa,
    this.refazendo = false,
    this.planoB = false,
    this.cliente = false,
    this.ligarPreferencia = true,
  });

  final EtapaFoto etapa;
  final bool refazendo;

  /// #201 (V7): frente e verso do documento; a selfie já foi tirada.
  final bool planoB;
  final bool cliente;

  /// Cliente: ao terminar, liga "Preferir profissionais mulheres".
  final bool ligarPreferencia;

  /// Desligado nos testes e nas capturas (sem câmera de verdade).
  static bool cameraAoVivo = true;

  @override
  State<CameraVerificacaoPage> createState() => _CameraVerificacaoPageState();
}

class _CameraVerificacaoPageState extends State<CameraVerificacaoPage> {
  late EtapaFoto _etapa = widget.etapa;
  CameraController? _camera;
  List<CameraDescription> _cameras = const [];
  Uint8List? _foto;
  bool _tirando = false;

  /// #200: guia de enquadramento da selfie (só Android, câmera ao vivo).
  FaceDetector? _detector;
  DicaSelfie? _dica;
  bool _analisando = false;
  DateTime _ultimaAnalise = DateTime(0);
  bool get _comGuia =>
      _selfie &&
      !widget.cliente &&
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android;

  bool get _selfie => _etapa == EtapaFoto.selfie;
  bool get _aoVivo => _camera?.value.isInitialized ?? false;

  @override
  void initState() {
    super.initState();
    _ligarCamera();
  }

  @override
  void dispose() {
    _pararGuia();
    _camera?.dispose();
    super.dispose();
  }

  /// Liga a análise do rosto nos quadros da câmera (poucas por segundo).
  Future<void> _ligarGuia() async {
    final cam = _camera;
    if (!_comGuia || cam == null || !cam.value.isInitialized) return;
    if (cam.value.isStreamingImages) return;
    _detector ??= FaceDetector(
      options: FaceDetectorOptions(performanceMode: FaceDetectorMode.fast),
    );
    try {
      await cam.startImageStream(_analisar);
    } catch (_) {
      // Sem guia: a selfie continua funcionando.
    }
  }

  Future<void> _pararGuia() async {
    final cam = _camera;
    try {
      if (cam != null && cam.value.isStreamingImages) {
        await cam.stopImageStream();
      }
    } catch (_) {}
  }

  Future<void> _analisar(CameraImage quadro) async {
    final agora = DateTime.now();
    if (_analisando ||
        agora.difference(_ultimaAnalise) < const Duration(milliseconds: 300)) {
      return;
    }
    final cam = _camera;
    final detector = _detector;
    if (cam == null || detector == null || quadro.planes.isEmpty) return;
    _analisando = true;
    _ultimaAnalise = agora;
    try {
      final giro = InputImageRotationValue.fromRawValue(
        cam.description.sensorOrientation,
      );
      if (giro == null) return;
      final imagem = InputImage.fromBytes(
        bytes: quadro.planes.first.bytes,
        metadata: InputImageMetadata(
          size: Size(quadro.width.toDouble(), quadro.height.toDouble()),
          rotation: giro,
          format: InputImageFormat.nv21,
          bytesPerRow: quadro.planes.first.bytesPerRow,
        ),
      );
      final rostos = await detector.processImage(imagem);
      // Imagem em pé: largura e altura trocam quando a câmera está deitada.
      final deitada =
          giro == InputImageRotation.rotation90deg ||
          giro == InputImageRotation.rotation270deg;
      final larg = (deitada ? quadro.height : quadro.width).toDouble();
      final alt = (deitada ? quadro.width : quadro.height).toDouble();
      final dica = dicaDoEnquadramento(
        rostos: [for (final f in rostos) f.boundingBox],
        largura: larg,
        altura: alt,
        giro: rostos.length == 1 ? rostos.single.headEulerAngleY : null,
      );
      if (mounted && dica != _dica) setState(() => _dica = dica);
    } catch (_) {
      // Quadro que não deu para ler: tenta no próximo.
    } finally {
      _analisando = false;
    }
  }

  CameraDescription? _escolher(bool frontal) {
    final lado = frontal ? CameraLensDirection.front : CameraLensDirection.back;
    for (final c in _cameras) {
      if (c.lensDirection == lado) return c;
    }
    return _cameras.isEmpty ? null : _cameras.first;
  }

  Future<void> _ligarCamera() async {
    if (!CameraVerificacaoPage.cameraAoVivo) return;
    try {
      if (_cameras.isEmpty) {
        _cameras = await availableCameras().timeout(const Duration(seconds: 8));
      }
      final desc = _escolher(_selfie);
      if (desc == null) throw CameraException('sem-camera', '');
      final antiga = _camera;
      if (antiga != null && antiga.description == desc) return;
      final nova = CameraController(
        desc,
        // Selfie menor: o fornecedor aceita até 2 MB (#200).
        _selfie ? ResolutionPreset.medium : ResolutionPreset.high,
        enableAudio: false,
        // NV21: o formato que a detecção de rosto lê no Android.
        imageFormatGroup: _comGuia ? ImageFormatGroup.nv21 : null,
      );
      _camera = nova;
      await antiga?.dispose();
      await nova.initialize().timeout(const Duration(seconds: 8));
      if (mounted) setState(() {});
      await _ligarGuia();
    } catch (_) {
      // Sem câmera ao vivo: o botão abre a câmera do celular.
      if (mounted) setState(() {});
    }
  }

  Future<void> _tirar() async {
    if (_tirando) return;
    setState(() => _tirando = true);
    try {
      Uint8List? foto;
      if (_aoVivo) {
        await _pararGuia();
        final arquivo = await _camera!.takePicture();
        foto = await arquivo.readAsBytes();
      } else {
        foto = await profissional.tirarFoto(frontal: _selfie);
      }
      if (!mounted) return;
      setState(() => _foto = foto ?? _foto);
    } on CameraDoDocumentoNegada {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Permita o uso da câmera nos ajustes do celular.'),
          ),
        );
    } finally {
      if (mounted) setState(() => _tirando = false);
    }
  }

  void _usar() {
    final foto = _foto!;
    if (widget.cliente) {
      if (_selfie) {
        seguranca.verificarIdentidade(
          ligarPreferencia: widget.ligarPreferencia,
        );
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => IdentidadeVerificadaPage(
              paraPreferencia: widget.ligarPreferencia,
            ),
          ),
        );
        return;
      }
      setState(() {
        _foto = null;
        _etapa = EtapaFoto.selfie;
      });
      _ligarCamera();
      return;
    }
    switch (_etapa) {
      case EtapaFoto.frente:
        profissional.fotoFrente = foto;
      case EtapaFoto.verso:
        profissional.fotoVerso = foto;
      case EtapaFoto.selfie:
        profissional.selfie = foto;
    }
    // #201: o verso fecha o plano B; documento e selfie vão juntos.
    if (widget.planoB && _etapa == EtapaFoto.verso) {
      final selfie = profissional.selfie;
      if (selfie != null) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) =>
                ConferindoSelfiePage(selfie: selfie, documento: true),
          ),
        );
        return;
      }
    }
    if (_selfie && widget.refazendo) {
      // V6 → nova selfie: confere de novo (#200).
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => ConferindoSelfiePage(selfie: foto)),
      );
      return;
    }
    if (_selfie && !widget.refazendo) {
      // RN-150: aceite ativo antes de enviar para análise.
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AceiteProfissionalPage(onEnviar: _enviarAnalise),
        ),
      );
      return;
    }
    if (widget.refazendo) {
      _enviarAnalise();
      return;
    }
    // Próxima foto na mesma tela, com a câmera já ligada.
    setState(() {
      _foto = null;
      _etapa = _etapa == EtapaFoto.frente ? EtapaFoto.verso : EtapaFoto.selfie;
    });
    if (_selfie) _ligarCamera();
  }

  /// Envia para análise e abre "Em análise".
  Future<void> _enviarAnalise() async {
    // Fase 2: profissões e Pix vão para o servidor (RN-06). PENDENTE: as
    // fotos (Fase 5, Storage).
    final bool aprovado;
    try {
      aprovado = await profissional.enviarAoServidor();
    } on ErroLogin catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.mensagem)));
      }
      return;
    }
    if (!mounted) return;
    // Cadastro enviado: o app passa a abrir no modo profissional, mesmo se
    // a pessoa fechar antes do resultado.
    lembrarModo(ModoApp.profissional);
    final selfie = profissional.selfie;
    // RN-115/RN-116: cadastro concluído: o canal do Tatu dá as
    // boas-vindas (só na primeira vez).
    if (!widget.refazendo) {
      canalTatu.profissional.comecar(
        boasVindasProfissional(profissional.primeiroNome),
      );
    }
    // #200 (RN-357): a selfie é conferida com a foto oficial (V4), que
    // decide a próxima tela. Sem selfie (refazendo o documento): como antes.
    if (selfie != null && !widget.refazendo) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => ConferindoSelfiePage(selfie: selfie)),
        (r) => r.isFirst,
      );
      return;
    }
    if (aprovado) {
      profissional.definirVerificacao(Verificacao.aprovada);
    } else {
      profissional.enviarVerificacao();
    }
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => aprovado ? const AprovadoPage() : const EmAnalisePage(),
      ),
      (r) => r.isFirst,
    );
  }

  String get _topo => switch (_etapa) {
    EtapaFoto.frente =>
      widget.refazendo ? 'Frente do documento' : 'Documento · 1 de 2',
    EtapaFoto.verso => 'Documento · 2 de 2',
    EtapaFoto.selfie => 'Selfie',
  };

  String get _titulo {
    if (_foto != null) return 'Ficou boa?';
    return switch (_etapa) {
      EtapaFoto.frente => 'Frente do documento',
      EtapaFoto.verso => 'Agora, o verso',
      EtapaFoto.selfie => 'Agora, uma selfie',
    };
  }

  String get _texto {
    if (_foto != null) {
      return _selfie
          ? 'Confira se o rosto aparece inteiro e nítido.'
          : 'Confira se dá para ler todos os dados.';
    }
    return switch (_etapa) {
      EtapaFoto.frente => 'Encaixe o documento no quadro.',
      EtapaFoto.verso => 'Vire o documento e encaixe no quadro.',
      EtapaFoto.selfie => 'Olhe para a câmera e fique parado.',
    };
  }

  /// O que aparece dentro do quadro: a foto tirada ou a câmera ao vivo.
  Widget _conteudoQuadro() {
    if (_foto != null) {
      final foto = Image.memory(_foto!, fit: BoxFit.cover);
      // #216: a câmera da frente mostra a pessoa como num espelho; a foto
      // tirada aparece do mesmo jeito, para não parecer "virada". Só a
      // tela muda: o que vai para a conferência é a foto como saiu.
      return _etapa == EtapaFoto.selfie
          ? Transform.flip(flipX: true, child: foto)
          : foto;
    }
    if (_aoVivo) {
      final tamanho = _camera!.value.previewSize;
      final larg = tamanho?.height ?? 3;
      final alt = tamanho?.width ?? 4;
      return FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: larg,
          height: alt,
          child: CameraPreview(_camera!),
        ),
      );
    }
    return _selfie
        ? const FractionallySizedBox(
            widthFactor: 0.7,
            child: FittedBox(
              alignment: Alignment.bottomCenter,
              child: Icon(
                TablerIcons.user_filled,
                color: TatuColors.editorTrilho,
              ),
            ),
          )
        : const Icon(TablerIcons.id, size: 64, color: TatuColors.editorTrilho);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.cliente) return _visualCliente();
    const branco = TatuColors.onAction;
    final cinzaClaro = branco.withValues(alpha: 0.75);
    final dica = _foto == null ? _dica : null;
    final quadro = _selfie
        ? AspectRatio(
            aspectRatio: 0.78,
            child: Container(
              decoration: ShapeDecoration(
                color: TatuColors.editorFundo,
                // #200: oval verde quando o rosto está bem enquadrado.
                shape: OvalBorder(
                  side: BorderSide(
                    color: dica == DicaSelfie.ok
                        ? TatuColors.online
                        : TatuColors.onAction,
                    width: 4,
                  ),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: _conteudoQuadro(),
            ),
          )
        : AspectRatio(
            aspectRatio: 1.58,
            child: Container(
              decoration: BoxDecoration(
                color: TatuColors.editorFundo,
                borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
                border: Border.all(color: TatuColors.onAction, width: 3),
              ),
              clipBehavior: Clip.antiAlias,
              child: _conteudoQuadro(),
            ),
          );
    return Scaffold(
      backgroundColor: TatuColors.action,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: TatuMedidas.larguraMax),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                TatuMedidas.margemCadastro,
                TatuMedidas.topo,
                TatuMedidas.margemCadastro,
                TatuMedidas.base,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Semantics(
                        button: true,
                        label: 'Fechar',
                        child: Material(
                          color: TatuColors.editorTrilho,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => Navigator.of(context).maybePop(),
                            child: const SizedBox(
                              width: 40,
                              height: 40,
                              child: Icon(
                                TablerIcons.x,
                                size: 20,
                                color: branco,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          _topo,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: branco,
                          ),
                        ),
                      ),
                      const SizedBox(width: 40),
                    ],
                  ),
                  const SizedBox(height: TatuMedidas.entreSecoes),
                  Text(
                    _titulo,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: branco,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    dica?.texto ?? _texto,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: dica == null
                          ? FontWeight.w400
                          : FontWeight.w600,
                      color: dica == DicaSelfie.ok
                          ? TatuColors.online
                          : dica == null
                          ? cinzaClaro
                          : branco,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Expanded(child: Center(child: quadro)),
                  const SizedBox(height: TatuMedidas.entreSecoes),
                  if (_foto != null) ...[
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: branco,
                        foregroundColor: TatuColors.textPrimary,
                      ),
                      onPressed: _usar,
                      child: const Text('Usar esta foto'),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: TatuColors.editorFundo,
                        foregroundColor: branco,
                      ),
                      onPressed: () {
                        setState(() {
                          _foto = null;
                          _dica = null;
                        });
                        // Sem câmera ao vivo, já abre a câmera do celular.
                        if (!_aoVivo) _tirar();
                        _ligarGuia();
                      },
                      child: const Text('Tirar outra'),
                    ),
                  ] else ...[
                    NotaIcone(
                      icone: _selfie
                          ? TablerIcons.eyeglass_off
                          : TablerIcons.sun,
                      texto: _selfie
                          ? 'Sem óculos escuros ou boné.'
                          : 'Lugar claro, sem reflexo no documento.',
                      cor: cinzaClaro,
                    ),
                    const SizedBox(height: 10),
                    NotaIcone(
                      icone: _selfie ? TablerIcons.sun : TablerIcons.id,
                      texto: _selfie
                          ? 'Boa luz no rosto, sem sombras.'
                          : 'Tire o documento da capinha.',
                      cor: cinzaClaro,
                    ),
                    const SizedBox(height: 28),
                    Center(
                      child: Semantics(
                        button: true,
                        label: 'Tirar foto',
                        child: GestureDetector(
                          onTap: _tirar,
                          child: Container(
                            width: 76,
                            height: 76,
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: branco, width: 4),
                            ),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: _tirando
                                    ? branco.withValues(alpha: 0.5)
                                    : branco,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Visual da verificação do cliente: título no topo, quadro com cantos
  /// verdes (documento) ou oval verde (selfie), instrução embaixo e o
  /// botão redondo de tirar.
  Widget _visualCliente() {
    const branco = TatuColors.onAction;
    final cinza = branco.withValues(alpha: 0.6);
    final conferindo = _foto != null;
    final quadro = _selfie
        ? AspectRatio(
            aspectRatio: 0.76,
            child: Container(
              decoration: const ShapeDecoration(
                color: TatuColors.editorFundo,
                shape: OvalBorder(
                  side: BorderSide(color: TatuColors.online, width: 4),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: _conteudoQuadro(),
            ),
          )
        : AspectRatio(
            aspectRatio: 1.52,
            child: CustomPaint(
              foregroundPainter: const _CantosVerdes(),
              child: Container(
                margin: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: TatuColors.editorFundo,
                  borderRadius: BorderRadius.circular(TatuMedidas.raioCampo),
                  border: Border.all(color: branco, width: 3),
                ),
                clipBehavior: Clip.antiAlias,
                child: _conteudoQuadro(),
              ),
            ),
          );
    final titulo = conferindo
        ? 'Ficou boa?'
        : _selfie
        ? 'Olhe para a câmera e pisque'
        : 'Encaixe o documento no quadro';
    final texto = conferindo
        ? (_selfie
              ? 'Confira se o rosto aparece inteiro e nítido.'
              : 'Confira se dá para ler todos os dados.')
        : _selfie
        ? 'Assim sabemos que é uma pessoa de verdade.'
        : 'A foto é tirada sozinha quando estiver nítida.';
    return Scaffold(
      backgroundColor: TatuColors.textPrimary,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: TatuMedidas.larguraMax),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                TatuMedidas.margem,
                TatuMedidas.topo,
                TatuMedidas.margem,
                TatuMedidas.base,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 36,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Semantics(
                            button: true,
                            label: 'Voltar',
                            child: Material(
                              color: TatuColors.editorFundo,
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () => Navigator.of(context).maybePop(),
                                child: const SizedBox(
                                  width: 36,
                                  height: 36,
                                  child: Icon(
                                    TablerIcons.chevron_left,
                                    size: 20,
                                    color: branco,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Text(
                          _selfie ? 'Agora uma selfie' : 'Frente do documento',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: branco,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: _selfie ? 50 : 0),
                    child: quadro,
                  ),
                  const SizedBox(height: TatuMedidas.entreSecoes + 12),
                  Text(
                    titulo,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w500,
                      color: branco,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    texto,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: cinza),
                  ),
                  const Spacer(),
                  if (conferindo) ...[
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: branco,
                        foregroundColor: TatuColors.textPrimary,
                      ),
                      onPressed: _usar,
                      child: const Text('Usar esta foto'),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: TatuColors.editorFundo,
                        foregroundColor: branco,
                      ),
                      onPressed: () {
                        setState(() => _foto = null);
                        if (!_aoVivo) _tirar();
                      },
                      child: const Text('Tirar outra'),
                    ),
                  ] else
                    Center(
                      child: Semantics(
                        button: true,
                        label: 'Tirar foto',
                        child: GestureDetector(
                          onTap: _tirar,
                          child: Container(
                            width: 72,
                            height: 72,
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: branco, width: 4),
                            ),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: _tirando
                                    ? branco.withValues(alpha: 0.5)
                                    : branco,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Cantos verdes em volta do quadro do documento.
class _CantosVerdes extends CustomPainter {
  const _CantosVerdes();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = TatuColors.online
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    const l = 34.0;
    final w = size.width;
    final h = size.height;
    for (final (x, y, dx, dy) in [
      (0.0, 0.0, 1.0, 1.0),
      (w, 0.0, -1.0, 1.0),
      (0.0, h, 1.0, -1.0),
      (w, h, -1.0, -1.0),
    ]) {
      canvas.drawLine(Offset(x, y), Offset(x + dx * l, y), p);
      canvas.drawLine(Offset(x, y), Offset(x, y + dy * l), p);
    }
  }

  @override
  bool shouldRepaint(_CantosVerdes oldDelegate) => false;
}
