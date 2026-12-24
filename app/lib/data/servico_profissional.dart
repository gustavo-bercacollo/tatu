import 'anexos.dart';
import 'foto_perfil.dart';

import 'package:flutter/foundation.dart';

/// Serviço aceito pelo profissional (endereço já revelado, valor
/// confirmado). Versão simulada (sem backend).
@immutable
class ServicoAceito {
  const ServicoAceito({
    this.cliente = 'Ana Julia',
    this.notaCliente = 4.8,
    this.rua = 'Rua Bruno Lobo, 29',
    this.referencia = 'Casa com portão amarelo',
    this.descricao = 'Conserto do cano da pia',
    this.valor = 150,
    this.visita = 40,
    this.observacao = '',
    this.distanciaKm = 1.2,
    this.minutos = 6,
    this.feminino = true,
    this.bairro = 'Vila Mariana, São Paulo',
    this.celularCliente = '(11) 9••••-7777',
    this.pedido = 'TT-48213',
    this.distancia = false,
    this.sinal = 0,
    this.codigo = '4821',
  });

  /// RN-39: código que o cliente passa na porta (só ele vê no app).
  final String codigo;

  /// RN-95: serviço à distância (sem visita, rota, "Cheguei" nem porta).
  final bool distancia;

  /// RN-102/RN-103: sinal pago pelo cliente (0 = sem sinal).
  final double sinal;

  /// Bairro e cidade (para ler ao 190).
  final String bairro;

  /// Celular do cliente, mascarado.
  final String celularCliente;

  /// Número do pedido (sem o "#").
  final String pedido;

  final String cliente;
  final double notaCliente;
  final String rua;

  /// Ponto de referência (ex.: "Casa com portão amarelo").
  final String referencia;
  final String descricao;

  /// Total combinado (visita + serviço).
  final double valor;

  /// Parte da visita: é cobrada mesmo se o serviço não acontecer.
  final double visita;

  /// Detalhe opcional do valor (vazio = não mostra).
  final String observacao;
  final double distanciaKm;
  final int minutos;
  final bool feminino;

  String get primeiroNome => cliente.split(' ').first;

  /// RN-32: o mesmo serviço, com o total novo que o cliente confirmou.
  ServicoAceito comValor(double valor) => ServicoAceito(
    cliente: cliente,
    notaCliente: notaCliente,
    rua: rua,
    referencia: referencia,
    descricao: descricao,
    valor: valor,
    visita: visita,
    observacao: observacao,
    distanciaKm: distanciaKm,
    minutos: minutos,
    feminino: feminino,
    bairro: bairro,
    celularCliente: celularCliente,
    pedido: pedido,
    distancia: distancia,
    sinal: sinal,
    codigo: codigo,
  );
}

/// Serviço de exemplo para a demonstração.
const servicoExemplo = ServicoAceito();

/// Serviço à distância de exemplo (RN-95).
const servicoDistanciaExemplo = ServicoAceito(
  cliente: 'Ana Martins',
  descricao: 'Logo para loja de bolos',
  valor: 250,
  visita: 0,
  rua: '',
  referencia: '',
  distanciaKm: 0,
  minutos: 0,
  distancia: true,
  sinal: 75,
);

/// Chamado que chega para o profissional aceitar ou recusar.
/// O endereço exato só aparece depois do valor confirmado.
@immutable
class ChamadoNovo {
  const ChamadoNovo({
    this.profissao = 'Encanador',
    this.titulo = 'Vazamento na pia',
    this.descricao =
        'O cano embaixo da pia da cozinha está vazando e a água não para.',
    this.resumo = 'Vazamento na pia da cozinha',
    this.distanciaKm = 1.2,
    this.minutos = 6,
    this.urgente = true,
    this.bairro = 'Vila Mariana',
    this.cliente = 'Ana Martins',
    this.rua = 'Rua das Flores, 120',
    this.complemento = 'apto 32',
    this.cidade = 'São Paulo',
    this.notaCliente = 4.8,
    this.estimativaMin = 80,
    this.estimativaMax = 250,
    this.anexos = const [
      AnexoPedido('foto-1.jpg'),
      AnexoPedido('foto-2.jpg'),
      AnexoPedido('foto-3.jpg'),
      AnexoPedido('foto-4.jpg'),
    ],
    this.pedidosCliente = 12,
    this.feminino = true,
    this.distancia = false,
    this.pediuDeNovoEm,
    this.valorAnterior,
    this.prazo,
    this.fotoCliente,
  });

  /// RN-05/RN-310: foto ou avatar da cliente (do servidor); nulo = a
  /// inicial.
  final FotoPerfil? fotoCliente;

  /// RN-18: segundos do chamado vindos do servidor (configuração única,
  /// RN-247). Nulo = [segundosParaAceitar].
  final int? prazo;

  /// RN-28: o mesmo chamado com o endereço exato (liberado com o valor
  /// confirmado).
  ChamadoNovo comEndereco({
    required String rua,
    required String complemento,
    required String cidade,
  }) => ChamadoNovo(
    profissao: profissao,
    titulo: titulo,
    descricao: descricao,
    resumo: resumo,
    distanciaKm: distanciaKm,
    minutos: minutos,
    urgente: urgente,
    bairro: bairro,
    cliente: cliente,
    rua: rua,
    complemento: complemento,
    cidade: cidade,
    notaCliente: notaCliente,
    estimativaMin: estimativaMin,
    estimativaMax: estimativaMax,
    anexos: anexos,
    pedidosCliente: pedidosCliente,
    feminino: feminino,
    distancia: distancia,
    pediuDeNovoEm: pediuDeNovoEm,
    valorAnterior: valorAnterior,
    prazo: prazo,
    fotoCliente: fotoCliente,
  );

