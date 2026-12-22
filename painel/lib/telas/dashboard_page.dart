import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:tatu_comum/tema/tatu_colors.dart';
import 'package:tatu_comum/tema/tatu_medidas.dart';
import 'package:tatu_comum/tema/tatu_texto.dart';

import '../dados/revisao.dart';
import '../medidas_painel.dart';
import 'comuns.dart';

/// #268 (RN-361): os números do Tatu, só para gestores. Só somas e médias,
/// sem dados de ninguém; sem dados, "—" ou "Sem dados ainda".
class DashboardPage extends StatefulWidget {
  const DashboardPage({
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
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  String _periodo = '7d';
  bool _teste = false;
  Dashboard? _d;
  String? _erro;
  Timer? _relogio;
  int _pedido = 0;

  @override
  void initState() {
    super.initState();
    _carregar();
    _relogio = Timer.periodic(const Duration(minutes: 1), (_) => _carregar());
  }

  @override
  void dispose() {
    _relogio?.cancel();
    super.dispose();
  }

  Future<void> _carregar() async {
    // Trocou o filtro no meio: a resposta antiga não vale mais.
    final este = ++_pedido;
    try {
      final d = await widget.servidor.dashboard(_periodo, contasTeste: _teste);
      if (!mounted || este != _pedido) return;
      setState(() {
        _d = d;
        _erro = null;
      });
    } catch (_) {
      if (!mounted || este != _pedido) return;
      setState(() => _erro = 'Não deu para carregar. Tente de novo.');
    }
  }

  void _mudar(VoidCallback m) {
    setState(() {
      m();
      _d = null;
      _erro = null;
    });
    _carregar();
  }

  @override
  Widget build(BuildContext context) => MolduraPainel(
    nome: widget.nome,
    sair: widget.sair,
    esperando: 0,
    secao: 'dashboard',
    irPara: widget.irPara,
    filho: ListView(
      padding: const EdgeInsets.all(MedidasPainel.margemConteudo),
      children: [
        Text('Dashboard', style: TatuTexto.tituloGrande),
        const SizedBox(height: 4),
        Text(
          'Os números do Tatu, sem dados de ninguém. "Antes" é o período '
          'anterior, do mesmo tamanho.',
          style: TatuTexto.detalhe,
        ),
        const SizedBox(height: TatuMedidas.entreSecoes),
        Wrap(
          spacing: TatuMedidas.entreSecoes,
          runSpacing: TatuMedidas.entreItens,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'hoje', label: Text('Hoje')),
                ButtonSegment(value: '7d', label: Text('7 dias')),
                ButtonSegment(value: '30d', label: Text('30 dias')),
              ],
              selected: {_periodo},
              showSelectedIcon: false,
              onSelectionChanged: (s) => _mudar(() => _periodo = s.first),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  value: _teste,
                  activeTrackColor: TatuColors.online,
                  onChanged: (v) => _mudar(() => _teste = v),
                ),
                const SizedBox(width: TatuMedidas.tituloSecao),
                Text('Incluir contas de teste', style: TatuTexto.nota),
              ],
            ),
          ],
        ),
        if (_erro != null) ...[
          const SizedBox(height: TatuMedidas.entreSecoes),
          CaixaErro(_erro!),
          TextButton(onPressed: _carregar, child: const Text('Tentar de novo')),
        ],
        if (_d == null && _erro == null)
          const Padding(
            padding: EdgeInsets.all(MedidasPainel.margemConteudo),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_d != null)
          ..._numeros(_d!),
      ],
    ),
  );

  List<Widget> _numeros(Dashboard d) {
    final a = d.atual, b = d.anterior;
    return [
      _secao('Pessoas'),
      _Grade([
        _Numero('Contas', '${d.agora('pessoas')}', 'no total'),
        _Numero(
          'Profissionais',
          '${d.agora('profissionais')}',
          'no total, com perfil criado',
        ),
        _Numero('Contas novas', '${a.cadastros}', 'antes: ${b.cadastros}'),
        _Numero(
          'Profissionais novos',
          '${a.novosProfissionais}',
          'antes: ${b.novosProfissionais}',
        ),
        _Numero(
          'Clientes ativos',
          '${a.clientesAtivos}',
          'fizeram pedido · antes: ${b.clientesAtivos}',
        ),
        _Numero(
          'Profissionais ativos',
          '${d.profissionaisAtivos}',
          'ficaram online ou atenderam',
        ),
        _Numero('Online agora', '${d.agora('online')}', 'profissionais'),
        _Numero(
          'Verificação em análise',
          '${d.verificacao('em_analise')}',
          'aprovados: ${d.verificacao('aprovada')} · recusados: '
              '${d.verificacao('recusada_corrigivel') + d.verificacao('recusada_definitiva')}',
        ),
      ]),
      _secao('Pedidos'),
      _Grade([
        _Numero('Pedidos', '${a.pedidos}', 'antes: ${b.pedidos}'),
        _Numero(
          'Em andamento agora',
          '${d.agora('em_andamento')}',
          'da busca até a conclusão',
        ),
        _Numero(
          'Sem ninguém para atender',
          porcento(a.semNinguem, a.pedidos),
          '${a.semNinguem} de ${a.pedidos} · antes: '
              '${porcento(b.semNinguem, b.pedidos)}',
        ),
        _Numero(
          'Tempo até aceitar',
          duracao(a.aceiteMinutos),
          'metade aceita em até isso · antes: ${duracao(b.aceiteMinutos)}',
        ),
      ]),
      const SizedBox(height: TatuMedidas.entreItens),
      _Cartao(
        titulo: _periodo == 'hoje'
            ? 'Pedidos por dia · últimos 7 dias'
            : 'Pedidos por dia',
        filho: GraficoDias(d.porDia),
      ),
      const SizedBox(height: TatuMedidas.entreItens),
      _Grade(colunas: 2, [
        _Cartao(
          titulo: 'Do pedido à conclusão',
          filho: a.pedidos == 0
              ? const _SemDados()
              : Column(
                  children: [
                    _Barra('Pedidos', a.pedidos, a.pedidos),
                    _Barra('Aceitos', a.aceitos, a.pedidos),
                    _Barra('Valor confirmado', a.confirmados, a.pedidos),
                    _Barra('Concluídos', a.concluidos, a.pedidos),
                  ],
                ),
        ),
        _Cartao(
          titulo:
              'Cancelados · ${porcento(a.cancelados, a.pedidos)} dos pedidos',
          filho: a.cancelados == 0
              ? const _SemDados('Nenhum cancelado.')
              : Column(
                  children: [
                    for (final (c, t) in const [
                      ('cliente', 'Pelo cliente'),
                      ('profissional', 'Pelo profissional'),
                      ('tatu', 'Sem resposta (automático)'),
                    ])
                      if ((a.canceladosPor[c] ?? 0) > 0)
                        _Barra(t, a.canceladosPor[c]!, a.cancelados),
                    const Divider(height: TatuMedidas.entreSecoes),
                    for (final (c, t) in const [
                      ('busca', 'Na busca'),
                      ('conversa', 'Na conversa do valor'),
                      ('valor_confirmado', 'Com o valor confirmado'),
                      ('a_caminho', 'A caminho'),
                      ('chegou', 'Depois de chegar'),
                    ])
                      if ((a.canceladosEtapa[c] ?? 0) > 0)
                        _Barra(t, a.canceladosEtapa[c]!, a.cancelados),
                  ],
                ),
        ),
        _Cartao(
          titulo: 'Profissões mais pedidas',
          filho: _Tabela(d.profissoes, 'Profissão', comOnline: true),
        ),
        _Cartao(
          titulo: 'Bairros com mais pedidos',
          filho: _Tabela(d.bairros, 'Bairro'),
        ),
      ]),
      _secao('Dinheiro', etiqueta: d.dinheiroTeste ? 'Teste' : null),
      _Grade([
        _Numero(
          'Valor movimentado',
          reaisDeCentavos(a.valorCentavos),
          'antes: ${reaisDeCentavos(b.valorCentavos)}',
        ),
        _Numero(
          'Comissão do Tatu',
          reaisDeCentavos(a.comissaoCentavos),
          'antes: ${reaisDeCentavos(b.comissaoCentavos)}',
        ),
        _Numero(
          'Valor médio por serviço',
          reaisDeCentavos(a.medioCentavos),
          'antes: ${reaisDeCentavos(b.medioCentavos)}',
        ),
        _Numero('Serviços concluídos', '${a.servicos}', 'antes: ${b.servicos}'),
      ]),
      if (d.dinheiroTeste) ...[
        const SizedBox(height: TatuMedidas.tituloSecao),
        Text(
          'O pagamento ainda é simulado: são os valores combinados nos '
          'serviços concluídos, não dinheiro recebido.',
          style: TatuTexto.nota,
        ),
      ],
      _secao('Qualidade'),
      _Grade([
        _Numero(
          'Nota média',
          a.nota == null ? '—' : _virgula(a.nota!),
          '${a.avaliacoes} avaliações · antes: '
              '${b.nota == null ? '—' : _virgula(b.nota!)}',
        ),
        _Numero(
          'Serviços com avaliação',
          porcento(a.servicosAvaliados, a.servicos),
          '${a.servicosAvaliados} de ${a.servicos} · antes: '
              '${porcento(b.servicosAvaliados, b.servicos)}',
        ),
        _Numero(
          'Pediram de novo em 30 dias',
          porcento(d.voltaram, d.voltaBase),
          '${d.voltaram} de ${d.voltaBase} · serviço há 30 a 60 dias',
        ),
        _Numero(
          'Suporte · 1ª resposta',
          duracao(a.suporteMinutos),
          'abertos: ${d.agora('suporte_abertos')} · atrasados: '
              '${d.agora('suporte_atrasados')}',
        ),
      ]),
      _secao('Uso de hoje'),
      _Cartao(
        titulo: 'Perto do limite',
        filho: Column(
          children: [
            _Uso('Rotas do Google', d.uso('rotas'), d.uso('rotas_limite')),
            _Uso('E-mails do código', d.uso('emails'), d.uso('emails_limite')),
            _Uso(
              d.iaLigada ? 'Perguntas à IA' : 'Perguntas à IA (desligada)',
              d.uso('ia'),
              d.uso('ia_limite'),
            ),
            _LinhaTexto('SMS enviados', '${d.uso('sms')}'),
            _LinhaTexto(
              'Verificação de identidade no mês',
              '${_dolar(d.uso('verificacao_mes_centavos_usd'))} · aviso em '
                  '${_dolar(d.uso('verificacao_alerta_centavos_usd'))}',
            ),
          ],
        ),
      ),
      const SizedBox(height: TatuMedidas.entreItens),
      Text(
        'Atualizado às ${_dois(d.em.hour)}:${_dois(d.em.minute)}. '
        'Atualiza sozinho a cada minuto.',
        style: TatuTexto.nota,
      ),
    ];
  }

  Widget _secao(String t, {String? etiqueta}) => Padding(
    padding: const EdgeInsets.only(
      top: TatuMedidas.entreSecoes + TatuMedidas.tituloSecao,
      bottom: TatuMedidas.entreItens,
    ),
    child: Row(
      children: [
        Text(t, style: TatuTexto.tituloFolha),
        if (etiqueta != null) ...[
          const SizedBox(width: TatuMedidas.entreItens),
          EtiquetaMotivo(etiqueta),
        ],
      ],
    ),
  );
}

