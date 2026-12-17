import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:tatu_comum/tema/tatu_colors.dart';
import 'package:tatu_comum/tema/tatu_medidas.dart';
import 'package:tatu_comum/tema/tatu_texto.dart';
import 'package:url_launcher/url_launcher.dart';

import '../dados/revisao.dart';
import '../medidas_painel.dart';
import 'caso_page.dart';
import 'comuns.dart';

/// Abre o site de consulta (trocado nos testes).
Future<void> Function(Uri) abrirConsulta = (u) async {
  await launchUrl(u, webOnlyWindowName: '_blank');
};

/// #181 (RN-157 a RN-159): o time confere o registro de quem tem profissão
/// regulada na consulta pública do conselho e libera ou marca "não
/// encontrado". Só a partir daí a profissão recebe chamados.
class RegistrosPage extends StatefulWidget {
  const RegistrosPage({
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
  State<RegistrosPage> createState() => _RegistrosPageState();
}

class _RegistrosPageState extends State<RegistrosPage> {
  String _aba = 'esperando';
  List<LinhaRegistro>? _linhas;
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
      final l = await widget.servidor.filaRegistros(_aba);
      final e = _aba == 'esperando'
          ? l.length
          : (await widget.servidor.filaRegistros('esperando')).length;
      if (mounted) {
        setState(() {
          _linhas = l;
          _esperando = e;
          _erro = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _erro = 'Não deu para carregar. Tente de novo.');
      }
    }
  }

  Future<void> _decidir(LinhaRegistro r, String decisao) async {
    String? motivo;
    if (decisao == 'nao_encontrado') {
      motivo = await showDialog<String>(
        context: context,
        builder: (_) => DialogoRecusar(
          nome: r.nome,
          titulo: 'Registro de ${r.nome} não encontrado?',
          motivos: motivosRegistro,
          oQueVe:
              'O profissional vê:\n"Não encontramos seu registro" · pode '
              'corrigir o número e o estado. As outras profissões dele seguem.',
          botao: 'Não encontrado',
        ),
      );
      if (motivo == null) return;
    }
    setState(() => _ocupado = r.id);
    try {
      await widget.servidor.decidirRegistro(r.id, decisao, motivo: motivo);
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
    secao: 'registros',
    registros: _esperando,
    irPara: widget.irPara,
    filho: ListView(
      padding: const EdgeInsets.all(MedidasPainel.margemConteudo),
      children: [
        Text('Registros', style: TatuTexto.tituloGrande),
        const SizedBox(height: 4),
        Text(
          'Profissões reguladas (OAB, CREF, CREA…). Confira na consulta pública '
          'do conselho: o número existe, está ativo e o nome é o mesmo da '
          'Receita. Prazo: 2 dias úteis.',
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
              const ButtonSegment(value: 'decididos', label: Text('Decididos')),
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
          _lista(_linhas!),
      ],
    ),
  );

  Widget _lista(List<LinhaRegistro> linhas) => Container(
    decoration: BoxDecoration(
      color: TatuColors.bg,
      borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
    ),
    child: Column(
      children: [
        if (linhas.isEmpty)
          Padding(
            padding: const EdgeInsets.all(TatuMedidas.entreSecoes),
            child: Text(
              _aba == 'esperando'
                  ? 'Nenhum registro esperando.'
                  : 'Nada decidido nos últimos 30 dias.',
              style: TatuTexto.detalhe,
            ),
          ),
        for (final (i, r) in linhas.indexed) ...[
          if (i > 0) const Divider(height: 1),
          _Linha(
            r: r,
            agora: _agora,
            esperando: _aba == 'esperando',
            ocupado: _ocupado == r.id,
            decidir: (d) => _decidir(r, d),
          ),
        ],
      ],
    ),
  );
}

class _Linha extends StatelessWidget {
  const _Linha({
    required this.r,
    required this.agora,
    required this.esperando,
    required this.ocupado,
    required this.decidir,
  });
  final LinhaRegistro r;
  final DateTime agora;
  final bool esperando, ocupado;
  final ValueChanged<String> decidir;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: TatuMedidas.margem,
      vertical: TatuMedidas.entreItens + 2,
    ),
    child: Row(
      children: [
        Iniciais(r.nome),
        const SizedBox(width: TatuMedidas.entreItens),
        Expanded(
          flex: 4,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(r.nome, style: TatuTexto.selo),
              Text('${r.cpf} · ${r.profissao}', style: TatuTexto.legenda),
            ],
          ),
        ),
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(r.rotulo, style: TatuTexto.corpo),
              InkWell(
                onTap: () => abrirConsulta(linkConsulta(r.conselho, r.uf)),
                child: Text(
                  'Abrir consulta do ${r.conselho}',
                  style: TatuTexto.legenda.copyWith(color: TatuColors.verified),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          flex: 2,
          child: Text(
            esperando
                ? venceEm(r.prazo, agora)
                : r.situacao == 'liberada'
                ? 'Liberado'
                : 'Não encontrado${r.motivo == null ? '' : ' · ${r.motivo}'}',
            style: TatuTexto.legenda,
          ),
        ),
        if (esperando)
          ocupado
              ? const SizedBox(
                  width: MedidasPainel.larguraBotaoLado,
                  child: Center(child: CircularProgressIndicator()),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      onPressed: () => decidir('nao_encontrado'),
                      style: TextButton.styleFrom(
                        foregroundColor: TatuColors.danger,
                      ),
                      child: const Text('Não encontrado'),
                    ),
                    const SizedBox(width: 6),
                    SizedBox(
                      width: MedidasPainel.larguraBotaoMenor,
                      child: FilledButton.icon(
                        onPressed: () => decidir('liberar'),
                        icon: const Icon(TablerIcons.check, size: 16),
                        label: const Text('Liberar'),
                      ),
                    ),
                  ],
                ),
      ],
    ),
  );
}
