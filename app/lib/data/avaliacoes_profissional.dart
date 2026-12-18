import 'package:flutter/foundation.dart';

import 'foto_perfil.dart';

/// Avaliação que um cliente deu ao profissional.
class AvaliacaoDeCliente {
  AvaliacaoDeCliente({
    required this.cliente,
    required this.servico,
    required this.nota,
    required this.data,
    this.comentario = '',
    this.contestada = false,
    this.id,
    this.criadaEm,
    this.foto,
  });

  /// Id no servidor (nulo nos exemplos e no modo duas telas).
  final String? id;

  /// Quando foi feita (para a variação do mês).
  final DateTime? criadaEm;

  final String cliente;

  /// RN-05: foto ou avatar da outra pessoa (nulo = iniciais).
  final FotoPerfil? foto;

  /// "Encanadora · Vazamento".
  final String servico;
  final int nota;

  /// "04 nov".
  final String data;
  final String comentario;

  /// Já mandou para revisão da equipe.
  bool contestada;

  /// Notas muito baixas (1 ou 2 estrelas) podem ser contestadas.
  bool get contestavel => nota <= 2 && !contestada;
}

/// Motivos para contestar uma avaliação.
const motivosContestacao = [
  'Ofensa ou preconceito',
  'Avaliou outro serviço',
  'Tentou pagar menos',
  'Outro motivo',
];

/// Avaliações recebidas pelo profissional. Versão simulada (sem backend):
/// as 312 da conta resumidas em média, barras e elogios; a lista mostra
/// as mais recentes.
class AvaliacoesProfissionalRepo extends ChangeNotifier {
  AvaliacoesProfissionalRepo() {
    restaurar();
  }

  late List<AvaliacaoDeCliente> recentes;
  int total = 312;
  double media = 4.9;

  /// Variação da média no mês (positivo = subiu).
  double variacaoMes = 0.1;

  /// Fração de avaliações com cada nota (5 a 1).
  Map<int, double> porNota = const {5: 0.86, 4: 0.1, 3: 0.03, 2: 0.01, 1: 0};

  /// Elogios mais citados com a contagem.
  List<(String, int)> elogios = const [('Pontual', 128), ('Educada', 97)];

  /// Palavra que mais aparece nas notas baixas (dica da IA).
  String? queixa = 'demora';
  int vezesQueixa = 3;

  bool get vazio => recentes.isEmpty;

  void restaurar() {
    total = 312;
    media = 4.9;
    variacaoMes = 0.1;
    recentes = [
      AvaliacaoDeCliente(
        cliente: 'Ana Martins',
        servico: 'Encanadora · Vazamento',
        nota: 5,
        data: '04 nov',
        comentario: 'Chegou rápido e deixou tudo limpo.',
      ),
      AvaliacaoDeCliente(
        cliente: 'Carlos Pereira',
        servico: 'Eletricista · Tomada',
        nota: 4,
        data: '28 out',
        comentario: 'Resolveu, mas demorou um pouco.',
      ),
      AvaliacaoDeCliente(
        cliente: 'Marina Lopes',
        servico: 'Encanadora · Torneira',
        nota: 5,
        data: '25 out',
      ),
      AvaliacaoDeCliente(
        cliente: 'Roberto Alves',
        servico: 'Encanador · Registro',
        nota: 3,
        data: '20 out',
        comentario: 'Atrasou 40 minutos sem avisar.',
      ),
      AvaliacaoDeCliente(
        cliente: 'Júlia Costa',
        servico: 'Eletricista · Chuveiro',
        nota: 1,
        data: '12 out',
        comentario: 'Não gostei do jeito dela.',
      ),
    ];
    notifyListeners();
  }

  /// Para a demo do estado vazio (profissional novo).
  void limpar() {
    recentes = [];
    total = 0;
    media = 0;
    variacaoMes = 0;
    porNota = const {5: 0, 4: 0, 3: 0, 2: 0, 1: 0};
    elogios = const [];
    queixa = null;
    notifyListeners();
  }

  /// Fase 6: as avaliações recebidas do servidor (só as que contam,
  /// RN-249), da mais nova à mais antiga, com os elogios contados. Sem a
  /// dica da IA por enquanto.
  void doServidor(
    List<AvaliacaoDeCliente> lista, {
    required DateTime agora,
    List<(String, int)> elogios = const [],
  }) {
    recentes = [...lista];
    total = lista.length;
    double mediaDe(Iterable<AvaliacaoDeCliente> l) =>
        l.isEmpty ? 0 : l.fold(0, (s, a) => s + a.nota) / l.length;
    media = mediaDe(lista);
    final inicioMes = DateTime(agora.year, agora.month);
    final antes = lista.where(
      (a) => a.criadaEm != null && a.criadaEm!.isBefore(inicioMes),
    );
    // Quanto a média mudou com as avaliações deste mês.
    variacaoMes = antes.isEmpty ? 0 : media - mediaDe(antes);
    porNota = {
      for (var n = 5; n >= 1; n--)
        n: total == 0 ? 0 : lista.where((a) => a.nota == n).length / total,
    };
    this.elogios = elogios;
    queixa = null;
    notifyListeners();
  }

  void contestar(AvaliacaoDeCliente a) {
    a.contestada = true;
    notifyListeners();
  }
}

final avaliacoesProfissional = AvaliacoesProfissionalRepo();
