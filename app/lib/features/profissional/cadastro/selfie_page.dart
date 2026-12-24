import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/login.dart';
import '../../../data/profissional.dart';
import '../../../data/verificacao_selfie.dart';
import '../../../shared/widgets/barrinhas_cadastro.dart';
import '../../../shared/widgets/grupo_cartao.dart';
import '../../../shared/widgets/nota_icone.dart';
import '../../../shared/widgets/tela_permissao.dart';
import 'resultado_page.dart';
import 'verificacao_page.dart';

/// Ícone grande das telas da selfie (rosto).
Widget iconeRostoSelfie() =>
    const Icon(TablerIcons.face_id, size: 40, color: TatuColors.textPrimary);

/// Linha de dica com ícone (V2).
class DicaLinhaSelfie extends StatelessWidget {
  const DicaLinhaSelfie(this.icone, this.texto, {super.key});

  final IconData icone;
  final String texto;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: TatuMedidas.alturaLinha,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Icon(icone, size: 20, color: TatuColors.textPrimary),
          const SizedBox(width: 12),
          Expanded(child: Text(texto, style: TatuTexto.corpo)),
        ],
      ),
    ),
  );
}

/// V2 (#200, RN-277): antes da selfie. Ninguém envia documento no caminho
/// normal: a selfie é comparada com a foto que o governo já tem (RN-357).
class AntesDaSelfiePage extends StatelessWidget {
  const AntesDaSelfiePage({super.key});

  @override
  Widget build(BuildContext context) => TelaPermissao(
    passo: ParteCadastro.selfie,
    icone: iconeRostoSelfie(),
    titulo: 'Agora uma selfie',
    texto:
        'Comparamos com a foto que o governo já tem de você, da CNH ou do '
        'RG. Você não envia nenhum documento.',
    extra: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GrupoCartao(
          fundo: TatuColors.surfaceGrouped,
          inicioDivisor: 48,
          linhas: const [
            DicaLinhaSelfie(TablerIcons.sun, 'Lugar com luz'),
            DicaLinhaSelfie(
              TablerIcons.sunglasses,
              'Sem boné e sem óculos escuros',
            ),
            DicaLinhaSelfie(TablerIcons.face_id, 'Rosto inteiro no círculo'),
          ],
        ),
        const SizedBox(height: TatuMedidas.entreItens),
        const Text(
          'Sua selfie serve só para confirmar quem você é.',
          textAlign: TextAlign.center,
          style: TatuTexto.nota,
        ),
      ],
    ),
    principal: 'Tirar selfie',
    onPrincipal: () => Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const CameraVerificacaoPage(etapa: EtapaFoto.selfie),
      ),
    ),
  );
}

/// V4 (#200): conferindo a selfie no servidor. Leva alguns segundos; o
/// resultado decide a próxima tela.
class ConferindoSelfiePage extends StatefulWidget {
  const ConferindoSelfiePage({
    super.key,
    required this.selfie,
    this.documento = false,
  });

  final Uint8List selfie;

  /// Plano B (#201): confere o documento (frente e verso já tirados) com a
  /// selfie, em vez da foto do governo.
  final bool documento;

  @override
  State<ConferindoSelfiePage> createState() => _ConferindoSelfiePageState();
}

class _ConferindoSelfiePageState extends State<ConferindoSelfiePage> {
  String? _erro;

  @override
  void initState() {
    super.initState();
    _conferir();
  }

