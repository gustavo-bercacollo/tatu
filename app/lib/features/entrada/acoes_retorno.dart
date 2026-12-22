import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import '../../data/anexos.dart';
import '../../data/arquivos_servidor.dart';
import '../../data/limites.dart';
import '../../data/login.dart';
import '../../data/meus_retornos.dart';
import '../../data/pagamento.dart' show PagamentoTeste;
import '../../data/pedidos.dart';
import '../../data/retorno.dart' show FotoProva, OpcaoHorario;
import '../../data/retorno_v98.dart';
import '../../shared/salvar_ou_avisar.dart';
import '../../shared/widgets/campo_texto_longo.dart';
import '../../shared/widgets/folha.dart';
import '../../shared/widgets/grupo_cartao.dart';
import '../../shared/widgets/popup_horario.dart';
import '../../shared/widgets/retorno.dart' show MiniaturaProva;
import '../cliente/chamar/chamar.dart';
import 'camera_prova_page.dart';

/// O que cada botão do retorno faz (RN-362 a RN-366), igual no card e na
/// página, para cliente e profissional: abre o pop-up quando precisa e
/// manda a ação ao servidor.
Future<void> agirNoRetorno(
  BuildContext context,
  Retorno r,
  AcaoRetorno acao,
) async {
  switch (acao) {
    case AcaoRetorno.marcarHorario:
    case AcaoRetorno.escolherHorario:
    case AcaoRetorno.mudarHorario:
    case AcaoRetorno.naoPossoOuNaoConcordo:
    case AcaoRetorno.servicoCerto:
    case AcaoRetorno.voltarOutroDia:
      final resposta = await mostrarFolha<_Resposta>(
        context,
        builder: (_) => _FolhaDoRetorno(retorno: r, acao: acao),
      );
      if (resposta == null || !context.mounted) return;
      return _mandar(context, r, resposta);
    case AcaoRetorno.devolver:
      return _mandar(context, r, const _Resposta('devolver'));
    case AcaoRetorno.estouACaminho:
      return _mandar(context, r, const _Resposta('a_caminho'));
    case AcaoRetorno.cheguei:
      // RN-38: só perto do endereço; sem resposta do GPS, libera (senão o
      // retorno trava).
      final metros = meusRetornos.metrosDe(r);
      if (metros != null &&
          metros > Limites.raioEsperaMetros &&
          !PagamentoTeste.ligado) {
        return avisarErro(
          context,
          '“Cheguei” libera quando você estiver perto.',
        );
      }
      return _mandar(context, r, const _Resposta('cheguei'));
    case AcaoRetorno.ninguemAtende:
      return _mandar(context, r, const _Resposta('ninguem_atende'));
    case AcaoRetorno.terminei:
      final p = PessoaRetorno(r.outroNome, r.outroGenero);
      final foto = await tirarFotoProva(
        context,
        titulo: 'Foto do serviço pronto',
        aviso: 'Obrigatória para concluir',
        texto: 'Ela protege você se ${p.aoMeio} reclamar depois.',
      );
      if (foto == null || !context.mounted) return;
      return _mandar(context, r, _Resposta('terminei', fotos: [foto]));
    case AcaoRetorno.mandarFoto:
      final foto = await tirarFotoProva(context);
      if (foto == null || !context.mounted) return;
      return _mandar(context, r, _Resposta('foto_agora', fotos: [foto]));
    case AcaoRetorno.ficou:
      return _mandar(context, r, const _Resposta('ficou'));
    case AcaoRetorno.aindaNao:
      return _mandar(context, r, const _Resposta('ainda_nao'));
    case AcaoRetorno.vouEsperar:
      return _mandar(context, r, const _Resposta('vou_esperar'));
    case AcaoRetorno.queroDinheiro:
      return _mandar(context, r, const _Resposta('quero_dinheiro'));
    case AcaoRetorno.cancelar:
      return _mandar(context, r, const _Resposta('cancelar'));
    case AcaoRetorno.pedirRevisao:
      return _mandar(context, r, const _Resposta('pedir_revisao'));
    case AcaoRetorno.chamarOutro:
      return _chamarOutro(context, r);
  }
}