String _dois(int n) => n.toString().padLeft(2, '0');
String _virgula(num n) => n.toStringAsFixed(1).replaceFirst('.', ',');
String _dolar(int centavos) =>
    'US\$ ${(centavos / 100).toStringAsFixed(2).replaceFirst('.', ',')}';

/// Cartões lado a lado, da mesma altura; em tela estreita, metade.
class _Grade extends StatelessWidget {
  const _Grade(this.filhos, {this.colunas = 4});
  final List<Widget> filhos;
  final int colunas;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, c) {
      final n = c.maxWidth < MedidasPainel.larguraDashboardInteira
          ? max(1, colunas ~/ 2)
          : colunas;
      return Column(
        children: [
          for (var i = 0; i < filhos.length; i += n) ...[
            if (i > 0) const SizedBox(height: TatuMedidas.entreItens),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var k = i; k < i + n; k++) ...[
                    if (k > i) const SizedBox(width: TatuMedidas.entreItens),
                    Expanded(
                      child: k < filhos.length ? filhos[k] : const SizedBox(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    },
  );
}

class _Cartao extends StatelessWidget {
  const _Cartao({required this.titulo, required this.filho});
  final String titulo;
  final Widget filho;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(TatuMedidas.margem),
    decoration: BoxDecoration(
      color: TatuColors.bg,
      borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(titulo, style: TatuTexto.grupo),
        const SizedBox(height: TatuMedidas.entreItens),
        filho,
      ],
    ),
  );
}

/// Um número com o nome em cima e a comparação embaixo.
class _Numero extends StatelessWidget {
  const _Numero(this.nome, this.valor, this.detalhe);
  final String nome, valor, detalhe;

  @override
  Widget build(BuildContext context) => _Cartao(
    titulo: nome,
    filho: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(valor, style: TatuTexto.digito),
        ),
        const SizedBox(height: 4),
        Text(detalhe, style: TatuTexto.legenda),
      ],
    ),
  );
}

