import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import '../../data/login.dart';
import '../../data/seguranca.dart';
import '../../data/verificacao_selfie.dart';
import '../../shared/widgets/grupo_cartao.dart';
import '../../shared/widgets/tela_permissao.dart';
import '../profissional/cadastro/selfie_page.dart';
import '../profissional/cadastro/verificacao_page.dart';
import 'chamar/cadastro_chamar_sheet.dart';

/// C3 (#203, RN-59): a cliente confirma que é ela com uma selfie, comparada
/// com a foto que o governo já tem (CNH ou RG). Sem documento.
class VerificarIdentidadePage extends StatelessWidget {
  const VerificarIdentidadePage({super.key, this.paraPreferencia = true});

  /// Veio do "Preferir profissionais mulheres" (senão, do Perfil).
  final bool paraPreferencia;

  Future<void> _tirar(BuildContext context) async {
    // A selfie é comparada com a foto ligada ao CPF: sem CPF conferido,
    // pede antes (o mesmo "Quase lá" do primeiro Chamar).
    if (!await completarCadastroParaChamar(context, 'profissional')) return;
    if (!context.mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => CameraVerificacaoPage(
          etapa: EtapaFoto.selfie,
          cliente: true,
          ligarPreferencia: paraPreferencia,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => TelaPermissao(
    icone: iconeRostoSelfie(),
    titulo: 'Confirme que é você',
    texto: paraPreferencia
        ? 'Para usar a preferência por mulheres, tire uma selfie. '
              'Comparamos com a foto que o governo já tem de você.'
        : 'Alguns profissionais só atendem clientes verificados. Tire uma '
              'selfie: comparamos com a foto que o governo já tem de você.',
    extra: const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GrupoCartao(
          fundo: TatuColors.surfaceGrouped,
          inicioDivisor: 48,
          linhas: [
            DicaLinhaSelfie(TablerIcons.sun, 'Lugar com luz'),
            DicaLinhaSelfie(
              TablerIcons.sunglasses,
              'Sem boné e sem óculos escuros',
            ),
            DicaLinhaSelfie(TablerIcons.face_id, 'Rosto inteiro no círculo'),
          ],
        ),
        SizedBox(height: TatuMedidas.entreItens),
        Text(
          'Sua selfie não aparece para ninguém.',
          textAlign: TextAlign.center,
          style: TatuTexto.nota,
        ),
      ],
    ),
    principal: 'Tirar selfie',
    onPrincipal: () => _tirar(context),
  );
}

/// #203: conferindo a selfie da cliente. Aprovada, ganha o selo "Cliente
/// verificada" (e liga a preferência, se veio dela). Selfie ruim tira de
/// novo; dúvida fica com uma pessoa do Tatu (RN-357). Nunca aprova por
/// falha.
class ConferindoClientePage extends StatefulWidget {
  const ConferindoClientePage({
    super.key,
    required this.selfie,
    this.ligarPreferencia = true,
  });

  final Uint8List selfie;
  final bool ligarPreferencia;

  @override
  State<ConferindoClientePage> createState() => _ConferindoClientePageState();
}

enum _Fim { ruim, analise, erro, limite }

class _ConferindoClientePageState extends State<ConferindoClientePage> {
  _Fim? _fim;
  String? _mensagem;

  @override
  void initState() {
    super.initState();
    _conferir();
  }

