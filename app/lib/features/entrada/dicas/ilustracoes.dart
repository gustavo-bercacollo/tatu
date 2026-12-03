import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/dicas.dart';
import '../../../shared/widgets/avatar_iniciais.dart';
import '../../../shared/widgets/icone_profissao.dart';

/// Ilustrações das dicas, desenhadas em código (sem imagem). As de
/// [IlustracaoDica.animadas] repetem em ciclos de 2,5 s.
class IlustracaoDica extends StatefulWidget {
  const IlustracaoDica(this.tipo, {super.key});

  final IlustracaoTipo tipo;

  /// Desligado nos testes e capturas (a repetição não deixa "assentar").
  static bool animar = true;

  static const animadas = {
    IlustracaoTipo.aceita,
    IlustracaoTipo.cresceu,
    IlustracaoTipo.espera,
    IlustracaoTipo.pedirDeNovo,
    IlustracaoTipo.codigo,
  };

  @override
  State<IlustracaoDica> createState() => _IlustracaoDicaState();
}

class _IlustracaoDicaState extends State<IlustracaoDica>
    with SingleTickerProviderStateMixin {
  late final _ciclo = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2500),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // "Reduzir movimento" deixa o desenho parado.
    final anima =
        IlustracaoDica.animar &&
        IlustracaoDica.animadas.contains(widget.tipo) &&
        !MediaQuery.disableAnimationsOf(context);
    if (anima) {
      if (!_ciclo.isAnimating) _ciclo.repeat();
    } else {
      _ciclo
        ..stop()
        // Parada no quadro do desenho (a espera, com o pino dentro).
        ..value = widget.tipo == IlustracaoTipo.espera ? 0 : 1;
    }
  }

  @override
  void dispose() {
    _ciclo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: 176,
      child: AnimatedBuilder(
        animation: _ciclo,
        builder: (context, _) => Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: _desenho(_ciclo.value),
          ),
        ),
      ),
    ),
  );

  Widget _desenho(double t) => switch (widget.tipo) {
    IlustracaoTipo.aceita => _aceita(t),
    IlustracaoTipo.fotos => _fotos(),
    IlustracaoTipo.visita => _visita(),
    IlustracaoTipo.valor => _valor(),
    IlustracaoTipo.cresceu => _cresceu(t),
    IlustracaoTipo.garantido => _garantido(),
    IlustracaoTipo.espera => _espera(t),
    IlustracaoTipo.fora => _fora(),
    IlustracaoTipo.deNovo => _deNovo(),
    IlustracaoTipo.fixo => _fixo(),
    IlustracaoTipo.descreva => _descreva(),
    IlustracaoTipo.perfil => _perfil(),
    IlustracaoTipo.pedirDeNovo => _pedirDeNovo(t),
    IlustracaoTipo.combinado => _combinado(),
    IlustracaoTipo.cancelar => _cancelar(),
    IlustracaoTipo.codigo => _codigo(t),
    IlustracaoTipo.peloApp => _fora(const [
      'Garantia',
      'Proteção',
      'Avaliação',
    ]),
    IlustracaoTipo.mulheres => _mulheres(),
    IlustracaoTipo.algoErrado => _algoErrado(),
    IlustracaoTipo.garantia => _garantia(),
  };
}

const _forte = TextStyle(fontSize: 14, fontWeight: FontWeight.w600);

Widget _circulo(Widget filho, {double tamanho = 60}) => Container(
  width: tamanho,
  height: tamanho,
  alignment: Alignment.center,
  decoration: const BoxDecoration(
    color: TatuColors.surfaceGrouped,
    shape: BoxShape.circle,
  ),
  child: filho,
);

Widget _selo(bool certo, {double tamanho = 24}) => Container(
  width: tamanho,
  height: tamanho,
  decoration: BoxDecoration(
    color: certo ? TatuColors.online : TatuColors.danger,
    shape: BoxShape.circle,
  ),
  child: Icon(
    certo ? TablerIcons.check : TablerIcons.x,
    size: tamanho * 0.65,
    color: TatuColors.onAction,
  ),
);