class _SemDados extends StatelessWidget {
  const _SemDados([this.texto = 'Sem dados ainda.']);
  final String texto;

  @override
  Widget build(BuildContext context) => Text(texto, style: TatuTexto.detalhe);
}

/// Nome, barra e "n · x%".
class _Barra extends StatelessWidget {
  const _Barra(this.nome, this.valor, this.todo);
  final String nome;
  final int valor, todo;

  @override
  Widget build(BuildContext context) => _LinhaBarra(
    nome: nome,
    fracao: valor / todo,
    texto: '$valor · ${porcento(valor, todo)}',
  );
}

/// Uso do dia: laranja a partir de 80% do limite, com o aviso escrito.
class _Uso extends StatelessWidget {
  const _Uso(this.nome, this.valor, this.limite);
  final String nome;
  final int valor, limite;

  @override
  Widget build(BuildContext context) {
    if (limite <= 0) return _LinhaTexto(nome, '$valor · desligado');
    final perto = valor >= limite * 0.8;
    return _LinhaBarra(
      nome: nome,
      fracao: min(1, valor / limite),
      texto: '$valor de $limite${perto ? ' · perto do limite' : ''}',
      cor: perto ? TatuColors.warning : TatuColors.action,
    );
  }
}

class _LinhaBarra extends StatelessWidget {
  const _LinhaBarra({
    required this.nome,
    required this.fracao,
    required this.texto,
    this.cor = TatuColors.action,
  });
  final String nome, texto;
  final double fracao;
  final Color cor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(flex: 4, child: Text(nome, style: TatuTexto.selo)),
        Expanded(
          flex: 5,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(MedidasPainel.raioBarra),
            child: LinearProgressIndicator(
              value: fracao,
              minHeight: MedidasPainel.alturaBarra,
              color: cor,
              backgroundColor: TatuColors.surfaceGrouped,
            ),
          ),
        ),
        const SizedBox(width: TatuMedidas.entreItens),
        Expanded(flex: 4, child: Text(texto, style: TatuTexto.nota)),
      ],
    ),
  );
}

