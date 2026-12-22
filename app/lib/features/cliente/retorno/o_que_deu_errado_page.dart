import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/conversas.dart';
import '../../../data/login.dart' show ErroLogin;
import '../../../data/meus_retornos.dart';
import '../../../data/pedidos.dart';
import '../../../data/plano_fixo.dart' show diaMes;
import '../../../data/retorno.dart'
    show FotoProva, OpcaoHorario, RegrasRetorno, motivosAlgoErrado;
import '../../../data/retorno_v98.dart';
import '../../../shared/campo_texto.dart';
import '../../../shared/formatadores.dart';
import '../../../shared/salvar_ou_avisar.dart';
import '../../../shared/widgets/abas_cliente.dart' show AbaCliente;
import '../../../shared/widgets/back_circle_button.dart';
import '../../../shared/widgets/folha.dart';
import '../../../shared/widgets/grupo_cartao.dart';
import '../../../shared/widgets/opcao_selecionavel.dart';
import '../../../shared/widgets/popup_horario.dart';
import '../../entrada/camera_prova_page.dart';
import '../../entrada/retorno_ligado.dart' show abrirRetorno;
import '../abas.dart';

/// RN-262/RN-366: "O que deu errado?", uma tela só: motivo, fotos pela
/// câmera, texto opcional e os horários (ou o dinheiro de volta). Vale nas
/// primeiras 24 horas e durante todo o prazo de retorno.
class OQueDeuErradoPage extends StatefulWidget {
  const OQueDeuErradoPage({
    super.key,
    required this.pedido,
    required this.nome,
    required this.genero,
    required this.valor,
    this.andamento,
  });

  /// Serviço já concluído.
  OQueDeuErradoPage.concluido(PedidoConcluido p, {Key? key})
    : this(
        key: key,
        pedido: p.idServidor,
        nome: p.profissional,
        genero: p.feminino ? 'mulher' : 'homem',
        valor: p.servicoParaDevolver,
      );

  /// Serviço esperando a confirmação do cliente (RN-31, RN-172).
  OQueDeuErradoPage.andamento(PedidoAndamento p, {Key? key})
    : this(
        key: key,
        pedido: conversas.numeroDoPedido(p),
        nome: p.profissional,
        genero: p.feminino ? 'mulher' : 'homem',
        valor: lerReais(p.valor) - p.visita,
        andamento: p,
      );

  /// O número do pedido no servidor.
  final String? pedido;
  final String nome;
  final String genero;
  final double valor;
  final PedidoAndamento? andamento;

  @override
  State<OQueDeuErradoPage> createState() => _OQueDeuErradoPageState();
}

class _OQueDeuErradoPageState extends State<OQueDeuErradoPage> {
  static const _maximoFotos = 10;
  static const _cobrouDiferente = 'Cobrou diferente do combinado';

  String _motivo = motivosAlgoErrado.first;
  bool _dinheiro = false;
  bool _enviando = false;
  final _fotos = <FotoProva>[];
  final _texto = TextEditingController();
  List<OpcaoHorario> _horarios = const [];

  late final _p = PessoaRetorno(widget.nome, widget.genero);

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  Future<void> _camera() async {
    final f = await tirarFotoProva(context);
    if (f != null && mounted) setState(() => _fotos.add(f));
  }

  Future<void> _escolherHorarios() async {
    final l = await mostrarFolha<List<OpcaoHorario>>(
      context,
      builder: (context) => FolhaMarcarHorarios(
        titulo: 'Quando dá para você?',
        detalhe: 'Marque quantos quiser. ${_p.oNome} escolhe um.',
        botao: 'Pronto',
        agora: meusRetornos.agora,
        inicial: _horarios,
        onPronto: (l) => Navigator.of(context).pop(l),
      ),
    );
    if (l != null && mounted) setState(() => _horarios = l);
  }

  Future<void> _enviar() async {
    final pedido = widget.pedido;
    if (pedido == null) {
      return avisarErro(context, 'Não deu para salvar. Tente de novo.');
    }
    setState(() => _enviando = true);
    try {
      await meusRetornos.pedir(
        pedido: pedido,
        motivo: _motivo,
        descricao: _texto.text.trim(),
        fotos: _fotos,
        horarios: _horarios,
        dinheiro: _dinheiro,
      );
    } on ErroLogin catch (e) {
      if (!mounted) return;
      setState(() => _enviando = false);
      return avisarErro(context, e.mensagem);
    }
    // RN-172: a confirmação pendente sai da Home e da Atividade.
    if (widget.andamento case final p?) pedidos.foiParaRetorno(p);
    if (mounted) irParaAba(context, AbaCliente.atividade);
  }

