import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/duas_telas/lado_cliente.dart';
import '../../../data/escolha_cliente.dart';
import '../../../shared/widgets/abas_cliente.dart';
import '../../../shared/widgets/avatar_iniciais.dart';
import '../../../shared/widgets/aviso_topo.dart';
import '../../../shared/widgets/icone_profissao.dart';
import '../../../shared/widgets/tela_permissao.dart';
import '../abas.dart';
import 'encontrado_page.dart';
import 'procurando_page.dart';

/// C13c · RN-308/RN-309: o tempo para escolher acabou. O profissional foi
/// liberado e o pedido continua salvo: "Buscar de novo" (conta como uma
/// troca) ou "Cancelar pedido" (grátis).
class TempoAcabouPage extends StatelessWidget {
  const TempoAcabouPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = escolhaCliente.pedido;
    if (p == null) return const SizedBox.shrink();
    final buscar = p.podeBuscarDeNovo;
    final nome = p.artigoNome;
    return TelaPermissao(
      icone: const IconePermissao(TablerIcons.clock),
      titulo: 'O tempo para escolher acabou',
      texto:
          '${nome[0].toUpperCase()}${nome.substring(1)} foi '
          'liberad${p.feminino ? 'a' : 'o'} para outros chamados.\n'
          'Seu pedido continua salvo.',
      extra: Padding(
        padding: const EdgeInsets.only(top: TatuMedidas.entreSecoes),
        child: _CartaoPedido(pedido: p),
      ),
      abas: const AbasDoCliente(ativa: AbaCliente.inicio),
      principal: buscar ? 'Buscar de novo' : 'Cancelar pedido',
      onPrincipal: buscar
          ? () => _buscarDeNovo(context, p)
          : () => _cancelar(context),
      alternativa: buscar ? 'Cancelar pedido' : null,
      onAlternativa: buscar ? () => _cancelar(context) : null,
    );
  }

  /// RN-309: conta como uma das 3 trocas e começa por outra pessoa.
  void _buscarDeNovo(BuildContext context, PedidoEscolha p) {
    escolhaCliente.limpar();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ProcurandoPage(
          servico: p.servico,
          endereco: p.endereco,
          distancia: p.distancia,
          descricao: p.descricao,
          anexos: p.anexos,
          trocas: p.trocas + 1,
          depoisDe: p.indice,
        ),
      ),
    );
  }

  /// RN-308: grátis, ninguém saiu de casa.
  void _cancelar(BuildContext context) {
    escolhaCliente.limpar();
    ladoCliente.cancelou();
    irParaAba(context, AbaCliente.inicio);
    mostrarAvisoTopo(
      context,
      titulo: 'Pedido cancelado',
      texto: 'Nada foi cobrado.',
    );
  }
}

class _CartaoPedido extends StatelessWidget {
  const _CartaoPedido({required this.pedido});

  final PedidoEscolha pedido;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: TatuColors.surfaceGrouped,
      borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
    ),
    child: Row(
      children: [
        IconeProfissaoCirculo(pedido.servico, fundo: TatuColors.bg),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                pedido.servico,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (pedido.descricao.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  pedido.descricao,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TatuTexto.nota,
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

/// C13b/C13d · RN-307/RN-308: faixa no topo do Início. Preta enquanto o
/// cliente escolhe (reabre "Encontramos…"); laranja quando o tempo acabou
/// (abre "O tempo para escolher acabou").
class FaixaEscolha extends StatefulWidget {
  const FaixaEscolha({super.key});

  @override
  State<FaixaEscolha> createState() => _FaixaEscolhaState();
}

class _FaixaEscolhaState extends State<FaixaEscolha> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    escolhaCliente.addListener(_mudou);
    _mudou();
  }

  /// O relógio só anda enquanto há escolha.
  void _mudou() {
    if (escolhaCliente.escolhendo) {
      _timer ??= Timer.periodic(const Duration(seconds: 1), (_) {
        escolhaCliente.conferir();
        if (mounted) setState(() {});
      });
    } else {
      _timer?.cancel();
      _timer = null;
    }
    // A tela "Encontramos…" começa a escolha enquanto se desenha: aqui
    // redesenha depois do quadro.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    escolhaCliente.removeListener(_mudou);
    _timer?.cancel();
    super.dispose();
  }

  void _reabrir(PedidoEscolha p) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => EncontradoPage(
        servico: p.servico,
        endereco: p.endereco,
        indice: p.indice,
        inicio: p.inicio,
        trocas: p.trocas,
        distancia: p.distancia,
        descricao: p.descricao,
        anexos: p.anexos,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = escolhaCliente.pedido;
    if (p == null) return const SizedBox.shrink();
    final acabou = escolhaCliente.tempoAcabou;
    final titulo = acabou
        ? 'Tempo para escolher acabou'
        : 'Encontramos ${p.artigoNome}';
    final detalhe = acabou
        ? '${p.servico} · pedido salvo'
        : 'Escolha em ${relogioEscolha(escolhaCliente.restante)}';
    final frente = acabou ? TatuColors.warningTexto : TatuColors.onAction;
    return Padding(
      padding: const EdgeInsets.only(bottom: TatuMedidas.entreSecoes),
      child: Semantics(
        button: true,
        label: '$titulo · $detalhe',
        excludeSemantics: true,
        child: Material(
          color: acabou ? TatuColors.warningSoft : TatuColors.avisoEscuro,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: acabou
                ? () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const TempoAcabouPage()),
                  )
                : () => _reabrir(p),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: TatuMedidas.alturaFaixaEscolha,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 14, 8),
                child: Row(
                  children: [
                    if (acabou)
                      Container(
                        width: TatuMedidas.avatarFaixa,
                        height: TatuMedidas.avatarFaixa,
                        decoration: const BoxDecoration(
                          color: TatuColors.bg,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(TablerIcons.clock, size: 20, color: frente),
                      )
                    else
                      AvatarIniciais(
                        nome: p.nome,
                        tamanho: TatuMedidas.avatarFaixa,
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            titulo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: frente,
                            ),
                          ),
                          Text(
                            detalhe,
                            style: TextStyle(
                              fontSize: 13,
                              color: acabou
                                  ? TatuColors.warningTexto
                                  : TatuColors.avisoEscuroTexto,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!acabou) ...[
                      SizedBox.square(
                        dimension: TatuMedidas.relogioFaixa,
                        child: CircularProgressIndicator(
                          value: escolhaCliente.fracao,
                          strokeWidth: 3,
                          color: TatuColors.online,
                          backgroundColor: TatuColors.ligacaoBotao,
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Icon(TablerIcons.chevron_right, size: 20, color: frente),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