/// O check e o "Aceitou: 8 s" aparecem no profissional do meio.
Widget _aceita(double t) {
  final aceitou = t >= 0.35;
  Widget pro(String nome, bool meio) => SizedBox(
    width: 110,
    child: Column(
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            AvatarIniciais(nome: nome, tamanho: 52),
            if (meio && aceitou)
              Positioned(right: -6, top: -6, child: _selo(true, tamanho: 22)),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: ShapeDecoration(
            color: meio && aceitou
                ? TatuColors.onlineSoft
                : TatuColors.surfaceGrouped,
            shape: const StadiumBorder(),
          ),
          child: Text(
            meio && aceitou ? 'Aceitou: 8 s' : '…',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: meio && aceitou
                  ? TatuColors.onlineTexto
                  : TatuColors.textDisabled,
            ),
          ),
        ),
      ],
    ),
  );
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      pro('Rafael Lima', false),
      pro('Luiza Souza', true),
      pro('Marcos Alves', false),
    ],
  );
}

Widget _fotos() {
  Widget foto(bool certo, Widget filho, String rotulo) => Column(
    children: [
      Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 130,
            height: 96,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: TatuColors.surfaceGrouped,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: TatuColors.contornoClaro),
            ),
            child: filho,
          ),
          Positioned(right: -8, top: -8, child: _selo(certo)),
        ],
      ),
      const SizedBox(height: 10),
      Text(
        rotulo,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: certo ? TatuColors.onlineTexto : TatuColors.danger,
        ),
      ),
    ],
  );
  return Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 20,
    children: [
      foto(
        true,
        const IconeProfissao('Encanador', tamanho: 40),
        'Trabalho pronto',
      ),
      foto(
        false,
        const Icon(TablerIcons.user, size: 56, color: TatuColors.textDisabled),
        'Rosto de pessoa',
      ),
    ],
  );
}

Widget _visita() {
  const traco = Text(
    ' - - - ',
    style: TextStyle(color: TatuColors.textDisabled),
  );
  return Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _circulo(const Icon(TablerIcons.home, size: 24)),
          traco,
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: const ShapeDecoration(
              color: TatuColors.action,
              shape: StadiumBorder(),
            ),
            child: Text(
              'Visita R\$ 40',
              style: _forte.copyWith(color: TatuColors.onAction),
            ),
          ),
          traco,
          _circulo(const Icon(TablerIcons.map_pin, size: 24)),
        ],
      ),
      const SizedBox(height: 24),
      const Text('paga a ida e o seu tempo', style: TatuTexto.nota),
    ],
  );
}

