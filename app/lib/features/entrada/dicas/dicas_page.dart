import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/conta.dart';
import '../../../data/dicas.dart';
import '../../../data/dicas_cliente.dart';
import '../../../data/dicas_profissional.dart';
import '../../../data/profissional.dart';
import '../../../shared/widgets/dica.dart';
import '../../../shared/widgets/lista_agrupada.dart';
import '../../../shared/widgets/tela_interna.dart';
import 'ilustracoes.dart';

void _ir(BuildContext context, Widget tela) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => tela));

/// RN-326: "Dicas Tatu" do perfil (Perfil e menu da conversa do Tatu).
void abrirDicas(BuildContext context, {required bool doCliente}) => _ir(
  context,
  doCliente ? const DicasPage.cliente() : const DicasPage.profissional(),
);

/// RN-326: linha "Dicas Tatu" do Perfil (cliente e profissional), logo
/// acima de "Ajuda", com o selo "Novo" nos primeiros 7 dias.
ItemLista itemDicasTatu(BuildContext context, {required bool doCliente}) =>
    ItemLista(
      icone: TablerIcons.sparkles,
      texto: 'Dicas Tatu',
      selo: RegrasDicas.novo(clock.now()) ? const SeloNovo() : null,
      onTap: () => abrirDicas(context, doCliente: doCliente),
    );

/// RN-326: link "na hora certa": abre o artigo [id] direto.
void abrirArtigoDica(
  BuildContext context,
  String id, {
  required bool doCliente,
}) {
  final secoes = doCliente ? secoesDicasCliente : secoesDicasProfissional;
  for (final s in secoes) {
    for (final a in s.artigos) {
      if (a.id != id) continue;
      _ir(context, ArtigoDicaPage(secao: s, artigo: a, doCliente: doCliente));
      return;
    }
  }
}

/// RN-326: card das telas vazias: abre a seção [nome].
void abrirSecaoDicas(
  BuildContext context,
  String nome, {
  required bool doCliente,
}) {
  final secoes = doCliente ? secoesDicasCliente : secoesDicasProfissional;
  for (final s in secoes) {
    if (s.nome != nome) continue;
    _ir(context, SecaoDicasPage(secao: s, doCliente: doCliente));
    return;
  }
}

/// Tela 00: "Dicas para você" (início → seção → artigo), igual para os
/// dois perfis (RN-279).
class DicasPage extends StatelessWidget {
  /// RN-280: Dicas do profissional.
  const DicasPage.profissional({super.key})
    : secoes = secoesDicasProfissional,
      subtitulo = 'Para ganhar mais e não perder dinheiro.',
      doCliente = false;

  /// RN-281: Dicas do cliente.
  const DicasPage.cliente({super.key})
    : secoes = secoesDicasCliente,
      subtitulo = 'Para ser bem atendido e não pagar a mais.',
      doCliente = true;

  final List<SecaoDicas> secoes;
  final String subtitulo;
  final bool doCliente;

  @override
  Widget build(BuildContext context) => TelaInterna(
    titulo: 'Dicas Tatu',
    fundoCinza: true,
    corpo: ListView(
      padding: const EdgeInsets.only(bottom: TatuMedidas.base),
      children: [
        _Topo(
          icone: TablerIcons.sparkles,
          titulo: 'Dicas para você',
          texto: subtitulo,
        ),
        for (final s in secoes) ...[
          _Cartao(
            inicio: Icon(s.icone, size: 22),
            titulo: s.nome,
            detalhe: '${s.frase} · ${s.artigos.length} dicas',
            onTap: () =>
                _ir(context, SecaoDicasPage(secao: s, doCliente: doCliente)),
          ),
          const SizedBox(height: TatuMedidas.entreItens),
        ],
      ],
    ),
  );
}

/// Telas 01 a 04: os artigos da seção, numerados.
class SecaoDicasPage extends StatelessWidget {
  const SecaoDicasPage({
    super.key,
    required this.secao,
    this.doCliente = false,
  });

  final SecaoDicas secao;
  final bool doCliente;

  @override
  Widget build(BuildContext context) => TelaInterna(
    titulo: 'Dicas Tatu',
    fundoCinza: true,
    corpo: ListView(
      padding: const EdgeInsets.only(bottom: TatuMedidas.base),
      children: [
        _Topo(icone: secao.icone, titulo: secao.nome, texto: '${secao.frase}.'),
        for (final (i, a) in secao.artigos.indexed) ...[
          _Cartao(
            inicio: _Numero(i + 1),
            titulo: a.titulo,
            detalhe: '1 min de leitura',
            onTap: () => _ir(
              context,
              ArtigoDicaPage(secao: secao, artigo: a, doCliente: doCliente),
            ),
          ),
          const SizedBox(height: TatuMedidas.entreItens),
        ],
      ],
    ),
  );
}

