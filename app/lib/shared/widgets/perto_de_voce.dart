import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import '../../data/a_distancia.dart';
import '../../data/avisos_chegada.dart';
import '../../data/enderecos.dart';
import '../../data/regiao.dart';
import 'avatar_iniciais.dart';

/// RN-315: a região do aviso (PROVISÓRIO: o bairro do endereço; a regra
/// pede a cidade, que o endereço ainda não tem).
String regiaoDoAviso() => enderecos.atual?.bairro ?? regiao.bairro;

/// RN-315/RN-317: à distância o aviso não depende de cidade (RN-93).
const regiaoDistancia = 'À distância';

/// "encanadores", "designers", "editores de vídeo" (só a 1ª palavra).
String plural(String servico, int n) {
  final s = servico.toLowerCase();
  if (n == 1) return s;
  final i = s.indexOf(' ');
  final w = i < 0 ? s : s.substring(0, i);
  final resto = i < 0 ? '' : s.substring(i);
  final p = w.endsWith('er')
      ? '${w}s'
      : w.endsWith('r')
      ? '${w}es'
      : w.endsWith('ão')
      ? '${w.substring(0, w.length - 2)}ões'
      : '${w}s';
  return '$p$resto';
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
  const _Rotulo(this.texto, {this.verde = false});

  final String texto;
  final bool verde;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      verde ? _ponto : _pontoCinza,
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          texto,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TatuTexto.nota,
        ),
      ),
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
          const Text('Ninguém ativo neste momento', style: TatuTexto.pergunta),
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
                if (!avisado) const Icon(TablerIcons.chevron_right, size: 16),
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
    builder: (context, _) => regiao.totalAtivos > 0
        ? _CartaoOnline(
            rotulo: 'Agora perto de você',
            titulo: '${regiao.totalAtivos} profissionais ativos',
            // Fase 3: do servidor só vêm números (RN-272), sem fotos.
            pessoas: [for (final n in regiao.fotos) (n, null)],
            tempo: 'chegam em ~${regiao.minutosAgora} min',
            resumo: [
              for (final (nome, n) in regiao.resumo) '$nome $n',
              if (regiao.outrasProfissoes > 0) '+${regiao.outrasProfissoes}',
            ].join(' · '),
          )
        : const _RegiaoSemAtivos(),
  );
}

/// RN-316 (telas 30 e 31): card da Home à distância, de todo o Brasil.
/// Nunca "o Tatu não chegou aqui" (RN-93).
class CartaoOnlineDistancia extends StatefulWidget {
  const CartaoOnlineDistancia({super.key});

  @override
  State<CartaoOnlineDistancia> createState() => _CartaoOnlineDistanciaState();
}

class _CartaoOnlineDistanciaState extends State<CartaoOnlineDistancia> {
  static const _rotulo = 'Online agora · de todo o Brasil';

  @override
  void initState() {
    super.initState();
    // Números atualizados ao abrir a aba (RN-316).
    aDistancia.carregar().ignore();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: aDistancia,
    builder: (context, _) {
      final d = aDistancia;
      if (d.totalOnline > 0) {
        return _CartaoOnline(
          rotulo: _rotulo,
          titulo:
              '${d.totalOnline} '
              '${d.totalOnline == 1 ? 'profissional' : 'profissionais'} online',
          pessoas: [for (final p in d.fotos) (p.nome, p.iniciais)],
          tempo: d.minutos == null ? null : 'respondem em ~${d.minutos} min',
          resumo: [
            for (final (nome, n) in d.resumo) '$nome $n',
            if (d.outros > 0) '+${d.outros}',
          ].join(' · '),
        );
      }
      final atendem = d.totalAtendem;
      return _Caixa(
        children: [
          const _Rotulo(_rotulo),
          const SizedBox(height: 8),
          const Text('Ninguém online neste momento', style: TatuTexto.pergunta),
          // Nunca "0 profissionais" (RN-313).
          if (atendem > 0) ...[
            const SizedBox(height: 6),
            Text(
              '$atendem ${atendem == 1 ? 'profissional atende' : 'profissionais atendem'} '
              'à distância.',
              style: TatuTexto.corpo,
            ),
          ],
          const SizedBox(height: 4),
          const Text(
            'Peça mesmo assim: avisamos quem ficar online.',
            style: TatuTexto.nota,
          ),
        ],
      );
    },
  );
}

/// Card com gente online (RN-272 no local, RN-316 à distância): rótulo
/// verde, total, iniciais de alguns, tempo e quantos de cada profissão.
class _CartaoOnline extends StatelessWidget {
  const _CartaoOnline({
    required this.rotulo,
    required this.titulo,
    required this.pessoas,
    required this.tempo,
    required this.resumo,
  });

  final String rotulo;
  final String titulo;

  /// Nome e iniciais prontas (nulas = tiradas do nome).
  final List<(String, String?)> pessoas;