class _LinhaTexto extends StatelessWidget {
  const _LinhaTexto(this.nome, this.texto);
  final String nome, texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(flex: 4, child: Text(nome, style: TatuTexto.selo)),
        Expanded(flex: 9, child: Text(texto, style: TatuTexto.nota)),
        const SizedBox(width: TatuMedidas.entreItens),
      ],
    ),
  );
}

/// Onde falta profissional: pedidos, sem ninguém e online agora.
class _Tabela extends StatelessWidget {
  const _Tabela(this.linhas, this.nome, {this.comOnline = false});
  final List<LinhaProcura> linhas;
  final String nome;
  final bool comOnline;

  @override
  Widget build(BuildContext context) {
    if (linhas.isEmpty) return const _SemDados();
    TableRow linha(List<String> c, TextStyle primeiro, TextStyle resto) =>
        TableRow(
          children: [
            for (final (i, t) in c.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  t,
                  textAlign: i == 0 ? TextAlign.start : TextAlign.end,
                  style: i == 0 ? primeiro : resto,
                ),
              ),
          ],
        );
    return Table(
      columnWidths: const {0: FlexColumnWidth(2)},
      children: [
        linha(
          [nome, 'Pedidos', 'Sem ninguém', if (comOnline) 'Online agora'],
          TatuTexto.legenda,
          TatuTexto.legenda,
        ),
        for (final l in linhas)
          linha(
            [
              l.nome,
              '${l.pedidos}',
              '${l.semNinguem}',
              if (comOnline) '${l.online ?? 0}',
            ],
            TatuTexto.selo,
            TatuTexto.selo,
          ),
      ],
    );
  }
}