/// Telas 11 a 20: o artigo.
class ArtigoDicaPage extends StatelessWidget {
  const ArtigoDicaPage({
    super.key,
    required this.secao,
    required this.artigo,
    this.doCliente = false,
  });

  final bool doCliente;

  final SecaoDicas secao;
  final ArtigoDica artigo;

  @override
  Widget build(BuildContext context) {
    BoxDecoration cartao() => BoxDecoration(
      color: TatuColors.bg,
      borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
    );
    return TelaInterna(
      titulo: secao.nome,
      fundoCinza: true,
      corpo: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(top: TatuMedidas.topo),
              children: [
                Text(
                  artigo.titulo,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: TatuMedidas.entreItens),
                Text(artigo.resumo, style: TatuTexto.detalhe),
                const SizedBox(height: TatuMedidas.entreSecoes),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: cartao(),
                  child: IlustracaoDica(artigo.ilustracao),
                ),
                const SizedBox(height: TatuMedidas.entreItens + 4),
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 2),
                  decoration: cartao(),
                  child: Column(
                    children: [
                      for (final (i, d) in artigo.dicas.indexed)
                        Padding(
                          padding: const EdgeInsets.only(
                            bottom: TatuMedidas.entreItens,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _Numero(i + 1, pequeno: true),
                              const SizedBox(width: TatuMedidas.entreItens),
                              Expanded(
                                child: Text(
                                  d,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: TatuMedidas.entreSecoes),
              ],
            ),
          ),
          _Ajudou(
            artigo.id,
            // Uma resposta por pessoa.
            pessoa: doCliente
                ? conta.cpf ?? conta.celular ?? 'sem conta'
                : profissional.cpf,
          ),
          const SizedBox(height: TatuMedidas.base),
        ],
      ),
    );
  }
}

/// "Isso ajudou? Sim · Não" (uma resposta por pessoa).
class _Ajudou extends StatelessWidget {
  const _Ajudou(this.artigo, {required this.pessoa});

  final String artigo;
  final String pessoa;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: votosDicas,
    builder: (context, _) {
      final voto = votosDicas.votoDe(pessoa, artigo);
      Widget botao(String texto, bool valor) => FilledButton(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, TatuMedidas.alturaChip),
          backgroundColor: TatuColors.bg,
          foregroundColor: TatuColors.textPrimary,
          disabledBackgroundColor: voto == valor
              ? TatuColors.action
              : TatuColors.bg,
          disabledForegroundColor: voto == valor
              ? TatuColors.onAction
              : TatuColors.textDisabled,
        ),
        onPressed: voto == null
            ? () => votosDicas.votar(pessoa, artigo, valor)
            : null,
        child: Text(texto),
      );
      return Row(
        children: [
          Expanded(
            child: Text(
              voto == null ? 'Isso ajudou?' : 'Obrigado!',
              style: TatuTexto.detalhe,
            ),
          ),
          botao('Sim', true),
          const SizedBox(width: TatuMedidas.entreItens),
          botao('Não', false),
        ],
      );
    },
  );
}

/// Ícone num círculo branco, título grande e frase, centralizados.
class _Topo extends StatelessWidget {
  const _Topo({required this.icone, required this.titulo, required this.texto});

  final IconData icone;
  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(
      top: TatuMedidas.entreSecoes + 16,
      bottom: TatuMedidas.entreSecoes + 12,
    ),
    child: Column(
      children: [
        Container(
          width: 96,
          height: 96,
          decoration: const BoxDecoration(
            color: TatuColors.bg,
            shape: BoxShape.circle,
          ),
          child: Icon(icone, size: 36),
        ),
        const SizedBox(height: TatuMedidas.entreSecoes),
        Text(
          titulo,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
          ),
        ),
        const SizedBox(height: TatuMedidas.entreItens),
        Text(texto, textAlign: TextAlign.center, style: TatuTexto.detalhe),
      ],
    ),
  );
}

class _Cartao extends StatelessWidget {
  const _Cartao({
    required this.inicio,
    required this.titulo,
    required this.detalhe,
    required this.onTap,
  });

  final Widget inicio;
  final String titulo;
  final String detalhe;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: TatuColors.bg,
    borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 12, 18),
        child: Row(
          children: [
            inicio,
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(detalhe, style: TatuTexto.detalhe),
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

class _Numero extends StatelessWidget {
  const _Numero(this.n, {this.pequeno = false});

  final int n;
  final bool pequeno;

  @override
  Widget build(BuildContext context) => Container(
    width: pequeno ? 24 : 30,
    height: pequeno ? 24 : 30,
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      color: TatuColors.action,
      shape: BoxShape.circle,
    ),
    child: Text(
      '$n',
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: TatuColors.onAction,
      ),
    ),
  );
}
