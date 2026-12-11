import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/plano_fixo.dart' show diaMes, diaLongo;
import '../../../data/retorno.dart';
import '../../../data/retorno_acoes.dart';
import 'caso_pro_page.dart';
import '../../../shared/formatadores.dart';
import '../../../shared/widgets/folha.dart';
import '../../../shared/widgets/horarios_retorno.dart';
import '../../../shared/widgets/nota_icone.dart';
import '../../../shared/widgets/opcao_selecionavel.dart';
import '../../../shared/widgets/retorno.dart';
import '../../../data/conversas_profissional.dart';
import '../../cliente/retorno/retorno_cliente.dart'
    show CartaoConfirmarRemarcar, remarcarRetorno;
import '../chamado/chat_profissional_page.dart';
import '../../../shared/campo_texto.dart';

/// P152 a P156 · o retorno no chat do profissional (RN-186 a RN-188).
/// [onOutroValor] abre o novo valor (RN-181) depois da foto no local.
List<Widget> secaoRetornoProfissional(BuildContext context, PedidoRetorno r) {
  return [
    const SizedBox(height: 18),
    CartaoPedidoRetorno(pedido: r, situacao: situacaoPro(r)),
    const SizedBox(height: 18),
    if (r.situacao == SituacaoRetorno.aguardando ||
        r.situacao == SituacaoRetorno.dinheiroPedido)
      FilledButton(
        onPressed: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => CasoProPage(retorno: r))),
        child: const Text('Responder'),
      )
    else
      ...secaoAndamentoPro(context, r),
  ];
}

/// A linha de situação do card, do lado do profissional.
SituacaoCartaoRetorno? situacaoPro(PedidoRetorno r) {
  SituacaoCartaoRetorno s(IconData i, String t, [Color? c]) =>
      SituacaoCartaoRetorno(i, t, c ?? TatuColors.textSecondary);
  return switch (r.situacao) {
    SituacaoRetorno.aguardando => s(
      TablerIcons.clock,
      'Responda até ${diaHora(r.respondaAte)}',
      TatuColors.warningTexto,
    ),
    SituacaoRetorno.dinheiroPedido => s(
      TablerIcons.clock,
      'Prefere o dinheiro · responda até ${diaHora(r.dinheiroAte!)}',
      TatuColors.warningTexto,
    ),
    SituacaoRetorno.emMediacao => s(
      TablerIcons.shield_check,
      'O Tatu decide até '
      '${diaMes(RegrasRetorno.prazoMediacao(r.mediacaoDesde!))}',
    ),
    SituacaoRetorno.devolvido => s(
      TablerIcons.check,
      'Você devolveu ${reais(r.valorServico)}',
    ),
    SituacaoRetorno.resolvidoAutomatico => s(TablerIcons.x, switch (r.falha) {
      FalhaProfissional.naoMarcou => 'Você não escolheu um horário',
      FalhaProfissional.naoVeio => 'Você não veio',
      FalhaProfissional.semHorarioQueSirva => 'Nenhum horário serviu',
      _ => 'Você não respondeu no prazo',
    }, TatuColors.danger),
    SituacaoRetorno.encerrado => s(
      TablerIcons.check,
      r.decisao == null
          ? 'Encerrado'
          : 'Decisão do Tatu: ${r.decisao!.rotulo.toLowerCase()}',
      TatuColors.onlineTexto,
    ),
    _ => null,
  };
}

