import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../data/avaliacoes_servidor.dart';
import '../../data/conversas.dart';
import '../../data/conversas_profissional.dart';
import '../../data/meus_retornos.dart';
import '../../data/pedidos.dart';
import '../../data/retorno_v98.dart';
import '../../shared/formatadores.dart';
import '../../shared/salvar_ou_avisar.dart';
import '../../shared/widgets/abas_cliente.dart' show AbaCliente;
import '../../shared/widgets/cartao_retorno.dart';
import '../../shared/widgets/grupo_cartao.dart' show CartaoAcao;
import '../../shared/widgets/grupo_cartao.dart' show CartaoAvisoLinha;
import '../cliente/mensagens/mensagens_page.dart' show abrirConversaCliente;
import '../profissional/mensagens/mensagens_profissional_page.dart'
    show abrirConversaProfissional;
import '../profissional/abas.dart' show irParaAbaProfissional;
import 'acoes_retorno.dart';
import 'retorno_page.dart';

/// O retorno do pedido, sempre em dia: refaz quando o servidor muda algo e
/// quando o relógio anda (prazos e os 10 minutos na porta).
class _DoServidor extends StatefulWidget {
  const _DoServidor({required this.pedido, required this.builder});

  final String pedido;
  final Widget Function(BuildContext context, Retorno r, DateTime agora)
  builder;

  @override
  State<_DoServidor> createState() => _DoServidorState();
}

class _DoServidorState extends State<_DoServidor> {
  late final Timer _relogio = Timer.periodic(
    const Duration(seconds: 5),
    (_) => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _relogio;
    meusRetornos.naTela.add(_naTela);
  }

  @override
  void dispose() {
    _relogio.cancel();
    meusRetornos.naTela.remove(_naTela);
    super.dispose();
  }

  /// RN-360: aqui a novidade já aparece, sem o aviso do topo.
  bool _naTela(String pedido) =>
      mounted &&
      pedido == widget.pedido &&
      ModalRoute.of(context)?.isCurrent == true;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: meusRetornos,
    builder: (context, _) {
      final r = meusRetornos.doPedido(widget.pedido);
      if (r == null) return const SizedBox.shrink();
      return widget.builder(context, r, meusRetornos.agora);
    },
  );
}

/// RN-207: o card da Atividade, ligado ao servidor.
class CartaoRetornoLigado extends StatelessWidget {
  const CartaoRetornoLigado({super.key, required this.pedido});

  final String pedido;

  @override
  Widget build(BuildContext context) => _DoServidor(
    pedido: pedido,
    builder: (context, r, agora) => CartaoDoRetorno(
      retorno: r,
      agora: agora,
      minutos: meusRetornos.minutosDe(r),
      caminho: meusRetornos.caminhoDe(r),
      codigoErrado: meusRetornos.codigoErrado(r),
      onAbrir: () => abrirRetorno(context, pedido),
      onAcao: meusRetornos.enviando(r)
          ? null
          : (a) => agirNoRetorno(context, r, a),
      onCodigo: meusRetornos.enviando(r)
          ? null
          : (c) => digitarCodigoRetorno(context, r, c),
    ),
  );
}

/// RN-362: abre a página do retorno do pedido [pedido] (pelo número,
/// nunca pelo nome).
Future<void> abrirRetorno(BuildContext context, String pedido) =>
    Navigator.of(context).push(rotaDoRetorno(pedido));

Route<void> rotaDoRetorno(String pedido) =>
    MaterialPageRoute<void>(builder: (_) => RetornoLigadoPage(pedido: pedido));

class RetornoLigadoPage extends StatefulWidget {
  const RetornoLigadoPage({super.key, required this.pedido});

  final String pedido;

  @override
  State<RetornoLigadoPage> createState() => _RetornoLigadoPageState();
}

class _RetornoLigadoPageState extends State<RetornoLigadoPage> {
  /// Ao sair da página, o retorno terminado que a pessoa viu sai de "Em
  /// andamento" (RN-207).
  void _viu() {
    final r = meusRetornos.doPedido(widget.pedido);
    if (r != null) meusRetornos.viu(r);
  }

