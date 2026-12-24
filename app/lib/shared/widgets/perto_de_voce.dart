import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import '../../data/a_distancia.dart';
import '../../data/avisos_chegada.dart';
import '../../data/conexao.dart';
import '../../data/enderecos.dart';
import '../../data/foto_perfil.dart';
import '../../data/onde_estou.dart';
import '../../data/regiao.dart';
import '../../data/sugestao_servico.dart';
import '../../features/cliente/endereco/onde_sheet.dart';
import 'avatar_iniciais.dart';
import 'esqueleto.dart';
import 'selo_verificado.dart';

/// RN-315: a região do aviso (PROVISÓRIO: o bairro do endereço; a regra
/// pede a cidade, que o endereço ainda não tem).
String regiaoDoAviso() => enderecos.atual?.bairro ?? regiao.bairro;

/// RN-315/RN-317: à distância o aviso não depende de cidade (RN-93).
const regiaoDistancia = 'À distância';

/// Profissões em que não basta mudar a 1ª palavra (#404).
const _plurais = {
  'motorista particular': 'motoristas particulares',
  'personal trainer': 'personal trainers',
  'professor particular': 'professores particulares',
  'designer gráfico': 'designers gráficos',
  'social media': 'social medias',
  'médico veterinário': 'médicos veterinários',
  'redator e revisor': 'redatores e revisores',
  'garçom / garçonete': 'garçons e garçonetes',
  'manicure e pedicure': 'manicures e pedicures',
  'consultor financeiro': 'consultores financeiros',
  'faz-tudo': 'faz-tudo',
  'dj e som': 'DJs',
};

/// Nomes de serviço, não de pessoa: "profissional de banho e tosa".
const _servicos = {'limpeza de estofados', 'frete e mudança', 'banho e tosa'};

/// O nome da profissão no meio da frase: "encanador", "encanadores",
/// "editores de vídeo", "profissional de banho e tosa".
String plural(String servico, int n) {
  final s = servico.toLowerCase();
  if (_servicos.contains(s)) {
    return '${n == 1 ? 'profissional' : 'profissionais'} de $s';
  }
  if (n == 1) return s == 'dj e som' ? 'DJ e som' : s;
  if (_plurais[s] case final certo?) return certo;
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

/// RN-355 (2): quem está perto ou online vem só do servidor; enquanto não
/// chega (ou sem internet), o esqueleto.
const _esperandoServidor = BlocoEsqueleto(altura: TatuMedidas.cartaoEsqueleto);

final _oQueMuda = Listenable.merge([regiao, conexao, ondeEstou, enderecos]);

/// RN-313 (#407): sem saber onde a pessoa está, o app pergunta; nunca diz
/// que não há ninguém. O cartão inteiro abre "Onde vai ser o serviço?".
class _OndeVoceEsta extends StatelessWidget {
  const _OndeVoceEsta();

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => abrirOndeServico(context),
      child: _Caixa(
        children: [
          const _Rotulo('Perto de você'),
          const SizedBox(height: 8),
          const Text('Onde você está?', style: TatuTexto.pergunta),
          const SizedBox(height: 6),
          const Text(
            'Coloque o endereço para ver os profissionais da sua região.',
            style: TatuTexto.detalhe,
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  'Colocar endereço',
                  style: TatuTexto.opcao.copyWith(fontSize: 15),
                ),
              ),
              const Icon(TablerIcons.chevron_right, size: 16),
            ],
          ),
        ],
      ),
    ),
  );
}

/// Issue #166, RN-355 (2): sem internet, nem o que tinha chegado antes
/// aparece (quem está perto muda a toda hora).
class _SemInternet extends StatelessWidget {
  const _SemInternet();

  @override
  Widget build(BuildContext context) => const _Caixa(
    children: [
      Text('Sem internet', style: TatuTexto.pergunta),
      SizedBox(height: 6),
      Text(
        'Os profissionais disponíveis aparecem aqui quando ela voltar.',
        style: TatuTexto.corpo,
      ),
    ],
  );
}