Widget _valor() => Container(
  width: 300,
  padding: const EdgeInsets.all(18),
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(18),
    border: Border.all(color: TatuColors.action, width: 1.5),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text('Visita R\$ 40 · Serviço R\$ 150', style: TatuTexto.nota),
      const SizedBox(height: 4),
      const Text(
        'R\$ 190,00',
        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: TatuColors.onlineSoft,
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Row(
          children: [
            Icon(TablerIcons.check, size: 18, color: TatuColors.onlineTexto),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Inclui troca do sifão\ne vedação da pia',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: TatuColors.onlineTexto,
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  ),
);

/// A seta corre e o valor muda de R$ 190 para R$ 260.
Widget _cresceu(double t) {
  final seta = (t / 0.5).clamp(0.0, 1.0);
  final mudou = t >= 0.5;
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: TatuColors.surfaceGrouped,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Text(
          'R\$ 190',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: TatuColors.textSecondary,
          ),
        ),
      ),
      SizedBox(width: 80, height: 24, child: CustomPaint(painter: _Seta(seta))),
      Container(
        width: 120,
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: TatuColors.action, width: 1.5),
        ),
        child: Column(
          children: [
            const Text('Novo valor', style: TatuTexto.nota),
            Text(
              mudou ? 'R\$ 260' : 'R\$ 190',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            Opacity(
              opacity: mudou ? 1 : 0,
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    TablerIcons.check,
                    size: 12,
                    color: TatuColors.onlineTexto,
                  ),
                  SizedBox(width: 3),
                  Text(
                    'aprovado no app',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: TatuColors.onlineTexto,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _Seta extends CustomPainter {
  const _Seta(this.avanco);

  final double avanco;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = TatuColors.action
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final y = size.height / 2;
    final x = 12 + (size.width - 24) * avanco;
    canvas
      ..drawLine(Offset(12, y), Offset(x, y), p)
      ..drawLine(Offset(x - 7, y - 7), Offset(x, y), p)
      ..drawLine(Offset(x - 7, y + 7), Offset(x, y), p);
  }

  @override
  bool shouldRepaint(_Seta old) => old.avanco != avanco;
}

Widget _garantido() {
  Widget caixa(
    Color fundo,
    Color cor,
    IconData icone,
    String texto, [
    String? direita,
  ]) => Container(
    width: 310,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    decoration: BoxDecoration(
      color: fundo,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        Icon(icone, size: 20, color: cor),
        const SizedBox(width: 10),
        Expanded(
          child: Text(texto, style: _forte.copyWith(color: cor)),
        ),
        if (direita != null)
          Text(direita, style: TextStyle(fontSize: 13, color: cor)),
      ],
    ),
  );
  return Column(
    mainAxisSize: MainAxisSize.min,
    spacing: 16,
    children: [
      caixa(
        TatuColors.warningSoft,
        TatuColors.warningTexto,
        TablerIcons.clock,
        'Aguardando o pagamento',
        'espere',
      ),
      caixa(
        TatuColors.onlineSoft,
        TatuColors.onlineTexto,
        TablerIcons.circle_check_filled,
        'Pagamento garantido · pode ir',
      ),
    ],
  );
}

/// O relógio corre e para quando o pino sai do círculo de 200 m.
Widget _espera(double t) {
  // Até 60% do ciclo o pino está dentro; depois sai e o relógio para.
  final corre = (t / 0.6).clamp(0.0, 1.0);
  final sai = ((t - 0.6) / 0.25).clamp(0.0, 1.0);
  final segundos = 372 + (corre * 48).round();
  final relogio =
      '${segundos ~/ 60}:${(segundos % 60).toString().padLeft(2, '0')}';
  final cor = sai > 0 ? TatuColors.warning : TatuColors.action;
  return Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 40,
    children: [
      SizedBox(
        width: 118,
        height: 118,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: segundos / 600,
              strokeWidth: 9,
              color: cor,
              backgroundColor: TatuColors.circle,
            ),
            Center(
              child: Text(
                relogio,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 120,
            height: 100,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    color: TatuColors.onlineSoft,
                    shape: BoxShape.circle,
                    border: Border.all(color: TatuColors.chevron),
                  ),
                ),
                Transform.translate(
                  offset: Offset(62 * sai, 0),
                  child: Icon(
                    TablerIcons.map_pin,
                    size: 26,
                    color: sai > 0
                        ? TatuColors.warningTexto
                        : TatuColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const Text('até 200 m', style: TatuTexto.nota),
        ],
      ),
    ],
  );
}

Widget _fora([
  List<String> itens = const ['Pagamento', 'Avaliação', 'Deslocamento'],
]) {
  Widget coluna(bool app) => Container(
    width: 150,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: TatuColors.surfaceGrouped,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      children: [
        Text(
          app ? 'No app' : 'Por fora',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: app ? TatuColors.onlineTexto : TatuColors.danger,
          ),
        ),
        for (final item in itens)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              children: [
                Icon(
                  app ? TablerIcons.check : TablerIcons.x,
                  size: 16,
                  color: app ? TatuColors.onlineTexto : TatuColors.danger,
                ),
                const SizedBox(width: 8),
                Text(item, style: const TextStyle(fontSize: 13)),
              ],
            ),
          ),
      ],
    ),
  );
  return Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 10,
    children: [coluna(true), coluna(false)],
  );
}

