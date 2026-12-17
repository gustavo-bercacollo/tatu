import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:tatu_comum/tema/tatu_colors.dart';
import 'package:tatu_comum/tema/tatu_medidas.dart';
import 'package:tatu_comum/tema/tatu_texto.dart';

import '../dados/revisao.dart';
import '../medidas_painel.dart';
import 'comuns.dart';

/// Motivos de recusa (P4). "Outro" pede o texto.
const motivosRecusa = [
  'Rosto não confere com a foto do governo',
  'Documento parece adulterado',
  'Antecedentes (critério combinado com o advogado)',
  'Outro',
];

/// P3: o caso aberto, com fotos, conferências, histórico e decisão.
class CasoPage extends StatefulWidget {
  const CasoPage({
    super.key,
    required this.servidor,
    required this.pessoaId,
    required this.agora,
    required this.voltar,
  });
  final ServidorPainel servidor;
  final String pessoaId;
  final DateTime agora;
  final VoidCallback voltar;

  @override
  State<CasoPage> createState() => _CasoPageState();
}

class _CasoPageState extends State<CasoPage> {
  CasoDetalhe? _caso;
  String? _erro;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final c = await widget.servidor.caso(widget.pessoaId);
      if (mounted) setState(() => _caso = c);
    } catch (_) {
      if (mounted) setState(() => _erro = 'Não deu para abrir o caso.');
    }
  }

  Future<void> _decidir(String decisao, {String? motivo}) async {
    setState(() => _ocupado = true);
    try {
      await widget.servidor.decidir(widget.pessoaId, decisao, motivo: motivo);
      widget.voltar();
    } catch (_) {
      if (mounted) {
        setState(() {
          _ocupado = false;
          _erro = 'Não deu para salvar a decisão. Tente de novo.';
        });
      }
    }
  }

  Future<void> _recusar() async {
    final motivo = await showDialog<String>(
      context: context,
      builder: (_) => DialogoRecusar(nome: _caso!.nome),
    );
    if (motivo != null) await _decidir('recusar', motivo: motivo);
  }

  @override
  Widget build(BuildContext context) {
    final c = _caso;
    return ListView(
      padding: const EdgeInsets.all(MedidasPainel.margemConteudo),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: widget.voltar,
            icon: const Icon(TablerIcons.chevron_left, size: 16),
            label: const Text('Revisão'),
          ),
        ),
        if (_erro != null) ...[
          CaixaErro(_erro!),
          const SizedBox(height: TatuMedidas.entreItens),
        ],
        if (c == null && _erro == null)
          const Center(child: CircularProgressIndicator())
        else if (c != null) ...[
          Wrap(
            spacing: TatuMedidas.entreItens,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(c.nome, style: TatuTexto.tituloGrande),
              EtiquetaMotivo(c.motivo),
            ],
          ),
          Text(
            [
              'Profissional',
              if (c.profissoes.isNotEmpty) c.profissoes.join(', '),
              'CPF ${c.cpf}',
              'entrou ${haQuanto(c.entrou, widget.agora)}',
              venceEm(c.prazo, widget.agora),
            ].join(' · '),
            style: TatuTexto.detalhe,
          ),
          const SizedBox(height: TatuMedidas.entreSecoes),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _provas(c)),
              const SizedBox(width: TatuMedidas.entreSecoes),
              SizedBox(width: MedidasPainel.larguraDecisao, child: _decisao(c)),
            ],
          ),
          const SizedBox(height: TatuMedidas.entreItens),
          Text(
            'Fornecedor de verificação${c.sessao == null ? '' : ' · sessão ${c.sessao}'}',
            style: TatuTexto.legenda,
          ),
        ],
      ],
    );
  }

  Widget _provas(CasoDetalhe c) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: TatuMedidas.entreItens,
        runSpacing: TatuMedidas.entreItens,
        children: [
          _Foto(
            servidor: widget.servidor,
            caminho: c.fotos['selfie'],
            rotulo: 'Selfie',
          ),
          if (c.fotos['frente'] != null)
            _Foto(
              servidor: widget.servidor,
              caminho: c.fotos['frente'],
              rotulo: 'Documento (frente)',
            ),
          if (c.fotos['verso'] != null)
            _Foto(
              servidor: widget.servidor,
              caminho: c.fotos['verso'],
              rotulo: 'Documento (verso)',
            ),
          if (c.fotos['frente'] == null)
            const _Foto(
              servidor: null,
              caminho: null,
              rotulo: 'Foto do governo (CNH/RG)',
            ),
        ],
      ),
      const SizedBox(height: TatuMedidas.entreSecoes),
      Container(
        decoration: BoxDecoration(
          color: TatuColors.bg,
          borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
        ),
        child: Column(
          children: [
            for (final (i, conf) in c.conferencias.indexed) ...[
              if (i > 0) const Divider(height: 1, indent: TatuMedidas.margem),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: TatuMedidas.margem,
                  vertical: TatuMedidas.entreItens,
                ),
                child: Row(
                  children: [
                    Expanded(child: Text(conf.rotulo, style: TatuTexto.corpo)),
                    Text(
                      conf.valor,
                      style: TatuTexto.selo.copyWith(
                        color: switch (conf.bom) {
                          true => TatuColors.onlineTexto,
                          false => TatuColors.dangerTexto,
                          null => TatuColors.warningTexto,
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    ],
  );

  Widget _decisao(CasoDetalhe c) => Container(
    padding: const EdgeInsets.all(TatuMedidas.margem),
    decoration: BoxDecoration(
      color: TatuColors.bg,
      borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Decisão', style: TatuTexto.pergunta),
        Text(
          c.decidido
              ? 'Este caso já foi decidido.'
              : 'O que acontece em cada uma:',
          style: TatuTexto.nota,
        ),
        if (!c.decidido) ...[
          const SizedBox(height: TatuMedidas.entreItens),
          FilledButton(
            onPressed: _ocupado ? null : () => _decidir('aprovar'),
            child: const Text('Aprovar'),
          ),
          _efeito('Libera para receber chamados e avisa: "Cadastro aprovado!"'),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: TatuColors.fill,
              foregroundColor: TatuColors.textPrimary,
            ),
            onPressed: _ocupado ? null : () => _decidir('pedir_selfie'),
            child: const Text('Pedir selfie de novo'),
          ),
          _efeito(
            'Avisa: "A selfie não ficou boa" e libera mais uma tentativa.',
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: TatuColors.dangerSoft,
              foregroundColor: TatuColors.danger,
            ),
            onPressed: _ocupado ? null : _recusar,
            child: const Text('Recusar'),
          ),
          _efeito('Pede o motivo. Avisa: "Não conseguimos verificar".'),
        ],
        const Divider(height: TatuMedidas.entreSecoes),
        Text('Histórico', style: TatuTexto.legenda),
        const SizedBox(height: 4),
        for (final (em, texto) in c.historico)
          Text(
            '${_hora(em)} · $texto',
            style: TatuTexto.legenda.copyWith(color: TatuColors.textPrimary),
          ),
      ],
    ),
  );

  Widget _efeito(String t) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: TatuMedidas.entreItens + 4),
    child: Text(t, style: TatuTexto.legenda),
  );
}

