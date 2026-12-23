import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import '../../data/meus_retornos.dart' show FotoIndo;
import '../../data/retorno_v98.dart';
import '../../shared/widgets/avatar_iniciais.dart';
import '../../shared/widgets/barrinhas_retorno.dart';
import '../../shared/widgets/cartao_retorno.dart';
import '../../shared/widgets/estrelas.dart';
import '../../shared/widgets/fotos_de_agora.dart';
import '../../shared/widgets/tela_interna.dart';

/// RN-362: a página do retorno, uma só, dos dois lados e em todos os
/// estados. Só mostra; quem age é quem a abre ([onAcao]).
class RetornoPage extends StatelessWidget {
  const RetornoPage({
    super.key,
    required this.retorno,
    required this.agora,
    required this.onMensagem,
    this.onAcao,
    this.onCodigo,
    this.codigoErrado = false,
    this.onNota,
    this.minutos,
    this.caminho,
    this.fotosIndo = const [],
    this.onTentarFoto,
  });

  final Retorno retorno;
  final DateTime agora;
  final VoidCallback onMensagem;

  /// Nulo enquanto uma ação está indo para o servidor.
  final ValueChanged<AcaoRetorno>? onAcao;
  final ValueChanged<String>? onCodigo;
  final bool codigoErrado;

  /// RN-41: mudar a nota depois de resolvido.
  final ValueChanged<int>? onNota;
  final int? minutos;
  final double? caminho;

  /// RN-265: fotos de agora ainda indo para o servidor, ou que não foram.
  final List<FotoIndo> fotosIndo;
  final ValueChanged<FotoIndo>? onTentarFoto;