Widget _deNovo() {
  Widget item(IconData icone, String nome) => SizedBox(
    width: 106,
    child: Column(
      children: [
        _circulo(Icon(icone, size: 24)),
        const SizedBox(height: 14),
        Text(nome, style: _forte),
      ],
    ),
  );
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      item(TablerIcons.clock, 'Na hora'),
      item(TablerIcons.sparkles, 'Limpo'),
      item(TablerIcons.message_circle, 'Explica'),
    ],
  );
}

Widget _fixo() => Column(
  mainAxisSize: MainAxisSize.min,
  children: [
    Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        for (final (i, d) in const ['S', 'T', 'Q', 'Q', 'S', 'S', 'D'].indexed)
          Container(
            width: 38,
            height: 70,
            padding: const EdgeInsets.only(top: 14),
            decoration: BoxDecoration(
              color: i == 1 || i == 4
                  ? TatuColors.action
                  : TatuColors.surfaceGrouped,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Text(
                  d,
                  style: _forte.copyWith(
                    color: i == 1 || i == 4
                        ? TatuColors.onAction
                        : TatuColors.textSecondary,
                  ),
                ),
                if (i == 1 || i == 4)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Icon(
                      TablerIcons.check,
                      size: 18,
                      color: TatuColors.onAction,
                    ),
                  ),
              ],
            ),
          ),
      ],
    ),
    const SizedBox(height: 22),
    const Text('até 2 dias por semana na mesma casa', style: TatuTexto.nota),
  ],
);

// ---------- Cliente (RN-281) ----------

Widget _balao(String texto, {bool escuro = false}) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
  decoration: BoxDecoration(
    color: escuro ? TatuColors.action : TatuColors.surfaceGrouped,
    borderRadius: BorderRadius.circular(18),
  ),
  child: Text(
    texto,
    style: TextStyle(
      fontSize: 14,
      height: 1.4,
      color: escuro ? TatuColors.onAction : TatuColors.textPrimary,
    ),
  ),
);

Widget _marcado(bool certo, Widget filho) => Stack(
  clipBehavior: Clip.none,
  children: [
    filho,
    Positioned(right: -10, top: -10, child: _selo(certo)),
  ],
);

Widget _miniFoto(double largura, double altura) => Container(
  width: largura,
  height: altura,
  decoration: BoxDecoration(
    color: TatuColors.surfaceGrouped,
    borderRadius: BorderRadius.circular(12),
  ),
  child: const Icon(TablerIcons.photo, color: TatuColors.textSecondary),
);

Widget _descreva() => SizedBox(
  width: 310,
  child: Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _marcado(false, _balao('tá quebrado')),
      const SizedBox(height: 2),
      Align(
        alignment: Alignment.centerRight,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _marcado(
              true,
              _balao(
                'A torneira da cozinha\npinga embaixo da pia',
                escuro: true,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _miniFoto(56, 40),
                const SizedBox(width: 10),
                Text(
                  '+ foto',
                  style: _forte.copyWith(color: TatuColors.onlineTexto),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  ),
);

Widget _numeroDica(int n) => Container(
  width: 28,
  height: 28,
  alignment: Alignment.center,
  decoration: const BoxDecoration(
    color: TatuColors.action,
    shape: BoxShape.circle,
  ),
  child: Text('$n', style: _forte.copyWith(color: TatuColors.onAction)),
);

Widget _perfil() => SizedBox(
  width: 310,
  child: Column(
    mainAxisSize: MainAxisSize.min,
    spacing: 18,
    children: [
      Row(
        children: [
          const AvatarIniciais(nome: 'Luiza Souza', tamanho: 56),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Luiza Souza',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(width: 6),
                    Icon(
                      TablerIcons.rosette_discount_check_filled,
                      size: 18,
                      color: TatuColors.verified,
                    ),
                  ],
                ),
                Row(
                  children: [
                    Icon(
                      TablerIcons.star_filled,
                      size: 14,
                      color: TatuColors.textSecondary,
                    ),
                    SizedBox(width: 4),
                    Text('4,9 · 230 serviços', style: TatuTexto.nota),
                  ],
                ),
              ],
            ),
          ),
          _numeroDica(1),
        ],
      ),
      Row(
        children: [
          for (var i = 0; i < 3; i++) ...[
            _miniFoto(76, 64),
            const SizedBox(width: 8),
          ],
          const Spacer(),
          _numeroDica(2),
        ],
      ),
    ],
  ),
);