  Future<void> _conferir() async {
    setState(() => _erro = null);
    ResultadoSelfie? r;
    try {
      final frente = profissional.fotoFrente;
      r = widget.documento && frente != null
          ? await conferirDocumento(
              frente,
              profissional.fotoVerso,
              widget.selfie,
            )
          : await conferirSelfie(widget.selfie);
    } on ErroLogin catch (e) {
      if (mounted) setState(() => _erro = e.mensagem);
      return;
    }
    if (!mounted) return;
    // Sem servidor (testes, demonstração): segue como antes (em análise).
    final situacao = r?.situacao ?? SituacaoSelfie.analise;
    switch (situacao) {
      case SituacaoSelfie.aprovado:
        profissional.definirVerificacao(Verificacao.aprovada);
        _ir(const AprovadoPage());
      case SituacaoSelfie.tenteDeNovo when motivoDoDocumento(r!.motivo):
        // #201: o documento não serviu; outra foto dele (a selfie fica).
        _ir(PrecisamosDocumentoPage(motivo: r.motivo));
      case SituacaoSelfie.tenteDeNovo:
        _ir(SelfieRuimPage(motivo: r!.motivo, tentativa: r.tentativa));
      // #201 (V7): a base oficial não tem foto da pessoa: documento.
      case SituacaoSelfie.planoB when !widget.documento:
        _ir(const PrecisamosDocumentoPage());
      case SituacaoSelfie.analise:
      case SituacaoSelfie.planoB:
        profissional.enviarVerificacao();
        _ir(const EmAnalisePage());
      case SituacaoSelfie.limite:
        setState(() => _erro = 'Muitas tentativas hoje. Tente amanhã.');
      case SituacaoSelfie.erro:
        setState(
          () => _erro = 'Não deu para conferir agora. Tente em instantes.',
        );
    }
  }

  void _ir(Widget tela) => Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => tela),
    (r) => r.isFirst,
  );

  @override
  Widget build(BuildContext context) {
    final erro = _erro;
    if (erro != null) {
      return TelaPermissao(
        voltar: false,
        aviso: true,
        icone: const Icon(
          TablerIcons.alert_triangle,
          size: 40,
          color: TatuColors.warningTexto,
        ),
        titulo: 'Não deu para conferir',
        texto: erro,
        principal: 'Tentar de novo',
        onPrincipal: _conferir,
        // Sai para a Home do profissional (em análise), nunca a do cliente.
        alternativa: 'Fazer depois',
        onAlternativa: () => abrirHomeProfissional(context),
      );
    }
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: TatuMedidas.margem),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: SizedBox(
                    width: 100,
                    height: 100,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        const SizedBox.expand(
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: TatuColors.action,
                            backgroundColor: TatuColors.trilho,
                          ),
                        ),
                        iconeRostoSelfie(),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: TatuMedidas.entreSecoes),
                const Text(
                  'Conferindo sua identidade',
                  textAlign: TextAlign.center,
                  style: TatuTexto.tituloFolha,
                ),
                const SizedBox(height: 8),
                Text(
                  widget.documento
                      ? 'Comparando sua selfie com a foto do documento.'
                      : 'Comparando sua selfie com a foto que o governo já '
                            'tem de você.',
                  textAlign: TextAlign.center,
                  style: TatuTexto.detalhe,
                ),
                const SizedBox(height: TatuMedidas.entreSecoes),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: TatuColors.surfaceGrouped,
                    borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
                  ),
                  child: Checklist([
                    const ItemChecklist('CPF na Receita', EstadoItem.feito),
                    const ItemChecklist('Selfie ao vivo', EstadoItem.feito),
                    if (widget.documento) ...const [
                      ItemChecklist('Documento', EstadoItem.analise),
                      ItemChecklist(
                        'Rosto confere com o documento',
                        EstadoItem.analise,
                      ),
                    ] else
                      const ItemChecklist(
                        'Rosto confere com o governo',
                        EstadoItem.analise,
                      ),
                  ]),
                ),
                const SizedBox(height: TatuMedidas.entreItens),
                const Text(
                  'Não feche o app.',
                  textAlign: TextAlign.center,
                  style: TatuTexto.nota,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// V6 (#200): a selfie não serviu; tira de novo (até [tentativasSelfie]).
class SelfieRuimPage extends StatelessWidget {
  const SelfieRuimPage({
    super.key,
    required this.motivo,
    required this.tentativa,
  });

  final MotivoSelfie motivo;
  final int tentativa;

  @override
  Widget build(BuildContext context) {
    final (titulo, texto, icone) = switch (motivo) {
      _ when motivoDoDocumento(motivo) || motivo == MotivoSelfie.poucaLuz => (
        'Pouca luz',
        'Procure um lugar claro, de frente para a janela.',
        TablerIcons.sun,
      ),
      MotivoSelfie.semRosto => (
        'Rosto fora do círculo',
        'Deixe o rosto inteiro no círculo, sem boné e sem óculos escuros.',
        TablerIcons.face_id,
      ),
      _ => (
        'Mais de uma pessoa',
        'Tire a selfie sozinho, sem ninguém atrás.',
        TablerIcons.users,
      ),
    };
    return TelaPermissao(
      aviso: true,
      icone: const Icon(
        TablerIcons.alert_triangle,
        size: 40,
        color: TatuColors.warningTexto,
      ),
      titulo: 'A selfie não ficou boa',
      texto: 'Quase lá. Só precisamos de outra foto.',
      extra: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CaixaAviso('$titulo\n$texto', icone: icone, negrito: true),
          const SizedBox(height: TatuMedidas.entreItens),
          Text(
            'Tentativa $tentativa de $tentativasSelfie',
            style: TatuTexto.nota,
          ),
        ],
      ),
      principal: 'Tirar de novo',
      onPrincipal: () => Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => const CameraVerificacaoPage(
            etapa: EtapaFoto.selfie,
            refazendo: true,
          ),
        ),
      ),
    );
  }
}