/// RN-39: os 4 números que o cliente mostrou.
Future<void> digitarCodigoRetorno(
  BuildContext context,
  Retorno r,
  String codigo,
) => _mandar(context, r, _Resposta('codigo', codigo: codigo));

@immutable
class _Resposta {
  const _Resposta(
    this.acao, {
    this.horarios,
    this.quando,
    this.texto,
    this.codigo,
    this.fotos,
  });

  final String acao;
  final List<OpcaoHorario>? horarios;
  final DateTime? quando;
  final String? texto;
  final String? codigo;
  final List<FotoProva>? fotos;
}

Future<void> _mandar(BuildContext context, Retorno r, _Resposta p) async {
  final barra = ScaffoldMessenger.of(context);
  final erro = await meusRetornos.agir(
    r,
    p.acao,
    horarios: p.horarios,
    quando: p.quando,
    texto: p.texto,
    codigo: p.codigo,
    fotos: p.fotos,
  );
  if (erro != null) return _avisar(barra, erro);
  _oferecerDesfazer(barra, r.pedidoId);
}

void _avisar(ScaffoldMessengerState barra, String texto) {
  if (!barra.mounted) return;
  barra
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto)));
}

/// RN-366: "Desfazer" por 5 segundos. Quem diz até quando é o servidor.
void _oferecerDesfazer(ScaffoldMessengerState barra, String pedido) {
  final r = meusRetornos.doPedido(pedido);
  final ate = r?.desfazerAte;
  if (r == null || ate == null || !barra.mounted) return;
  final agora = meusRetornos.agora;
  final falta = ate.difference(agora);
  if (falta <= Duration.zero) return;
  barra
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(frasesDoRetorno(r, agora).titulo),
        duration: falta,
        action: SnackBarAction(
          label: 'Desfazer',
          onPressed: () async {
            final erro = await meusRetornos.agir(r, 'desfazer');
            if (erro != null) _avisar(barra, erro);
          },
        ),
      ),
    );
}

/// RN-366: "Chamar outro [profissão]": pedido novo já com a descrição, as
/// fotos e o endereço.
Future<void> _chamarOutro(BuildContext context, Retorno r) async {
  final anexos = <AnexoPedido>[];
  for (final (nome, caminho) in r.anexosServico) {
    try {
      final bytes = await arquivos?.baixar('pedidos', caminho);
      if (bytes != null) anexos.add(AnexoPedido(nome, imagem: bytes));
    } on ErroLogin {
      // Segue sem esta foto.
    }
  }
  if (!context.mounted) return;
  final endereco = pedidos.concluidos
      .where((p) => p.idServidor == r.pedidoId)
      .firstOrNull
      ?.endereco;
  await chamarProfissional(
    context,
    r.profissao,
    endereco: endereco == null || endereco.isEmpty ? null : endereco,
    descricao: r.descricaoServico,
    anexos: anexos,
  );
}

enum _Passo { escolher, caso, marcar, certo }

/// O pop-up do retorno: um só, que troca de conteúdo no lugar (RN-213,
/// RN-263, RN-264, RN-267). Fecha com a [_Resposta] para o servidor.
class _FolhaDoRetorno extends StatefulWidget {
  const _FolhaDoRetorno({required this.retorno, required this.acao});

  final Retorno retorno;
  final AcaoRetorno acao;

  @override
  State<_FolhaDoRetorno> createState() => _FolhaDoRetornoState();
}

class _FolhaDoRetornoState extends State<_FolhaDoRetorno> {
  final _agora = meusRetornos.agora;
  late final _t = TextosPopup(widget.retorno, _agora);
  late _Passo _passo = _primeiro();

  Retorno get _r => widget.retorno;

  /// O outro lado pediu para mudar um horário já marcado (RN-214).
  bool get _mudando => _r.pediramParaMudar;

  List<OpcaoHorario> get _oferecidos => _mudando
      ? _r.mudanca!.horarios
      : _r.souCliente
      ? _r.horariosProfissional
      : _r.horarios;

