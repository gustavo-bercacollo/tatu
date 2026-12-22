import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import '../../data/plano_fixo.dart' show diaMes;
import '../../data/retorno.dart' show OpcaoHorario, PeriodoDia, nomeDoDia;
import '../../data/retorno_v98.dart';
import 'folha.dart';

/// RN-213: o pop-up de horário do retorno, único jeito de escolher horário.
/// São duas formas do mesmo conteúdo, para cliente e profissional:
/// [FolhaMarcarHorarios] (marca quantos quiser) e [FolhaEscolherHorario]
/// (escolhe um dos oferecidos e a hora). Vão dentro de `mostrarFolha`.

/// Molde da folha: título e botão sempre à vista; o meio rola se a tela
/// for pequena ou a letra, grande.
class _Molde extends StatelessWidget {
  const _Molde({
    required this.titulo,
    required this.detalhe,
    required this.meio,
    required this.botao,
    required this.onBotao,
    this.acao,
    this.onAcao,
    this.nota,
    this.link,
    this.onLink,
  });

  final String titulo;
  final String detalhe;
  final String? acao;
  final VoidCallback? onAcao;
  final List<Widget> meio;
  final String? nota;
  final String botao;
  final VoidCallback? onBotao;
  final String? link;
  final VoidCallback? onLink;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          TatuMedidas.margem,
          8,
          TatuMedidas.margem,
          8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AlcaFolha(),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(titulo, style: TatuTexto.tituloFolha),
                  ),
                ),
                if (acao != null)
                  Semantics(
                    button: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onAcao,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 0, 8),
                        child: Text(
                          acao!,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(detalhe, style: TatuTexto.apoio),
                    const SizedBox(height: 8),
                    ...meio,
                    if (nota != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        nota!,
                        textAlign: TextAlign.center,
                        style: TatuTexto.apoioMenor,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(onPressed: onBotao, child: Text(botao)),
            if (link != null)
              TextButton(
                onPressed: onLink,
                style: TextButton.styleFrom(
                  foregroundColor: TatuColors.textPrimary,
                  minimumSize: const Size.fromHeight(TatuMedidas.alturaCelula),
                  textStyle: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                child: Text(link!, textAlign: TextAlign.center),
              )
            else
              const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

/// Como fica cada quadradinho do calendário.
enum _Celula {
  livre(null),
  marcada('marcado'),
  pode('pode'),
  apagada('não dá');

  const _Celula(this.fala);

  /// Leitor de tela: "Amanhã, manhã, marcado".
  final String? fala;
}

/// 7 dias × manhã, tarde e noite.
class _Calendario extends StatelessWidget {
  const _Calendario({
    required this.agora,
    required this.celula,
    required this.onTocar,
  });

  final DateTime agora;
  final _Celula Function(OpcaoHorario) celula;
  final ValueChanged<OpcaoHorario> onTocar;

  @override
  Widget build(BuildContext context) {
    Widget linha(Widget dia, Widget Function(PeriodoDia) cada) => Row(
      children: [
        SizedBox(width: TatuMedidas.larguraDiaPopup, child: dia),
        for (final (i, p) in PeriodoDia.values.indexed) ...[
          if (i > 0) const SizedBox(width: TatuMedidas.vaoCelula),
          Expanded(child: cada(p)),
        ],
      ],
    );
    return Column(
      children: [
        linha(
          const SizedBox.shrink(),
          (p) => Column(
            children: [
              FittedBox(
                child: Text(
                  p.nome,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              FittedBox(child: Text(p.faixa, style: _pequeno)),
            ],
          ),
        ),
        for (final d in diasDoRetorno(agora)) ...[
          const SizedBox(height: TatuMedidas.vaoCelula),
          linha(
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nomeDoDia(d, agora),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(diaMes(d), style: _pequeno),
                ],
              ),
            ),
            (p) => _quadrado(OpcaoHorario(d, p)),
          ),
        ],
      ],
    );
  }

  static const _pequeno = TextStyle(fontSize: 12, color: TatuColors.textoApoio);

  Widget _quadrado(OpcaoHorario o) {
    final c = celula(o);
    final apagada = c == _Celula.apagada;
    return Semantics(
      button: !apagada,
      enabled: !apagada,
      selected: c == _Celula.marcada,
      label: [
        nomeDoDia(o.dia, agora),
        o.periodo.nome.toLowerCase(),
        ?c.fala,
      ].join(', '),
      excludeSemantics: true,
      onTap: apagada ? null : () => onTocar(o),
      child: _Caixa(
        marcada: c == _Celula.marcada,
        apagada: apagada,
        raio: TatuMedidas.raioHorario,
        onTap: apagada ? null : () => onTocar(o),
        child: switch (c) {
          _Celula.marcada => const Icon(
            TablerIcons.check,
            size: 18,
            color: TatuColors.onAction,
          ),
          _Celula.pode => const Text('Pode', style: _Caixa.texto),
          _ => null,
        },
      ),
    );
  }
}

class _Caixa extends StatelessWidget {
  const _Caixa({
    required this.marcada,
    required this.onTap,
    this.apagada = false,
    this.raio = TatuMedidas.raioCaixaHora,
    this.child,
  });

  static const texto = TextStyle(fontSize: 14, fontWeight: FontWeight.w600);

  final bool marcada;
  final bool apagada;
  final double raio;
  final VoidCallback? onTap;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Material(
    color: marcada
        ? TatuColors.action
        : apagada
        ? TatuColors.celulaApagada
        : TatuColors.celula,
    borderRadius: BorderRadius.circular(raio),
    child: InkWell(
      borderRadius: BorderRadius.circular(raio),
      onTap: onTap,
      child: SizedBox(
        height: TatuMedidas.alturaCelula,
        child: Center(
          child: FittedBox(fit: BoxFit.scaleDown, child: child),
        ),
      ),
    ),
  );
}

/// "Quando dá para você?": quem oferece marca quantos quiser, sem limite.
class FolhaMarcarHorarios extends StatefulWidget {
  const FolhaMarcarHorarios({
    super.key,
    required this.titulo,
    required this.detalhe,
    required this.botao,
    required this.agora,
    required this.onPronto,
    this.inicial = const [],
    this.nota,
    this.link,
    this.onLink,
  });

  final String titulo;
  final String detalhe;
  final String botao;
  final DateTime agora;
  final List<OpcaoHorario> inicial;

  /// Os marcados, na ordem do calendário (nunca vazio).
  final ValueChanged<List<OpcaoHorario>> onPronto;
  final String? nota;
  final String? link;
  final VoidCallback? onLink;

  @override
  State<FolhaMarcarHorarios> createState() => _FolhaMarcarHorariosState();
}

class _FolhaMarcarHorariosState extends State<FolhaMarcarHorarios> {
  late final _livres = horariosLivres(widget.agora);
  late final _marcados = {
    for (final o in widget.inicial)
      if (_livres.contains(o)) o,
  };

  @override
  Widget build(BuildContext context) {
    final todos = _livres.isNotEmpty && _marcados.length == _livres.length;
    return _Molde(
      titulo: widget.titulo,
      detalhe: widget.detalhe,
      acao: todos ? 'Limpar' : 'Marcar todos',
      onAcao: () =>
          setState(() => todos ? _marcados.clear() : _marcados.addAll(_livres)),
      meio: [
        _Calendario(
          agora: widget.agora,
          celula: (o) => _marcados.contains(o)
              ? _Celula.marcada
              : _livres.contains(o)
              ? _Celula.livre
              : _Celula.apagada,
          onTocar: (o) => setState(
            () =>
                _marcados.contains(o) ? _marcados.remove(o) : _marcados.add(o),
          ),
        ),
      ],
      nota: widget.nota,
      botao: widget.botao,
      onBotao: _marcados.isEmpty
          ? null
          : () => widget.onPronto([
              for (final o in _livres)
                if (_marcados.contains(o)) o,
            ]),
      link: widget.link,
      onLink: widget.onLink,
    );
  }
}

/// "Quando você volta?": quem responde toca num período oferecido e na hora.
/// Com um só período, ele já vem marcado.
class FolhaEscolherHorario extends StatefulWidget {
  const FolhaEscolherHorario({
    super.key,
    required this.titulo,
    required this.detalhe,
    required this.agora,
    required this.oferecidos,
    required this.verbo,
    required this.onEscolher,
    this.link,
    this.onLink,
  });

  final String titulo;
  final String detalhe;
  final DateTime agora;
  final List<OpcaoHorario> oferecidos;

  /// "Volto" ou "Fica": o botão diz a escolha ("Volto amanhã, 9h").
  final String verbo;
  final ValueChanged<DateTime> onEscolher;
  final String? link;
  final VoidCallback? onLink;

  @override
  State<FolhaEscolherHorario> createState() => _FolhaEscolherHorarioState();
}

class _FolhaEscolherHorarioState extends State<FolhaEscolherHorario> {
  late final _podem = [
    for (final o in widget.oferecidos)
      if (horasLivres(o, widget.agora).isNotEmpty) o,
  ];
  late OpcaoHorario? _periodo = _podem.length == 1 ? _podem.single : null;
  int? _hora;

  @override
  Widget build(BuildContext context) {
    final periodo = _periodo;
    final quando = periodo == null || _hora == null ? null : periodo.as(_hora!);
    return _Molde(
      titulo: widget.titulo,
      detalhe: widget.detalhe,
      meio: [
        _Calendario(
          agora: widget.agora,
          celula: (o) => o == periodo
              ? _Celula.marcada
              : _podem.contains(o)
              ? _Celula.pode
              : _Celula.apagada,
          onTocar: (o) => setState(() {
            if (o != _periodo) _hora = null;
            _periodo = o;
          }),
        ),
        if (periodo != null) ...[
          const SizedBox(height: 12),
          const Text(
            'Que horas?',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final h in horasLivres(periodo, widget.agora))
                Semantics(
                  button: true,
                  selected: h == _hora,
                  label: '$h horas',
                  excludeSemantics: true,
                  onTap: () => setState(() => _hora = h),
                  child: SizedBox(
                    width: TatuMedidas.larguraHora,
                    child: _Caixa(
                      marcada: h == _hora,
                      onTap: () => setState(() => _hora = h),
                      child: Text(
                        '${h}h',
                        style: _Caixa.texto.copyWith(
                          fontSize: 15,
                          color: h == _hora ? TatuColors.onAction : null,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
      ],
      botao: quando == null
          ? 'Escolha um horário'
          : '${widget.verbo} ${quandoVolta(quando, widget.agora)}',
      onBotao: quando == null ? null : () => widget.onEscolher(quando),
      link: widget.link,
      onLink: widget.onLink,
    );
  }
}
