import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import '../../data/avisos_chegada.dart';
import '../../data/enderecos.dart';
import '../../data/regiao.dart';
import 'avatar_iniciais.dart';

/// RN-315: a região do aviso (PROVISÓRIO: o bairro do endereço; a regra
/// pede a cidade, que o endereço ainda não tem).
String regiaoDoAviso() => enderecos.atual?.bairro ?? regiao.bairro;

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

/// RN-313/RN-314: ponto cinza (ninguém ativo).
const _pontoCinza = SizedBox(
  width: 8,
  height: 8,
  child: DecoratedBox(
    decoration: BoxDecoration(
      color: TatuColors.textDisabled,
      shape: BoxShape.circle,
    ),
  ),
);

/// Caixa cinza da região (RN-272, RN-313, RN-314).
class _Caixa extends StatelessWidget {
  const _Caixa({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: TatuColors.surfaceGrouped,
      borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );
}

/// Ponto e texto pequeno no alto da caixa ("Agora perto de você").
class _Rotulo extends StatelessWidget {
  const _Rotulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _pontoCinza,
      const SizedBox(width: 10),
      Text(texto, style: TatuTexto.nota),
    ],
  );
}

/// RN-313: Home sem ninguém ativo ou sem cobertura (sem profissão
/// escolhida). Nunca "0 profissionais ativos".
class _RegiaoSemAtivos extends StatelessWidget {
  const _RegiaoSemAtivos();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: avisosChegada,
    builder: (context, _) => _conteudo(),
  );

  Widget _conteudo() {
    final atendem = regiao.atendemRegiao;
    if (atendem > 0) {
      return _Caixa(
        children: [
          const _Rotulo('Agora perto de você'),
          const SizedBox(height: 8),
          const Text(
            'Ninguém ativo neste momento',
            style: TatuTexto.pergunta,
          ),
          const SizedBox(height: 6),
          Text(
            '$atendem ${atendem == 1 ? 'profissional atende' : 'profissionais atendem'} '
            'sua região.',
            style: TatuTexto.corpo,
          ),
          const SizedBox(height: 4),
          const Text(
            'Peça mesmo assim: avisamos quem ficar online e você recebe '
            'notificação.',
            style: TatuTexto.nota,
          ),
        ],
      );
    }
    final r = regiaoDoAviso();
    final avisado = avisosChegada.pediu(regiao: r);
    return _Caixa(
      children: [
        const _Rotulo('Sua região'),
        const SizedBox(height: 8),
        const Text('O Tatu ainda não chegou aqui', style: TatuTexto.pergunta),
        const SizedBox(height: 6),
        const Text(
          'Serviços à distância funcionam em qualquer cidade.',
          style: TatuTexto.nota,
        ),
        const SizedBox(height: 10),
        // RN-315.
        Semantics(
          button: !avisado,
          child: GestureDetector(
            onTap: avisado ? null : () => avisosChegada.pedir(regiao: r),
            behavior: HitTestBehavior.opaque,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (avisado) ...[
                  const Icon(
                    TablerIcons.check,
                    size: 16,
                    color: TatuColors.onlineTexto,
                  ),
                  const SizedBox(width: 4),
                ],
                Text(
                  avisado ? 'Vamos te avisar' : 'Avisar quando chegar',
                  style: TatuTexto.opcao.copyWith(
                    fontSize: 15,
                    color: avisado ? TatuColors.onlineTexto : null,
                  ),
                ),
                if (!avisado)
                  const Icon(TablerIcons.chevron_right, size: 16),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// RN-272: card "Agora perto de você" (C1 da entrada).
class CartaoAgoraPerto extends StatelessWidget {
  const CartaoAgoraPerto({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: regiao,
    builder: (context, _) =>
        regiao.totalAtivos > 0 ? _comAtivos() : const _RegiaoSemAtivos(),
  );

  Widget _comAtivos() {
    final resumo = [
      for (final (nome, n) in regiao.resumo) '$nome $n',
      if (regiao.outrasProfissoes > 0) '+${regiao.outrasProfissoes}',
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
              // Fase 3: do servidor só vêm números (RN-272), sem fotos.
              if (regiao.fotos.isNotEmpty) ...[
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
              ],
              Expanded(
                child: Text(
                  'chegam em ~${regiao.minutosAgora} min',
                  style: TatuTexto.detalhe,
                ),
              ),
            ],
          ),
          if (resumo.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(resumo, style: TatuTexto.nota),
          ],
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
      // RN-97: à distância conta quem atende de qualquer cidade.
      final n = distancia
          ? regiao.ativosDistancia(servico)
          : regiao.ativos(servico);
      if (n == 0) {
        // RN-314: nunca "0 ativos". À distância vale qualquer cidade.
        final atendem = regiao.atendem(servico);
        if (atendem > 0 || distancia) return _NinguemAtivo(servico, atendem);
        return _SemCobertura(servico);
      }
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
          // A nota numa linha e os km na outra: nunca uma sobre a outra.
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                TablerIcons.star_filled,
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
            ],
          ),
          if (!distancia) Text('$km km', style: TatuTexto.nota),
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

/// RN-314 (1): a região tem [servico], mas ninguém ativo agora. O pedido
/// segue para a busca em segundo plano (RN-20).
class _NinguemAtivo extends StatelessWidget {
  const _NinguemAtivo(this.servico, this.atendem);

  final String servico;
  final int atendem;

  @override
  Widget build(BuildContext context) {
    final nomes = regiao.quemAtende(servico);
    final mais = atendem - nomes.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Cabecalho('Nenhum ${servico.toLowerCase()} ativo agora'),
        const SizedBox(height: TatuMedidas.entreItens),
        _Caixa(
          children: [
            if (nomes.isNotEmpty) ...[
              _Iniciais(nomes: nomes, mais: mais),
              const SizedBox(height: 10),
            ],
            if (atendem > 0)
              Text(
                '$atendem ${plural(servico, atendem)} '
                '${atendem == 1 ? 'atende' : 'atendem'} sua região.',
                style: TatuTexto.opcao.copyWith(fontSize: 15),
              ),
            const SizedBox(height: 4),
            const Text(
              'Peça mesmo assim: avisamos quem ficar online.',
              style: TatuTexto.nota,
            ),
          ],
        ),
      ],
    );
  }
}

/// RN-314 (2): ninguém do [servico] na região; o botão da Home vira
/// "Avisar quando chegar" (RN-315).
class _SemCobertura extends StatelessWidget {
  const _SemCobertura(this.servico);

  final String servico;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _Cabecalho('Ainda sem ${servico.toLowerCase()} na sua região'),
      const SizedBox(height: TatuMedidas.entreItens),
      _Caixa(
        children: [
          Text(
            'Estamos trazendo profissionais para cá.',
            style: TatuTexto.opcao.copyWith(fontSize: 15),
          ),
          const SizedBox(height: 4),
          Text(
            'Avisamos quando o primeiro ${servico.toLowerCase()} começar a '
            'atender perto de você.',
            style: TatuTexto.nota,
          ),
        ],
      ),
    ],
  );
}

/// Ponto cinza e o texto em negrito acima da caixa (RN-314).
class _Cabecalho extends StatelessWidget {
  const _Cabecalho(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _pontoCinza,
      const SizedBox(width: 10),
      Expanded(
        child: Text(texto, style: TatuTexto.opcao.copyWith(fontSize: 15)),
      ),
    ],
  );
}

/// Iniciais sobrepostas e "+N" (RN-314).
class _Iniciais extends StatelessWidget {
  const _Iniciais({required this.nomes, required this.mais});

  final List<String> nomes;
  final int mais;

  static const _tamanho = 30.0;
  static const _passo = 22.0;

  @override
  Widget build(BuildContext context) {
    final total = nomes.length + (mais > 0 ? 1 : 0);
    Widget aro(Widget filho) => Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: TatuColors.surfaceGrouped, width: 2),
      ),
      child: filho,
    );
    return SizedBox(
      width: _tamanho + 4 + _passo * (total - 1),
      height: _tamanho + 4,
      child: Stack(
        children: [
          for (final (i, nome) in nomes.indexed)
            Positioned(
              left: _passo * i,
              child: aro(AvatarIniciais(nome: nome, tamanho: _tamanho)),
            ),
          if (mais > 0)
            Positioned(
              left: _passo * nomes.length,
              child: aro(
                Container(
                  width: _tamanho,
                  height: _tamanho,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: TatuColors.circle,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '+$mais',
                    style: TatuTexto.legenda.copyWith(
                      fontWeight: FontWeight.w600,
                      color: TatuColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