/// O que o profissional faz depois de responder (RN-264/RN-265).
List<Widget> secaoAndamentoPro(BuildContext context, PedidoRetorno r) {
  final cliente = r.primeiroCliente;
  final a = r.clienteFeminina ? 'a' : 'o';
  switch (r.situacao) {
    case SituacaoRetorno.aceito when r.marcadoPara == null:
      return r.horarios.isEmpty
          ? [
              CartaoSituacaoRetorno(
                titulo: 'Volta aceita · sem custo',
                nota: 'Aguardando $a $cliente marcar os horários.',
              ),
            ]
          : [
              if (r.urgente) ...[_Urgente(r), const SizedBox(height: 12)],
              CartaoSituacaoRetorno(
                titulo: 'Volta aceita · sem custo',
                nota: '${_maiuscula(r.oCliente)} marcou os horários.',
              ),
              const SizedBox(height: TatuMedidas.entreItens),
              FilledButton(
                onPressed: () => aceitarRetorno(context, r),
                child: const Text('Escolher horário'),
              ),
              const SizedBox(height: 4),
              Center(
                child: LinkAzul(
                  'Nenhum serve · devolver o dinheiro',
                  onTap: () => nenhumHorarioServe(r),
                ),
              ),
            ];
    case SituacaoRetorno.aceito:
      final m = r.marcadoPara!;
      final rem = r.remarcacao;
      return [
        CartaoSituacaoRetorno(
          titulo: 'Volta aceita · sem custo',
          linha: quandoRetorno(m),
          nota:
              'Na hora, peça o código à $cliente para começar.\n'
              'Ele aparece na sua Atividade.',
        ),
        // RN-214: remarcação pedida por um dos lados.
        if (rem != null) ...[
          const SizedBox(height: TatuMedidas.entreItens),
          rem.doCliente
              ? CartaoConfirmarRemarcar(
                  titulo: '$cliente pediu para remarcar',
                  remarcacao: rem,
                  onConfirmar: (h) => retornos.confirmarRemarcar(r, h),
                )
              : CartaoSituacaoRetorno(
                  aviso: true,
                  titulo: 'Remarcação pedida',
                  nota:
                      '${textoOpcao(rem.opcao, clock.now())}. '
                      '${_maiuscula(r.oCliente)} escolhe a hora e confirma.',
                ),
        ],
        const SizedBox(height: TatuMedidas.entreItens),
        FilledButton(
          onPressed: () => digitarCodigoRetorno(context, r),
          child: const Text('Cheguei · digitar o código'),
        ),
        const SizedBox(height: 4),
        Center(
          child: LinkAzul(
            '$cliente não estava',
            onTap: () => clienteNaoEstava(context, r),
          ),
        ),
        // RN-214: o profissional também remarca uma vez.
        if (retornos.podeRemarcar(r, cliente: false))
          Center(
            child: LinkAzul(
              'Remarcar',
              onTap: () => remarcarRetorno(context, r, cliente: false),
            ),
          ),
      ];
    case SituacaoRetorno.feito:
      return [
        CartaoSituacaoRetorno(
          titulo: 'Volta feita · sem custo',
          nota: 'Esperando $a $cliente dizer se resolveu.',
        ),
      ];
    case SituacaoRetorno.cumpridoAusente:
      return [
        CartaoSituacaoRetorno(
          titulo: 'Caso encerrado',
          nota: '$cliente não estava no horário. O valor é seu.',
        ),
      ];
    case SituacaoRetorno.resolvidoAutomatico:
      return [
        CartaoSituacaoRetorno(
          aviso: r.contouFalta,
          titulo: r.contouFalta
              ? 'Devolução automática · 1 falta'
              : 'Devolução · sem falta',
          nota:
              '${reais(RegrasRetorno.devolucao(r.valorServico).doProfissional)}'
              ' descontados dos seus repasses.',
        ),
        // RN-198: decidido pelo sistema.
        if (r.decididoEm != null)
          PedirRevisao(
            decisao: DecisaoAutomatica.falta,
            quem: r.profissional,
            decididoEm: r.decididoEm!,
            servico: r.servico,
            texto: 'Pedir revisão',
          ),
      ];
    default:
      return [
        if (situacaoPro(r) case final s?)
          CartaoSituacaoRetorno(titulo: 'Caso', nota: s.texto),
      ];
  }
}

/// P157 · RN-213: "Aceitar retorno": escolhe uma das opções do cliente e
/// a hora; fica marcado, sem confirmação. Sem opção que sirva (ou sem
/// opções), sugere outro horário (P158).
Future<void> aceitarRetorno(BuildContext context, PedidoRetorno r) async {
  final agora = clock.now();
  final opcoes = [
    for (final o in r.horarios)
      if (!o.passou(agora)) o,
  ];
  if (opcoes.isEmpty) {
    nenhumHorarioServe(r);
    return;
  }
  final quando = await mostrarFolha<DateTime>(
    context,
    builder: (_) => _FolhaQuandoVai(retorno: r, opcoes: opcoes),
  );
  if (quando != null) retornos.aceitar(r, quando);
}

class _FolhaQuandoVai extends StatefulWidget {
  const _FolhaQuandoVai({required this.retorno, required this.opcoes});

  final PedidoRetorno retorno;
  final List<OpcaoHorario> opcoes;

  @override
  State<_FolhaQuandoVai> createState() => _FolhaQuandoVaiState();
}

class _FolhaQuandoVaiState extends State<_FolhaQuandoVai> {
  int _opcao = 0;
  int? _hora;