/// Caixa cinza da região (RN-272, RN-313, RN-314).
class _Caixa extends StatelessWidget {
  const _Caixa({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(TatuMedidas.margem),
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
                Flexible(
                  child: Text(
                    avisado ? 'Vamos te avisar' : 'Avisar quando chegar',
                    style: TatuTexto.opcao.copyWith(
                      fontSize: 15,
                      color: avisado ? TatuColors.onlineTexto : null,
                    ),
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
    listenable: _oQueMuda,
    builder: (context, _) => conexao.semInternet
        ? const _SemInternet()
        : regiao.esperando || ondeEstou.lugar == Lugar.procurando
        ? _esperandoServidor
        : ondeEstou.lugar == Lugar.desconhecido
        ? const _OndeVoceEsta()
        : regiao.totalAtivos > 0
        ? _CartaoOnline(
            rotulo: 'Agora perto de você',
            titulo: regiao.totalAtivos == 1
                ? '1 profissional ativo'
                : '${regiao.totalAtivos} profissionais ativos',
            // RN-272: fotos (ou iniciais) de alguns dos ativos.
            pessoas: regiao.fotos,
            tempo:
                '${regiao.totalAtivos == 1 ? 'chega' : 'chegam'} em '
                '~${regiao.minutosAgora} min',
            resumo: [
              for (final (nome, n) in regiao.resumo) '${nomeNaHome(nome)} $n',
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
    listenable: Listenable.merge([aDistancia, conexao]),
    builder: (context, _) {
      final d = aDistancia;
      if (conexao.semInternet) return const _SemInternet();
      if (d.esperando) return _esperandoServidor;
      if (d.totalOnline > 0) {
        return _CartaoOnline(
          rotulo: _rotulo,
          titulo:
              '${d.totalOnline} '
              '${d.totalOnline == 1 ? 'profissional' : 'profissionais'} online',
          pessoas: [for (final p in d.fotos) (p.nome, p.iniciais, p.foto)],
          tempo: d.minutos == null ? null : 'respondem em ~${d.minutos} min',
          resumo: [
            for (final (nome, n) in d.resumo) '${nomeNaHome(nome)} $n',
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

  /// Nome, iniciais prontas (nulas = tiradas do nome) e foto.
  final List<(String, String?, FotoPerfil?)> pessoas;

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
                    for (final (i, (nome, iniciais, foto)) in pessoas.indexed)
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
                            foto: foto,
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

/// RN-273: quem atende o [servico] escolhido: a contagem e os mais perto
/// (1 card largo, 2 lado a lado ou os 3 mais perto). Nenhum: RN-314.
/// À distância, RN-317.
class QuemAtende extends StatelessWidget {
  const QuemAtende({super.key, required this.servico, this.distancia = false});

  final String servico;

  /// À distância: online de todo o Brasil, sem quilômetros (RN-317).
  final bool distancia;

  @override
  Widget build(BuildContext context) => distancia
      ? _QuemAtendeDistancia(servico)
      : ListenableBuilder(
          listenable: _oQueMuda,
          builder: (context, _) {
            if (conexao.semInternet) return const _SemInternet();
            if (regiao.esperando || ondeEstou.lugar == Lugar.procurando) {
              return _esperandoServidor;
            }
            if (ondeEstou.lugar == Lugar.desconhecido) {
              return const _OndeVoceEsta();
            }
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
                cabecalho: 'Nenhum ${plural(servico, 1)} ativo agora',
              );
            }
            final perto = regiao.perto(servico);
            final m = regiao.minutosDe(servico);
            return _ComOnline(
              titulo: n == 1
                  ? '1 ${plural(servico, 1)} ativo · chega em ~$m min'
                  : '$n ${plural(servico, n)} ativos · chegam em ~$m min',
              cartoes: [
                if (perto.length == 1)
                  _CartaoLargo(perto.first, minutos: m)
                else
                  for (final p in perto)
                    perto.length == 2 ? _CartaoMeio(p) : _CartaoAtivo(p),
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
    listenable: Listenable.merge([aDistancia, conexao]),
    builder: (context, _) {
      final d = aDistancia;
      if (conexao.semInternet) return const _SemInternet();
      if (d.esperando) return _esperandoServidor;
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
          cabecalho: 'Nenhum ${plural(servico, 1)} online agora',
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
              foto: p.foto,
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

/// RN-273: iniciais com o selo azul de verificado no canto.
class _AvatarVerificado extends StatelessWidget {
  const _AvatarVerificado(this.p, {this.tamanho = 40});

  final ProfissionalPerto p;
  final double tamanho;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      AvatarIniciais(
        nome: p.nome,
        iniciais: p.iniciais ?? iniciaisDe(p.nome),
        tamanho: tamanho,
        foto: p.foto,
      ),
      const Positioned(right: -4, top: -4, child: SeloVerificado()),
    ],
  );
}

/// "★ 4,9 · 214 serviços · 3,8 km" numa linha só (a nota nunca fica por
/// cima da distância, RN-273).
class _LinhaNota extends StatelessWidget {
  const _LinhaNota(this.partes, {this.nota});

  final double? nota;
  final List<String> partes;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (nota != null) ...[
          const Icon(
            TablerIcons.star_filled,
            size: 12,
            color: TatuColors.textSecondary,
            semanticLabel: 'Nota',
          ),
          const SizedBox(width: 3),
        ],
        Text(
          [if (nota != null) _virgula(nota!), ...partes].join(' · '),
          maxLines: 1,
          style: TatuTexto.nota,
        ),
      ],
    ),
  );
}

String _virgula(double v) => v.toStringAsFixed(1).replaceAll('.', ',');

String _km(double km) =>
    '${km == km.roundToDouble() ? '${km.round()}' : _virgula(km)} km';

/// Borda clara e a mesma altura nos 3 jeitos (o botão não pula).
BoxDecoration get _bordaCard => BoxDecoration(
  borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
  border: Border.all(color: TatuColors.contornoClaro),
);

/// RN-273, 1 ativo: card largo com foto, nome, "★ nota · N serviços ·
/// X km" e o tempo de chegada num selo verde.
class _CartaoLargo extends StatelessWidget {
  const _CartaoLargo(this.p, {required this.minutos});

  final ProfissionalPerto p;
  final int minutos;

  @override
  Widget build(BuildContext context) {
    final servicos = p.servicos;
    return Container(
      height: TatuMedidas.alturaCardAtivo,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: _bordaCard,
      child: Row(
        children: [
          _AvatarVerificado(p, tamanho: 52),
          const SizedBox(width: TatuMedidas.entreItens),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.primeiroNome,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TatuTexto.pergunta,
                ),
                const SizedBox(height: 4),
                _LinhaNota(nota: p.nota, [
                  if (servicos != null)
                    '$servicos ${servicos == 1 ? 'serviço' : 'serviços'}',
                  _km(p.km),
                ]),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: TatuColors.onlineSoft,
              borderRadius: BorderRadius.circular(TatuMedidas.raioSelo),
            ),
            child: Text(
              '~${p.minutos ?? minutos} min',
              style: TatuTexto.selo.copyWith(color: TatuColors.onlineTexto),
            ),
          ),
        ],
      ),
    );
  }
}

/// RN-273, 2 ativos: foto e nome com a nota ao lado; "X km de você"
/// embaixo.
class _CartaoMeio extends StatelessWidget {
  const _CartaoMeio(this.p);

  final ProfissionalPerto p;

  @override
  Widget build(BuildContext context) => Container(
    height: TatuMedidas.alturaCardAtivo,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    decoration: _bordaCard,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _AvatarVerificado(p),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.primeiroNome,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TatuTexto.opcao,
                  ),
                  if (p.nota != null) _LinhaNota(nota: p.nota, const []),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text('${_km(p.km)} de você', style: TatuTexto.nota),
      ],
    ),
  );
}

/// RN-273, 3 ou mais: foto em cima, nome e "★ nota · X km" numa linha.
class _CartaoAtivo extends StatelessWidget {
  const _CartaoAtivo(this.p);

  final ProfissionalPerto p;

  @override
  Widget build(BuildContext context) => Container(
    height: TatuMedidas.alturaCardAtivo,
    padding: const EdgeInsets.symmetric(horizontal: 6),
    decoration: _bordaCard,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _AvatarVerificado(p),
        const SizedBox(height: 8),
        Text(
          p.primeiroNome,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TatuTexto.opcao.copyWith(fontSize: 15),
        ),
        const SizedBox(height: 2),
        Center(child: _LinhaNota(nota: p.nota, [_km(p.km)])),
      ],
    ),
  );
}

/// RN-317: card de quem está online à distância: iniciais com selo de
/// verificado, primeiro nome e "★ nota · N serviços" numa linha.
class _Cartao extends StatelessWidget {
  const _Cartao({
    required this.nome,
    required this.iniciais,
    required this.nota,
    required this.servicos,
    this.foto,
  });

  final String nome;
  final String iniciais;
  final double? nota;
  final int servicos;
  final FotoPerfil? foto;

  @override
  Widget build(BuildContext context) => Container(
    height: TatuMedidas.alturaCardAtivo,
    padding: const EdgeInsets.symmetric(horizontal: 6),
    decoration: _bordaCard,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _AvatarVerificado(
          ProfissionalPerto(nome, nota, 0, iniciais: iniciais, foto: foto),
        ),
        const SizedBox(height: 8),
        Text(
          nome,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TatuTexto.opcao.copyWith(fontSize: 15),
        ),
        const SizedBox(height: 2),
        Center(
          child: _LinhaNota(nota: nota, [
            '$servicos ${servicos == 1 ? 'serviço' : 'serviços'}',
          ]),
        ),
      ],
    ),
  );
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
        'Ainda sem ${plural(servico, 1)} '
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
            'Avisamos quando o primeiro ${plural(servico, 1)} começar a '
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

  /// Nome, iniciais prontas (nulas = tiradas do nome) e foto.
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
