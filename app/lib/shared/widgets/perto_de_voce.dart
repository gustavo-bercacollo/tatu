import '../../data/exemplos.dart';

import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import '../../data/regiao.dart';
import 'avatar_iniciais.dart';

/// "encanadores", "eletricistas".
String plural(String servico, int n) {
  final s = servico.toLowerCase();
  if (n == 1) return s;
  if (s.endsWith('r')) return '${s}es';
  if (s.endsWith('ão')) return '${s.substring(0, s.length - 2)}ões';
  return '${s}s';
}

const _ponto = SizedBox(
  width: 8,
  height: 8,
  child: DecoratedBox(
    decoration: BoxDecoration(color: TatuColors.online, shape: BoxShape.circle),
  ),
);

/// RN-272: card "Agora perto de você" (C1 da entrada).
class CartaoAgoraPerto extends StatelessWidget {
  const CartaoAgoraPerto({super.key});

  @override
  Widget build(BuildContext context) {
    // Fase real: sem servidor ainda, não mostra contagem inventada.
    if (!Exemplos.ligados) return const SizedBox.shrink();
    final resumo = [
      for (final (nome, n) in regiao.resumo) '$nome $n',
      '+${regiao.outrasProfissoes}',
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: TatuColors.surfaceGrouped,
        borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              _ponto,
              SizedBox(width: 10),
              Text('Agora perto de você', style: TatuTexto.nota),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${regiao.totalAtivos} profissionais ativos',
            style: TatuTexto.tituloFolha,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              SizedBox(
                width: 36 + 24.0 * (regiao.fotos.length - 1),
                height: 36,
                child: Stack(
                  children: [
                    for (final (i, nome) in regiao.fotos.indexed)
                      Positioned(
                        left: 24.0 * i,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: TatuColors.bg, width: 2),
                          ),
                          child: AvatarIniciais(nome: nome, tamanho: 32),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: TatuMedidas.entreItens),
              Expanded(
                child: Text(
                  'chegam em ~${regiao.minutos} min',
                  style: TatuTexto.detalhe,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(resumo, style: TatuTexto.nota),
        ],
      ),
    );
  }
}

/// RN-273/RN-275: quem atende o [servico] escolhido: a contagem e até 3
/// cards; com poucos, "Ainda estamos chegando aqui".
class QuemAtende extends StatelessWidget {
  const QuemAtende({super.key, required this.servico, this.distancia = false});

  final String servico;

  /// À distância: sem quilômetros nem tempo de chegada.
  final bool distancia;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: regiao,
    builder: (context, _) {
      // Fase real: sem servidor ainda, nenhuma contagem nem nome.
      if (!Exemplos.ligados) return const SizedBox.shrink();
      final n = regiao.ativos(servico);
      if (n < RegiaoRepo.poucosProfissionais) return _Poucos(servico, n);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _ponto,
              const SizedBox(width: 10),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '$n ${plural(servico, n)} ativos · '
                    '${distancia ? 'online agora' : 'chegam em ~${regiao.minutosDe(servico)} min'}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: TatuMedidas.entreItens),
          Row(
            spacing: TatuMedidas.entreItens,
            children: [
              for (final p in regiao.perto(servico))
                Expanded(child: _Cartao(p, distancia: distancia)),
            ],
          ),
        ],
      );
    },
  );
}

class _Cartao extends StatelessWidget {
  const _Cartao(this.p, {required this.distancia});

  final ProfissionalPerto p;
  final bool distancia;

  @override
  Widget build(BuildContext context) {
    final km = p.km == p.km.roundToDouble()
        ? '${p.km.round()}'
        : p.km.toStringAsFixed(1).replaceAll('.', ',');
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
        border: Border.all(color: TatuColors.contornoClaro),
      ),
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              AvatarIniciais(nome: p.nome, tamanho: 40),
              const Positioned(
                right: -4,
                top: -4,
                child: Icon(
                  TablerIcons.rosette_discount_check_filled,
                  size: 18,
                  color: TatuColors.verified,
                  semanticLabel: 'Verificado',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            p.primeiroNome,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                const Icon(
                  TablerIcons.star,
                  size: 13,
                  color: TatuColors.warning,
                ),
                const SizedBox(width: 4),
                Text(
                  p.nota.toStringAsFixed(1).replaceAll('.', ','),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (!distancia) Text(' · $km km', style: TatuTexto.nota),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Poucos extends StatelessWidget {
  const _Poucos(this.servico, this.n);

  final String servico;
  final int n;

  @override
  Widget build(BuildContext context) {
    final avisado = regiao.avisar.contains(servico);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: TatuColors.warningSoft,
        borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Ainda estamos chegando aqui',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: TatuColors.warningTexto,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$n ${plural(servico, n)} ${n == 1 ? 'ativo' : 'ativos'} agora em '
            '${regiao.bairro}. Pode demorar um pouco mais.',
            style: const TextStyle(
              fontSize: 14,
              color: TatuColors.warningTexto,
            ),
          ),
          const SizedBox(height: TatuMedidas.entreItens),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: TatuColors.warningTexto,
              side: const BorderSide(color: TatuColors.warningTexto),
              shape: const StadiumBorder(),
            ),
            onPressed: avisado ? null : () => regiao.meAvise(servico),
            icon: Icon(
              avisado ? TablerIcons.check : TablerIcons.bell,
              size: 18,
            ),
            label: Text(
              avisado ? 'Vamos te avisar' : 'Me avise quando tiver mais',
            ),
          ),
        ],
      ),
    );
  }
}
