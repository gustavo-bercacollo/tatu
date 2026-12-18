import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_theme.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/avaliacoes_servidor.dart' show nomesDosMeses;
import '../../../data/conversas.dart';
import '../../../data/deslocamento.dart';
import '../../../data/dicas.dart' show RegrasDicas;
import '../../../data/duas_telas/ponte.dart';
import '../../../data/pedidos.dart';
import '../../../shared/formatadores.dart';
import '../../../shared/widgets/avatar_iniciais.dart';
import '../../../shared/widgets/dica.dart';
import '../../../shared/widgets/folha.dart';
import '../../entrada/dicas/dicas_page.dart' show abrirArtigoDica;
import '../../../shared/widgets/linha_do_tempo.dart';
import '../../../shared/widgets/tatu_chip.dart';
import '../mensagens/cartao_valor.dart' show horaMinuto;

/// RN-320: motivo opcional do cancelamento (só o Tatu vê). O código vai
/// ao servidor (`motivos_cancelamento`).
enum MotivoCancelamento {
  resolviSozinho('Resolvi sozinho', 'resolvi_sozinho'),
  acheiCaro('Achei caro', 'achei_caro'),
  demorando('Está demorando', 'demorando'),
  outro('Outro', 'outro');

  const MotivoCancelamento(this.texto, this.codigo);

  final String texto;
  final String codigo;
}

/// O que a pessoa escolheu na folha: o custo (zero = grátis), os km do
/// deslocamento cobrado e o motivo.
typedef CancelamentoEscolhido = ({
  double custo,
  double? km,
  MotivoCancelamento? motivo,
});

/// RN-43/RN-250/RN-252: quanto custa cancelar [p] agora (zero = grátis) e
/// os km já andados. Antes de "Estou a caminho" é sempre grátis.
({double custo, double km}) custoParaCancelar(
  PedidoAndamento? p, [
  DateTime? agora,
]) {
  if (p == null || p.saiuEm == null) return (custo: 0.0, km: 0.0);
  final andou = RegrasDeslocamento.kmAndados(p.km, p.kmFaltando(agora));
  final custo = RegrasDeslocamento.custoCancelar(
    desdeQueSaiu: p.desdeQueSaiu(agora),
    kmInicial: p.km,
    kmFaltando: p.kmFaltando(agora),
  );
  if (custo == null) return (custo: 0.0, km: andou);
  // RN-250: visita menor que a taxa vale a visita.
  return (custo: Deslocamento(km: andou, visita: p.visita).valor, km: andou);
}

/// 16c/16d · RN-320: folha "Cancelar pedido?" do cliente. Mostra o custo
/// antes de confirmar (grátis ou o deslocamento), o que acontece com o
/// dinheiro e o motivo opcional. Nulo = manteve o pedido.
Future<CancelamentoEscolhido?> mostrarCancelarPedido(
  BuildContext context, {
  required String profissional,
  required String servico,
  required bool feminino,
  PedidoAndamento? pedido,
  double? reserva,
}) => mostrarFolha<CancelamentoEscolhido>(
  context,
  builder: (_) => _FolhaCancelar(
    profissional: profissional,
    servico: servico,
    feminino: feminino,
    pedido: pedido,
    reserva: reserva,
  ),
);

class _FolhaCancelar extends StatefulWidget {
  const _FolhaCancelar({
    required this.profissional,
    required this.servico,
    required this.feminino,
    required this.pedido,
    required this.reserva,
  });

  final String profissional;
  final String servico;
  final bool feminino;
  final PedidoAndamento? pedido;
  final double? reserva;

  @override
  State<_FolhaCancelar> createState() => _FolhaCancelarState();
}

class _FolhaCancelarState extends State<_FolhaCancelar> {
  Timer? _relogio;
  MotivoCancelamento? _motivo;

  @override
  void initState() {
    super.initState();
    // RN-252: o grátis acaba sozinho depois de 2 min a caminho.
    if (widget.pedido?.saiuEm != null) {
      _relogio = Timer.periodic(
        const Duration(milliseconds: 250),
        (_) => setState(() {}),
      );
    }
  }

