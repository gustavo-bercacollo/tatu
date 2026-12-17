import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:tatu_comum/tema/tatu_colors.dart';
import 'package:tatu_comum/tema/tatu_medidas.dart';
import 'package:tatu_comum/tema/tatu_texto.dart';

import '../dados/revisao.dart';
import '../medidas_painel.dart';
import 'comuns.dart';
import 'registros_page.dart' show abrirConsulta;

/// #231 (RN-173): sugestões de clientes e profissionais. Novas → Guardadas
/// (com "Criar issue") ou Arquivadas (o print sai na hora; o texto some
/// sozinho em 90 dias). "Apagar agora" para spam.
class SugestoesPage extends StatefulWidget {
  const SugestoesPage({
    super.key,
    required this.servidor,
    required this.nome,
    required this.sair,
    this.irPara,
  });
  final ServidorPainel servidor;
  final String nome;
  final VoidCallback sair;
  final ValueChanged<String>? irPara;

  @override
  State<SugestoesPage> createState() => _SugestoesPageState();
}

class _SugestoesPageState extends State<SugestoesPage> {
  String _aba = 'novas';
  List<SugestaoPainel>? _linhas;
  int _novas = 0;
  String? _erro;
  String? _aberta;
  Timer? _relogio;

  @override
  void initState() {
    super.initState();
    _carregar();
    _relogio = Timer.periodic(const Duration(seconds: 30), (_) => _carregar());
  }

  @override
  void dispose() {
    _relogio?.cancel();
    super.dispose();
  }

  Future<void> _carregar() async {
    try {
      final l = await widget.servidor.filaSugestoes(_aba);
      final n = _aba == 'novas'
          ? l
          : await widget.servidor.filaSugestoes('novas');
      if (mounted) {
        setState(() {
          _linhas = l;
          _novas = n.where((s) => s.nova).length;
          _erro = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _erro = 'Não deu para carregar. Tente de novo.');
      }
    }
  }

  Future<void> _fazer(Future<void> Function() acao) async {
    try {
      await acao();
      await _carregar();
    } catch (_) {
      if (mounted) {
        setState(() => _erro = 'Não deu para salvar. Tente de novo.');
      }
    }
  }

  void _abrir(SugestaoPainel s) {
    setState(() => _aberta = _aberta == s.id ? null : s.id);
    if (s.nova) _fazer(() => widget.servidor.mudarSugestao(s.id, 'lida'));
  }

  Future<void> _apagar(SugestaoPainel s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Apagar de vez?'),
        content: const Text(
          'Para spam ou ofensa. Some o texto e o print, sem volta.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            style: TextButton.styleFrom(foregroundColor: TatuColors.danger),
            child: const Text('Apagar'),
          ),
        ],
      ),
    );
    if (ok == true) await _fazer(() => widget.servidor.apagarSugestao(s.id));
  }

  @override
  Widget build(BuildContext context) => MolduraPainel(
    nome: widget.nome,
    sair: widget.sair,
    esperando: 0,
    secao: 'sugestoes',
    sugestoes: _novas,
    irPara: widget.irPara,
    filho: ListView(
      padding: const EdgeInsets.all(MedidasPainel.margemConteudo),
      children: [
        Text('Sugestões', style: TatuTexto.tituloGrande),
        const SizedBox(height: 4),
        Text(
          'O que clientes e profissionais mandam em Perfil → Enviar sugestão. '
          'Arquivadas somem sozinhas em 90 dias.',
          style: TatuTexto.detalhe,
        ),
        const SizedBox(height: TatuMedidas.entreSecoes),
        Align(
          alignment: Alignment.centerLeft,
          child: SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'novas', label: Text('Novas · $_novas')),
              const ButtonSegment(value: 'guardadas', label: Text('Guardadas')),
              const ButtonSegment(
                value: 'arquivadas',
                label: Text('Arquivadas'),
              ),
            ],
            selected: {_aba},
            showSelectedIcon: false,
            onSelectionChanged: (s) {
              setState(() {
                _aba = s.first;
                _linhas = null;
                _aberta = null;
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
                      'Nenhuma sugestão aqui.',
                      style: TatuTexto.detalhe,
                    ),
                  ),
                for (final (i, s) in _linhas!.indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  _Linha(
                    s: s,
                    aba: _aba,
                    aberta: _aberta == s.id,
                    servidor: widget.servidor,
                    abrir: () => _abrir(s),
                    mudar: (sit) =>
                        _fazer(() => widget.servidor.mudarSugestao(s.id, sit)),
                    apagar: () => _apagar(s),
                  ),
                ],
              ],
            ),
          ),
      ],
    ),
  );
}

class _Linha extends StatelessWidget {
  const _Linha({
    required this.s,
    required this.aba,
    required this.aberta,
    required this.servidor,
    required this.abrir,
    required this.mudar,
    required this.apagar,
  });
  final SugestaoPainel s;
  final String aba;
  final bool aberta;
  final ServidorPainel servidor;
  final VoidCallback abrir, apagar;
  final ValueChanged<String> mudar;

  @override
  Widget build(BuildContext context) {
    final d = s.em.toLocal();
    String dois(int n) => n.toString().padLeft(2, '0');
    return InkWell(
      onTap: abrir,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: TatuMedidas.margem,
          vertical: TatuMedidas.entreItens + 2,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (s.nova) ...[
                  const Icon(Icons.circle, size: 8, color: TatuColors.verified),
                  const SizedBox(width: 8),
                ],
                Text(nomeTipoSugestao(s.tipo), style: TatuTexto.selo),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${s.nome} · ${s.modo} · ${dois(d.day)}/${dois(d.month)} '
                    '${dois(d.hour)}:${dois(d.minute)}',
                    style: TatuTexto.legenda,
                  ),
                ),
                if (s.print != null) const Icon(TablerIcons.photo, size: 16),
              ],
            ),
            const SizedBox(height: 4),
            SelectableText(
              s.texto,
              style: TatuTexto.corpo,
              maxLines: aberta ? null : 2,
            ),
            if (aberta) ...[
              const SizedBox(height: 6),
              Text(
                'Versão ${s.versao ?? '?'} · ${s.aparelho ?? '?'}',
                style: TatuTexto.legenda,
              ),
              if (s.print != null) ...[
                const SizedBox(height: TatuMedidas.entreItens),
                FutureBuilder<String>(
                  future: servidor.linkPrint(s.print!),
                  builder: (_, f) => f.hasData && f.data!.isNotEmpty
                      ? ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 360),
                          child: Image.network(f.data!),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
              const SizedBox(height: TatuMedidas.entreItens),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (aba != 'guardadas')
                    FilledButton.icon(
                      onPressed: () => mudar('guardada'),
                      icon: const Icon(TablerIcons.bookmark, size: 16),
                      label: const Text('Guardar'),
                    ),
                  if (aba == 'guardadas')
                    FilledButton.icon(
                      onPressed: () => abrirConsulta(linkIssueSugestao(s)),
                      icon: const Icon(TablerIcons.brand_github, size: 16),
                      label: const Text('Criar issue'),
                    ),
                  if (aba != 'arquivadas')
                    OutlinedButton(
                      onPressed: () => mudar('arquivada'),
                      child: const Text('Arquivar'),
                    ),
                  TextButton(
                    onPressed: apagar,
                    style: TextButton.styleFrom(
                      foregroundColor: TatuColors.danger,
                    ),
                    child: const Text('Apagar agora'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