  Future<void> _conferir() async {
    setState(() => _fim = null);
    ResultadoSelfie? r;
    try {
      r = await conferirSelfie(widget.selfie);
    } on ErroLogin catch (e) {
      if (mounted) {
        setState(() {
          _fim = _Fim.erro;
          _mensagem = e.mensagem;
        });
      }
      return;
    }
    if (!mounted) return;
    // Sem servidor (testes, demonstração): aprova como antes.
    switch (r?.situacao ?? SituacaoSelfie.aprovado) {
      case SituacaoSelfie.aprovado:
        seguranca.verificarIdentidade(
          ligarPreferencia: widget.ligarPreferencia,
        );
        await Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => IdentidadeVerificadaPage(
              paraPreferencia: widget.ligarPreferencia,
            ),
          ),
        );
      case SituacaoSelfie.tenteDeNovo:
        setState(() => _fim = _Fim.ruim);
      case SituacaoSelfie.analise:
      case SituacaoSelfie.planoB:
        setState(() => _fim = _Fim.analise);
      case SituacaoSelfie.limite:
        setState(() => _fim = _Fim.limite);
      case SituacaoSelfie.erro:
        setState(() {
          _fim = _Fim.erro;
          _mensagem = null;
        });
    }
  }

  void _deNovo() => Navigator.of(context).pushReplacement(
    MaterialPageRoute(
      builder: (_) => CameraVerificacaoPage(
        etapa: EtapaFoto.selfie,
        cliente: true,
        ligarPreferencia: widget.ligarPreferencia,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    switch (_fim) {
      case null:
        return PopScope(
          canPop: false,
          child: Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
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
                  const SizedBox(height: TatuMedidas.entreSecoes),
                  const Text(
                    'Conferindo sua identidade',
                    style: TatuTexto.tituloFolha,
                  ),
                ],
              ),
            ),
          ),
        );
      case _Fim.ruim:
        return TelaPermissao(
          voltar: false,
          icone: iconeRostoSelfie(),
          titulo: 'A selfie não ficou boa',
          texto:
              'Tente de novo em um lugar com luz, com o rosto inteiro no '
              'círculo.',
          principal: 'Tirar de novo',
          onPrincipal: _deNovo,
          alternativa: 'Fazer depois',
          onAlternativa: () => Navigator.of(context).maybePop(),
        );
      case _Fim.analise:
        return TelaPermissao(
          voltar: false,
          icone: const Icon(
            TablerIcons.clock,
            size: 40,
            color: TatuColors.textPrimary,
          ),
          titulo: 'Estamos analisando',
          texto:
              'Uma pessoa do Tatu confere em até 1 dia útil. Avisamos '
              'assim que terminar.',
          principal: 'Entendi',
          onPrincipal: () => Navigator.of(context).maybePop(),
        );
      case _Fim.limite:
      case _Fim.erro:
        return TelaPermissao(
          voltar: false,
          aviso: true,
          icone: const Icon(
            TablerIcons.alert_triangle,
            size: 40,
            color: TatuColors.warningTexto,
          ),
          titulo: 'Não deu para conferir',
          texto: _fim == _Fim.limite
              ? 'Muitas tentativas hoje. Tente amanhã.'
              : _mensagem ?? 'Não deu para conferir agora. Tente em instantes.',
          principal: 'Tentar de novo',
          onPrincipal: _conferir,
          alternativa: 'Fazer depois',
          onAlternativa: () => Navigator.of(context).maybePop(),
        );
    }
  }
}

/// Fim da verificação do cliente: a preferência já fica ligada.
class IdentidadeVerificadaPage extends StatelessWidget {
  const IdentidadeVerificadaPage({super.key, this.paraPreferencia = true});

  final bool paraPreferencia;

  @override
  Widget build(BuildContext context) {
    return TelaPermissao(
      voltar: false,
      sucesso: true,
      icone: const Icon(TablerIcons.check, size: 44, color: TatuColors.online),
      titulo: 'Identidade verificada',
      texto: paraPreferencia
          ? 'A preferência por profissionais mulheres está ativa. Você pode '
                'desligar quando quiser, no Perfil ou na Home.'
          : 'Pronto! Agora você também pode chamar profissionais que só '
                'atendem clientes verificados.',
      principal: 'Concluir',
      onPrincipal: () => Navigator.of(context).maybePop(),
    );
  }
}

/// Liga a preferência: pede a verificação antes, se ainda não fez.
Future<void> ligarPreferenciaMulheres(BuildContext context) async {
  if (seguranca.identidadeVerificada) {
    seguranca.definirPreferirMulheres(true);
    return;
  }
  await Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => const VerificarIdentidadePage()));
}