  @override
  Widget build(BuildContext context) {
    final r = widget.retorno;
    final o = widget.opcoes[_opcao];
    final h = _hora;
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
            const Text('Quando você vai?', style: TatuTexto.tituloFolha),
            const SizedBox(height: 6),
            Text(
              '${_maiuscula(r.oCliente)} pode nestes horários:',
              style: TatuTexto.detalhe,
            ),
            if (r.urgente) ...[
              const SizedBox(height: TatuMedidas.entreItens),
              _Urgente(r),
            ],
            const SizedBox(height: TatuMedidas.entreItens + 4),
            for (final (i, x) in widget.opcoes.indexed) ...[
              if (i > 0) const SizedBox(height: 10),
              OpcaoSelecionavel(
                selecionado: i == _opcao,
                rotulo: textoOpcao(x, clock.now()),
                onTap: () => setState(() {
                  _opcao = i;
                  _hora = null;
                }),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 14, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_maiuscula(diaLongo(x.dia.weekday))}, '
                              '${diaMes(x.dia)}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${x.periodo.nome} · ${x.periodo.faixaLonga}',
                              style: TatuTexto.nota,
                            ),
                          ],
                        ),
                      ),
                      BolinhaEscolha(selecionado: i == _opcao),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: TatuMedidas.entreSecoes),
            Text(
              'Que horas?',
              style: TatuTexto.nota.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            SeletorHora(
              horas: o.periodo.horas,
              selecionada: h,
              onEscolher: (v) => setState(() => _hora = v),
            ),
            const SizedBox(height: TatuMedidas.entreSecoes),
            FilledButton(
              onPressed: h == null
                  ? null
                  : () => Navigator.of(context).pop(o.as(h)),
              child: Text(
                h == null ? 'Aceitar' : 'Aceitar · ${quandoCurto(o.as(h))}',
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

/// RN-215: "Urgente · a [cliente] pediu hoje, se der".
class _Urgente extends StatelessWidget {
  const _Urgente(this.retorno);

  final PedidoRetorno retorno;

  @override
  Widget build(BuildContext context) => CaixaAviso(
    'Urgente · ${retorno.oCliente} pediu hoje, se der',
    icone: TablerIcons.flame,
    negrito: true,
  );
}

String _maiuscula(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

/// RN-187: no dia, o cliente passa o código e o retorno começa e
/// termina (o profissional faz o reparo).
Future<void> digitarCodigoRetorno(BuildContext context, PedidoRetorno r) async {
  final controle = TextEditingController();
  final codigo = await mostrarFolha<String>(
    context,
    builder: (ctx) => SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          TatuMedidas.margem,
          10,
          TatuMedidas.margem,
          TatuMedidas.base + MediaQuery.viewInsetsOf(ctx).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AlcaFolha(),
            const SizedBox(height: TatuMedidas.entreSecoes),
            Text(
              'Código ${r.clienteFeminina ? 'da' : 'do'} ${r.primeiroCliente}',
              style: TatuTexto.tituloFolha,
            ),
            const SizedBox(height: 6),
            const Text(
              'Peça os 4 números na porta. O retorno começa com o código.',
              style: TatuTexto.corpo,
            ),
            const SizedBox(height: TatuMedidas.entreSecoes),
            TextField(
              controller: controle,
              // RN-354: dado, sem correção.
              spellCheckConfiguration: CampoTexto.dado.correcao,
              autocorrect: CampoTexto.dado.autocorrige,
              enableSuggestions: CampoTexto.dado.sugestoes,
              autofocus: true,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
              ],
              style: const TextStyle(fontSize: 30, letterSpacing: 12),
            ),
            const SizedBox(height: TatuMedidas.entreSecoes),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(controle.text),
              child: const Text('Começar retorno'),
            ),
          ],
        ),
      ),
    ),
  );
  controle.dispose();
  if (codigo == null || !context.mounted) return;
  if (!retornos.digitarCodigo(r, codigo)) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Código errado.')));
  }
}

/// RN-187: cliente ausente no dia (depois da espera): dado como cumprido.
Future<void> clienteNaoEstava(BuildContext context, PedidoRetorno r) async {
  final sim = await confirmar(
    context,
    titulo: '${r.primeiroCliente} não estava?',
    texto:
        'Depois de ${RegrasRetorno.esperaNaPorta.inMinutes} min de espera, o '
        'retorno é dado como cumprido.',
    confirmar: 'Dar como cumprido',
    cancelar: 'Continuar esperando',
    destacarCancelar: true,
  );
  if (sim) retornos.clienteAusente(r);
}

/// P158 · RN-185: "R$ 150,00 presos · Retorno da Ana aberto · solta ao
/// resolver" (Ganhos).
class CartaoRepassePreso extends StatelessWidget {
  const CartaoRepassePreso({super.key, required this.profissional});

  final String profissional;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: retornos,
      builder: (context, _) {
        final presos = retornos.presosDe(profissional);
        if (presos <= 0) return const SizedBox.shrink();
        final abertos = retornos.abertosDe(profissional).toList();
        final quem = abertos.length == 1
            ? 'Retorno ${abertos.first.clienteFeminina ? 'da' : 'do'} '
                  '${abertos.first.primeiroCliente} aberto'
            : '${abertos.length} retornos abertos';
        return Padding(
          padding: const EdgeInsets.only(bottom: TatuMedidas.entreItens + 4),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
            decoration: BoxDecoration(
              color: TatuColors.bg,
              borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
            ),
            child: Row(
              children: [
                const Icon(
                  TablerIcons.lock,
                  size: 24,
                  color: TatuColors.warningTexto,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${reais(presos)} presos',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text('$quem · solta ao resolver', style: TatuTexto.nota),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Abre o chat com o cliente do retorno (Atividade → card do retorno).
void abrirChatRetornoProfissional(BuildContext context, PedidoRetorno r) {
  final c = conversasProfissional.conversas
      .where((c) => c.chamado.cliente == r.cliente)
      .firstOrNull;
  if (c == null) return;
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ChatProfissionalPage(
        chamado: c.chamado,
        concluidoPor: c.concluidaPor,
        concluidoEm: c.concluidaEm,
        depois: c.depois,
        diaDepois: c.diaDepois,
      ),
    ),
  );
}

/// Confere os prazos do retorno (chamado ao abrir as telas).
void conferirRetornos() => conferirPrazosRetorno();