  /// Nulo = sem medida real (não mostra).
  final String? tempo;
  final String resumo;

  @override
  Widget build(BuildContext context) => _Caixa(
    children: [
      _Rotulo(rotulo, verde: true),
      const SizedBox(height: 8),
      Text(titulo, style: TatuTexto.tituloFolha),
      if (pessoas.isNotEmpty || tempo != null) ...[
        const SizedBox(height: 10),
        Row(
          children: [
            if (pessoas.isNotEmpty) ...[
              SizedBox(
                width: 34 + 26.0 * (pessoas.length - 1),
                height: 34,
                child: Stack(
                  children: [
                    for (final (i, (nome, iniciais)) in pessoas.indexed)
                      Positioned(
                        left: 26.0 * i,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: TatuColors.surfaceGrouped,
                              width: 2,
                            ),
                          ),
                          child: AvatarIniciais(
                            nome: nome,
                            iniciais: iniciais,
                            tamanho: 30,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: TatuMedidas.entreItens),
            ],
            if (tempo != null)
              Expanded(child: Text(tempo!, style: TatuTexto.detalhe)),
          ],
        ),
      ],
      if (resumo.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text(resumo, style: TatuTexto.nota),
      ],
    ],
  );
}

/// RN-273/RN-275: quem atende o [servico] escolhido: a contagem e até 3
/// cards; com poucos, "Ainda estamos chegando aqui". À distância, RN-317.
class QuemAtende extends StatelessWidget {
  const QuemAtende({super.key, required this.servico, this.distancia = false});

  final String servico;

  /// À distância: online de todo o Brasil, sem quilômetros (RN-317).
  final bool distancia;

  @override
  Widget build(BuildContext context) => distancia
      ? _QuemAtendeDistancia(servico)
      : ListenableBuilder(
          listenable: regiao,
          builder: (context, _) {
            final n = regiao.ativos(servico);
            if (n == 0) {
              // RN-314: nunca "0 ativos".
              final atendem = regiao.atendem(servico);
              if (atendem == 0) return _SemCobertura(servico);
              return _NinguemAtivo(
                servico,
                atendem,
                nomes: [for (final n in regiao.quemAtende(servico)) (n, null)],
                onde: 'sua região',
                cabecalho: 'Nenhum ${servico.toLowerCase()} ativo agora',
              );
            }
            if (n < RegiaoRepo.poucosProfissionais) return _Poucos(servico, n);
            return _ComOnline(
              titulo:
                  '$n ${plural(servico, n)} ativos · '
                  'chegam em ~${regiao.minutosDe(servico)} min',
              cartoes: [
                for (final p in regiao.perto(servico))
                  _Cartao(
                    nome: p.primeiroNome,
                    iniciais: iniciaisDe(p.nome),
                    nota: p.nota,
                    km: p.km,
                  ),
              ],
            );
          },
        );
}

/// RN-317 (telas 32 e 33): a profissão escolhida à distância.
class _QuemAtendeDistancia extends StatefulWidget {
  const _QuemAtendeDistancia(this.servico);

  final String servico;

  @override
  State<_QuemAtendeDistancia> createState() => _QuemAtendeDistanciaState();
}

class _QuemAtendeDistanciaState extends State<_QuemAtendeDistancia> {
  String get servico => widget.servico;

  @override
  void initState() {
    super.initState();
    aDistancia.carregarProfissao(servico).ignore();
  }

  @override
  void didUpdateWidget(_QuemAtendeDistancia antes) {
    super.didUpdateWidget(antes);
    if (antes.servico != servico) {
      aDistancia.carregarProfissao(servico).ignore();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: aDistancia,
    builder: (context, _) {
      final d = aDistancia;
      final n = d.online(servico);
      if (n == 0) {
        final atendem = d.atendem(servico);
        // Nenhum cadastrado: o botão vira "Avisar quando chegar" (RN-315).
        if (atendem == 0) return _SemCobertura(servico, distancia: true);
        return _NinguemAtivo(
          servico,
          atendem,
          nomes: [for (final p in d.nomes(servico)) (p.nome, p.iniciais)],
          onde: 'à distância',
          cabecalho: 'Nenhum ${servico.toLowerCase()} online agora',
        );
      }
      final m = d.minutosDe(servico);
      return _ComOnline(
        titulo:
            '$n ${plural(servico, n)} online'
            '${m == null ? '' : ' · respondem em ~$m min'}',
        cartoes: [
          for (final p in d.destaques(servico))
            _Cartao(
              nome: p.nome,
              iniciais: p.iniciais,
              nota: p.nota,
              servicos: p.servicos,
            ),
        ],
      );
    },
  );
}

/// Ponto verde, a contagem e até 3 cards (RN-273, RN-317).
class _ComOnline extends StatelessWidget {
  const _ComOnline({required this.titulo, required this.cartoes});

  final String titulo;
  final List<Widget> cartoes;

  @override
  Widget build(BuildContext context) => Column(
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
                titulo,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
      if (cartoes.isNotEmpty) ...[
        const SizedBox(height: TatuMedidas.entreItens),
        Row(
          spacing: TatuMedidas.entreItens,
          children: [for (final c in cartoes) Expanded(child: c)],
        ),
      ],
    ],
  );
}

/// Card de um profissional: iniciais com selo de verificado, primeiro
/// nome e nota; no local, os km (RN-273); à distância, os serviços feitos
/// na mesma linha da nota (RN-317).
class _Cartao extends StatelessWidget {
  const _Cartao({
    required this.nome,
    required this.iniciais,
    required this.nota,
    this.km,
    this.servicos,
  });

  final String nome;
  final String iniciais;
  final double? nota;
  final double? km;
  final int? servicos;

  @override
  Widget build(BuildContext context) {
    final km = this.km;
    final servicos = this.servicos;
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
              AvatarIniciais(nome: nome, iniciais: iniciais, tamanho: 40),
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
            nome,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          if (servicos != null)
            // RN-317: "★ 4,9 · 86 serviços" (sem nota, só os serviços).
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (nota != null) ...[
                      Icon(
                        TablerIcons.star_filled,
                        size: 11,
                        color: TatuTexto.legenda.color,
                        semanticLabel: 'Nota',
                      ),
                      const SizedBox(width: 3),
                    ],
                    Text(
                      [
                        if (nota != null) _virgula(nota!),
                        '$servicos ${servicos == 1 ? 'serviço' : 'serviços'}',
                      ].join(' · '),
                      style: TatuTexto.legenda,
                    ),
                  ],
                ),
              ),
            )
          else ...[
            // A nota numa linha e os km na outra: nunca uma sobre a outra.
            if (nota != null)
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
                    _virgula(nota!),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            if (km != null)
              Text(
                '${km == km.roundToDouble() ? '${km.round()}' : _virgula(km)} km',
                style: TatuTexto.nota,
              ),
          ],
        ],
      ),
    );
  }

  static String _virgula(double v) => v.toStringAsFixed(1).replaceAll('.', ',');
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