  @override
  void dispose() {
    _relogio?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.pedido;
    final (:custo, :km) = custoParaCancelar(p);
    final nome = widget.profissional.split(' ').first;
    final a = widget.feminino ? 'a' : 'o';
    final reserva = widget.reserva;
    final gratisPor = p?.saiuEm == null
        ? Duration.zero
        : RegrasDeslocamento.gratisPor(p!.desdeQueSaiu());
    final kmInteiros = km.round() < 1 ? 1 : km.round();
    final linhas = custo == 0
        ? [
            '${a == 'a' ? 'A' : 'O'} $nome é avisad$a na hora',
            if (reserva != null)
              'A reserva de ${reaisInteiros(reserva)} é liberada'
            else
              'Nada é cobrado',
          ]
        : [
            '${reaisInteiros(custo)} de deslocamento vão para $a $nome',
            if (reserva != null && reserva > custo)
              '${reaisInteiros(reserva - custo)} da reserva são liberados',
          ];
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          TatuMedidas.margem,
          10,
          TatuMedidas.margem,
          TatuMedidas.base,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AlcaFolha(),
            const SizedBox(height: TatuMedidas.entreSecoes),
            Row(
              children: [
                AvatarIniciais(
                  nome: widget.profissional,
                  tamanho: 40,
                  foto: conversas.fotoDe(widget.profissional),
                ),
                const SizedBox(width: TatuMedidas.entreItens),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Cancelar pedido?',
                        style: TatuTexto.tituloFolha,
                      ),
                      Text(
                        '${widget.servico} · ${widget.profissional}',
                        overflow: TextOverflow.ellipsis,
                        style: TatuTexto.nota,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: TatuMedidas.entreSecoes),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: TatuColors.surfaceGrouped,
                borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Custo para cancelar agora',
                    style: TatuTexto.nota,
                  ),
                  const SizedBox(height: 4),
                  // Wrap: em tela estreita o selo desce para a linha de baixo.
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        reais(custo),
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.6,
                        ),
                      ),
                      if (custo == 0)
                        SeloVerde(
                          // RN-252: "Ainda é grátis por m:ss" a caminho.
                          gratisPor > Duration.zero
                              ? 'Ainda é grátis por ${minSeg(gratisPor)}'
                              : 'Grátis',
                          pequeno: true,
                        )
                      else
                        SeloVerde(
                          '${a == 'a' ? 'Ela' : 'Ele'} já andou '
                          '$kmInteiros km',
                          aviso: true,
                          pequeno: true,
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  for (final l in linhas)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(
                        children: [
                          const Icon(
                            TablerIcons.check,
                            size: 14,
                            color: TatuColors.textSecondary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l,
                              style: const TextStyle(fontSize: 14),
                            ),
                          ),
                        ],
                      ),
                    ),
                  // 16f · RN-326: a dica na hora certa, abre o artigo.
                  const SizedBox(height: 8),
                  LinkDica(
                    'Quanto custa cancelar?',
                    onTap: () => abrirArtigoDica(
                      context,
                      RegrasDicas.cancelar,
                      doCliente: true,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: TatuMedidas.entreItens + 4),
            const Text(
              'POR QUÊ? (OPCIONAL, SÓ O TATU VÊ)',
              style: TatuTexto.secao,
            ),
            const SizedBox(height: TatuMedidas.tituloSecao),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in MotivoCancelamento.values)
                  TatuChip(
                    label: m.texto,
                    pequeno: true,
                    selecionado: _motivo == m,
                    onTap: () =>
                        setState(() => _motivo = _motivo == m ? null : m),
                  ),
              ],
            ),
            const SizedBox(height: TatuMedidas.entreSecoes),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Manter pedido'),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.of(
                context,
              ).pop((custo: custo, km: custo > 0 ? km : null, motivo: _motivo)),
              style: tatuBotaoTextoPerigo(),
              child: const Text('Cancelar pedido'),
            ),
          ],
        ),
      ),
    );
  }
}

/// RN-320/RN-321: aplica o cancelamento do cliente: o pedido sai de "Em
/// andamento", a conversa fica só para leitura com o resumo, o card entra
/// em Concluídos e o profissional é avisado (servidor ou outra janela).
void aplicarCancelamentoCliente({
  required CancelamentoEscolhido escolha,
  required String profissional,
  required String profissao,
  required String servico,
  String descricao = '',
  String endereco = '',
  PedidoAndamento? pedido,
  Conversa? conversa,
  double? reserva,
}) {
  final agora = clock.now();
  final p = pedido;
  if (p != null) {
    pedidos.abrir(p);
    pedidos.cancelarAndamento();
  }
  final c = conversa;
  if (c != null) {
    conversas.cancelarPedido(
      c,
      CancelamentoPedido(
        em: agora,
        cobrado: escolha.custo,
        reserva: reserva,
        km: escolha.km,
      ),
    );
  }
  pedidos.registrarCancelado(
    PedidoConcluido(
      servico: servico,
      profissao: profissao,
      profissional: profissional,
      descricao: descricao,
      endereco: endereco,
      pagamento: escolha.custo > 0 ? (p?.pagamento ?? '') : '',
      valor: reserva == null ? '' : reais(reserva),
      dia: 'hoje',
      hora: horaMinuto(agora),
      mes: nomesDosMeses[agora.month - 1],
      ano: '${agora.year}',
      numero: '#TT-${agora.millisecondsSinceEpoch % 100000}',
      cancelado: true,
      deslocamento: escolha.custo,
      kmDeslocamento: escolha.km,
      etapas: [
        if (p?.confirmadoEm case final em?)
          EtapaFeita('Valor combinado · ${reaisInteiros(reserva ?? 0)}', em),
        if (p?.saiuEm case final em?) EtapaFeita('Saiu para o endereço', em),
        EtapaFeita('Você cancelou', agora),
      ],
    ),
  );
  // RN-321: o outro lado fica sabendo (o motivo vai só ao Tatu).
  ponte?.enviar({
    'tipo': 'cancelou_atendimento',
    'motivo': escolha.motivo?.codigo,
    'cobrado': escolha.custo,
    'km': escolha.km,
    'a_caminho': p?.saiuEm != null,
  });
}
