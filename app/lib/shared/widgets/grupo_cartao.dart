import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';

/// Cartão branco de lista agrupada com qualquer conteúdo: título de seção
/// opcional, linhas separadas por divisores e nota opcional embaixo.
class GrupoCartao extends StatelessWidget {
  const GrupoCartao({
    super.key,
    required this.linhas,
    this.titulo,
    this.nota,
    this.inicioDivisor = 16,
    this.fundo = TatuColors.bg,
  });

  final List<Widget> linhas;

  /// Cor do cartão: branco; cinza dentro de folhas brancas (P21d).
  final Color fundo;
  final String? titulo;
  final String? nota;

  /// Onde o divisor começa (alinhado com o texto das linhas).
  final double inicioDivisor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (titulo != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              16,
              0,
              16,
              TatuMedidas.tituloSecao,
            ),
            child: Text(titulo!.toUpperCase(), style: TatuTexto.secao),
          ),
        Material(
          color: fundo,
          borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < linhas.length; i++) ...[
                if (i > 0)
                  Padding(
                    padding: EdgeInsets.only(left: inicioDivisor),
                    child: const Divider(height: 0.5),
                  ),
                linhas[i],
              ],
            ],
          ),
        ),
        if (nota != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 0, 0),
            child: Text(nota!, style: TatuTexto.nota),
          ),
      ],
    );
  }
}

/// Linha com texto (e detalhe opcional) e interruptor verde à direita.
/// Com [habilitado] falso, fica cinza e não responde.
class LinhaInterruptor extends StatelessWidget {
  const LinhaInterruptor({
    super.key,
    required this.texto,
    required this.valor,
    required this.onMudar,
    this.detalhe,
    this.habilitado = true,
    this.destaque = false,
    this.icone,
  });

  final String texto;
  final String? detalhe;
  final bool valor;

  /// Ícone à esquerda (ex.: profissão em P21d); com ele, o título fica em
  /// negrito.
  final Widget? icone;
  final ValueChanged<bool> onMudar;
  final bool habilitado;

  /// Título em negrito e explicação maior (cartão de uma opção só).
  final bool destaque;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: TatuMedidas.alturaLinha),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: destaque ? 16 : 12,
        ),
        child: Row(
          crossAxisAlignment: destaque
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.center,
          children: [
            if (icone != null) ...[icone!, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      texto,
                      maxLines: destaque ? 1 : null,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: destaque || icone != null
                            ? FontWeight.w600
                            : null,
                        // No destaque, só o interruptor fica apagado.
                        color: habilitado || destaque
                            ? TatuColors.textPrimary
                            : TatuColors.textSecondary,
                      ),
                    ),
                  ),
                  if (detalhe != null) ...[
                    SizedBox(height: destaque ? 6 : 2),
                    Text(
                      detalhe!,
                      style: destaque ? TatuTexto.detalhe : TatuTexto.nota,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Semantics(
              label: texto,
              toggled: valor,
              child: CupertinoSwitch(
                value: valor,
                activeTrackColor: TatuColors.online,
                inactiveTrackColor: TatuColors.trilho,
                onChanged: habilitado ? onMudar : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cartão branco com uma ação centralizada (ex.: "Sair da conta",
/// "Excluir conta" em vermelho).
class CartaoBotao extends StatelessWidget {
  const CartaoBotao({
    super.key,
    required this.texto,
    required this.onTap,
    this.cor = TatuColors.danger,
  });

  final String texto;
  final VoidCallback onTap;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: TatuColors.bg,
      borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: TatuMedidas.alturaLinha,
          child: Center(
            child: Text(texto, style: TextStyle(fontSize: 17, color: cor)),
          ),
        ),
      ),
    );
  }
}

/// Linha de lista só com texto e seta (perguntas, artigos, resultados).
class LinhaSimples extends StatelessWidget {
  const LinhaSimples({super.key, required this.texto, required this.onTap});

  final String texto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: TatuMedidas.alturaLinha,
        child: Padding(
          padding: const EdgeInsets.only(left: 16, right: 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  texto,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 17),
                ),
              ),
              const Icon(
                TablerIcons.chevron_right,
                size: 18,
                color: TatuColors.chevron,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cartão branco de ação: ícone num círculo, título, detalhe e seta
/// (ex.: "Falar com o suporte", "Baixar meus dados").
class CartaoAcao extends StatelessWidget {
  const CartaoAcao({
    super.key,
    required this.icone,
    required this.titulo,
    this.detalhe,
    required this.onTap,
    this.corTitulo = TatuColors.textPrimary,
    this.fundo = TatuColors.bg,
  });

  /// Normalmente um círculo de 40 px com o ícone.
  final Widget icone;
  final String titulo;

  /// Nulo = só o título (ex.: "Escolher da agenda", RN-329).
  final String? detalhe;
  final VoidCallback onTap;
  final Color corTitulo;

  /// Cinza dentro de um painel branco (ex.: dica no Início, RN-326).
  final Color fundo;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: fundo,
      borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
          child: Row(
            children: [
              icone,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: corTitulo,
                      ),
                    ),
                    if (detalhe != null) ...[
                      const SizedBox(height: 2),
                      Text(detalhe!, style: TatuTexto.nota),
                    ],
                  ],
                ),
              ),
              const Icon(
                TablerIcons.chevron_right,
                size: 18,
                color: TatuColors.chevron,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ícone de traço num círculo cinza de 40 px.
class IconeCirculo extends StatelessWidget {
  const IconeCirculo(
    this.icone, {
    super.key,
    this.cor = TatuColors.textPrimary,
    this.fundo = TatuColors.fill,
  });

  final IconData icone;
  final Color cor;
  final Color fundo;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: fundo, shape: BoxShape.circle),
      child: Icon(icone, size: 20, color: cor),
    );
  }
}

