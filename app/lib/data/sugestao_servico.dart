import 'dart:typed_data';

import 'catalogo_servicos.dart';
import 'leitura_catalogo.dart';
import 'profissional_dito.dart';

/// Serviços da Home, em ordem de prioridade (RN-318: entram nas 2 linhas
/// os que couberem inteiros; a ordem segue os desenhos da Home). RN-161:
/// sempre o nome do catálogo; o nome curto do botão é o [nomeNaHome].
const servicosHome = [
  'Encanador',
  'Eletricista',
  'Pedreiro',
  'Pintor',
  'Montador de móveis',
];

/// RN-92/RN-318: serviços da Home no modo "À distância", em ordem de
/// prioridade.
const servicosDistanciaHome = [
  'Designer gráfico',
  'Programador',
  'Professor particular',
  'Advogado',
  'Contador',
  'Tradutor',
];

/// RN-161: nome curto que o botão da Home mostra, por causa da largura. Só
/// para mostrar: o que se grava e se envia é o nome do catálogo.
String nomeNaHome(String profissao) => switch (profissao) {
  'Montador de móveis' => 'Montador',
  'Designer gráfico' => 'Designer',
  'Professor particular' => 'Professor',
  _ => profissao,
};

/// RN-256: os 3 níveis de certeza da IA.
enum Certeza { certeza, duvida, semPalpite }

/// Uma profissão possível, com a linha que ajuda a escolher (RN-257).
class Palpite {
  const Palpite(this.servico, [this.motivo = '']);
  final String servico;
  final String motivo;
}

/// RN-260: quem atende cada risco, com o número para ligar.
enum Autoridade {
  bombeiros('193'),
  samu('192'),
  policia('190'),
  defesaCivil('199');

  const Autoridade(this.numero);
  final String numero;
}

/// RN-260: riscos que pedem o aviso vermelho antes de tudo.
enum Risco {
  gas('Cheiro de gás?', _saiaGas, Autoridade.bombeiros, 'Instalador de gás'),
  incendio(
    'Fogo?',
    'Saia de casa e feche as portas ao passar. Não use o elevador. '
        'Ligue 193.',
    Autoridade.bombeiros,
  ),
  riscoDesabar(
    'Risco de desabar?',
    'Saia do local e afaste as pessoas. Ligue 199, a Defesa Civil.',
    Autoridade.defesaCivil,
    'Pedreiro',
  ),
  desabamento(
    'Algo desabou?',
    'Saia de perto e não mexa no que caiu. Ligue 193.',
    Autoridade.bombeiros,
    'Pedreiro',
  ),
  pessoaPresa(
    'Alguém preso?',
    'Não force a saída. Fique perto, falando com a pessoa. Ligue 193.',
    Autoridade.bombeiros,
  ),
  fumaca('Fumaça?', _saiaFumaca, Autoridade.bombeiros, 'Eletricista'),
  faisca('Faísca?', _desligue, Autoridade.bombeiros, 'Eletricista'),
  fio('Fio solto?', _desligue, Autoridade.bombeiros, 'Eletricista'),
  choque('Choque?', _desligue, Autoridade.bombeiros, 'Eletricista'),
  alagamento(
    'Água subindo?',
    'Se for seguro, desligue o disjuntor e vá para um lugar alto. '
        'Ligue 193.',
    Autoridade.bombeiros,
  ),
  violencia(
    'Alguém em perigo?',
    'Vá para um lugar seguro e não enfrente ninguém. Ligue 190.',
    Autoridade.policia,
  ),
  ferido(
    'Alguém ferido ou passando mal?',
    'Fique com a pessoa e não dê nada para comer ou beber. Ligue 192.',
    Autoridade.samu,
  );

  const Risco(this._pergunta, this.orientacao, this.autoridade, [this.servico]);
  final String _pergunta;
  final String orientacao;
  final Autoridade autoridade;

  /// A profissão certa para o risco. Nulo = a IA segue lendo a descrição
  /// normalmente e o aviso só aparece junto.
  final String? servico;

  String get titulo => '$_pergunta Primeiro, segurança.';
  String get numero => autoridade.numero;
}

const _saiaGas =
    'Saia do local, não acenda a luz nem use fogo. Depois ligue 193.';
const _saiaFumaca = 'Saia do local e não use o elevador. Depois ligue 193.';
const _desligue =
    'Não toque no local e, se for seguro, desligue o disjuntor. '
    'Com fogo ou ferido, ligue 193.';

/// O que a IA entendeu da descrição.
class Analise {
  const Analise([this.palpites = const [], this.risco]);

  /// Vazio = sem palpite; 1 = certeza; 2 ou 3 = dúvida.
  final List<Palpite> palpites;
  final Risco? risco;

  Certeza get certeza => switch (palpites.length) {
    0 => Certeza.semPalpite,
    1 => Certeza.certeza,
    _ => Certeza.duvida,
  };

