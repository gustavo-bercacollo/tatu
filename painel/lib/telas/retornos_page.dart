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

/// #296 (RN-190, RN-191, RN-198, RN-266): os retornos que esperam uma
/// pessoa do Tatu, com as provas e as respostas possíveis.
class RetornosPage extends StatefulWidget {
  const RetornosPage({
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
  State<RetornosPage> createState() => _RetornosPageState();
}

class _RetornosPageState extends State<RetornosPage> {
  List<LinhaRetorno>? _linhas;
  String? _erro;
  String? _aberto;
  Timer? _relogio;

  DateTime get _agora => (widget.agora ?? DateTime.now)();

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
      final l = await widget.servidor.filaRetornos();
      if (mounted) {
        setState(() {
          _linhas = l;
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
    secao: 'retornos',
    retornos: _linhas?.length ?? 0,
    irPara: widget.irPara,
    filho: _aberto != null
        ? CasoRetornoPage(
            servidor: widget.servidor,
            id: _aberto!,
            agora: _agora,
            voltar: () {
              setState(() => _aberto = null);
              _carregar();
            },
          )
        : ListView(
            padding: const EdgeInsets.all(MedidasPainel.margemConteudo),
            children: [
              Text('Retornos', style: TatuTexto.tituloGrande),
              const SizedBox(height: 4),
              Text(
                'Casos que esperam a decisão do Tatu ou uma revisão. '
                'Responder em até 3 dias úteis.',
                style: TatuTexto.detalhe,
              ),
              const SizedBox(height: TatuMedidas.entreSecoes),
              if (_erro != null) ...[
                CaixaErro(_erro!),
                const SizedBox(height: TatuMedidas.entreItens),
              ],
              if (_linhas == null && _erro == null)
                const Center(child: CircularProgressIndicator())
              else if (_linhas != null)
                _tabela(_linhas!),
            ],
          ),
  );

  Widget _tabela(List<LinhaRetorno> linhas) => _Cartao(
    margem: EdgeInsets.zero,
    filho: Column(
      children: [
        if (linhas.isEmpty)
          Padding(
            padding: const EdgeInsets.all(TatuMedidas.entreSecoes),
            child: Text('Nenhum caso esperando.', style: TatuTexto.detalhe),
          ),
        for (final (i, l) in linhas.indexed) ...[
          if (i > 0) const Divider(height: 1),
          _linha(l),
        ],
      ],
    ),
  );

  Widget _linha(LinhaRetorno l) => InkWell(
    onTap: () => setState(() => _aberto = l.id),
    child: Padding(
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
                Text('${l.cliente} × ${l.profissional}', style: TatuTexto.selo),
                Text('${l.profissao} · ${l.valor}', style: TatuTexto.legenda),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerLeft,
              child: EtiquetaMotivo(l.revisao ? 'Revisão' : 'Decisão'),
            ),
          ),
          Expanded(flex: 4, child: Text(l.motivo, style: TatuTexto.corpo)),
          Expanded(
            flex: 2,
            child: Text(
              l.prazo == null ? '' : venceEm(l.prazo!, _agora),
              style: TatuTexto.corpo,
            ),
          ),
          const Icon(
            TablerIcons.chevron_right,
            size: 16,
            color: TatuColors.chevron,
          ),
        ],
      ),
    ),
  );
}

/// O caso aberto: provas à esquerda, decisão à direita (como a P3).
class CasoRetornoPage extends StatefulWidget {
  const CasoRetornoPage({
    super.key,
    required this.servidor,
    required this.id,
    required this.agora,
    required this.voltar,
  });
  final ServidorPainel servidor;
  final String id;
  final DateTime agora;
  final VoidCallback voltar;

  @override
  State<CasoRetornoPage> createState() => _CasoRetornoPageState();
}

class _CasoRetornoPageState extends State<CasoRetornoPage> {
  CasoRetorno? _caso;
  String? _erro;

  /// Junto dos botões: com a página rolada, no topo ninguém veria.
  String? _avisoDecisao;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar({String? aviso}) async {
    try {
      final c = await widget.servidor.casoRetorno(widget.id);
      if (mounted) {
        setState(() {
          _caso = c;
          _erro = null;
          _avisoDecisao = aviso;
          _ocupado = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _caso = null;
          _erro = 'Este caso não abriu. Ele pode já ter sido decidido.';
        });
      }
    }
  }