/// V7 (#201, RN-357): plano B. A base oficial não tem foto da pessoa (ex.:
/// nunca tirou CNH): frente e verso do documento; a selfie já foi feita.
/// Com [motivo], o documento anterior não serviu e a caixa diz por quê.
class PrecisamosDocumentoPage extends StatelessWidget {
  const PrecisamosDocumentoPage({super.key, this.motivo});

  final MotivoSelfie? motivo;

  @override
  Widget build(BuildContext context) {
    final aviso = switch (motivo) {
      MotivoSelfie.documentoVencido =>
        'Este documento está vencido. Use um RG ou uma CNH dentro da '
            'validade.',
      MotivoSelfie.outraPessoa =>
        'Este documento é de outra pessoa. Cada pessoa precisa da própria '
            'conta.',
      null => null,
      _ =>
        'Não deu para ler o documento. Tire em um lugar com luz, com o '
            'documento inteiro no quadro.',
    };
    return TelaPermissao(
      icone: const Icon(
        TablerIcons.id,
        size: 40,
        color: TatuColors.textPrimary,
      ),
      titulo: 'Precisamos do seu documento',
      texto:
          'Não achamos sua foto na base oficial. Acontece, por exemplo, com '
          'quem nunca tirou CNH. É rapidinho.',
      extra: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (aviso != null) ...[
            CaixaAviso(aviso, icone: TablerIcons.alert_triangle),
            const SizedBox(height: TatuMedidas.entreItens),
          ],
          GrupoCartao(
            fundo: TatuColors.surfaceGrouped,
            inicioDivisor: 48,
            linhas: const [
              _Passo(numero: '1', texto: 'Frente do RG ou da CNH'),
              _Passo(numero: '2', texto: 'Verso'),
              _Passo(texto: 'Selfie', feito: true),
            ],
          ),
        ],
      ),
      principal: 'Tirar foto do documento',
      onPrincipal: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const CameraVerificacaoPage(
            etapa: EtapaFoto.frente,
            planoB: true,
          ),
        ),
      ),
    );
  }
}

/// Linha da V7: número do passo, ou ✓ verde com "já feita".
class _Passo extends StatelessWidget {
  const _Passo({this.numero, required this.texto, this.feito = false});

  final String? numero;
  final String texto;
  final bool feito;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: TatuMedidas.alturaLinha,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: feito ? TatuColors.onlineTexto : null,
              border: feito
                  ? null
                  : Border.all(color: TatuColors.textPrimary, width: 1.5),
            ),
            child: feito
                ? const Icon(TablerIcons.check, size: 13, color: TatuColors.bg)
                : Text(
                    numero ?? '',
                    style: TatuTexto.nota.copyWith(
                      color: TatuColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              texto,
              style: TatuTexto.corpo.copyWith(
                color: feito ? TatuColors.textSecondary : null,
              ),
            ),
          ),
          if (feito)
            Text(
              'já feita',
              style: TatuTexto.nota.copyWith(color: TatuColors.onlineTexto),
            ),
        ],
      ),
    ),
  );
}