  @override
  Widget build(BuildContext context) {
    final r = retorno;
    final f = frasesDoRetorno(r, agora, minutos: minutos);
    final resolvido = r.estado == EstadoRetorno.resolvido;
    final fotos = _fotos();
    // Só enquanto o Tatu decide e para quem pode mandar.
    final manda = f.naPagina.any((b) => b.acao == AcaoRetorno.mandarFoto);
    final temAgora = manda && (r.fotosAgora.isNotEmpty || fotosIndo.isNotEmpty);
    return TelaInterna(
      titulo: 'Retorno',
      fundoCinza: true,
      corpo: ListView(
        padding: const EdgeInsets.only(top: 16),
        children: [
          _Cartao(
            padding: EdgeInsets.fromLTRB(
              18,
              26,
              18,
              f.nota != null && f.responda == null
                  ? 18
                  : baseDosBotoes([...f.botoes, if (!temAgora) ...f.naPagina]) +
                        2,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                BarrinhasRetorno(
                  etapas: etapasDoRetorno(r, caminho: caminho),
                  nomes: true,
                ),
                const SizedBox(height: 16),
                ConteudoRetorno(
                  retorno: r,
                  frases: f,
                  onAcao: onAcao,
                  onCodigo: onCodigo,
                  codigoErrado: codigoErrado,
                  pagina: true,
                  antesDosBotoes: fotos,
                  fotosAgora: !temAgora
                      ? null
                      : FotosDeAgora(
                          enviadas: r.fotosAgora,
                          indo: fotosIndo,
                          onCamera: onAcao == null
                              ? null
                              : () => onAcao!(AcaoRetorno.mandarFoto),
                          onTentar: onTentarFoto,
                        ),
                ),
              ],
            ),
          ),
          if (f.legal != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Text(
                f.legal!,
                textAlign: TextAlign.center,
                style: TatuTexto.apoioMenor,
              ),
            ),
          const SizedBox(height: TatuMedidas.entreItens),
          _Cartao(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                AvatarIniciais(
                  nome: r.outroNome,
                  foto: r.outroFoto,
                  tamanho: 40,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.outroNome,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _forte,
                      ),
                      Text(
                        r.souCliente ? r.profissao : 'Cliente',
                        style: TatuTexto.apoioMenor,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: onMensagem,
                  tooltip: 'Mensagem',
                  style: IconButton.styleFrom(
                    backgroundColor: TatuColors.surfaceGrouped,
                    foregroundColor: TatuColors.textPrimary,
                  ),
                  icon: const Icon(TablerIcons.message_circle, size: 22),
                ),
              ],
            ),
          ),
          // Resolvido, o "Antes" já mostra o problema (telas 34 e 32).
          if (!resolvido) ...[
            const SizedBox(height: TatuMedidas.entreItens),
            _Cartao(
              padding: const EdgeInsets.all(16),
              child: ProblemaRetorno(retorno: r),
            ),
          ],
          const SizedBox(height: TatuMedidas.entreItens),
          OQueAconteceu(linhas: historicoDoRetorno(r), agora: agora),
          if (f.embaixo.isNotEmpty) const SizedBox(height: 8),
          for (final b in f.embaixo) LinkRetorno(botao: b, onAcao: onAcao),
        ],
      ),
    );
  }

  static const _forte = TextStyle(fontSize: 15, fontWeight: FontWeight.w600);

  Widget? _fotos() {
    final r = retorno;
    final pronto = r.fotoPronto;
    if (r.estado == EstadoRetorno.conferindo && r.souCliente) {
      return pronto == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: FotoDoRetorno(
                foto: pronto,
                altura: TatuMedidas.alturaFotoPronto,
                etiqueta: quandoFoi(pronto.em, agora),
              ),
            );
    }
    if (r.estado != EstadoRetorno.resolvido) return null;
    final antes = r.fotos.firstOrNull;
    final podeNota =
        r.souCliente &&
        r.fim == 'ficou' &&
        onNota != null &&
        r.notaAte != null &&
        agora.isBefore(r.notaAte!);
    final lado = [
      if (antes != null) (antes, 'Antes'),
      if (pronto != null) (pronto, 'Agora'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (lado.isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              for (final (i, (foto, nome)) in lado.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: FotoDoRetorno(
                    foto: foto,
                    altura: TatuMedidas.alturaFotoAntes,
                    etiqueta: nome,
                  ),
                ),
              ],
            ],
          ),
        ],
        if (podeNota) ...[
          const SizedBox(height: 18),
          EstrelasEscolha(nota: r.nota ?? 0, onMudar: onNota),
        ],
        if (!r.souCliente && r.seloVoltou) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: TatuColors.surfaceGrouped,
              borderRadius: BorderRadius.circular(TatuMedidas.raioCaixa),
            ),
            child: const Row(
              children: [
                Icon(TablerIcons.rosette_discount_check, size: 24),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Voltou e resolveu', style: _forte),
                      Text(
                        'Agora aparece no seu perfil.',
                        style: TatuTexto.apoioMenor,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Cartao extends StatelessWidget {
  const _Cartao({required this.child, required this.padding});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Material(
    color: TatuColors.bg,
    borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
    clipBehavior: Clip.antiAlias,
    child: Padding(padding: padding, child: child),
  );
}

/// RN-362: "O que aconteceu" vem fechado; tocou, abre ali mesmo.
class OQueAconteceu extends StatefulWidget {
  const OQueAconteceu({super.key, required this.linhas, required this.agora});

  final List<(String, DateTime)> linhas;
  final DateTime agora;

  @override
  State<OQueAconteceu> createState() => _OQueAconteceuState();
}

class _OQueAconteceuState extends State<OQueAconteceu> {
  bool _aberto = false;

  @override
  Widget build(BuildContext context) {
    final linhas = widget.linhas;
    return _Cartao(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: _aberto,
            child: InkWell(
              onTap: () => setState(() => _aberto = !_aberto),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text('O que aconteceu', style: RetornoPage._forte),
                    ),
                    Icon(
                      _aberto
                          ? TablerIcons.chevron_up
                          : TablerIcons.chevron_down,
                      size: 20,
                      color: TatuColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_aberto)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
              child: Column(
                children: [
                  for (final (i, (texto, em)) in linhas.indexed)
                    IntrinsicHeight(
                      child: Row(
                        children: [
                          _Ponto(
                            primeiro: i == 0,
                            ultimo: i == linhas.length - 1,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Text(
                                texto,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: i == 0
                                      ? FontWeight.w500
                                      : FontWeight.w400,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            quandoFoi(em, widget.agora),
                            style: const TextStyle(
                              fontSize: 13,
                              color: TatuColors.textSecondary,
                            ),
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

class _Ponto extends StatelessWidget {
  const _Ponto({required this.primeiro, required this.ultimo});

  final bool primeiro;
  final bool ultimo;

  @override
  Widget build(BuildContext context) {
    Widget traco(bool some) => Expanded(
      child: Container(width: 2, color: some ? null : TatuColors.contornoClaro),
    );
    return SizedBox(
      width: 10,
      child: Column(
        children: [
          traco(primeiro),
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: primeiro ? TatuColors.action : TatuColors.textoTerciario,
            ),
          ),
          traco(ultimo),
        ],
      ),
    );
  }
}