  Future<void> _decidir(String decisao) async {
    final c = _caso!;
    final sim = await showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        backgroundColor: TatuColors.bg,
        title: Text(
          '${nomeDecisaoRetorno(decisao)}?',
          style: TatuTexto.tituloFolha,
        ),
        content: SizedBox(
          width: MedidasPainel.larguraDialogo,
          child: Text(
            '${c.efeito(decisao)}\n\nNão dá para desfazer. Fica registrado '
            'com seu nome e a hora.',
            style: TatuTexto.corpo,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(contexto, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(contexto, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (sim != true || !mounted) return;
    setState(() => _ocupado = true);
    try {
      await widget.servidor.decidirRetorno(c.id, c.versao, decisao);
      if (mounted) widget.voltar();
    } catch (_) {
      // RN-368: chegou foto nova ou outra pessoa decidiu. Mostra como está.
      await _carregar(
        aviso:
            'A decisão não foi salva. O caso pode ter mudado: confira e '
            'tente de novo.',
      );
    }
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
            label: const Text('Voltar'),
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
              Text(
                '${c.cliente} × ${c.profissional}',
                style: TatuTexto.tituloGrande,
              ),
              EtiquetaMotivo(c.revisao ? 'Revisão' : 'Decisão'),
            ],
          ),
          Text(
            [
              c.profissao,
              c.valor,
              if (c.concluidoEm case final d?) 'concluído em ${_quando(d)}',
              if (c.prazo case final p?) venceEm(p, widget.agora),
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
        ],
      ],
    );
  }

  Widget _provas(CasoRetorno c) {
    final fotos = [
      for (final g in c.fotos)
        if (g.$2.isNotEmpty) g,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Cartao(
          filho: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (c.revisao) _campo('O sistema decidiu', nomeFim(c.fim)),
              if (c.textoRevisao.isNotEmpty)
                _campo('Pedido de revisão', c.textoRevisao),
              _campo(
                'Problema',
                [c.motivo, c.descricao].where((t) => t.isNotEmpty).join('\n'),
              ),
              if (c.explicacao.isNotEmpty)
                _campo('Explicação do profissional', c.explicacao),
              _campo('Serviço pedido', c.descricaoServico),
              _campo(
                'Histórico dos dois',
                '${c.profissional}: ${_conta(c.faltas, 'falta')} em 90 dias\n'
                    '${c.cliente}: ${_conta(c.marcas, 'marca')} em 6 meses',
              ),
            ],
          ),
        ),
        const SizedBox(height: TatuMedidas.entreItens),
        _Cartao(
          filho: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Fotos', style: TatuTexto.pergunta),
              if (fotos.isEmpty)
                Text('Nenhuma foto neste caso.', style: TatuTexto.nota),
              for (final (titulo, l) in fotos) ...[
                const SizedBox(height: TatuMedidas.entreItens),
                Text(titulo, style: TatuTexto.legenda),
                const SizedBox(height: TatuMedidas.tituloSecao),
                Wrap(
                  spacing: TatuMedidas.entreItens,
                  runSpacing: TatuMedidas.entreItens,
                  children: [
                    for (final a in l)
                      _Arquivo(
                        key: ValueKey(a.caminho),
                        servidor: widget.servidor,
                        arquivo: a,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: TatuMedidas.entreItens),
        _Cartao(
          filho: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Conversa', style: TatuTexto.pergunta),
              const SizedBox(height: TatuMedidas.tituloSecao),
              if (c.conversa.isEmpty)
                Text('Nenhuma mensagem.', style: TatuTexto.nota)
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxHeight: MedidasPainel.alturaConversa,
                  ),
                  child: ListView(
                    shrinkWrap: true,
                    children: [for (final m in c.conversa) _fala(m)],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _fala(FalaRetorno m) => Padding(
    padding: const EdgeInsets.only(bottom: TatuMedidas.entreItens),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${m.autor}${m.em == null ? '' : ' · ${_quando(m.em!)}'}',
          style: TatuTexto.legenda,
        ),
        if (m.texto.isNotEmpty) SelectableText(m.texto, style: _prova),
        if (m.anexo case final a?)
          _Arquivo(
            key: ValueKey(a.caminho),
            servidor: widget.servidor,
            arquivo: a,
          ),
      ],
    ),
  );

  Widget _campo(String rotulo, String texto) => Padding(
    padding: const EdgeInsets.only(bottom: TatuMedidas.entreItens),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(rotulo, style: TatuTexto.legenda),
        SelectableText(texto.isEmpty ? '—' : texto, style: _prova),
      ],
    ),
  );

  Widget _decisao(CasoRetorno c) => _Cartao(
    filho: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Decisão', style: TatuTexto.pergunta),
        Text('O que acontece em cada uma:', style: TatuTexto.nota),
        const SizedBox(height: TatuMedidas.entreItens),
        if (_avisoDecisao case final a?) ...[
          CaixaErro(a),
          const SizedBox(height: TatuMedidas.entreItens),
        ],
        for (final d in [
          if (c.revisao) 'manter',
          'tem_defeito',
          'nao_da_para_saber',
          'sem_defeito',
        ]) ...[
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: TatuColors.fill,
              foregroundColor: TatuColors.textPrimary,
            ),
            onPressed: _ocupado || (d == 'nao_da_para_saber' && !c.podeDividir)
                ? null
                : () => _decidir(d),
            child: Text(nomeDecisaoRetorno(d)),
          ),
          Padding(
            padding: const EdgeInsets.only(
              top: 6,
              bottom: TatuMedidas.entreItens + 4,
            ),
            child: Text(c.efeito(d), style: TatuTexto.legenda),
          ),
        ],
        const Divider(height: TatuMedidas.entreSecoes),
        Text('O que aconteceu', style: TatuTexto.legenda),
        const SizedBox(height: 4),
        for (final (em, texto) in c.eventos)
          Text(
            '${_quando(em)} · $texto',
            style: TatuTexto.legenda.copyWith(color: TatuColors.textPrimary),
          ),
      ],
    ),
  );
}