  /// O serviço, só quando há certeza.
  String? get servico =>
      certeza == Certeza.certeza ? palpites.single.servico : null;
}

/// RN-258: as respostas da pergunta única, por modo.
const respostaOutro = 'Outro';
const respostasLocal = [
  'Água ou cano',
  'Luz ou tomada',
  'Porta ou fechadura',
  'Móvel ou montagem',
  'Limpeza',
  respostaOutro,
];
const respostasDistancia = [
  'Design',
  'Programação',
  'Aulas',
  'Contabilidade',
  'Vídeo e foto',
  respostaOutro,
];

/// IA que lê a descrição. Com [distancia], só serviços à distância (RN-92).
/// [resposta] é a da pergunta única (RN-258) e [foto] a foto do problema.
abstract class SugestaoServico {
  const SugestaoServico();

  Analise analisar(
    String descricao, {
    bool distancia = false,
    String? resposta,
    Uint8List? foto,
  });

  /// O serviço sugerido quando há certeza; senão, nulo.
  String? sugerir(String descricao, {bool distancia = false}) =>
      analisar(descricao, distancia: distancia).servico;
}

/// Versão simulada (sem backend): procura palavras-chave na descrição.
/// Não "enxerga" fotos.
class SugestaoServicoMock extends SugestaoServico {
  const SugestaoServicoMock();

  static const _palavras = {
    'Encanador': [
      'cano',
      'vaz',
      'pia',
      'torneira',
      'registro',
      'esgoto',
      'descarga',
      'entup',
      'água',
      'agua',
    ],
    'Eletricista': [
      'tomada',
      'luz',
      'chuveiro',
      'fio',
      'disjuntor',
      'lâmpada',
      'lampada',
      'energia',
      'curto',
    ],
    'Pedreiro': [
      'parede',
      'reboco',
      'piso',
      'azulejo',
      'muro',
      'rachadura',
      'cimento',
      'telhado',
    ],
    'Pintor': ['pintar', 'pintura', 'tinta', 'mofo'],
    'Montador de móveis': [
      'montar',
      'móvel',
      'movel',
      'armário',
      'armario',
      'estante',
      'cama',
      'guarda-roupa',
    ],
    'Chaveiro': ['fechadura', 'chave', 'trancad'],
    // #235: portão de ferro ou com motor.
    'Serralheiro': ['portão', 'portao', 'grade', 'solda'],
    'Diarista': ['faxina', 'limpeza', 'limpar'],
    'Instalador de gás': ['gás', 'fogão', 'aquecedor'],
  };

  static const _palavrasDistancia = {
    'Designer gráfico': [
      'logo',
      'design',
      'arte',
      'banner',
      'identidade',
      'cardápio',
    ],
    'Programador': ['site', 'aplicativo', 'app', 'sistema', 'planilha'],
    'Professor particular': [
      'aula',
      'prova',
      'reforço',
      'inglês',
      'matemática',
    ],
    'Contador': ['imposto', 'nota fiscal', 'mei', 'declaração', 'contab'],
    'Advogado': ['processo', 'contrato', 'jurídic', 'trabalhista', 'advog'],
  };

  static const _umidade = [
    Palpite('Encanador', 'Vazamento em cano dentro da parede'),
    Palpite('Impermeabilizador', 'Infiltração vindo de fora ou do piso'),
    Palpite('Pintor', 'Só a mancha, sem vazamento'),
  ];

  static const _porta = [
    Palpite('Chaveiro', 'Fechadura, chave ou porta trancada'),
    Palpite('Marceneiro', 'Porta de madeira empenada ou quebrada'),
    Palpite('Serralheiro', 'Porta ou portão de ferro'),
  ];

  static const _porResposta = {
    'Água ou cano': [Palpite('Encanador')],
    'Luz ou tomada': [Palpite('Eletricista')],
    'Porta ou fechadura': _porta,
    'Móvel ou montagem': [
      Palpite('Montador de móveis', 'Montar ou desmontar um móvel'),
      Palpite('Marceneiro', 'Consertar ou fazer um móvel'),
    ],
    'Limpeza': [Palpite('Diarista')],
    'Design': [Palpite('Designer gráfico')],
    'Programação': [Palpite('Programador')],
    'Aulas': [Palpite('Professor particular')],
    'Contabilidade': [Palpite('Contador')],
    'Vídeo e foto': [
      Palpite('Editor de vídeo', 'Cortar e finalizar um vídeo'),
      Palpite('Fotógrafo', 'Fotos ou tratamento de imagem'),
    ],
  };