  _Passo _primeiro() {
    switch (widget.acao) {
      case AcaoRetorno.naoPossoOuNaoConcordo:
        return _Passo.caso;
      case AcaoRetorno.servicoCerto:
        return _Passo.certo;
      case AcaoRetorno.mudarHorario:
      case AcaoRetorno.voltarOutroDia:
        return _Passo.marcar;
      default:
        // Todos os horários do cliente já passaram: o profissional marca os
        // dele.
        final livre = _oferecidos.any((o) => horasLivres(o, _agora).isNotEmpty);
        return livre || _r.souCliente ? _Passo.escolher : _Passo.marcar;
    }
  }

  void _pronto(_Resposta r) => Navigator.of(context).pop(r);
  void _ir(_Passo p) => setState(() => _passo = p);

  @override
  Widget build(BuildContext context) => switch (_passo) {
    _Passo.escolher => _escolher(),
    _Passo.caso => _QualCaso(
      textos: _t,
      onHorario: () => _ir(_Passo.marcar),
      onDevolver: () => _pronto(const _Resposta('devolver')),
      onCerto: () => _ir(_Passo.certo),
    ),
    _Passo.marcar => _marcar(),
    _Passo.certo => _TudoCerto(
      textos: _t,
      onEnviar: (texto, fotos) =>
          _pronto(_Resposta('servico_certo', texto: texto, fotos: fotos)),
    ),
  };

  Widget _escolher() {
    final cliente = _r.souCliente;
    return FolhaEscolherHorario(
      titulo: cliente ? 'Qual fica melhor?' : 'Quando você volta?',
      detalhe: _mudando ? _t.pediuParaMudar : _t.podeNestes,
      agora: _agora,
      oferecidos: _oferecidos,
      verbo: cliente ? 'Fica' : 'Volto',
      onEscolher: (d) =>
          _pronto(_Resposta(_mudando ? 'mudar' : 'marcar', quando: d)),
      link: switch ((cliente, _mudando)) {
        (true, true) => _t.manter,
        (true, false) => 'Nenhum serve, quero meu dinheiro',
        (false, true) => 'Nenhum serve',
        (false, false) => 'Não posso ou não concordo',
      },
      onLink: switch ((cliente, _mudando)) {
        (true, true) => () => _pronto(const _Resposta('manter')),
        (true, false) => () => _pronto(const _Resposta('nenhum_serve')),
        (false, true) => () => _ir(_Passo.marcar),
        (false, false) => () => _ir(_Passo.caso),
      },
    );
  }

  Widget _marcar() {
    if (widget.acao == AcaoRetorno.mudarHorario) {
      return FolhaMarcarHorarios(
        titulo: 'Quando fica melhor?',
        detalhe: _t.ateResponder,
        botao: 'Pedir para mudar',
        agora: _agora,
        onPronto: (l) => _pronto(_Resposta('pedir_mudar', horarios: l)),
        link: _r.souCliente ? null : _t.prefiroDevolver,
        onLink: () => _pronto(const _Resposta('devolver')),
      );
    }
    final outroDia = widget.acao == AcaoRetorno.voltarOutroDia;
    return FolhaMarcarHorarios(
      titulo: 'Quando você pode?',
      detalhe: _t.marqueQuantos,
      botao: _t.enviar,
      agora: _agora,
      // Mudança: se nenhum servir, vale o horário de antes.
      nota: _mudando ? _t.ateResponder : _t.seNenhum,
      onPronto: (l) => _pronto(
        _Resposta(
          outroDia
              ? 'voltar_outro_dia'
              : _mudando
              ? 'mudar_outros'
              : 'mandar_horarios',
          horarios: l,
        ),
      ),
    );
  }
}

/// RN-263: "Qual é o caso?".
class _QualCaso extends StatelessWidget {
  const _QualCaso({
    required this.textos,
    required this.onHorario,
    required this.onDevolver,
    required this.onCerto,
  });

