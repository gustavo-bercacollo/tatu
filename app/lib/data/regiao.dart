import 'exemplos.dart';
import 'package:flutter/foundation.dart';

/// RN-272, RN-273, RN-275, RN-276 e RN-278: números da região. No app de
/// verdade vêm do servidor, sempre reais e agregados; aqui são exemplos.
/// Nunca há localização exata, descrição, endereço nem nome de cliente.

/// Um profissional ativo como o cliente sem cadastro vê (RN-273).
@immutable
class ProfissionalPerto {
  const ProfissionalPerto(this.nome, this.nota, this.km);

  /// Nome completo (para as iniciais); a tela mostra só o primeiro.
  final String nome;
  final double nota;

  /// Distância arredondada.
  final double km;

  String get primeiroNome => nome.split(' ').first;
}

/// RN-276: um pedido "agora", sem nada que identifique o cliente.
@immutable
class PedidoAgora {
  const PedidoAgora(this.tipo, this.bairro, this.haMinutos);

  final String tipo;
  final String bairro;
  final int haMinutos;
}

@immutable
class DemandaProfissao {
  const DemandaProfissao({
    required this.pedidosSemana,
    this.valorMedio,
    this.agora = const [],
  });

  final int pedidosSemana;

  /// Média dos últimos 30 dias (nula = poucos dados).
  final int? valorMedio;
  final List<PedidoAgora> agora;

  bool get poucosDados => pedidosSemana < 5 || valorMedio == null;
}

class RegiaoRepo extends ChangeNotifier {
  /// RN-275: abaixo disso, "Ainda estamos chegando aqui" (exemplo).
  static const poucosProfissionais = 3;

  // Fase real: sem servidor ainda, nenhum número nem nome inventado
  // (zero ativos mostra "Ainda estamos chegando aqui", RN-275).
  String get bairro => Exemplos.ligados ? 'Botafogo' : '';
  int get totalAtivos => ativosForcados ?? (Exemplos.ligados ? 38 : 0);

  /// RN-313/RN-314 (testes e capturas): força quantos estão ativos e
  /// quantos atendem a região, em qualquer profissão. Nulo = os números
  /// normais.
  int? ativosForcados;
  int? atendemForcados;

  /// RN-313: quantos profissionais atendem a região (ativos ou não).
  int get atendemRegiao =>
      atendemForcados ?? (Exemplos.ligados ? 42 : 0);

  /// RN-314: quantos do [servico] atendem a região (ativos ou não).
  int atendem(String servico) =>
      atendemForcados ?? (Exemplos.ligados ? ativos(servico) + 4 : 0);

  /// RN-314: nomes de alguns que atendem (para as iniciais).
  List<String> quemAtende(String servico) =>
      atendem(servico) == 0 ? const [] : _fotos.take(3).toList();
  final minutos = 15;

  /// Profissionais cujas fotos aparecem no card (RN-272).
  List<String> get fotos => Exemplos.ligados ? _fotos : const [];
  static const _fotos = [
    'Luiza Souza',
    'Rafael Lima',
    'Julia Costa',
    'Marcos Alves',
    'Pedro Dias',
  ];

  /// Quantos há de cada profissão, para o resumo do card.
  List<(String, int)> get resumo => Exemplos.ligados
      ? const [('Eletricista', 12), ('Encanador', 8), ('Diarista', 9)]
      : const [];
  int get outrasProfissoes => Exemplos.ligados ? 9 : 0;

  static const _poucos = {'Serralheiro': 2, 'Impermeabilizador': 2};
  static const _contagem = {'Eletricista': 12, 'Encanador': 8, 'Diarista': 9};

  int ativos(String servico) =>
      ativosForcados ??
      (Exemplos.ligados ? _poucos[servico] ?? _contagem[servico] ?? 5 : 0);

  int minutosDe(String servico) => servico == 'Encanador' ? 12 : minutos;

  /// Quem avisar quando tiver mais profissionais (RN-275).
  final avisar = <String>{};

  void meAvise(String servico) {
    avisar.add(servico);
    notifyListeners();
  }

  List<ProfissionalPerto> perto(String servico) => const [
    ProfissionalPerto('Luiza Souza', 4.9, 1.2),
    ProfissionalPerto('Rafael Lima', 4.8, 2),
    ProfissionalPerto('Marcos Alves', 5, 2.4),
  ].take(ativos(servico)).toList();

  DemandaProfissao demanda(String profissao) => !Exemplos.ligados
      ? const DemandaProfissao(pedidosSemana: 0)
      : switch (profissao) {
    'Encanador' => const DemandaProfissao(
      pedidosSemana: 34,
      valorMedio: 180,
      agora: [
        PedidoAgora('Vazamento na pia', 'Botafogo', 5),
        PedidoAgora('Trocar torneira', 'Flamengo', 12),
        PedidoAgora('Chuveiro sem água quente', 'Catete', 20),
      ],
    ),
    'Eletricista' => const DemandaProfissao(
      pedidosSemana: 27,
      valorMedio: 160,
      agora: [
        PedidoAgora('Tomada sem energia', 'Flamengo', 8),
        PedidoAgora('Disjuntor caindo', 'Botafogo', 15),
      ],
    ),
    'Diarista' => const DemandaProfissao(
      pedidosSemana: 41,
      valorMedio: 170,
      agora: [PedidoAgora('Faxina completa', 'Botafogo', 3)],
    ),
    'Pintor' => const DemandaProfissao(
      pedidosSemana: 11,
      valorMedio: 420,
      agora: [PedidoAgora('Pintar um quarto', 'Catete', 31)],
    ),
    _ => const DemandaProfissao(pedidosSemana: 2),
  };

  void restaurar() {
    avisar.clear();
    ativosForcados = null;
    atendemForcados = null;
  }
}

final regiao = RegiaoRepo();