/// O que as pessoas escreveram: em preto, para ler.
final _prova = TatuTexto.corpo.copyWith(color: TatuColors.textPrimary);

String _conta(int n, String nome) => n == 1 ? '1 $nome' : '$n ${nome}s';

String _quando(DateTime t) =>
    '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')} '
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

class _Cartao extends StatelessWidget {
  const _Cartao({
    required this.filho,
    this.margem = const EdgeInsets.all(TatuMedidas.margem),
  });
  final Widget filho;
  final EdgeInsets margem;

  @override
  Widget build(BuildContext context) => Material(
    color: TatuColors.bg,
    borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
    clipBehavior: Clip.antiAlias,
    child: Padding(padding: margem, child: filho),
  );
}

/// Foto (miniatura) ou documento; tocar abre inteiro em outra aba. O link
/// vale 5 minutos: cada toque pede um novo.
class _Arquivo extends StatefulWidget {
  const _Arquivo({super.key, required this.servidor, required this.arquivo});
  final ServidorPainel servidor;
  final ArquivoRetorno arquivo;

  @override
  State<_Arquivo> createState() => _ArquivoState();
}

class _ArquivoState extends State<_Arquivo> {
  late final Future<String>? _link = widget.arquivo.foto
      ? widget.servidor.linkRetorno(widget.arquivo)
      : null;

  Future<void> _abrir() async {
    try {
      await abrirConsulta(
        Uri.parse(await widget.servidor.linkRetorno(widget.arquivo)),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não deu para abrir. Tente de novo.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.arquivo;
    if (!a.foto) {
      return Align(
        alignment: Alignment.centerLeft,
        widthFactor: 1,
        child: TextButton.icon(
          onPressed: _abrir,
          icon: const Icon(TablerIcons.file, size: 16),
          label: Text(a.nome ?? 'Abrir documento'),
        ),
      );
    }
    final legenda = [
      ?a.autor,
      if (a.em case final em?) _quando(em),
    ].join(' · ');
    return SizedBox(
      width: MedidasPainel.fotoRetorno,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: _abrir,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(TatuMedidas.raioCaixa),
              child: SizedBox.square(
                dimension: MedidasPainel.fotoRetorno,
                child: FutureBuilder<String>(
                  future: _link,
                  builder: (_, s) => s.hasError
                      ? _vazio(TablerIcons.photo_off)
                      : s.hasData
                      ? Image.network(
                          s.data!,
                          fit: BoxFit.cover,
                          semanticLabel: 'Abrir foto',
                          errorBuilder: (_, _, _) =>
                              _vazio(TablerIcons.photo_off),
                        )
                      : _vazio(TablerIcons.photo),
                ),
              ),
            ),
          ),
          if (legenda.isNotEmpty) Text(legenda, style: TatuTexto.legenda),
        ],
      ),
    );
  }

  Widget _vazio(IconData icone) => Container(
    color: TatuColors.circle,
    alignment: Alignment.center,
    child: Icon(icone, color: TatuColors.chevron),
  );
}