Widget _caixa(Widget filho) => Container(
  width: 320,
  padding: const EdgeInsets.all(16),
  decoration: BoxDecoration(
    color: TatuColors.surfaceGrouped,
    borderRadius: BorderRadius.circular(18),
  ),
  child: filho,
);

/// O dedo toca em "Pedir de novo": o botão afunda e a onda aparece.
Widget _pedirDeNovo(double t) {
  final toque = t > 0.35 && t < 0.6;
  Widget pilula(String texto, {bool escuro = false}) => Container(
    height: 40,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    decoration: ShapeDecoration(
      color: escuro ? TatuColors.action : TatuColors.bg,
      shape: const StadiumBorder(),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (escuro) ...[
          const Icon(TablerIcons.refresh, size: 18, color: TatuColors.onAction),
          const SizedBox(width: 8),
        ],
        Text(
          texto,
          style: _forte.copyWith(
            color: escuro ? TatuColors.onAction : TatuColors.textPrimary,
          ),
        ),
      ],
    ),
  );
  return _caixa(
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Row(
          children: [
            AvatarIniciais(nome: 'Luiza Souza', tamanho: 36),
            SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Luiza Souza', style: _forte),
                Text('Encanadora · 04 nov', style: TatuTexto.nota),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                Transform.scale(
                  scale: toque ? 0.93 : 1,
                  child: pilula('Pedir de novo', escuro: true),
                ),
                if (toque)
                  Positioned(
                    right: 18,
                    bottom: -10,
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: TatuColors.textSecondary.withValues(alpha: 0.35),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 10),
            pilula('Tornar fixa'),
          ],
        ),
      ],
    ),
  );
}

Widget _combinado() => Container(
  width: 300,
  padding: const EdgeInsets.all(16),
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(18),
    border: Border.all(color: TatuColors.action, width: 1.5),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text('Visita R\$ 40 · Serviço R\$ 150', style: TatuTexto.nota),
      const SizedBox(height: 4),
      const Text(
        'R\$ 190,00',
        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 10),
      Container(
        height: 40,
        alignment: Alignment.center,
        decoration: const ShapeDecoration(
          color: TatuColors.action,
          shape: StadiumBorder(),
        ),
        child: Text(
          'Confirmar valor',
          style: _forte.copyWith(color: TatuColors.onAction),
        ),
      ),
      const SizedBox(height: 8),
      const Row(
        children: [
          Icon(TablerIcons.lock, size: 14, color: TatuColors.textSecondary),
          SizedBox(width: 6),
          Text('nada muda sem você aprovar', style: TatuTexto.nota),
        ],
      ),
    ],
  ),
);

