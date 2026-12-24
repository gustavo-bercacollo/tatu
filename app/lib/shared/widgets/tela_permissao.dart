import 'package:flutter/material.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import '../../core/theme/tatu_theme.dart';
import 'back_circle_button.dart';
import 'barrinhas_cadastro.dart';
import 'opcao_selecionavel.dart';

/// Tela de permissão negada (localização, câmera…): ícone num círculo,
/// título, explicação, "Abrir Ajustes" e uma alternativa.
class TelaPermissao extends StatelessWidget {
  const TelaPermissao({
    super.key,
    required this.icone,
    required this.titulo,
    required this.texto,
    this.alternativa,
    this.onAlternativa,
    this.principal = 'Abrir Ajustes',
    this.onPrincipal,
    this.aviso = false,
    this.sucesso = false,
    this.perigo = false,
    this.voltar = true,
    this.extra,
    this.abas,
    this.estiloPrincipal,
    this.link,
    this.onLink,
    this.notaBotao,
    this.passo,
  });

  /// Cadastro do profissional ([ParteCadastro]): as 3 barrinhas (RN-277).
  final double? passo;

  /// Link azul embaixo dos botões (ex.: "Algo errado? Avise o Tatu").
  final String? link;
  final VoidCallback? onLink;

  /// Nota cinza centralizada logo acima do botão principal (ex.: RN-309).
  final String? notaBotao;

  /// Estilo do botão principal (ex.: cinza em "Voltar ao início").
  final ButtonStyle? estiloPrincipal;

  final Widget icone;
  final String titulo;
  final String texto;

  /// Botão cinza embaixo do principal (opcional).
  final String? alternativa;
  final VoidCallback? onAlternativa;

  /// Botão preto; sem [onPrincipal] mostra "em breve" (Ajustes do celular).
  final String principal;
  final VoidCallback? onPrincipal;

  /// Círculo laranja claro de atenção em vez do cinza.
  final bool aviso;

  /// Círculo verde claro de sucesso (ex.: "Pedido recebido").
  final bool sucesso;

  /// Círculo vermelho claro (ex.: "Conta suspensa").
  final bool perigo;

  /// Mostra o botão de voltar no topo.
  final bool voltar;

  /// Conteúdo abaixo do texto (ex.: cartão "Buscando em segundo plano").
  final Widget? extra;

  /// Barra de abas embaixo (telas que fazem parte de uma aba).
  final Widget? abas;

  @override
  Widget build(BuildContext context) {
    final corpo = TelaPermissaoCorpo(
      icone: icone,
      titulo: titulo,
      texto: texto,
      aviso: aviso,
      sucesso: sucesso,
      perigo: perigo,
      extra: extra,
    );
    return Scaffold(
      bottomNavigationBar: abas,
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
                  if (voltar)
                    Row(
                      children: [
                        const BackCircleButton(),
                        if (passo != null) ...[
                          const SizedBox(width: TatuMedidas.entreItens),
                          Expanded(child: BarrinhasCadastro(passo!)),
                        ],
                      ],
                    )
                  else
                    const SizedBox(height: 36),
                  Expanded(
                    child: passo == null
                        ? corpo
                        // RN-277: em tela baixa ou com letra maior, rola.
                        : LayoutBuilder(
                            builder: (context, c) => SingleChildScrollView(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: c.maxHeight,
                                ),
                                child: IntrinsicHeight(child: corpo),
                              ),
                            ),
                          ),
                  ),
                  if (notaBotao != null) ...[
                    Text(
                      notaBotao!,
                      textAlign: TextAlign.center,
                      style: TatuTexto.nota,
                    ),
                    const SizedBox(height: TatuMedidas.entreSecoes),
                  ],
                  FilledButton(
                    style: estiloPrincipal,
                    onPressed:
                        onPrincipal ??
                        () => ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(content: Text('$principal: em breve')),
                          ),
                    child: Text(principal),
                  ),
                  if (alternativa != null) ...[
                    const SizedBox(height: 10),
                    FilledButton(
                      style: tatuBotaoSecundario(),
                      onPressed: onAlternativa,
                      child: Text(alternativa!),
                    ),
                  ],
                  if (link != null) ...[
                    const SizedBox(height: 4),
                    LinkAzul(link!, onTap: onLink ?? () {}),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Miolo centralizado da tela de permissão/aviso: ícone num círculo,
/// título e texto. Também usado em estados vazios de tela cheia
/// (ex.: "Nada encontrado").
class TelaPermissaoCorpo extends StatelessWidget {
  const TelaPermissaoCorpo({
    super.key,
    required this.icone,
    required this.titulo,
    required this.texto,
    this.aviso = false,
    this.sucesso = false,
    this.perigo = false,
    this.extra,
  });

  final Widget icone;
  final String titulo;
  final String texto;
  final bool aviso;
  final bool sucesso;

  /// Círculo vermelho claro (segurança, perigo).
  final bool perigo;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Spacer(),
        Center(
          child: Container(
            width: 112,
            height: 112,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: perigo
                  ? TatuColors.dangerSoft
                  : aviso
                  ? TatuColors.warningSoft
                  : sucesso
                  ? TatuColors.onlineSoft
                  : TatuColors.fill,
              shape: BoxShape.circle,
            ),
            child: icone,
          ),
        ),
        const SizedBox(height: 40),
        // Uma linha só; diminui um pouco se não couber.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            titulo,
            maxLines: 1,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(texto, textAlign: TextAlign.center, style: TatuTexto.corpo),
        if (extra != null) ...[
          const SizedBox(height: TatuMedidas.entreSecoes + 8),
          extra!,
        ],
        const Spacer(flex: 2),
      ],
    );
  }
}

/// Ícone cinza da tela de permissão (44 px), com risco vermelho opcional.
class IconePermissao extends StatelessWidget {
  const IconePermissao(
    this.icone, {
    super.key,
    this.riscado = false,
    this.cor = TatuColors.textSecondary,
  });

  final IconData icone;
  final bool riscado;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    final i = Icon(icone, size: 44, color: cor);
    if (!riscado) return i;
    return SizedBox(
      width: 66,
      height: 76,
      child: CustomPaint(
        foregroundPainter: _Risco(),
        child: Center(child: i),
      ),
    );
  }
}

class _Risco extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
      Offset.zero,
      Offset(size.width, size.height),
      Paint()
        ..color = TatuColors.danger
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_Risco oldDelegate) => false;
}
