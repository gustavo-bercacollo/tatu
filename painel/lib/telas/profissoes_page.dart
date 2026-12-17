import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:tatu_comum/tema/tatu_colors.dart';
import 'package:tatu_comum/tema/tatu_medidas.dart';
import 'package:tatu_comum/tema/tatu_texto.dart';

import '../dados/revisao.dart';
import '../medidas_painel.dart';
import 'caso_page.dart';
import 'comuns.dart';
import 'registros_page.dart' show abrirConsulta;

/// #233 (RN-162): profissões que os profissionais sugerem ("Não achei a
/// minha"). Aprovar abre a issue para pôr no catálogo; recusar exige
/// motivo, que o profissional vê. As iguais são decididas juntas.
class ProfissoesPage extends StatefulWidget {
  const ProfissoesPage({
    super.key,
    required this.servidor,
    required this.nome,
    required this.sair,
    this.irPara,
    this.agora,
  });
  final ServidorPainel servidor;
  final String nome;
  final VoidCallback sair;
  final ValueChanged<String>? irPara;
  final DateTime Function()? agora;

  @override
  State<ProfissoesPage> createState() => _ProfissoesPageState();
}

class _ProfissoesPageState extends State<ProfissoesPage> {
  String _aba = 'esperando';
  List<SugestaoProfissaoPainel>? _linhas;
  int _esperando = 0;
  String? _erro;
  String? _ocupado;
  Timer? _relogio;

  DateTime get _agora => (widget.agora ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _carregar();
    _relogio = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_ocupado == null) _carregar();
    });
  }

  @override
  void dispose() {
    _relogio?.cancel();
    super.dispose();
  }

  Future<void> _carregar() async {
    try {
      final l = await widget.servidor.filaProfissoes(_aba);
      final e = _aba == 'esperando'
          ? l
          : await widget.servidor.filaProfissoes('esperando');
      if (mounted) {
        setState(() {
          _linhas = _juntar(l);
          _esperando = _juntar(e).length;
          _erro = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _erro = 'Não deu para carregar. Tente de novo.');
      }
    }
  }

  /// Uma linha por nome (o servidor decide as iguais juntas).
  List<SugestaoProfissaoPainel> _juntar(List<SugestaoProfissaoPainel> l) {
    final vistos = <String>{};
    return [
      for (final s in l)
        if (vistos.add(s.nome.toLowerCase())) s,
    ];
  }

  Future<void> _decidir(SugestaoProfissaoPainel s, String decisao) async {
    String? motivo;
    if (decisao == 'recusada') {
      motivo = await showDialog<String>(
        context: context,
        builder: (_) => DialogoRecusar(
          nome: s.nome,
          titulo: 'Recusar "${s.nome}"?',
          motivos: motivosProfissao,
          oQueVe:
              'O profissional vê "Não entrou" e o motivo em Suas profissões, '
              'e recebe um aviso.',
          botao: 'Recusar',
        ),
      );
      if (motivo == null) return;
    }
    setState(() => _ocupado = s.id);
    try {
      await widget.servidor.decidirProfissao(s.id, decisao, motivo: motivo);
      if (decisao == 'aprovada') {
        await abrirConsulta(linkIssueProfissao(s.nome));
      }
      await _carregar();
    } catch (_) {
      if (mounted) {
        setState(() => _erro = 'Não deu para salvar a decisão. Tente de novo.');
      }
    }
    if (mounted) setState(() => _ocupado = null);
  }

  @override
  Widget build(BuildContext context) => MolduraPainel(
    nome: widget.nome,
    sair: widget.sair,
    esperando: 0,
    secao: 'profissoes',
    profissoes: _esperando,
    irPara: widget.irPara,
    filho: ListView(
      padding: const EdgeInsets.all(MedidasPainel.margemConteudo),
      children: [
        Text('Profissões', style: TatuTexto.tituloGrande),
        const SizedBox(height: 4),
        Text(
          'Sugeridas em "Não achei a minha". Aprovar abre a tarefa para pôr no '
          'catálogo (entra na próxima versão do app). Prazo: 2 dias úteis.',
          style: TatuTexto.detalhe,
        ),
        const SizedBox(height: TatuMedidas.entreSecoes),
        Align(
          alignment: Alignment.centerLeft,
          child: SegmentedButton<String>(
            segments: [
              ButtonSegment(
                value: 'esperando',
                label: Text('Esperando · $_esperando'),
              ),
              const ButtonSegment(value: 'decididas', label: Text('Decididas')),
            ],
            selected: {_aba},
            showSelectedIcon: false,
            onSelectionChanged: (s) {
              setState(() {
                _aba = s.first;
                _linhas = null;
              });
              _carregar();
            },
          ),
        ),
        const SizedBox(height: TatuMedidas.entreSecoes),
        if (_erro != null) ...[
          CaixaErro(_erro!),
          const SizedBox(height: TatuMedidas.entreItens),
        ],
        if (_linhas == null && _erro == null)
          const Center(child: CircularProgressIndicator())
        else if (_linhas != null)
          Container(
            decoration: BoxDecoration(
              color: TatuColors.bg,
              borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
            ),
            child: Column(
              children: [
                if (_linhas!.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(TatuMedidas.entreSecoes),
                    child: Text(
                      _aba == 'esperando'
                          ? 'Nenhuma profissão esperando.'
                          : 'Nada decidido nos últimos 30 dias.',
                      style: TatuTexto.detalhe,
                    ),
                  ),
                for (final (i, s) in _linhas!.indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  _linha(s),
                ],
              ],
            ),
          ),
      ],
    ),
  );

  Widget _linha(SugestaoProfissaoPainel s) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: TatuMedidas.margem,
      vertical: TatuMedidas.entreItens + 2,
    ),
    child: Row(
      children: [
        Expanded(
          flex: 4,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(s.nome, style: TatuTexto.selo),
              Text(
                s.pedidos > 1
                    ? '${s.pedidos} profissionais pediram'
                    : 'Pedida por ${s.quem}',
                style: TatuTexto.legenda,
              ),
            ],
          ),
        ),
        Expanded(
          flex: 2,
          child: Text(
            _aba == 'esperando'
                ? venceEm(s.prazo, _agora)
                : s.situacao == 'aprovada'
                ? 'Aprovada'
                : 'Recusada${s.motivo == null ? '' : ' · ${s.motivo}'}',
            style: TatuTexto.legenda,
          ),
        ),
        if (_aba == 'esperando')
          _ocupado == s.id
              ? const SizedBox(
                  width: MedidasPainel.larguraBotaoLado,
                  child: Center(child: CircularProgressIndicator()),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      onPressed: () => _decidir(s, 'recusada'),
                      style: TextButton.styleFrom(
                        foregroundColor: TatuColors.danger,
                      ),
                      child: const Text('Recusar'),
                    ),
                    const SizedBox(width: 6),
                    SizedBox(
                      width: MedidasPainel.larguraBotaoMenor,
                      child: FilledButton.icon(
                        onPressed: () => _decidir(s, 'aprovada'),
                        icon: const Icon(TablerIcons.check, size: 16),
                        label: const Text('Aprovar'),
                      ),
                    ),
                  ],
                ),
      ],
    ),
  );
}
