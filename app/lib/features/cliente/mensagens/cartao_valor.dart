import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../core/theme/tatu_theme.dart';
import '../../../data/ajuda.dart' show artigoPagamento, artigoSinal;
import '../../../data/conversa_servidor.dart' show validoAte;
import '../../../data/conversas.dart';
import '../../../data/pagamentos.dart';
import '../../../data/regras_valor.dart';
import '../../../shared/formatadores.dart';
import '../../../shared/widgets/campo_valor.dart';
import '../../../shared/widgets/dica.dart';
import '../ajuda/abrir_ajuda.dart' show abrirArtigo;
import '../../../shared/widgets/folha.dart';
import '../../../shared/widgets/opcao_selecionavel.dart';
import '../../../shared/widgets/avatar_iniciais.dart';
import '../../../shared/widgets/tatu_chip.dart';
import '../../../data/deslocamento.dart';
import '../../../data/pagamento.dart';
import '../pagamento/pagamento_page.dart';

/// Cada lado pode propor até 3 valores.
const maxRodadasValor = 3;

/// RN-312: "Visita R$ 45 + serviço R$ 400" só quando as duas partes têm
/// valor (nunca "Serviço R$ 0"); à distância, "Serviço · sem visita"
/// (RN-95); valor novo, "Novo serviço · troca da tubulação". Nulo = sem
/// linha.
String? detalheValor(ValorProposta v) {
  if (v.distancia) return 'Serviço · sem visita';
  // RN-181: novo valor no chat de um serviço concluído.
  if (v.novo && v.descricao != null) return 'Novo serviço · ${v.descricao}';
  if (v.visita > 0 && v.servico > 0) {
    return 'Visita ${reaisInteiros(v.visita)} + serviço '
        '${reaisInteiros(v.servico)}';
  }
  if (v.descricao != null) return 'Serviço · ${v.descricao}';
  return null;
}

/// RN-312: cartão escolhido no valor (ou o padrão).
Cartao? cartaoDoValor(ValorProposta v) =>
    pagamentos.cartoes.where((c) => c.id == v.cartaoId).firstOrNull ??
    pagamentos.padrao;

/// "Visa •••• 4242".
String nomeCartao(Cartao c) => '${c.bandeira} •••• ${c.final4}';

/// RN-312: a linha de pagamento: "Visa •••• 4242 · À vista", "Pix".
String linhaPagamento(ValorProposta v) {
  if (v.pix) return 'Pix';
  final c = cartaoDoValor(v);
  if (c == null) return 'Escolha como pagar';
  return '${nomeCartao(c)} · ${v.parcelas <= 1 ? 'À vista' : '${v.parcelas}x'}';
}

/// "R$ 445" (sem centavos quando é inteiro), para o botão.
String reaisBotao(double v) => reaisInteiros(v);

/// O que a folha "Pagamento" devolve.
class EscolhaPagamento {
  const EscolhaPagamento({this.cartaoId, this.pix = false, this.parcelas = 1});

  final String? cartaoId;
  final bool pix;
  final int parcelas;
}

/// C17c · RN-312: folha "Pagamento": cartões salvos ou Pix e parcelas
/// (RN-91). Devolve a escolha (null se fechar).
Future<EscolhaPagamento?> escolherPagamento(
  BuildContext context, {
  required ValorProposta valor,
}) => mostrarFolha<EscolhaPagamento>(
  context,
  builder: (_) => _FolhaPagamento(valor: valor),
);

class _FolhaPagamento extends StatefulWidget {
  const _FolhaPagamento({required this.valor});

  final ValorProposta valor;

  @override
  State<_FolhaPagamento> createState() => _FolhaPagamentoState();
}

class _FolhaPagamentoState extends State<_FolhaPagamento> {
  late String? _cartao = cartaoDoValor(widget.valor)?.id;
  late bool _pix = widget.valor.pix;
  late int _parcelas = widget.valor.parcelas;

  bool get _podeParcelar => RegrasValor.podeParcelar(widget.valor.total);

