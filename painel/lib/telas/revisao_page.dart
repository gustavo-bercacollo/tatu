import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:tatu_comum/tema/tatu_colors.dart';
import 'package:tatu_comum/tema/tatu_medidas.dart';
import 'package:tatu_comum/tema/tatu_texto.dart';

import '../dados/revisao.dart';
import '../medidas_painel.dart';
import 'caso_page.dart';
import 'comuns.dart';

/// P2: fila de revisão, com as abas "Esperando" e "Decididos".
class RevisaoPage extends StatefulWidget {
  const RevisaoPage({
    super.key,
    required this.servidor,
    required this.nome,
    required this.sair,
    this.agora,
    this.irPara,
  });
  final ServidorPainel servidor;
  final String nome;
  final VoidCallback sair;
  final ValueChanged<String>? irPara;
  final DateTime Function()? agora;

  @override
  State<RevisaoPage> createState() => _RevisaoPageState();
}

class _RevisaoPageState extends State<RevisaoPage> {
  bool _decididos = false;
  List<CasoFila>? _esperando;
  List<Decidido>? _feitos;
  String? _erro;
  String? _aberto;

  DateTime get _agora => (widget.agora ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() => _erro = null);
    try {
      final e = await widget.servidor.esperando();
      final d = await widget.servidor.decididos();
      if (mounted) {
        setState(() {
          _esperando = e;
          _feitos = d;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _erro = 'Não deu para carregar. Tente de novo.');
      }
    }
  }

  @override
  Widget build(BuildContext context) => MolduraPainel(
    nome: widget.nome,
    sair: widget.sair,
    esperando: _esperando?.length ?? 0,
    irPara: widget.irPara,
    filho: _aberto != null
        ? CasoPage(
            servidor: widget.servidor,
            pessoaId: _aberto!,
            agora: _agora,
            voltar: () {
              setState(() => _aberto = null);
              _carregar();
            },
          )
        : _fila(),
  );

  Widget _fila() => ListView(
    padding: const EdgeInsets.all(MedidasPainel.margemConteudo),
    children: [
      Text('Revisão', style: TatuTexto.tituloGrande),
      const SizedBox(height: 4),
      Text(
        'Casos que a verificação automática não resolveu. Responder em até 1 dia útil.',
        style: TatuTexto.detalhe,
      ),
      const SizedBox(height: TatuMedidas.entreSecoes),
      Align(
        alignment: Alignment.centerLeft,
        child: SegmentedButton<bool>(
          segments: [
            ButtonSegment(
              value: false,
              label: Text('Esperando · ${_esperando?.length ?? 0}'),
            ),
            const ButtonSegment(value: true, label: Text('Decididos')),
          ],
          selected: {_decididos},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() => _decididos = s.first),
        ),
      ),
      const SizedBox(height: TatuMedidas.entreSecoes),
      if (_erro != null)
        CaixaErro(_erro!)
      else if (_esperando == null)
        const Center(child: CircularProgressIndicator())
      else
        _tabela(),
      const SizedBox(height: TatuMedidas.entreItens),
      Text(
        'Quando um caso novo chega, você recebe um aviso no e-mail.',
        style: TatuTexto.nota,
      ),
    ],
  );

  Widget _tabela() {
    final linhas = _decididos
        ? [
            for (final d in _feitos!)
              _Linha(
                nome: d.nome,
                cpf: nomeDecisao(d.decisao),
                tipo: 'Profissional',
                motivo: d.motivo ?? '—',
                etiqueta: false,
                entrou: haQuanto(d.em, _agora),
                prazo: d.por,
                tocar: null,
              ),
          ]
        : [
            for (final c in _esperando!)
              _Linha(
                nome: c.nome,
                cpf: 'CPF ${c.cpf}',
                tipo: 'Profissional',
                motivo: c.motivo,
                etiqueta: true,
                entrou: haQuanto(c.entrou, _agora),
                prazo: venceEm(c.prazo, _agora),
                tocar: () => setState(() => _aberto = c.pessoaId),
              ),
          ];
    return Container(
      decoration: BoxDecoration(
        color: TatuColors.bg,
        borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
      ),
      child: Column(
        children: [
          _Linha.cabecalho(_decididos),
          if (linhas.isEmpty)
            Padding(
              padding: const EdgeInsets.all(TatuMedidas.entreSecoes),
              child: Text(
                _decididos
                    ? 'Nenhuma decisão ainda.'
                    : 'Nenhum caso esperando.',
                style: TatuTexto.detalhe,
              ),
            ),
          for (final l in linhas) ...[const Divider(height: 1), l],
        ],
      ),
    );
  }
}

class _Linha extends StatelessWidget {
  const _Linha({
    required this.nome,
    required this.cpf,
    required this.tipo,
    required this.motivo,
    required this.etiqueta,
    required this.entrou,
    required this.prazo,
    required this.tocar,
  }) : cabeca = false;

  const _Linha.cabecalho(bool decididos)
    : nome = 'PESSOA',
      cpf = '',
      tipo = 'TIPO',
      motivo = decididos ? 'MOTIVO' : 'MOTIVO',
      etiqueta = false,
      entrou = decididos ? 'QUANDO' : 'ENTROU',
      prazo = decididos ? 'POR' : 'PRAZO',
      tocar = null,
      cabeca = true;

  final String nome, cpf, tipo, motivo, entrou, prazo;
  final bool etiqueta, cabeca;
  final VoidCallback? tocar;

  @override
  Widget build(BuildContext context) {
    final estilo = cabeca ? TatuTexto.secao : TatuTexto.corpo;
    return InkWell(
      onTap: tocar,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: TatuMedidas.margem,
          vertical: TatuMedidas.entreItens + 2,
        ),
        child: Row(
          children: [
            Expanded(
              flex: 4,
              child: cabeca
                  ? Text(nome, style: estilo)
                  : Row(
                      children: [
                        Iniciais(nome),
                        const SizedBox(width: TatuMedidas.entreItens),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(nome, style: TatuTexto.selo),
                              Text(cpf, style: TatuTexto.legenda),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
            Expanded(flex: 2, child: Text(tipo, style: estilo)),
            Expanded(
              flex: 4,
              child: Align(
                alignment: Alignment.centerLeft,
                child: etiqueta
                    ? EtiquetaMotivo(motivo)
                    : Text(motivo, style: estilo),
              ),
            ),
            Expanded(flex: 2, child: Text(entrou, style: estilo)),
            Expanded(flex: 3, child: Text(prazo, style: estilo)),
            SizedBox(
              width: 20,
              child: tocar == null
                  ? null
                  : const Icon(
                      TablerIcons.chevron_right,
                      size: 16,
                      color: TatuColors.chevron,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