/// Pedidos por dia: uma barra por dia; passar o mouse mostra dia e número.
class GraficoDias extends StatelessWidget {
  const GraficoDias(this.dias, {super.key});
  final List<(DateTime, int)> dias;

  static String _dia(DateTime d) => '${_dois(d.day)}/${_dois(d.month)}';

  @override
  Widget build(BuildContext context) {
    final maior = dias.fold(0, (m, d) => max(m, d.$2));
    if (maior == 0) return const _SemDados();
    // Com 30 dias, uma data a cada 5 (contando de hoje para trás).
    final passo = dias.length > 10 ? 5 : 1;
    return Column(
      children: [
        SizedBox(
          height: MedidasPainel.alturaGrafico,
          child: Row(
            children: [
              for (final (dia, n) in dias)
                Expanded(
                  child: Tooltip(
                    message:
                        '${_dia(dia)} · $n ${n == 1 ? 'pedido' : 'pedidos'}',
                    child: Container(
                      color: Colors.transparent, // área toda responde
                      alignment: Alignment.bottomCenter,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (passo == 1 || n == maior)
                            Text('$n', style: TatuTexto.legenda),
                          const SizedBox(height: 4),
                          Container(
                            height: n * MedidasPainel.alturaMaiorBarra / maior,
                            constraints: const BoxConstraints(
                              maxWidth: MedidasPainel.larguraBarraDia,
                            ),
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            decoration: const BoxDecoration(
                              color: TatuColors.action,
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(MedidasPainel.raioBarra),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const Divider(height: 1),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final (i, (dia, _)) in dias.indexed)
              Expanded(
                child: (dias.length - 1 - i) % passo == 0
                    ? OverflowBox(
                        fit: OverflowBoxFit.deferToChild,
                        minWidth: 0,
                        maxWidth: MedidasPainel.larguraData,
                        child: Text(
                          _dia(dia),
                          textAlign: TextAlign.center,
                          style: TatuTexto.legenda,
                        ),
                      )
                    : const SizedBox(),
              ),
          ],
        ),
      ],
    );
  }
}