  /// RN-178: veio de "Pedir de novo": dia em que o profissional atendeu
  /// este cliente ("12 nov"). Nulo = chamado normal.
  final String? pediuDeNovoEm;

  /// Valor do serviço anterior (para o marco "Serviço concluído").
  final double? valorAnterior;

  /// RN-177: só para este profissional por [segundosExclusivo].
  bool get pediuDeNovo => pediuDeNovoEm != null;

  /// Segundos para aceitar: 2 min quando é "Pedir de novo" (RN-177).
  int get segundos =>
      pediuDeNovo ? segundosExclusivo : prazo ?? segundosParaAceitar;

  final bool feminino;

  /// RN-93: chamado à distância (cliente de qualquer cidade, sem visita).
  final bool distancia;

  final String profissao;
  final String titulo;
  final String descricao;

  /// Uma linha, para o cartão do pedido no chat.
  final String resumo;
  final double distanciaKm;
  final int minutos;
  final bool urgente;
  final String bairro;
  final String cliente;

  /// Endereço exato: só aparece depois do valor combinado.
  final String rua;
  final String complemento;
  final String cidade;

  String get primeiroNome => cliente.split(' ').first;
  final double notaCliente;

  /// Estimativa da plataforma (região + serviço), nunca o preço final.
  final int estimativaMin;
  final int estimativaMax;

  /// RN-139: fotos e arquivos que o cliente anexou à descrição.
  final List<AnexoPedido> anexos;

  /// RN-310: quantos pedidos o cliente já fez no Tatu.
  final int pedidosCliente;

  /// Modo duas telas: o pedido que veio da janela do cliente (RN-310).
  factory ChamadoNovo.deRecado(Map<String, dynamic> r) {
    final servico = r['servico'] as String;
    final descricao = (r['descricao'] as String? ?? '').trim();
    final titulo = tituloCurto(descricao, servico);
    final bairro = r['bairro'] as String? ?? '';
    return ChamadoNovo(
      profissao: servico,
      titulo: titulo,
      // Sem descrição, fica só o título (nunca o nome da profissão
      // repetido como se fosse o que a pessoa escreveu).
      descricao: descricao,
      resumo: descricao.isEmpty ? titulo : descricao,
      cliente: r['cliente'] as String,
      feminino: r['feminino'] as bool? ?? true,
      rua: r['endereco'] as String,
      complemento: '',
      bairro: bairro,
      notaCliente: (r['nota'] as num?)?.toDouble() ?? 0,
      pedidosCliente: r['pedidos'] as int? ?? 0,
      anexos: [
        for (final a in r['anexos'] as List? ?? const [])
          AnexoPedido.deRecado(a as Map<String, dynamic>),
      ],
      urgente: r['urgente'] as bool? ?? true,
      distancia: r['distancia'] == true,
      // Fase 3b: distância e estimativa do servidor (sem elas, as do
      // modo duas telas).
      distanciaKm: (r['km'] as num?)?.toDouble() ?? 1.2,
      minutos: (r['minutos'] as num?)?.toInt() ?? 6,
      estimativaMin: (r['estimativa_min'] as num?)?.toInt() ?? 80,
      estimativaMax: (r['estimativa_max'] as num?)?.toInt() ?? 250,
      cidade: r['cidade'] as String? ?? '',
      prazo: (r['segundos'] as num?)?.toInt(),
      pediuDeNovoEm: r['de_novo_em'] as String?,
      fotoCliente: FotoPerfil.de(r['foto']),
    );
  }
}

/// RN-310: título curto do pedido a partir da descrição ("O cano da pia
/// está vazando. Já fechei o registro." → "O cano da pia está vazando").
/// Provisório: depois a IA resume (como no desenho, "Vazamento na pia").
String tituloCurto(String descricao, String servico) {
  final frase = descricao.trim().split(RegExp(r'[.!?\n]')).first.trim();
  if (frase.isEmpty) return servico;
  final palavras = frase.split(RegExp(r'\s+'));
  final curto = palavras.length <= _palavrasTitulo
      ? frase
      : '${palavras.take(_palavrasTitulo).join(' ')}…';
  return '${curto[0].toUpperCase()}${curto.substring(1)}';
}

const _palavrasTitulo = 6;

/// Chamado de exemplo para a demonstração.
const chamadoExemplo = ChamadoNovo();

/// Chamado à distância de exemplo (RN-93).
const chamadoDistanciaExemplo = ChamadoNovo(
  profissao: 'Designer gráfico',
  titulo: 'Logo para loja de bolos',
  descricao:
      'Preciso de um logo simples e colorido para a minha loja de bolos.',
  resumo: 'Logo para loja de bolos',
  distanciaKm: 0,
  minutos: 0,
  urgente: false,
  bairro: '',
  rua: '',
  complemento: '',
  cidade: '',
  estimativaMin: 150,
  estimativaMax: 600,
  anexos: [],
  distancia: true,
);

/// RN-18: segundos para analisar e aceitar um chamado (exemplo; o do
/// servidor vem em cada chamado, configuração `chamado_segundos`).
const segundosParaAceitar = 90;

/// RN-177: "Pedir de novo" fica só para a mesma pessoa por 2 minutos.
const segundosExclusivo = 120;

/// RN-178: chamado de quem pediu o mesmo profissional de novo.
const chamadoPediuDeNovo = ChamadoNovo(
  titulo: 'Chuveiro pingando',
  descricao: 'o chuveiro está pingando sem parar',
  resumo: 'Chuveiro pingando sem parar',
  anexos: [AnexoPedido('foto.jpg')],
  pediuDeNovoEm: '12 nov',
  valorAnterior: 190,
);
