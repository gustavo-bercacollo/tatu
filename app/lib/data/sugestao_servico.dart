import 'dart:typed_data';

/// Serviços da Home, em ordem de prioridade (RN-318: entram nas 2 linhas
/// os que couberem inteiros; a ordem segue os desenhos da Home).
const servicosHome = [
  'Encanador',
  'Eletricista',
  'Pedreiro',
  'Pintor',
  'Montador',
];

/// RN-92/RN-318: serviços da Home no modo "À distância", em ordem de
/// prioridade.
const servicosDistanciaHome = [
  'Designer',
  'Programador',
  'Professor',
  'Advogado',
  'Contador',
  'Tradutor',
];

/// RN-256: os 3 níveis de certeza da IA.
enum Certeza { certeza, duvida, semPalpite }

/// Uma profissão possível, com a linha que ajuda a escolher (RN-257).
class Palpite {
  const Palpite(this.servico, [this.motivo = '']);
  final String servico;
  final String motivo;
}

/// RN-260: riscos que pedem o aviso vermelho antes de tudo.
enum Risco {
  gas('Cheiro de gás?', _saiaGas, 'Instalador de gás'),
  fumaca('Fumaça?', _saiaFumaca, 'Eletricista'),
  faisca('Faísca?', _desligue, 'Eletricista'),
  fio('Fio solto?', _desligue, 'Eletricista'),
  choque('Choque?', _desligue, 'Eletricista');

  const Risco(this._pergunta, this.orientacao, this.servico);
  final String _pergunta;
  final String orientacao;

  /// A profissão certa para o risco.
  final String servico;

  String get titulo => '$_pergunta Primeiro, segurança.';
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
    'Montador': [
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
    'Diarista': ['faxina', 'limpeza', 'limpar'],
    'Instalador de gás': ['gás', 'fogão', 'aquecedor'],
  };

  static const _palavrasDistancia = {
    'Designer': ['logo', 'design', 'arte', 'banner', 'identidade', 'cardápio'],
    'Programador': ['site', 'aplicativo', 'app', 'sistema', 'planilha'],
    'Professor': ['aula', 'prova', 'reforço', 'inglês', 'matemática'],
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
      Palpite('Montador', 'Montar ou desmontar um móvel'),
      Palpite('Marceneiro', 'Consertar ou fazer um móvel'),
    ],
    'Limpeza': [Palpite('Diarista')],
    'Design': [Palpite('Designer')],
    'Programação': [Palpite('Programador')],
    'Aulas': [Palpite('Professor')],
    'Contabilidade': [Palpite('Contador')],
    'Vídeo e foto': [
      Palpite('Editor de vídeo', 'Cortar e finalizar um vídeo'),
      Palpite('Fotógrafo', 'Fotos ou tratamento de imagem'),
    ],
  };

  static Risco? _risco(String t) {
    bool tem(String r) => RegExp(r).hasMatch(t);
    if (tem(
          r'(cheiro|vazamento|vazando|escapando).{0,20}g[áa]s(\s|$|[.,!?])',
        ) ||
        tem(r'g[áa]s.{0,20}(vazando|escapando)')) {
      return Risco.gas;
    }
    if (tem(r'fuma[çc]a')) return Risco.fumaca;
    if (tem(r'fa[íi]sca|soltando fogo')) return Risco.faisca;
    if (tem(r'(fio|fios|fia[çc][ãa]o).{0,15}(solt|desencapad|expost)')) {
      return Risco.fio;
    }
    if (tem(r'\bchoque')) return Risco.choque;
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
    if (risco != null) return Analise([Palpite(risco.servico)], risco);
    final daResposta = _porResposta[resposta];
    if (daResposta != null) return Analise(daResposta);
    if (texto.trim().length < 8) return const Analise();
    if (!distancia && RegExp(r'umidade|infiltra|mancha').hasMatch(texto)) {
      return const Analise(_umidade);
    }
    String? melhor;
    var pontos = 0;
    (distancia ? _palavrasDistancia : _palavras).forEach((servico, palavras) {
      final p = palavras.where(texto.contains).length;
      if (p > pontos) {
        pontos = p;
        melhor = servico;
      }
    });
    if (melhor != null) return Analise([Palpite(melhor!)]);
    return !distancia && RegExp(r'\bporta\b|portão').hasMatch(texto)
        ? const Analise(_porta)
        : const Analise();
  }
}