  /// RN-260: o primeiro risco que aparece, na ordem desta lista.
  static Risco? _risco(String t) {
    bool tem(String r) => RegExp(r).hasMatch(t);
    if (tem(
          r'(cheiro|vazamento|vazando|escapando).{0,20}g[áa]s(\s|$|[.,!?])',
        ) ||
        tem(r'g[áa]s.{0,20}(vazando|escapando)')) {
      return Risco.gas;
    }
    if (tem(r'pegou fogo|pegando fogo|inc[êe]ndio|em chamas|labareda')) {
      return Risco.incendio;
    }
    final desabou = tem(r'desabou|desmoronou|despencou');
    if (!desabou &&
        (tem(
              r'(vai|pode|ameaça\w*|risco de|perigo de|prestes a) '
              r'(desabar|ceder|desmoronar)|desabamento|deslizamento|'
              r'desliz(ou|ando)|(barranco|encosta|morro).{0,20}'
              r'(cedendo|caindo|desceu)',
            ) ||
            tem(
              r'(parede|muro|teto|laje|viga|marquise|casa|pr[ée]dio).{0,25}'
              r'(cedendo|envergad|(vai|pode|prestes a|ameaçando) cair)',
            ))) {
      return Risco.riscoDesabar;
    }
    if (desabou || tem(r'(teto|laje|parede|muro|marquise).{0,15}\bcaiu')) {
      return Risco.desabamento;
    }
    if (tem(r'pres[oa]s? no elevador') ||
        tem(
          r'(crian[çc]a|beb[êe]|idos[oa]|algu[ée]m|pessoa).{0,25}'
          r'(pres[oa]|trancad[oa]|soterrad[oa])',
        )) {
      return Risco.pessoaPresa;
    }
    if (tem(r'fuma[çc]a')) return Risco.fumaca;
    if (tem(r'fa[íi]sca|soltando fogo')) return Risco.faisca;
    if (tem(r'(fio|fios|fia[çc][ãa]o).{0,15}(solt|desencapad|expost)')) {
      return Risco.fio;
    }
    if (tem(r'\bchoque')) return Risco.choque;
    if (tem(
      r'enchente|[áa]gua (est[áa] |t[áa] )?subindo|'
      r'[áa]gua da (rua|chuva).{0,20}(entr|invad)',
    )) {
      return Risco.alagamento;
    }
    if (tem(
      r'invadi(u|ram|ndo)|invas[ãa]o|arromb|ladr[ãa]o|ladr[õo]es|assalt|'
      r'me ameaç|ameaçou|ameaçad[oa]|agrediu|agress|viol[êe]ncia|'
      r'me bateu|bateram em|armad[oa]|\btiros?\b',
    )) {
      return Risco.violencia;
    }
    if (tem(
      r'ferid[oa]|sangr|desmai|inconsciente|passando mal|n[ãa]o respira|'
      r'convuls|infarto|enfarte|derrame|caiu d[oa] (escada|telhado|laje)|'
      r'bateu a cabe[çc]a|quebrou (o braço|a perna)',
    )) {
      return Risco.ferido;
    }
    return null;
  }

  @override
  Analise analisar(
    String descricao, {
    bool distancia = false,
    String? resposta,
    Uint8List? foto,
  }) {
    final texto = descricao.toLowerCase();
    final risco = distancia ? null : _risco(texto);
    if (risco?.servico case final servico?) {
      return Analise([Palpite(servico)], risco);
    }
    final lida = _ler(texto, distancia: distancia, resposta: resposta);
    // RN-260: risco sem profissão própria: o aviso vem junto da leitura.
    return risco == null ? lida : Analise(lida.palpites, risco);
  }

  Analise _ler(String texto, {required bool distancia, String? resposta}) {
    final daResposta = _porResposta[resposta];
    if (daResposta != null) return Analise(daResposta);
    // #441: disse o profissional ("preciso de um garçom"): é ele.
    final ditos = profissionaisDitos(
      texto,
      segmentos: catalogoServicos.segmentos,
      distancia: distancia,
    );
    if (ditos.isNotEmpty) return Analise([for (final d in ditos) Palpite(d)]);
    if (texto.trim().length < 8) return const Analise();
    if (!distancia && RegExp(r'umidade|infiltra|mancha').hasMatch(texto)) {
      return const Analise(_umidade);
    }
    // #235: uma nota só, somando o catálogo inteiro (nome, sinônimos e
    // especialidades) e as palavras-chave de cada profissão.
    final notas = {
      for (final (nome, nota) in notasDoCatalogo(
        texto,
        segmentos: catalogoServicos.segmentos,
        distancia: distancia,
      ))
        nome: nota,
    };
    (distancia ? _palavrasDistancia : _palavras).forEach((servico, palavras) {
      final p = palavras.where(texto.contains).length;
      if (p == 0) return;
      notas[servico] = (notas[servico] ?? 0) + 3.0 * p;
    });
    final ordem = notas.entries.map((e) => (e.key, e.value)).toList()
      ..sort((a, b) => b.$2.compareTo(a.$2));
    final escolhidas = decidir(ordem);
    if (escolhidas.isEmpty &&
        !distancia &&
        RegExp(r'\bporta\b|portão').hasMatch(texto)) {
      return const Analise(_porta);
    }
    return Analise([for (final s in escolhidas) Palpite(s)]);
  }
}