/// RN-314 (1) e RN-317: há quem atenda o [servico], mas ninguém ativo
/// agora. O pedido segue para a busca em segundo plano (RN-20).
class _NinguemAtivo extends StatelessWidget {
  const _NinguemAtivo(
    this.servico,
    this.atendem, {
    required this.nomes,
    required this.onde,
    required this.cabecalho,
  });

  final String servico;
  final int atendem;

  /// Nome e iniciais prontas de alguns que atendem.
  final List<(String, String?)> nomes;

  /// "sua região" (no local) ou "à distância".
  final String onde;
  final String cabecalho;

  @override
  Widget build(BuildContext context) {
    final mais = atendem - nomes.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Cabecalho(cabecalho),
        const SizedBox(height: TatuMedidas.entreItens),
        _Caixa(
          children: [
            if (nomes.isNotEmpty) ...[
              _Iniciais(nomes: nomes, mais: mais),
              const SizedBox(height: 10),
            ],
            Text(
              '$atendem ${plural(servico, atendem)} '
              '${atendem == 1 ? 'atende' : 'atendem'} $onde.',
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

/// RN-314 (2) e RN-317: ninguém do [servico] na região (ou no Tatu, à
/// distância); o botão da Home vira "Avisar quando chegar" (RN-315).
class _SemCobertura extends StatelessWidget {
  const _SemCobertura(this.servico, {this.distancia = false});

  final String servico;
  final bool distancia;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _Cabecalho(
        'Ainda sem ${servico.toLowerCase()} '
        '${distancia ? 'no Tatu' : 'na sua região'}',
      ),
      const SizedBox(height: TatuMedidas.entreItens),
      _Caixa(
        children: [
          Text(
            distancia
                ? 'Estamos trazendo profissionais para o Tatu.'
                : 'Estamos trazendo profissionais para cá.',
            style: TatuTexto.opcao.copyWith(fontSize: 15),
          ),
          const SizedBox(height: 4),
          Text(
            'Avisamos quando o primeiro ${servico.toLowerCase()} começar a '
            '${distancia ? 'atender à distância' : 'atender perto de você'}.',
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

/// Iniciais sobrepostas e "+N" (RN-314, RN-317).
class _Iniciais extends StatelessWidget {
  const _Iniciais({required this.nomes, required this.mais});

  /// Nome e iniciais prontas (nulas = tiradas do nome).
  final List<(String, String?)> nomes;
  final int mais;

  static const _tamanho = 28.0;
  static const _passo = 24.0;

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
          for (final (i, (nome, iniciais)) in nomes.indexed)
            Positioned(
              left: _passo * i,
              child: aro(
                AvatarIniciais(
                  nome: nome,
                  iniciais: iniciais,
                  tamanho: _tamanho,
                ),
              ),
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