  Future<void> _adicionarCartao() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const PagamentoPage()));
    if (!mounted) return;
    setState(() => _cartao ??= pagamentos.padrao?.id);
  }

  Widget _linha(String texto, bool marcada, VoidCallback onTap) => Semantics(
    button: true,
    selected: marcada,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        height: TatuMedidas.alturaLinha + 4,
        child: Row(
          children: [
            Expanded(child: Text(texto, style: const TextStyle(fontSize: 17))),
            BolinhaEscolha(selecionado: marcada),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final cartoes = pagamentos.cartoes;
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
            const SizedBox(height: 22),
            const Text('Pagamento', style: TatuTexto.tituloFolha),
            const SizedBox(height: TatuMedidas.entreItens + 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: TatuColors.fill,
                borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
              ),
              child: Column(
                children: [
                  for (final c in cartoes) ...[
                    _linha(
                      nomeCartao(c),
                      !_pix && _cartao == c.id,
                      () => setState(() {
                        _pix = false;
                        _cartao = c.id;
                      }),
                    ),
                    const Divider(height: 1, color: TatuColors.hairline),
                  ],
                  if (cartoes.isEmpty) ...[
                    Semantics(
                      button: true,
                      child: GestureDetector(
                        onTap: _adicionarCartao,
                        behavior: HitTestBehavior.opaque,
                        child: const SizedBox(
                          height: TatuMedidas.alturaLinha + 4,
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Adicionar cartão',
                                  style: TextStyle(fontSize: 17),
                                ),
                              ),
                              Icon(
                                TablerIcons.chevron_right,
                                size: 18,
                                color: TatuColors.chevron,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const Divider(height: 1, color: TatuColors.hairline),
                  ],
                  _linha('Pix', _pix, () => setState(() => _pix = true)),
                ],
              ),
            ),
            if (!_pix) ...[
              const SizedBox(height: TatuMedidas.entreSecoes),
              const Text('PARCELAS', style: TatuTexto.secao),
              const SizedBox(height: TatuMedidas.tituloSecao),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final n in RegrasValor.opcoesParcelas)
                    TatuChip(
                      label: n == 1 ? 'À vista' : '${n}x',
                      selecionado: _parcelas == n,
                      desabilitado: n > 1 && !_podeParcelar,
                      onTap: () => setState(() => _parcelas = n),
                    ),
                ],
              ),
              const SizedBox(height: TatuMedidas.entreItens),
              Text(
                'Parcelas a partir de '
                '${reaisInteiros(RegrasValor.parcelarAPartirDe)}. '
                'Juros do cartão.',
                style: TatuTexto.nota,
              ),
            ],
            const SizedBox(height: TatuMedidas.entreSecoes),
            FilledButton(
              onPressed: !_pix && _cartao == null
                  ? null
                  : () => Navigator.of(context).pop(
                      EscolhaPagamento(
                        cartaoId: _cartao,
                        pix: _pix,
                        parcelas: _pix || !_podeParcelar ? 1 : _parcelas,
                      ),
                    ),
              child: const Text('Pronto'),
            ),
          ],
        ),
      ),
    );
  }
}

/// C17 · Cartão do valor que o profissional enviou: total, forma de
/// pagamento (com "Trocar"), "Reservamos agora. Só cobramos no fim.",
/// Confirmar valor e Pedir outro valor.
class CartaoValorRecebido extends StatelessWidget {
  const CartaoValorRecebido({
    super.key,
    required this.valor,
    required this.onConfirmar,
    required this.onTrocar,
    required this.onPedirOutro,
    this.onRecusar,
    this.nome = '',
    this.onOutroCartao,
    this.onPix,
  });

  /// RN-223: cartão recusado: "Usar outro cartão".
  final VoidCallback? onOutroCartao;

  /// RN-223/RN-224: cartão recusado: "Pagar com Pix".
  final VoidCallback? onPix;

  /// RN-300: no 3º valor (sem [onPedirOutro]), "Recusar valor".
  final VoidCallback? onRecusar;

  /// "a Marina" (para "O sinal paga o tempo da Marina.").
  final String nome;

  final ValorProposta valor;
  final VoidCallback onConfirmar;
  final VoidCallback onTrocar;

  /// null = já usou as 3 rodadas.
  final VoidCallback? onPedirOutro;