Widget _cancelar() {
  Widget barra(double largura, Color cor) => Container(
    width: largura,
    height: 14,
    decoration: BoxDecoration(
      color: cor,
      borderRadius: BorderRadius.circular(7),
    ),
  );
  return SizedBox(
    width: 310,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Saiu', style: _forte),
        const SizedBox(height: 8),
        SizedBox(
          width: 310,
          height: 18,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Positioned(left: 4, child: barra(100, TatuColors.online)),
              Positioned(left: 108, child: barra(200, TatuColors.warning)),
              const CircleAvatar(radius: 9, backgroundColor: TatuColors.action),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 108,
              child: Text(
                '2 min grátis',
                textAlign: TextAlign.center,
                style: _forte.copyWith(color: TatuColors.onlineTexto),
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    'só o deslocamento',
                    style: _forte.copyWith(color: TatuColors.warningTexto),
                  ),
                  const Text('até R\$ 20', style: TatuTexto.nota),
                ],
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

/// O código aparece e o balão "Me manda o código?" é riscado.
Widget _codigo(double t) {
  final aparece = (t / 0.3).clamp(0.0, 1.0);
  final risco = ((t - 0.45) / 0.25).clamp(0.0, 1.0);
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 170,
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: BoxDecoration(
          color: TatuColors.surfaceGrouped,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          children: [
            const Text('Seu código', style: TatuTexto.nota),
            Opacity(
              opacity: aparece,
              child: const Text(
                '0417',
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 4,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Opacity(opacity: aparece, child: _selo(true)),
          ],
        ),
      ),
      const SizedBox(width: 24),
      _marcado(
        false,
        CustomPaint(
          foregroundPainter: _Risco(risco),
          child: _balao('Me manda\no código?'),
        ),
      ),
    ],
  );
}

class _Risco extends CustomPainter {
  const _Risco(this.avanco);

  final double avanco;

  @override
  void paint(Canvas canvas, Size size) {
    if (avanco <= 0) return;
    final de = Offset(10, size.height - 10);
    final ate = Offset(size.width - 10, 10);
    canvas.drawLine(
      de,
      Offset.lerp(de, ate, avanco)!,
      Paint()
        ..color = TatuColors.danger
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_Risco old) => old.avanco != avanco;
}

Widget _mulheres() => SizedBox(
  width: 310,
  child: Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text('Perfil → Segurança', style: TatuTexto.nota),
      const SizedBox(height: 12),
      _caixa(
        Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Só profissionais mulheres', style: _forte),
                  Text('Vale para todos os pedidos', style: TatuTexto.nota),
                ],
              ),
            ),
            Container(
              width: 52,
              height: 32,
              padding: const EdgeInsets.all(2),
              alignment: Alignment.centerRight,
              decoration: const ShapeDecoration(
                color: TatuColors.online,
                shape: StadiumBorder(),
              ),
              child: const CircleAvatar(
                radius: 14,
                backgroundColor: TatuColors.bg,
              ),
            ),
          ],
        ),
      ),
    ],
  ),
);

Widget _algoErrado() {
  Widget passo(IconData icone, String nome) => SizedBox(
    width: 100,
    child: Column(
      children: [
        _circulo(Icon(icone, size: 24)),
        const SizedBox(height: 10),
        FittedBox(child: Text(nome, style: _forte)),
      ],
    ),
  );
  return Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          passo(TablerIcons.message_circle, 'Você avisa'),
          passo(TablerIcons.refresh, 'Ela resolve'),
          passo(TablerIcons.shield_check, 'Se não, o Tatu'),
        ],
      ),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 7),
        decoration: const ShapeDecoration(
          color: TatuColors.onlineSoft,
          shape: StadiumBorder(),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              TablerIcons.lock,
              size: 16,
              color: TatuColors.onlineTexto,
            ),
            const SizedBox(width: 10),
            Text(
              'dinheiro guardado',
              style: _forte.copyWith(color: TatuColors.onlineTexto),
            ),
          ],
        ),
      ),
    ],
  );
}

Widget _garantia() => _caixa(
  Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      const Text('Recibo · Encanadora · 04 nov', style: TatuTexto.nota),
      const SizedBox(height: 4),
      const Text(
        'R\$ 190,00',
        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: TatuColors.onlineSoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(
              TablerIcons.shield_check,
              size: 20,
              color: TatuColors.onlineTexto,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Retorno sem custo\naté 02 fev (90 dias)',
                style: _forte.copyWith(color: TatuColors.onlineTexto),
              ),
            ),
          ],
        ),
      ),
    ],
  ),
);