  /// RN-41: muda só a nota; os elogios e o comentário ficam.
  Future<void> _nota(int nota) async {
    final antes = pedidos.concluidos
        .where((p) => p.idServidor == widget.pedido)
        .firstOrNull
        ?.minhaAvaliacao;
    final erro = await avaliarNoServidor(
      widget.pedido,
      nota: nota,
      elogios: antes?.tags ?? const [],
      comentario: antes?.comentario ?? '',
    );
    if (erro != null && mounted) avisarErro(context, erro);
    await meusRetornos.carregar();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    onPopInvokedWithResult: (saiu, _) {
      if (saiu) _viu();
    },
    child: _DoServidor(
      pedido: widget.pedido,
      builder: (context, r, agora) => RetornoPage(
        retorno: r,
        agora: agora,
        minutos: meusRetornos.minutosDe(r),
        caminho: meusRetornos.caminhoDe(r),
        codigoErrado: meusRetornos.codigoErrado(r),
        onMensagem: () => _abrirConversa(context, r),
        onAcao: meusRetornos.enviando(r)
            ? null
            : (a) => agirNoRetorno(context, r, a),
        onCodigo: meusRetornos.enviando(r)
            ? null
            : (c) => digitarCodigoRetorno(context, r, c),
        onNota: _nota,
        fotosIndo: meusRetornos.fotosIndo(r),
        onTentarFoto: (f) => meusRetornos.tentarFotoDeNovo(r, f),
      ),
    ),
  );
}

/// A conversa com a outra pessoa do retorno.
void _abrirConversa(BuildContext context, Retorno r) {
  if (r.souCliente) {
    final c = _achar(
      conversas.conversas,
      r,
      pedido: (c) => c.idPedido,
      nome: (c) => c.nome,
    );
    if (c != null) abrirConversaCliente(context, c);
  } else {
    final c = _achar(
      conversasProfissional.conversas,
      r,
      pedido: (c) => c.idPedido,
      nome: (c) => c.chamado.cliente,
    );
    if (c != null) abrirConversaProfissional(context, c);
  }
}

/// Pelo pedido. A conversa é uma por pessoa e pode já estar num pedido mais
/// novo: aí vale o nome, só se houver uma pessoa com ele.
T? _achar<T>(
  Iterable<T> lista,
  Retorno r, {
  required String? Function(T) pedido,
  required String Function(T) nome,
}) {
  final certa = lista.where((c) => pedido(c) == r.pedidoId).firstOrNull;
  if (certa != null) return certa;
  final iguais = lista.where((c) => nome(c) == r.outroNome).toList();
  return iguais.length == 1 ? iguais.single : null;
}

/// RN-322: "Retorno resolvido em 11 nov ›", só texto e setinha. Nada se o
/// pedido não teve retorno ou ele ainda não acabou.
class LinhaRetornoAcabou extends StatelessWidget {
  const LinhaRetornoAcabou({
    super.key,
    required this.pedido,
    this.cartao = false,
  });

  final String? pedido;

  /// Num cartão próprio ("Detalhes do chamado", RN-324).
  final bool cartao;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: meusRetornos,
    builder: (context, _) {
      final r = meusRetornos.doPedido(pedido);
      if (r == null || !r.estado.terminou) return const SizedBox.shrink();
      if (cartao) {
        return Padding(
          padding: const EdgeInsets.only(top: TatuMedidas.entreItens),
          child: CartaoAvisoLinha(
            icone: TablerIcons.refresh,
            titulo: retornoAcabouEm(r),
            onTap: () => abrirRetorno(context, r.pedidoId),
          ),
        );
      }
      return Semantics(
        button: true,
        child: InkWell(
          onTap: () => abrirRetorno(context, r.pedidoId),
          child: Padding(
            padding: const EdgeInsets.only(bottom: TatuMedidas.entreItens),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    retornoAcabouEm(r),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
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
    },
  );
}

/// RN-185: "R$ X presos", em Ganhos, enquanto há retorno aberto e o
/// dinheiro que segura cobre o serviço (RN-188).
class CartaoPresoPorRetorno extends StatelessWidget {
  const CartaoPresoPorRetorno({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: meusRetornos,
    builder: (context, _) {
      final abertos = [
        for (final r in meusRetornos.abertosDoProfissional)
          if (r.cobre) r,
      ];
      if (abertos.isEmpty) return const SizedBox.shrink();
      final total = abertos.fold<double>(0, (t, r) => t + r.valor);
      final um = abertos.first;
      final p = PessoaRetorno(um.outroNome, um.outroGenero);
      final quem = abertos.length == 1
          ? 'Retorno ${p.doMeio} aberto'
          : '${abertos.length} retornos abertos';
      return Padding(
        padding: const EdgeInsets.only(bottom: TatuMedidas.entreItens + 4),
        child: CartaoAcao(
          icone: const Icon(
            TablerIcons.lock,
            size: 24,
            color: TatuColors.warningTexto,
          ),
          titulo: '${reais(total)} presos',
          detalhe: '$quem · solta ao resolver',
          onTap: () => abertos.length == 1
              ? abrirRetorno(context, um.pedidoId)
              : irParaAbaProfissional(context, AbaCliente.atividade),
        ),
      );
    },
  );
}