  @override
  Widget build(BuildContext context) {
    final pag = valor.pagamento;
    // C110 · RN-223: reserva recusada (ou Pix gerado): o card mostra o
    // motivo e as duas saídas; o atendimento fica parado.
    if (pag != null && (pag.pendente || pag.expirado)) {
      return _Cartao(
        children: [
          _Total(valor.total),
          if (detalheValor(valor) case final d?) ...[
            const SizedBox(height: 6),
            Text(d, style: TatuTexto.detalhe),
          ],
          const SizedBox(height: TatuMedidas.entreItens + 4),
          if (pag.expirado)
            const AvisoPagamento(
              titulo: 'Valor expirado',
              texto: 'Passou o prazo sem pagamento · nada foi cobrado',
            )
          else if (pag.cartaoRecusado == null &&
              pag.situacao == SituacaoPagamento.pixAguardando) ...[
            // #455 · RN-224: escolheu o Pix e ainda não pagou; nenhum cartão
            // foi recusado.
            const AvisoPagamento(
              titulo: 'Falta pagar o Pix',
              texto: 'O valor só é confirmado depois do pagamento',
            ),
            const SizedBox(height: TatuMedidas.entreItens),
            FilledButton(
              onPressed: onPix,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(
                  TatuMedidas.alturaBotaoCartao,
                ),
              ),
              child: const Text('Pagar com Pix'),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: onOutroCartao,
              style: tatuBotaoSecundario().copyWith(
                minimumSize: const WidgetStatePropertyAll(
                  Size.fromHeight(TatuMedidas.alturaBotaoCartao),
                ),
              ),
              child: const Text('Usar cartão'),
            ),
          ] else ...[
            AvisoPagamento(
              titulo: 'Cartão recusado',
              texto: '${pag.cartaoRecusado ?? 'Cartão'} · nada foi cobrado',
              perigo: true,
            ),
            const SizedBox(height: TatuMedidas.entreItens),
            FilledButton(
              onPressed: onOutroCartao,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(
                  TatuMedidas.alturaBotaoCartao,
                ),
              ),
              child: const Text('Usar outro cartão'),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: onPix,
              style: tatuBotaoSecundario().copyWith(
                minimumSize: const WidgetStatePropertyAll(
                  Size.fromHeight(TatuMedidas.alturaBotaoCartao),
                ),
              ),
              child: const Text('Pagar com Pix'),
            ),
          ],
        ],
      );
    }
    final semCartao = !valor.pix && cartaoDoValor(valor) == null;
    return _Cartao(
      children: [
        // C17b · RN-312: rótulo e o prazo num selo laranja (RN-229).
        Row(
          children: [
            Expanded(
              child: Text(
                valor.noServico ? 'NOVO VALOR' : 'VALOR DO SERVIÇO',
                style: TatuTexto.secao,
              ),
            ),
            _Selo(
              icone: TablerIcons.clock,
              texto: 'até ${validoAte(valor.valeAte)}',
              fundo: TatuColors.warningSoft,
              cor: TatuColors.warningTexto,
            ),
          ],
        ),
        const SizedBox(height: TatuMedidas.entreItens),
        _Total(valor.total),
        if (detalheValor(valor) case final d?) ...[
          const SizedBox(height: 8),
          Text(d, style: TatuTexto.detalhe),
        ],
        const SizedBox(height: TatuMedidas.entreItens + 2),
        // RN-102/RN-103: sinal cobrado agora, restante quando aprovar.
        if (valor.sinal > 0) ...[
          _Sinal(valor: valor),
          const SizedBox(height: 8),
        ],
        // RN-312: uma linha só, que abre a folha "Pagamento".
        Semantics(
          button: true,
          label: 'Forma de pagamento',
          child: GestureDetector(
            onTap: onTrocar,
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                color: TatuColors.fill,
                borderRadius: BorderRadius.circular(TatuMedidas.raioCampo),
              ),
              child: Row(
                children: [
                  Icon(
                    valor.pix ? TablerIcons.qrcode : TablerIcons.credit_card,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      linhaPagamento(valor),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16),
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
        ),
        const SizedBox(height: 10),
        _Cadeado(
          // RN-224: no Pix, paga tudo agora; o restante fica guardado.
          valor.sinal > 0 && valor.pix
              ? 'Você paga tudo agora. Guardamos o restante até você aprovar.'
              : valor.sinal > 0
              ? 'O sinal paga o tempo ${_daDo(nome)}.'
              : valor.pix
              ? 'Você paga agora. Guardamos até o serviço acabar.'
              : 'Reservamos agora, cobramos no fim',
        ),
        // RN-326: a dica na hora certa, abre o artigo direto.
        LinkDica(
          valor.sinal > 0
              ? 'Como funciona o sinal?'
              : 'Como funciona a reserva?',
          onTap: () => abrirArtigo(
            context,
            valor.sinal > 0 ? artigoSinal : artigoPagamento,
          ),
        ),
        // RN-300: avisa antes que este é o último valor.
        if (onPedirOutro == null && onRecusar != null) ...[
          const SizedBox(height: 6),
          Text(
            valor.noServico
                // RN-32: no meio do serviço.
                ? 'Se recusar, continua valendo '
                      '${reais(valor.anterior?.total ?? 0)}.'
                : 'Último valor. Se recusar, a conversa com $nome termina '
                      'sem custo.',
            style: TatuTexto.nota,
          ),
        ],
        const SizedBox(height: TatuMedidas.entreItens),
        FilledButton(
          onPressed: semCartao ? onTrocar : onConfirmar,
          child: Text('Confirmar ${reaisBotao(valor.total)}'),
        ),
        if (onPedirOutro != null) ...[
          const SizedBox(height: 4),
          // RN-312: em preto, sem azul.
          TextButton(
            onPressed: onPedirOutro,
            style: TextButton.styleFrom(
              foregroundColor: TatuColors.textPrimary,
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: const Text('Pedir outro valor'),
          ),
        ] else if (onRecusar != null) ...[
          const SizedBox(height: 4),
          Center(
            child: LinkAzul('Recusar valor', onTap: onRecusar!, perigo: true),
          ),
        ],
      ],
    );
  }
}

/// Selo pequeno do card: "até 13:29" (laranja) ou "Confirmado" (verde).
class _Selo extends StatelessWidget {
  const _Selo({
    required this.icone,
    required this.texto,
    required this.fundo,
    required this.cor,
  });

  final IconData icone;
  final String texto;
  final Color fundo;
  final Color cor;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: fundo,
      borderRadius: BorderRadius.circular(TatuMedidas.raioSelo),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icone, size: 15, color: cor),
        const SizedBox(width: 5),
        Text(texto, style: TatuTexto.selo.copyWith(color: cor)),
      ],
    ),
  );
}