  @override
  Widget build(BuildContext context) {
    final agora = meusRetornos.agora;
    final pode = !_enviando && (_dinheiro || _horarios.isNotEmpty);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: TatuMedidas.larguraMax),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                TatuMedidas.margem,
                TatuMedidas.entreItens,
                TatuMedidas.margem,
                TatuMedidas.entreItens,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: BackCircleButton(),
                  ),
                  const SizedBox(height: TatuMedidas.entreItens),
                  Expanded(
                    child: ListView(
                      children: [
                        const Text(
                          'O que deu errado?',
                          style: TatuTexto.tituloPagina,
                        ),
                        const SizedBox(height: TatuMedidas.entreItens),
                        _motivos(),
                        const SizedBox(height: 14),
                        _fotosETexto(),
                        const SizedBox(height: TatuMedidas.entreSecoes),
                        if (_dinheiro)
                          ..._querDinheiro(agora)
                        else ...[
                          const Text(
                            'Quando dá para você?',
                            style: TatuTexto.frase,
                          ),
                          const SizedBox(height: TatuMedidas.entreItens),
                          _linhaHorarios(agora),
                        ],
                        const SizedBox(height: TatuMedidas.entreSecoes),
                      ],
                    ),
                  ),
                  FilledButton(
                    onPressed: pode ? _enviar : null,
                    child: Text(
                      _dinheiro ? 'Pedir dinheiro de volta' : 'Pedir retorno',
                    ),
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: _enviando
                        ? null
                        : () => setState(() => _dinheiro = !_dinheiro),
                    style: TextButton.styleFrom(
                      foregroundColor: TatuColors.textoApoio,
                      minimumSize: const Size.fromHeight(
                        TatuMedidas.alturaCelula,
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    child: Text(
                      _dinheiro
                          ? 'Prefiro que ${_p.ela} volte e arrume'
                          : 'Prefiro meu dinheiro de volta',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _motivos() => Material(
    color: TatuColors.surfaceGrouped,
    borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (final (i, motivo) in motivosAlgoErrado.indexed) ...[
          if (i > 0) const Divider(height: 0.5, indent: 48),
          Semantics(
            button: true,
            selected: motivo == _motivo,
            child: InkWell(
              onTap: () => setState(() {
                _motivo = motivo;
                // RN-262: cobrança errada já abre no dinheiro de volta.
                _dinheiro = motivo == _cobrouDiferente;
              }),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    BolinhaEscolha(selecionado: motivo == _motivo),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        motivo,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: motivo == _motivo
                              ? FontWeight.w500
                              : FontWeight.w400,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );

  /// As fotos, a câmera e o texto na mesma linha; com mais fotos, elas
  /// rolam para o lado e o texto desce.
  Widget _fotosETexto() {
    const lado = TatuMedidas.fotoPedidoRetorno;
    final borda = BorderRadius.circular(TatuMedidas.raioCaixa);
    final quadrados = [
      for (final f in _fotos)
        Semantics(
          image: true,
          label: 'Foto do problema',
          child: ClipRRect(
            borderRadius: borda,
            child: SizedBox.square(
              dimension: lado,
              child: f.imagem == null
                  ? const ColoredBox(
                      color: TatuColors.circle,
                      child: Icon(
                        TablerIcons.photo,
                        size: 22,
                        color: TatuColors.textSecondary,
                      ),
                    )
                  : Image.memory(f.imagem!, fit: BoxFit.cover),
            ),
          ),
        ),
      if (_fotos.length < _maximoFotos)
        Semantics(
          button: true,
          label: 'Tirar foto',
          child: Material(
            color: TatuColors.bg,
            shape: RoundedRectangleBorder(
              borderRadius: borda,
              side: const BorderSide(color: TatuColors.chevron, width: 1.5),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _camera,
              child: const SizedBox.square(
                dimension: lado,
                child: Icon(
                  TablerIcons.camera,
                  size: 24,
                  color: TatuColors.textoApoio,
                ),
              ),
            ),
          ),
        ),
    ];
    final texto = Container(
      constraints: const BoxConstraints(minHeight: lado),
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: TatuColors.surfaceGrouped,
        borderRadius: borda,
      ),
      child: TextField(
        controller: _texto,
        // RN-354: texto livre, com corretor.
        spellCheckConfiguration: CampoTexto.livre.correcao,
        autocorrect: CampoTexto.livre.autocorrige,
        enableSuggestions: CampoTexto.livre.sugestoes,
        textCapitalization: TextCapitalization.sentences,
        maxLength: 1000,
        minLines: 1,
        maxLines: 4,
        style: const TextStyle(fontSize: 15, height: 20 / 15),
        decoration: const InputDecoration(
          hintText: 'Conte o que aconteceu (opcional)',
          hintStyle: TextStyle(color: TatuColors.textoApoio),
          hintMaxLines: 2,
          counterText: '',
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          filled: false,
          isCollapsed: true,
        ),
      ),
    );
    if (quadrados.length <= 2) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          ...quadrados,
          Expanded(child: texto),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(spacing: 8, children: quadrados),
        ),
        const SizedBox(height: 8),
        texto,
      ],
    );
  }

  Widget _linhaHorarios(DateTime agora) {
    final (titulo, detalhe) = resumoHorarios(_horarios, agora);
    return CartaoAcao(
      icone: const IconeCirculo(TablerIcons.calendar, fundo: TatuColors.bg),
      titulo: titulo,
      detalhe: detalhe.isEmpty ? null : detalhe,
      fundo: TatuColors.surfaceGrouped,
      onTap: _escolherHorarios,
    );
  }

  List<Widget> _querDinheiro(DateTime agora) => [
    Text(
      'Você quer os ${reaisInteiros(widget.valor)} de volta',
      style: TatuTexto.frase,
    ),
    const SizedBox(height: 6),
    Text(
      '${_p.oNome} responde até '
      '${ateQuando(agora.add(const Duration(hours: 48)), agora)}. '
      'Se ${_p.ela} não concordar, uma pessoa do Tatu decide.',
      style: TatuTexto.apoio,
    ),
  ];
}

/// RN-323: o card do "Algo errado" em Pedido concluído. Primeiras 24
/// horas, verde; depois, até o fim do prazo, branco; com retorno, abre a
/// página dele.
class CartaoAlgoErrado extends StatelessWidget {
  const CartaoAlgoErrado({super.key, required this.pedido});

  final PedidoConcluido pedido;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: meusRetornos,
    builder: (context, _) {
      final p = pedido;
      final concluido = p.concluidoEm;
      if (p.cancelado || concluido == null) return const SizedBox.shrink();
      final agora = meusRetornos.agora;
      void pedir() => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => OQueDeuErradoPage.concluido(p)),
      );
      final Widget cartao;
      if (meusRetornos.doPedido(p.idServidor) case final r?) {
        cartao = CartaoAvisoLinha(
          icone: TablerIcons.refresh,
          titulo: r.estado.terminou
              ? retornoAcabouEm(r)
              : 'Retorno em andamento',
          onTap: () => abrirRetorno(context, r.pedidoId),
        );
      } else if (RegrasRetorno.protegidoAgora(concluido, agora)) {
        final ate = concluido.add(RegrasRetorno.protegido);
        cartao = CartaoAvisoLinha(
          verde: true,
          icone: TablerIcons.shield_check,
          titulo: 'Pagamento protegido por 24h',
          detalhe: 'Algo errado? Avise até ${ateQuando(ate, agora)}.',
          onTap: pedir,
        );
      } else if (agora.isBefore(p.retornoAte!)) {
        cartao = CartaoAvisoLinha(
          icone: TablerIcons.refresh,
          titulo: 'Algo deu errado?',
          detalhe: 'Peça um retorno sem custo até ${diaMes(p.retornoAte!)}.',
          onTap: pedir,
        );
      } else {
        // RN-183: depois do prazo, vício oculto vai pela Ajuda.
        return const SizedBox.shrink();
      }
      return Padding(
        padding: const EdgeInsets.only(top: TatuMedidas.entreItens),
        child: cartao,
      );
    },
  );
}