/// Linha de dado: rótulo cinza à esquerda e valor à direita; [destaque]
/// deixa os dois em negrito (ex.: Total).
class LinhaRotuloValor extends StatelessWidget {
  const LinhaRotuloValor({
    super.key,
    required this.rotulo,
    required this.valor,
    this.destaque = false,
    this.compacta = false,
    this.riscado = false,
    this.corValor,
  });

  final String rotulo;
  final String valor;
  final bool destaque;

  /// RN-322 a RN-324: linha menor dos detalhes do pedido (15 px).
  final bool compacta;

  /// RN-322/RN-324: valor riscado (serviço que não aconteceu).
  final bool riscado;

  /// Cor do valor (ex.: verde em "Recebido", RN-324).
  final Color? corValor;

  @override
  Widget build(BuildContext context) {
    final tamanho = compacta ? 15.0 : 17.0;
    return SizedBox(
      height: compacta
          ? TatuMedidas.alturaOpcaoLista - 10
          : TatuMedidas.alturaLinha,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Text(
              rotulo,
              style: destaque
                  ? TextStyle(
                      fontSize: compacta ? 16 : 17,
                      fontWeight: compacta ? FontWeight.w700 : FontWeight.w600,
                    )
                  : TextStyle(
                      fontSize: tamanho,
                      color: TatuColors.textSecondary,
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                valor,
                textAlign: TextAlign.right,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: destaque ? (compacta ? 16 : 20) : tamanho,
                  fontWeight: destaque ? FontWeight.w700 : FontWeight.w400,
                  color: riscado
                      ? TatuColors.textSecondary
                      : corValor ?? TatuColors.textPrimary,
                  decoration: riscado ? TextDecoration.lineThrough : null,
                  decorationColor: TatuColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Linha com rótulo cinza, valor, ✓ verde de confirmado e seta (ou
/// cadeado, quando o dado vem do documento).
class LinhaDado extends StatelessWidget {
  const LinhaDado({
    super.key,
    required this.rotulo,
    required this.valor,
    required this.onTap,
    this.confirmado = false,
    this.bloqueado = false,
  });

  final String rotulo;
  final String valor;
  final VoidCallback onTap;
  final bool confirmado;

  /// Vem do documento: cadeado no lugar da seta.
  final bool bloqueado;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(rotulo, style: TatuTexto.nota),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          valor,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 17),
                        ),
                      ),
                      if (confirmado) ...[
                        const SizedBox(width: 8),
                        const Icon(
                          TablerIcons.check,
                          size: 18,
                          color: TatuColors.online,
                          semanticLabel: 'Confirmado',
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            Icon(
              bloqueado ? TablerIcons.lock : TablerIcons.chevron_right,
              size: bloqueado ? 20 : 18,
              color: TatuColors.chevron,
              semanticLabel: bloqueado ? 'Do documento' : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// 143/143b · RN-323: cartão baixo de aviso com ícone solto, título,
/// detalhe e seta. [verde] = "Pagamento protegido por 24h" (fundo e
/// textos verdes); senão, branco ("O problema voltou?").
class CartaoAvisoLinha extends StatelessWidget {
  const CartaoAvisoLinha({
    super.key,
    required this.icone,
    required this.titulo,
    required this.detalhe,
    required this.onTap,
    this.verde = false,
  });

  final IconData icone;
  final String titulo;
  final String detalhe;
  final VoidCallback onTap;
  final bool verde;

  @override
  Widget build(BuildContext context) {
    final cor = verde ? TatuColors.onlineTexto : TatuColors.textPrimary;
    return Material(
      color: verde ? TatuColors.onlineSoft : TatuColors.bg,
      borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          child: Row(
            children: [
              Icon(icone, size: 22, color: cor),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: cor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detalhe,
                      style: verde
                          ? TatuTexto.nota.copyWith(color: cor)
                          : TatuTexto.nota,
                    ),
                  ],
                ),
              ),
              Icon(
                TablerIcons.chevron_right,
                size: 20,
                color: verde ? cor : TatuColors.chevron,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
