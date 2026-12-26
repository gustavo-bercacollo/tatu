import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_theme.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/avaliacoes_servidor.dart' show nomesDosMeses;
import '../../../data/cancelar_distancia.dart';
import '../../../data/conversas.dart';
import '../../../data/deslocamento.dart';
import '../../../data/dicas.dart' show RegrasDicas;
import '../../../data/duas_telas/ponte.dart';
import '../../../data/login.dart' show ErroLogin, mensagensDoServidor;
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
            _Cabecalho(
              profissional: widget.profissional,
              servico: widget.servico,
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
                  for (final l in linhas) _LinhaCheck(l),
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
            _Motivos(
              escolhido: _motivo,
              onEscolher: (m) => setState(() => _motivo = m),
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

class _Cabecalho extends StatelessWidget {
  const _Cabecalho({required this.profissional, required this.servico});

  final String profissional;
  final String servico;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      AvatarIniciais(
        nome: profissional,
        tamanho: 40,
        foto: conversas.fotoDe(profissional),
      ),
      const SizedBox(width: TatuMedidas.entreItens),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Cancelar pedido?', style: TatuTexto.tituloFolha),
            Text(
              '$servico · $profissional',
              overflow: TextOverflow.ellipsis,
              style: TatuTexto.nota,
            ),
          ],
        ),
      ),
    ],
  );
}

class _LinhaCheck extends StatelessWidget {
  const _LinhaCheck(this.l);

  final String l;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(
      children: [
        const Icon(
          TablerIcons.check,
          size: 14,
          color: TatuColors.textSecondary,
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(l, style: const TextStyle(fontSize: 14))),
      ],
    ),
  );
}

/// RN-320: o motivo opcional (só o Tatu vê).
class _Motivos extends StatelessWidget {
  const _Motivos({required this.escolhido, required this.onEscolher});

  final MotivoCancelamento? escolhido;
  final ValueChanged<MotivoCancelamento?> onEscolher;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text('POR QUÊ? (OPCIONAL, SÓ O TATU VÊ)', style: TatuTexto.secao),
      const SizedBox(height: TatuMedidas.tituloSecao),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final m in MotivoCancelamento.values)
            TatuChip(
              label: m.texto,
              pequeno: true,
              selecionado: escolhido == m,
              onTap: () => onEscolher(escolhido == m ? null : m),
            ),
        ],
      ),
    ],
  );
}

/// RN-103: folha "Cancelar pedido?" à distância. Diz o que acontece com o
/// sinal antes de confirmar e só fecha com o servidor confirmando. Devolve
/// o que valeu; nulo = manteve o pedido. [pago]: o que já pagou no Pix
/// (0 = cartão, ou não sabemos).
Future<CancelarDistancia?> mostrarCancelarDistancia(
  BuildContext context, {
  required String pedido,
  required String profissional,
  required String servico,
  required bool feminino,
  double pago = 0,
}) => mostrarFolha<CancelarDistancia>(
  context,
  builder: (_) => _FolhaCancelarDistancia(
    pedido: pedido,
    profissional: profissional,
    servico: servico,
    feminino: feminino,
    pago: pago,
  ),
);

class _FolhaCancelarDistancia extends StatefulWidget {
  const _FolhaCancelarDistancia({
    required this.pedido,
    required this.profissional,
    required this.servico,
    required this.feminino,
    required this.pago,
  });

  final double pago;
  final String pedido;
  final String profissional;
  final String servico;
  final bool feminino;

  @override
  State<_FolhaCancelarDistancia> createState() =>
      _FolhaCancelarDistanciaState();
}

class _FolhaCancelarDistanciaState extends State<_FolhaCancelarDistancia> {
  CancelarDistancia? _agora;
  MotivoCancelamento? _motivo;
  Timer? _relogio;
  bool _carregando = true;
  bool _cancelando = false;
  String? _erro;
  bool _mudou = false;

  @override
  void initState() {
    super.initState();
    _ver();
  }

  @override
  void dispose() {
    _relogio?.cancel();
    super.dispose();
  }