/// Cadeado e texto pequeno ("Reservamos agora, cobramos no fim").
class _Cadeado extends StatelessWidget {
  const _Cadeado(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Icon(TablerIcons.lock, size: 14, color: TatuColors.textSecondary),
      const SizedBox(width: 5),
      Expanded(child: Text(texto, style: TatuTexto.nota)),
    ],
  );
}

/// "17:55".
String horaMinuto(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// C114 · RN-229: valor expirado, encolhido numa linha cinza: "[nome] ·
/// R$ X · Valor expirado · [hora]", com "Pedir de novo" (quando é o
/// último valor).
class CartaoValorExpirado extends StatelessWidget {
  const CartaoValorExpirado({
    super.key,
    required this.nome,
    required this.total,
    required this.em,
    this.onPedirDeNovo,
    this.pedidoEnviado,
    this.recusado = false,
  });

  /// RN-32: novo valor do serviço que o cliente recusou.
  final bool recusado;

  /// "Luiza Souza" (o avatar) e o primeiro nome no texto.
  final String nome;
  final double total;
  final DateTime em;
  final VoidCallback? onPedirDeNovo;

  /// RN-237: "Pedido enviado à [nome]" no lugar do "Pedir de novo".
  final String? pedidoEnviado;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: 0.91,
      child: Container(
        constraints: const BoxConstraints(minHeight: TatuMedidas.alturaLinha),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(TatuMedidas.raioCampo),
          border: Border.all(color: TatuColors.contornoClaro, width: 1.2),
        ),
        child: Row(
          children: [
            AvatarIniciais(
              nome: nome,
              tamanho: TatuMedidas.avatarPropostaPequeno,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${nome.split(' ').first} · ${reais(total)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: TatuColors.textSecondary,
                    ),
                  ),
                  Text(
                    '${recusado ? 'Valor recusado' : 'Valor expirado'} · '
                    '${horaMinuto(em)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: TatuColors.textoTerciario,
                    ),
                  ),
                ],
              ),
            ),
            if (pedidoEnviado != null)
              Text(pedidoEnviado!, style: TatuTexto.nota)
            else if (onPedirDeNovo != null)
              GestureDetector(
                onTap: onPedirDeNovo,
                behavior: HitTestBehavior.opaque,
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Pedir de novo',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: TatuColors.verified,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// RN-223/RN-225: caixa vermelha clara ("Cartão recusado · Visa final
/// 4242 · nada foi cobrado") ou cinza (valor expirado).
class AvisoPagamento extends StatelessWidget {
  const AvisoPagamento({
    super.key,
    required this.titulo,
    required this.texto,
    this.perigo = false,
  });

  final String titulo;
  final String texto;
  final bool perigo;

  @override
  Widget build(BuildContext context) {
    final cor = perigo ? TatuColors.dangerTexto : TatuColors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: perigo ? TatuColors.dangerSoft : TatuColors.fill,
        borderRadius: BorderRadius.circular(TatuMedidas.raioHorario),
      ),
      child: Row(
        children: [
          Icon(TablerIcons.alert_circle, size: 20, color: cor),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: cor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(texto, style: TatuTexto.legenda.copyWith(color: cor)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Valor confirmado: reservado na forma de pagamento.
class CartaoValorConfirmado extends StatelessWidget {
  const CartaoValorConfirmado({
    super.key,
    required this.valor,
    this.avulso = false,
  });

  final ValorProposta valor;

  /// RN-203: com plano fixo, "Valor combinado · avulso".
  final bool avulso;

  @override
  Widget build(BuildContext context) {
    final cartao = cartaoDoValor(valor);
    final parcelas = valor.parcelas > 1 ? ' · ${valor.parcelas}x' : '';
    // C17d · RN-312: card curto com o selo verde.
    return _Cartao(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: _Selo(
            icone: TablerIcons.check,
            texto: avulso ? 'Confirmado · avulso' : 'Confirmado',
            fundo: TatuColors.onlineSoft,
            cor: TatuColors.onlineTexto,
          ),
        ),
        const SizedBox(height: TatuMedidas.entreItens),
        _Total(valor.total),
        if (detalheValor(valor) case final d?) ...[
          const SizedBox(height: 8),
          Text(d, style: TatuTexto.detalhe),
        ],
        const SizedBox(height: 6),
        _Cadeado(
          // RN-103: com sinal, uma parte sai antes do fim.
          valor.sinal > 0 && valor.pix
              ? 'Pix pago · ${reaisInteiros(valor.restante)} guardados até '
                    'você aprovar'
              : valor.sinal > 0
              ? 'Sinal de ${reaisInteiros(valor.sinal)} pago · '
                    '${reaisInteiros(valor.restante)} quando aprovar'
              : valor.pix
              ? 'Pix · pago'
              : cartao == null
              ? 'Cobramos no fim'
              : '${nomeCartao(cartao)}$parcelas · cobramos no fim',
        ),
      ],
    );
  }
}

/// Valor que o cliente pediu, esperando o profissional responder.
class CartaoValorPedido extends StatelessWidget {
  const CartaoValorPedido({super.key, required this.valor, required this.nome});

  final ValorProposta valor;
  final String nome;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: FractionallySizedBox(
        widthFactor: 0.74,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          decoration: BoxDecoration(
            color: TatuColors.fill,
            borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Seu valor · ${valor.rodada} de $maxRodadasValor',
                style: TatuTexto.nota,
              ),
              const SizedBox(height: 2),
              _Total(valor.pedido ?? 0),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(
                    TablerIcons.clock,
                    size: 15,
                    color: TatuColors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Aguardando $nome',
                      style: TatuTexto.nota.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// RN-312: card branco com borda fina.
class _Cartao extends StatelessWidget {
  const _Cartao({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: 0.82,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          decoration: BoxDecoration(
            color: TatuColors.bg,
            borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
            border: Border.all(color: TatuColors.contornoClaro),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total(this.valor);

  final double valor;

  /// RN-312: "R$" e centavos menores, no alto ("R$ 445,00").
  @override
  Widget build(BuildContext context) {
    final texto = reais(valor); // "R$ 1.200,00"
    final semMoeda = texto.replaceFirst(RegExp(r'^R\$\s*'), '');
    final virgula = semMoeda.lastIndexOf(',');
    return Semantics(
      label: texto,
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 4, right: 4),
              child: Text('R\$', style: TatuTexto.valorPequeno),
            ),
            Text(semMoeda.substring(0, virgula), style: TatuTexto.valorGrande),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                semMoeda.substring(virgula),
                style: TatuTexto.valorPequeno,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// C18 · Folha "Quanto você quer pagar?". Devolve o total pedido ou null.
Future<double?> pedirOutroValor(
  BuildContext context, {
  required String nome,
  required String artigo,
  required int rodada,
}) => mostrarFolha<double>(
  context,
  builder: (_) => _FolhaPedir(nome: nome, artigo: artigo, rodada: rodada),
);

class _FolhaPedir extends StatefulWidget {
  const _FolhaPedir({
    required this.nome,
    required this.artigo,
    required this.rodada,
  });

  final String nome;
  final String artigo;
  final int rodada;

  @override
  State<_FolhaPedir> createState() => _FolhaPedirState();
}

class _FolhaPedirState extends State<_FolhaPedir> {
  final _campo = TextEditingController();

  @override
  void dispose() {
    _campo.dispose();
    super.dispose();
  }

  double get _valor => (int.tryParse(soDigitos(_campo.text)) ?? 0).toDouble();

  /// RN-254: abaixo do mínimo (R$ 30).
  bool get _abaixo => RegrasDeslocamento.abaixoDoMinimo(_valor);

  @override
  Widget build(BuildContext context) {
    final artigo = widget.artigo.toUpperCase();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            TatuMedidas.margemCadastro,
            10,
            TatuMedidas.margemCadastro,
            TatuMedidas.base,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AlcaFolha(),
              const SizedBox(height: 22),
              const Text(
                'Quanto você quer pagar?',
                style: TatuTexto.tituloFolha,
              ),
              const SizedBox(height: 6),
              Text(
                '$artigo ${widget.nome} pode aceitar ou enviar outro valor.',
                style: TatuTexto.corpo,
              ),
              const SizedBox(height: TatuMedidas.entreItens + 4),
              CampoValorGrande(
                rotulo: 'Total (visita + serviço)',
                controller: _campo,
                onChanged: (_) => setState(() {}),
                erro: _abaixo,
              ),
              // RN-254: também na contraproposta do cliente.
              if (_abaixo) ...[
                const SizedBox(height: TatuMedidas.entreItens),
                AvisoValorMinimo(),
              ],
              const SizedBox(height: TatuMedidas.entreItens + 4),
              Text(
                'Valor ${widget.rodada} de $maxRodadasValor',
                style: TatuTexto.detalhe,
              ),
              const SizedBox(height: TatuMedidas.entreItens),
              FilledButton(
                onPressed: _valor > 0 && !_abaixo
                    ? () => Navigator.of(context).pop(_valor)
                    : null,
                child: Text('Enviar para ${widget.artigo} ${widget.nome}'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "a Marina" → "da Marina"; "o Tiago" → "do Tiago".
String _daDo(String artigoNome) {
  if (artigoNome.startsWith('a ')) return 'da ${artigoNome.substring(2)}';
  if (artigoNome.startsWith('o ')) return 'do ${artigoNome.substring(2)}';
  return 'do profissional';
}

/// Caixa cinza "Sinal · cobrado agora" e "Restante · quando aprovar". No
/// Pix, que cobra tudo de uma vez (RN-224), diz para onde vai cada parte.
class _Sinal extends StatelessWidget {
  const _Sinal({required this.valor});

  final ValorProposta valor;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: TatuColors.fill,
      borderRadius: BorderRadius.circular(TatuMedidas.raioCampo),
    ),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                valor.pix
                    ? 'Sinal · vai na 1ª entrega'
                    : 'Sinal · cobrado agora',
                style: const TextStyle(fontSize: 13),
              ),
            ),
            Text(
              reais(valor.sinal),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                valor.pix
                    ? 'Restante · até aprovar'
                    : 'Restante · quando aprovar',
                style: TatuTexto.nota,
              ),
            ),
            Text(reais(valor.restante), style: TatuTexto.nota),
          ],
        ),
      ],
    ),
  );
}
