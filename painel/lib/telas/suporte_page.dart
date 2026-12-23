import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:tatu_comum/tema/tatu_colors.dart';
import 'package:tatu_comum/tema/tatu_medidas.dart';
import 'package:tatu_comum/tema/tatu_texto.dart';

import '../dados/revisao.dart';
import '../medidas_painel.dart';
import 'alertas_caixa.dart';
import 'comuns.dart';

/// #225 (RN-331 a RN-334): Suporte no painel. Fila por prioridade e prazo;
/// a conversa mostra o que a pessoa já falou com o assistente do app e a
/// resposta da pessoa do Tatu volta para o app (com aviso no celular).
class SuportePage extends StatefulWidget {
  const SuportePage({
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
  State<SuportePage> createState() => _SuportePageState();
}

class _SuportePageState extends State<SuportePage> {
  String _aba = 'esperando';
  List<LinhaSuporte>? _linhas;
  int _esperando = 0;

  /// #333: alertas silenciosos sem tratar, sempre em cima da fila.
  List<AlertaPainel> _alertas = const [];
  bool _alertasFalharam = false;
  String? _erro;
  String? _aberto;
  Timer? _relogio;

  DateTime get _agora => (widget.agora ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _carregar();
    // Casos novos aparecem sozinhos.
    _relogio = Timer.periodic(const Duration(seconds: 20), (_) {
      _aberto == null ? _carregar() : _carregarAlertas();
    });
  }

  @override
  void dispose() {
    _relogio?.cancel();
    super.dispose();
  }

  /// À parte da fila: uma falha aqui aparece, nunca vira "nenhum alerta".
  Future<void> _carregarAlertas() async {
    try {
      final a = await widget.servidor.alertas();
      if (mounted) {
        setState(() {
          _alertas = a;
          _alertasFalharam = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _alertasFalharam = true);
    }
  }

  Future<void> _tratar(AlertaPainel a) async {
    final sim = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Alerta de ${a.nome} tratado?'),
        content: const Text(
          'Ele sai da lista e a posição para de chegar. Só marque depois de '
          'falar com a pessoa ou com a polícia.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Voltar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Já tratei'),
          ),
        ],
      ),
    );
    if (sim != true) return;
    try {
      await widget.servidor.tratarAlerta(a.id);
      await _carregarAlertas();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não deu para salvar. Tente de novo.')),
        );
      }
    }
  }

  Future<void> _carregar() async {
    _carregarAlertas().ignore();
    try {
      final l = await widget.servidor.filaSuporte(_aba);
      final e = _aba == 'esperando'
          ? l.length
          : (await widget.servidor.filaSuporte('esperando')).length;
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

  @override
  Widget build(BuildContext context) => MolduraPainel(
    nome: widget.nome,
    sair: widget.sair,
    esperando: 0,
    secao: 'suporte',
    suporte: _esperando + _alertas.length,
    irPara: widget.irPara,
    filho: _aberto != null
        ? ConversaSuporte(
            servidor: widget.servidor,
            casoId: _aberto!,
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
      if (_alertasFalharam) ...[
        const CaixaErro('Não deu para conferir os alertas de segurança.'),
        const SizedBox(height: TatuMedidas.entreItens),
      ],
      for (final a in _alertas) ...[
        CaixaAlerta(alerta: a, agora: _agora, tratar: () => _tratar(a)),
        const SizedBox(height: TatuMedidas.entreItens),
      ],
      Text('Suporte', style: TatuTexto.tituloGrande),
      const SizedBox(height: 4),
      Text(
        'Quem pediu para falar com uma pessoa do Tatu. Urgente: até 15 min; '
        'normal: até 2 h.',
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
            const ButtonSegment(
              value: 'respondidos',
              label: Text('Respondidos'),
            ),
            const ButtonSegment(value: 'encerrados', label: Text('Encerrados')),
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
      if (_erro != null)
        CaixaErro(_erro!)
      else if (_linhas == null)
        const Center(child: CircularProgressIndicator())
      else
        _tabela(_linhas!),
      const SizedBox(height: TatuMedidas.entreItens),
      Text(
        'Quando um caso novo chega, você recebe um aviso no e-mail.',
        style: TatuTexto.nota,
      ),
    ],
  );

  Widget _tabela(List<LinhaSuporte> linhas) => Container(
    decoration: BoxDecoration(
      color: TatuColors.bg,
      borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
    ),
    child: Column(
      children: [
        const _Linha.cabecalho(),
        if (linhas.isEmpty)
          Padding(
            padding: const EdgeInsets.all(TatuMedidas.entreSecoes),
            child: Text(
              _aba == 'esperando'
                  ? 'Ninguém esperando.'
                  : 'Nenhuma conversa aqui.',
              style: TatuTexto.detalhe,
            ),
          ),
        for (final l in linhas) ...[
          const Divider(height: 1),
          _Linha(
            nome: l.nome,
            detalhe: '${nomeModo(l.modo)} · ${l.assunto}',
            prioridade: l.prioridade,
            ultima: l.ultima ?? '—',
            quando: haQuanto(l.desde, _agora),
            prazo: _aba == 'esperando' ? venceEm(l.prazo, _agora) : '—',
            tocar: () => setState(() => _aberto = l.id),
          ),
        ],
      ],
    ),
  );
}

class _Linha extends StatelessWidget {
  const _Linha({
    required this.nome,
    required this.detalhe,
    required this.prioridade,
    required this.ultima,
    required this.quando,
    required this.prazo,
    required this.tocar,
  }) : cabeca = false;

  const _Linha.cabecalho()
    : nome = 'PESSOA',
      detalhe = '',
      prioridade = -1,
      ultima = 'ÚLTIMA MENSAGEM',
      quando = 'DESDE',
      prazo = 'PRAZO',
      tocar = null,
      cabeca = true;

  final String nome, detalhe, ultima, quando, prazo;
  final int prioridade;
  final bool cabeca;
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
                              Text(detalhe, style: TatuTexto.legenda),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
            Expanded(
              flex: 2,
              child: Align(
                alignment: Alignment.centerLeft,
                child: cabeca
                    ? Text('PRIORIDADE', style: estilo)
                    : EtiquetaMotivo(nomePrioridade(prioridade)),
              ),
            ),
            Expanded(
              flex: 5,
              child: Text(
                ultima,
                style: estilo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Expanded(flex: 2, child: Text(quando, style: estilo)),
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

/// A conversa de um caso: contexto à esquerda, mensagens e resposta.
class ConversaSuporte extends StatefulWidget {
  const ConversaSuporte({
    super.key,
    required this.servidor,
    required this.casoId,
    required this.voltar,
    required this.agora,
  });
  final ServidorPainel servidor;
  final String casoId;
  final VoidCallback voltar;
  final DateTime agora;

  @override
  State<ConversaSuporte> createState() => _ConversaSuporteState();
}

class _ConversaSuporteState extends State<ConversaSuporte> {
  final _campo = TextEditingController();
  CasoSuporte? _caso;
  String? _erro;
  bool _enviando = false;
  Timer? _relogio;

  @override
  void initState() {
    super.initState();
    _carregar();
    // Nova mensagem da pessoa aparece sozinha.
    _relogio = Timer.periodic(const Duration(seconds: 5), (_) => _carregar());
  }

  @override
  void dispose() {
    _relogio?.cancel();
    _campo.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    try {
      final c = await widget.servidor.casoSuporte(widget.casoId);
      if (mounted) setState(() => _caso = c);
    } catch (_) {
      if (mounted && _caso == null) {
        setState(() => _erro = 'Não deu para abrir o caso.');
      }
    }
  }

  Future<void> _responder() async {
    final texto = _campo.text.trim();
    if (texto.isEmpty || _enviando) return;
    setState(() => _enviando = true);
    try {
      final c = await widget.servidor.responderSuporte(widget.casoId, texto);
      _campo.clear();
      if (mounted) setState(() => _caso = c);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não deu para enviar. Tente de novo.')),
        );
      }
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _encerrar() async {
    try {
      await widget.servidor.encerrarSuporte(widget.casoId);
      widget.voltar();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final c = _caso;
    if (_erro != null) {
      return Padding(
        padding: const EdgeInsets.all(MedidasPainel.margemConteudo),
        child: CaixaErro(_erro!),
      );
    }
    if (c == null) return const Center(child: CircularProgressIndicator());
    return Padding(
      padding: const EdgeInsets.all(MedidasPainel.margemConteudo),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Voltar',
                onPressed: widget.voltar,
                icon: const Icon(TablerIcons.arrow_left),
              ),
              const SizedBox(width: 8),
              Iniciais(c.nome),
              const SizedBox(width: TatuMedidas.entreItens),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.nome, style: TatuTexto.tituloFolha),
                    Text(
                      '${nomeModo(c.modo)} · CPF ${c.cpf} · ${c.assunto}'
                      '${c.pedido == null ? '' : ' · ${c.pedido}'}',
                      style: TatuTexto.detalhe,
                    ),
                  ],
                ),
              ),
              EtiquetaMotivo(nomePrioridade(c.prioridade)),
              const SizedBox(width: TatuMedidas.entreItens),
              if (!c.encerrado)
                SizedBox(
                  width: MedidasPainel.larguraBotaoLado,
                  child: OutlinedButton(
                    onPressed: _encerrar,
                    child: const Text('Encerrar conversa'),
                  ),
                ),
            ],
          ),
          const SizedBox(height: TatuMedidas.entreItens),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: TatuColors.bg,
                borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
              ),
              child: ListView(
                reverse: true,
                padding: const EdgeInsets.all(TatuMedidas.margem),
                children: [for (final m in c.mensagens.reversed) _Balao(m)],
              ),
            ),
          ),
          const SizedBox(height: TatuMedidas.entreItens),
          if (c.encerrado)
            Text('Conversa encerrada.', style: TatuTexto.nota)
          else
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _campo,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 2000,
                    decoration: const InputDecoration(
                      hintText: 'Escreva a resposta',
                      counterText: '',
                    ),
                    onSubmitted: (_) => _responder(),
                  ),
                ),
                const SizedBox(width: TatuMedidas.entreItens),
                SizedBox(
                  width: MedidasPainel.larguraBotaoLado,
                  child: FilledButton(
                    onPressed: _enviando ? null : _responder,
                    child: const Text('Responder'),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 4),
          Text(
            'A resposta aparece no app da pessoa e ela recebe um aviso no '
            'celular. Nunca peça código de acesso, CPF completo ou foto de '
            'documento (RN-333).',
            style: TatuTexto.nota,
          ),
        ],
      ),
    );
  }
}

class _Balao extends StatelessWidget {
  const _Balao(this.m);
  final MensagemPainel m;

  @override
  Widget build(BuildContext context) {
    if (m.de == 'nota') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(
          m.texto,
          textAlign: TextAlign.center,
          style: TatuTexto.nota,
        ),
      );
    }
    final doTime = m.de == 'time';
    final rotulo = switch (m.de) {
      'time' => m.autor ?? 'Tatu',
      'assistente' => 'Assistente virtual',
      _ => 'Pessoa',
    };
    return Align(
      alignment: doTime ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment: doTime
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              Text(rotulo, style: TatuTexto.legenda),
              const SizedBox(height: 2),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: doTime
                      ? TatuColors.action
                      : m.de == 'assistente'
                      ? TatuColors.surfaceGrouped
                      : TatuColors.fill,
                  borderRadius: BorderRadius.circular(TatuMedidas.raioCampo),
                ),
                child: Text(
                  m.texto,
                  style: TatuTexto.corpo.copyWith(
                    color: doTime
                        ? TatuColors.onAction
                        : TatuColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