  Future<void> _ver() async {
    _relogio?.cancel();
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final x = await cancelamentoDistancia.ver(widget.pedido);
      if (!mounted) return;
      setState(() => _agora = x);
      // Os primeiros minutos acabam com a folha aberta: conta e confere.
      if (x?.voltaAte case final ate?) {
        _relogio = Timer.periodic(const Duration(milliseconds: 250), (_) {
          if (clock.now().isBefore(ate)) return setState(() {});
          _ver();
        });
      }
    } on ErroLogin catch (e) {
      if (mounted) setState(() => _erro = e.mensagem);
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  Future<void> _cancelar(CancelarDistancia x) async {
    setState(() {
      _cancelando = true;
      _erro = null;
    });
    try {
      await cancelamentoDistancia.cancelar(
        widget.pedido,
        sinalVolta: x.sinalVolta,
        motivo: _motivo?.codigo,
      );
      if (mounted) Navigator.of(context).pop(x);
    } on SinalMudou {
      _mudou = true;
      if (mounted) await _ver();
    } on ErroLogin catch (e) {
      if (mounted) setState(() => _erro = e.mensagem);
    } finally {
      if (mounted) setState(() => _cancelando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final x = _agora;
    final nome = widget.profissional.split(' ').first;
    final a = widget.feminino ? 'a' : 'o';
    final A = a.toUpperCase();
    final ate = x?.voltaAte;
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
            _Cabecalho(
              profissional: widget.profissional,
              servico: widget.servico,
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
                  Text(
                    switch (x) {
                      _ when _carregando && x == null => 'Conferindo o sinal…',
                      null when _erro != null =>
                        'Não deu para conferir o sinal',
                      null => 'Este pedido não pode mais ser cancelado',
                      _ when x.sinal == 0 => 'Você cancela sem custo',
                      _ when x.sinalVolta =>
                        'O sinal de ${reaisInteiros(x.sinal)} volta para você',
                      _ => 'Você perde o sinal de ${reaisInteiros(x.sinal)}',
                    },
                    style: TatuTexto.grupo.copyWith(
                      color: TatuColors.textPrimary,
                    ),
                  ),
                  if (ate != null && x!.sinalVolta && !_carregando) ...[
                    const SizedBox(height: 8),
                    SeloVerde(
                      'Só por mais ${minSeg(ate.difference(clock.now()))}',
                      pequeno: true,
                    ),
                  ],
                  if (x != null) ...[
                    const SizedBox(height: 4),
                    if (x.perde) _LinhaCheck('O sinal fica com $a $nome'),
                    _LinhaCheck(
                      // RN-103/RN-224: no Pix, o que já foi pago volta.
                      widget.pago > 0
                          ? 'Os ${x.perde ? 'outros ' : ''}'
                                '${reaisInteiros(widget.pago - (x.perde ? x.sinal : 0))}'
                                ' do Pix voltam para você'
                          : x.perde
                          ? 'O resto não é cobrado. No Pix, volta para você'
                          : 'Nada é cobrado. No Pix, tudo volta para você',
                    ),
                    _LinhaCheck('$A $nome é avisad$a na hora'),
                    if (x.perde && x.prazoPassou)
                      const _LinhaCheck(
                        'O prazo da entrega já passou: você também pode pedir '
                        'o sinal de volta pelo chat',
                      ),
                  ] else if (!_carregando && _erro == null)
                    const _LinhaCheck(
                      'Depois da entrega, você aprova, pede ajuste ou pede '
                      'reembolso pelo chat',
                    ),
                ],
              ),
            ),
            if (_erro ?? (_mudou ? mensagensDoServidor['sinal_mudou'] : null)
                case final aviso?) ...[
              const SizedBox(height: TatuMedidas.entreItens),
              Text(
                aviso,
                textAlign: TextAlign.center,
                style: TatuTexto.nota.copyWith(color: TatuColors.danger),
              ),
            ],
            if (x != null) ...[
              const SizedBox(height: TatuMedidas.entreItens + 4),
              _Motivos(
                escolhido: _motivo,
                onEscolher: (m) => setState(() => _motivo = m),
              ),
            ],
            const SizedBox(height: TatuMedidas.entreSecoes),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Manter pedido'),
            ),
            const SizedBox(height: 4),
            if (x != null)
              TextButton(
                onPressed: _cancelando || _carregando
                    ? null
                    : () => _cancelar(x),
                style: tatuBotaoTextoPerigo(),
                child: Text(_cancelando ? 'Cancelando…' : 'Cancelar pedido'),
              )
            else if (_erro != null)
              TextButton(
                onPressed: _carregando ? null : _ver,
                child: const Text('Tentar de novo'),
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
  CancelarDistancia? distancia,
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
        sinal: distancia?.sinal ?? 0,
        sinalVolta: distancia?.sinalVolta ?? false,
        pix: c.valor?.pix ?? p?.pix ?? false,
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
      sinalPago: distancia != null && distancia.perde ? distancia.sinal : 0,
      etapas: [
        if (p?.confirmadoEm case final em?)
          EtapaFeita('Valor combinado · ${reaisInteiros(reserva ?? 0)}', em),
        if (p?.saiuEm case final em?) EtapaFeita('Saiu para o endereço', em),
        EtapaFeita('Você cancelou', agora),
      ],
    ),
  );
  // RN-103: à distância, a folha já cancelou no servidor.
  if (distancia != null) return;
  // RN-321: o outro lado fica sabendo (o motivo vai só ao Tatu).
  ponte?.enviar({
    'tipo': 'cancelou_atendimento',
    'motivo': escolha.motivo?.codigo,
    'cobrado': escolha.custo,
    'km': escolha.km,
    'a_caminho': p?.saiuEm != null,
  });
}