  final TextosPopup textos;
  final VoidCallback onHorario;
  final VoidCallback onDevolver;
  final VoidCallback onCerto;

  @override
  Widget build(BuildContext context) => _MoldeFolha(
    titulo: 'Qual é o caso?',
    children: [
      for (final (i, (icone, titulo, detalhe, onTap)) in [
        (
          TablerIcons.clock,
          'Nenhum horário serve',
          'Diga quando você pode',
          onHorario,
        ),
        (TablerIcons.wallet, 'Prefiro devolver', textos.oQueVolta, onDevolver),
        (
          TablerIcons.shield_check,
          'O serviço está certo',
          'Explique e o Tatu decide',
          onCerto,
        ),
      ].indexed) ...[
        if (i > 0) const SizedBox(height: 8),
        CartaoAcao(
          icone: IconeCirculo(icone, fundo: TatuColors.bg),
          titulo: titulo,
          detalhe: detalhe,
          fundo: TatuColors.surfaceGrouped,
          onTap: onTap,
        ),
      ],
      const SizedBox(height: TatuMedidas.entreSecoes),
    ],
  );
}

/// RN-267: "Por que está tudo certo?".
class _TudoCerto extends StatefulWidget {
  const _TudoCerto({required this.textos, required this.onEnviar});

  final TextosPopup textos;
  final void Function(String texto, List<FotoProva> fotos) onEnviar;

  @override
  State<_TudoCerto> createState() => _TudoCertoState();
}

class _TudoCertoState extends State<_TudoCerto> {
  static const _maximoFotos = 3;

  final _texto = TextEditingController();
  final _fotos = <FotoProva>[];

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  Future<void> _camera() async {
    final f = await tirarFotoProva(context);
    if (f != null && mounted) setState(() => _fotos.add(f));
  }

  @override
  Widget build(BuildContext context) {
    final texto = _texto.text.trim();
    return _MoldeFolha(
      titulo: 'Por que está tudo certo?',
      detalhe: 'Uma pessoa do Tatu vai ler e ver as fotos.',
      children: [
        CampoTextoLongo(
          controller: _texto,
          hint: widget.textos.exemploCerto,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: TatuMedidas.entreItens),
        if (_fotos.isNotEmpty) ...[
          Wrap(
            spacing: TatuMedidas.entreItens,
            children: [for (final f in _fotos) MiniaturaProva(foto: f)],
          ),
          const SizedBox(height: TatuMedidas.entreItens),
        ],
        if (_fotos.length < _maximoFotos)
          CartaoAcao(
            icone: const Icon(TablerIcons.camera, size: 24),
            seta: false,
            titulo: 'Tem foto do serviço?',
            detalhe: 'Se tiver como, tire uma agora.',
            fundo: TatuColors.surfaceGrouped,
            onTap: _camera,
          ),
        const SizedBox(height: TatuMedidas.entreItens),
        Text(
          widget.textos.seAcharmos,
          textAlign: TextAlign.center,
          style: TatuTexto.apoioMenor.copyWith(color: TatuColors.warningTexto),
        ),
        const SizedBox(height: TatuMedidas.entreItens),
        FilledButton(
          onPressed: texto.isEmpty
              ? null
              : () => widget.onEnviar(texto, _fotos),
          child: const Text('Enviar para o Tatu'),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _MoldeFolha extends StatelessWidget {
  const _MoldeFolha({
    required this.titulo,
    required this.children,
    this.detalhe,
  });

  final String titulo;
  final String? detalhe;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        TatuMedidas.margem,
        8,
        TatuMedidas.margem,
        // O teclado não cobre o botão.
        8 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AlcaFolha(),
            const SizedBox(height: 14),
            Semantics(
              header: true,
              child: Text(titulo, style: TatuTexto.tituloFolha),
            ),
            if (detalhe != null) ...[
              const SizedBox(height: 4),
              Text(detalhe!, style: TatuTexto.apoio),
            ],
            const SizedBox(height: TatuMedidas.entreItens + 4),
            ...children,
          ],
        ),
      ),
    ),
  );
}
