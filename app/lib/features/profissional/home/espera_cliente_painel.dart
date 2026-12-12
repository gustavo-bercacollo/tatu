import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../core/theme/tatu_theme.dart';
import '../../../data/espera_cliente.dart';
import '../../../data/servico_profissional.dart';
import '../../../shared/widgets/icone_profissao.dart';

/// "a Ana" / "o Pedro".
String _artigoNome(ChamadoNovo c) =>
    '${c.feminino ? 'a' : 'o'} ${c.primeiroNome}';

/// P22b · RN-302: conteúdo do painel do Início enquanto o cliente escolhe.
class PainelEspera extends StatelessWidget {
  const PainelEspera({super.key, required this.chamado});

  final ChamadoNovo chamado;

  @override
  Widget build(BuildContext context) {
    final c = chamado;
    final km = c.distanciaKm.toStringAsFixed(1).replaceAll('.', ',');
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const RelogioEspera(),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Aguardando ${_artigoNome(c)}',
                    style: TatuTexto.tituloFolha,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${c.feminino ? 'Ela' : 'Ele'} está vendo seu perfil.',
                    style: TatuTexto.detalhe,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: TatuMedidas.entreItens + 4),
        // Resumo sem o endereço exato (RN-28): só o bairro.
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: TatuColors.surfaceGrouped,
            borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
          ),
          child: Row(
            children: [
              IconeProfissaoCirculo(c.profissao, fundo: TatuColors.bg),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.profissao.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                        color: TatuColors.onlineTexto,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      c.titulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      c.distancia
                          ? 'À distância'
                          : '${c.bairro} · $km km · ${c.minutos} min',
                      style: TatuTexto.detalhe,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: TatuMedidas.entreItens + 4),
        // RN-302: enquanto espera, não chegam outros chamados.
        const Text(
          'Enquanto espera, você não recebe outros chamados.',
          style: TatuTexto.nota,
        ),
        const SizedBox(height: TatuMedidas.entreItens),
        FilledButton(
          style: tatuBotaoSecundario(),
          onPressed: esperaCliente.desistir,
          child: const Text('Desistir'),
        ),
      ],
    );
  }
}

/// Relógio redondo dos 3 minutos (RN-302). [pequeno]: na faixa preta.
class RelogioEspera extends StatelessWidget {
  const RelogioEspera({super.key, this.pequeno = false});

  final bool pequeno;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    // const: se redesenha sozinho a cada segundo.
    listenable: esperaCliente,
    builder: (context, _) => _relogio(),
  );

  Widget _relogio() {
    final lado = pequeno
        ? TatuMedidas.relogioEsperaPequeno
        : TatuMedidas.relogioEspera;
    return SizedBox.square(
      dimension: lado,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CircularProgressIndicator(
              value: esperaCliente.fracao,
              strokeWidth: pequeno ? 3 : 4,
              color: pequeno ? TatuColors.onAction : TatuColors.action,
              backgroundColor: pequeno
                  ? TatuColors.ligacaoBotao
                  : TatuColors.trilho,
            ),
          ),
          if (!pequeno)
            Text(
              relogioEspera(esperaCliente.restante),
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
        ],
      ),
    );
  }
}

/// P22e · RN-305: "A [cliente] escolheu outro profissional." com X.
class AvisoEscolheuOutro extends StatelessWidget {
  const AvisoEscolheuOutro({super.key, required this.chamado});

  final ChamadoNovo chamado;

  @override
  Widget build(BuildContext context) {
    final nome = _artigoNome(chamado);
    return _AvisoEspera(
      titulo:
          '${nome[0].toUpperCase()}${nome.substring(1)} escolheu '
          'outro profissional.',
      texto: 'Não conta contra você.',
    );
  }
}

/// Issue #169: o aceite não chegou ao servidor.
class AvisoAceiteSemInternet extends StatelessWidget {
  const AvisoAceiteSemInternet({super.key, required this.chamado});

  final ChamadoNovo chamado;

  @override
  Widget build(BuildContext context) => _AvisoEspera(
    titulo: 'Sem internet. O chamado d${_artigoNome(chamado)} não foi aceito.',
    texto: 'Não conta contra você.',
  );
}

class _AvisoEspera extends StatelessWidget {
  const _AvisoEspera({required this.titulo, required this.texto});

  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: TatuColors.surfaceGrouped,
        borderRadius: BorderRadius.circular(TatuMedidas.raioCampo),
      ),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: 'Fechar aviso',
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: esperaCliente.fecharAviso,
              child: Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: TatuColors.bg,
                  shape: BoxShape.circle,
                ),
                child: const Icon(TablerIcons.x, size: 16),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(texto, style: TatuTexto.nota),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// P22c · RN-303: nas outras abas, faixa preta no topo "Aguardando a Ana
/// · 2:15 ›" que volta para o painel. Some quando o cliente responde.
class ComFaixaEspera extends StatelessWidget {
  const ComFaixaEspera({super.key, required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: esperaCliente,
    builder: (context, _) {
      final c = esperaCliente.chamado;
      if (c == null) return child;
      final mq = MediaQuery.of(context);
      const espaco = TatuMedidas.alturaFaixaEspera + 8;
      return Stack(
        children: [
          // A tela desce para dar lugar à faixa.
          MediaQuery(
            data: mq.copyWith(
              padding: mq.padding.copyWith(top: mq.padding.top + espaco),
              viewPadding: mq.viewPadding.copyWith(
                top: mq.viewPadding.top + espaco,
              ),
            ),
            child: child,
          ),
          Positioned(
            left: TatuMedidas.margem,
            right: TatuMedidas.margem,
            top: mq.padding.top + 8,
            child: _Faixa(chamado: c, onTap: onTap),
          ),
        ],
      );
    },
  );
}

class _Faixa extends StatelessWidget {
  const _Faixa({required this.chamado, required this.onTap});

  final ChamadoNovo chamado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final titulo = 'Aguardando ${_artigoNome(chamado)}';
    final tempo = relogioEspera(esperaCliente.restante);
    return Semantics(
      button: true,
      label: '$titulo · $tempo',
      excludeSemantics: true,
      child: Material(
        color: TatuColors.avisoEscuro,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: TatuMedidas.alturaFaixaEspera,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  const RelogioEspera(pequeno: true),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      titulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: TatuColors.onAction,
                      ),
                    ),
                  ),
                  Text(
                    tempo,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: TatuColors.onAction,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    TablerIcons.chevron_right,
                    size: 18,
                    color: TatuColors.onAction,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// P22b: rota no mapa do ponto do profissional até o bairro do cliente
/// (ilustrativa; o endereço exato só depois do valor, RN-28).
class RotaAteBairro extends CustomPainter {
  const RotaAteBairro();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final destino = c + const Offset(100, -150);
    final rota = Path()
      ..moveTo(c.dx, c.dy)
      ..lineTo(c.dx, c.dy - 72)
      ..lineTo(destino.dx, c.dy - 72)
      ..lineTo(destino.dx, destino.dy);
    canvas.drawCircle(destino, 34, Paint()..color = TatuColors.fillStrong);
    canvas.drawPath(
      rota,
      Paint()
        ..color = TatuColors.action
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(c, 9, Paint()..color = TatuColors.bg);
    canvas.drawCircle(c, 7, Paint()..color = TatuColors.action);
    canvas.drawCircle(destino, 7, Paint()..color = TatuColors.bg);
    canvas.drawCircle(
      destino,
      7,
      Paint()
        ..color = TatuColors.action
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(RotaAteBairro oldDelegate) => false;
}