String _hora(DateTime t) =>
    '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')} '
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// Foto pelo link temporário; sem foto, a moldura cinza do desenho.
class _Foto extends StatelessWidget {
  const _Foto({
    required this.servidor,
    required this.caminho,
    required this.rotulo,
  });
  final ServidorPainel? servidor;
  final String? caminho;
  final String rotulo;

  @override
  Widget build(BuildContext context) {
    final vazio = Container(
      color: TatuColors.circle,
      alignment: Alignment.center,
      child: const Icon(TablerIcons.user, size: 72, color: TatuColors.chevron),
    );
    return SizedBox(
      width: MedidasPainel.alturaFoto * 0.75,
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
            child: SizedBox(
              height: MedidasPainel.alturaFoto,
              width: double.infinity,
              child: caminho == null || servidor == null
                  ? vazio
                  : FutureBuilder<String>(
                      future: servidor!.linkFoto(caminho!),
                      builder: (_, s) => s.hasData
                          ? Image.network(
                              s.data!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => vazio,
                            )
                          : vazio,
                    ),
            ),
          ),
          const SizedBox(height: TatuMedidas.tituloSecao),
          Text(rotulo, style: TatuTexto.selo),
        ],
      ),
    );
  }
}

/// P4: recusar com motivo (obrigatório; "Outro" pede o texto).
class DialogoRecusar extends StatefulWidget {
  const DialogoRecusar({
    super.key,
    required this.nome,
    this.titulo,
    this.motivos = motivosRecusa,
    this.oQueVe = 'O profissional vê:\n"Não conseguimos verificar" · pode falar com a equipe.',
    this.botao = 'Recusar',
  });
  final String nome;

  /// #181: o mesmo diálogo para "Registro não encontrado".
  final String? titulo;
  final List<String> motivos;
  final String oQueVe;
  final String botao;

  @override
  State<DialogoRecusar> createState() => _DialogoRecusarState();
}

class _DialogoRecusarState extends State<DialogoRecusar> {
  String? _escolha;
  final _outro = TextEditingController();

  String? get _motivo => _escolha == 'Outro'
      ? (_outro.text.trim().isEmpty ? null : _outro.text.trim())
      : _escolha;

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: TatuColors.bg,
    title: Text(
      widget.titulo ?? 'Recusar ${widget.nome}?',
      style: TatuTexto.tituloFolha,
    ),
    content: SizedBox(
      width: MedidasPainel.larguraDialogo,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Escolha o motivo. Fica registrado com seu nome e a hora.',
            style: TatuTexto.nota,
          ),
          const SizedBox(height: TatuMedidas.entreItens),
          RadioGroup<String>(
            groupValue: _escolha,
            onChanged: (v) => setState(() => _escolha = v),
            child: Column(
              children: [
                for (final m in widget.motivos)
                  RadioListTile<String>(
                    value: m,
                    title: Text(m, style: TatuTexto.corpo),
                  ),
              ],
            ),
          ),
          if (_escolha == 'Outro')
            TextField(
              key: const Key('outro'),
              controller: _outro,
              decoration: const InputDecoration(hintText: 'Qual o motivo?'),
              onChanged: (_) => setState(() {}),
            ),
          const SizedBox(height: TatuMedidas.entreItens),
          Container(
            padding: const EdgeInsets.all(TatuMedidas.entreItens),
            decoration: BoxDecoration(
              color: TatuColors.surfaceGrouped,
              borderRadius: BorderRadius.circular(TatuMedidas.raioCaixa),
            ),
            child: Text(widget.oQueVe, style: TatuTexto.legenda),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        style: FilledButton.styleFrom(backgroundColor: TatuColors.danger),
        onPressed: _motivo == null
            ? null
            : () => Navigator.pop(context, _motivo),
        child: Text(widget.botao),
      ),
    ],
  );
}
