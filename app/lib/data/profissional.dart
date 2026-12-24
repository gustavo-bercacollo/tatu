import 'dart:async';
import 'dart:convert';

import 'avisos_push.dart';
import 'catalogo_servicos.dart';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../core/localizacao.dart';
import '../core/localizacao_fundo.dart';
import '../shared/formatadores.dart';
import 'consulta_registro.dart';
import 'conta.dart';
import 'fotos_servidor.dart';
import 'login.dart';
import 'limites.dart';
import 'pausa_conta.dart';
import 'prazos.dart';
import 'profissoes_reguladas.dart';
import 'guarda_dica.dart';
import 'guardado/fila_acoes.dart';
import 'guardado/guardados.dart';
import 'raio_busca.dart';
import 'regras_distancia.dart';
import 'retorno.dart';
import 'selos.dart';

/// Profissões que aparecem como atalho no cadastro ("Outros" abre a lista).
/// RN-161: sempre com o nome do catálogo.
const profissoesPrincipais = [
  'Encanador',
  'Eletricista',
  'Pedreiro',
  'Pintor',
  'Montador de móveis',
  'Chaveiro',
  'Instalador de ar-condicionado',
  'Jardineiro',
  'Diarista',
];

/// No máximo 3 profissões e 3 especialidades por profissão.
const maxProfissoes = 3;
const maxEspecialidades = 3;

/// Taxa do Tatu sobre o que o cliente paga pelo app.
/// Provisória: comissão ainda é decisão em aberto.
const taxaTatu = 0.10;

/// Conta pausada: [limiteVisitasSemServico] das últimas [janelaVisitas]
/// visitas terminaram sem serviço (só a visita cobrada). Provisório.
const janelaVisitas = 8;
const limiteVisitasSemServico = 5;

/// RN-07/RN-161: especialidades que dá para escolher em cada profissão,
/// da lista dela em `docs/catalogo-de-servicos.md` (até 15, das mais
/// pedidas para as menos). Aceita o nome curto dos atalhos ("Montador",
/// "Limpeza"). Profissão fora do catálogo (algumas reguladas, RN-156):
/// lista vazia, e o cadastro segue sem especialidade.
List<String> especialidadesDe(String profissao) =>
    catalogoServicos.encontrar(profissao)?.especialidades ?? const [];

/// "Encanador" → "Encanadora" quando [feminino].
String profissaoNoGenero(String p, {required bool feminino}) {
  if (!feminino) return p;
  // "Montadora de móveis", "Professora particular".
  final i = p.indexOf(' ');
  if (i > 0 &&
      (p.startsWith('de ', i + 1) || p.substring(i + 1) == 'particular')) {
    final primeira = profissaoNoGenero(p.substring(0, i), feminino: true);
    return '$primeira${p.substring(i)}';
  }
  if (p == 'Designer gráfico') return 'Designer gráfica';
  if (p.endsWith('or')) return '${p}a';
  if (p.endsWith('eiro')) return '${p.substring(0, p.length - 1)}a';
  return p;
}

/// RN-97: como o profissional atende em cada profissão.
enum ModoAtendimento { local, distancia, ambos }

extension ModoAtendimentoTexto on ModoAtendimento {
  String get nome => switch (this) {
    ModoAtendimento.local => 'No local',
    ModoAtendimento.distancia => 'À distância',
    ModoAtendimento.ambos => 'Os dois',
  };

  bool get local => this != ModoAtendimento.distancia;
  bool get remoto => this != ModoAtendimento.local;
}

/// Profissões que costumam ser à distância (escolha inicial em "Como você
/// atende?"; exemplos, decisão em aberto).
const profissoesDistancia = [
  'Designer gráfico',
  'Programador',
  'Professor particular',
  'Contador',
  'Advogado',
  'Tradutor',
  'Redator e revisor',
  'Editor de vídeo',
  'Social media',
];

/// RN-125: profissões de tecnologia: só nelas a entrega pode ter programa
/// pronto (.apk, .exe) e script/código-fonte.
const profissoesTecnologia = {'Programador'};

bool ehTecnologia(String profissao) =>
    profissoesTecnologia.contains(profissao) ||
    profissoesTecnologia.contains(profissao.replaceFirst(RegExp(r'a$'), ''));

/// RN-97: modos que o catálogo permite para a profissão (coluna "Atende"
/// de docs/catalogo-de-servicos.md). L → só no local; D → só à
/// distância; L/D (ou profissão fora do catálogo) → os três.
List<ModoAtendimento> modosPermitidos(String profissao) =>
    switch (catalogoServicos.encontrar(profissao)?.atende) {
      AtendeCatalogo.local => const [ModoAtendimento.local],
      AtendeCatalogo.distancia => const [ModoAtendimento.distancia],
      _ => ModoAtendimento.values,
    };

/// O único modo possível (nulo = há escolha, "Como você atende?").
ModoAtendimento? modoUnico(String profissao) {
  final m = modosPermitidos(profissao);
  return m.length == 1 ? m.single : null;
}

/// Modo sugerido para uma profissão nova: o do catálogo quando só há
/// um; com escolha, a sugestão inicial.
ModoAtendimento modoSugerido(String profissao) =>
    modoUnico(profissao) ??
    (profissoesDistancia.contains(profissao)
        ? ModoAtendimento.distancia
        : ModoAtendimento.local);

/// RN-97: a profissão com um modo que o catálogo permite.
ProfissaoEscolhida comModoValido(ProfissaoEscolhida p) =>
    modosPermitidos(p.nome).contains(p.modo)
    ? p
    : p.comModo(modoSugerido(p.nome));

@immutable
class ProfissaoEscolhida {
  const ProfissaoEscolhida(
    this.nome, [
    this.especialidades = const [],
    this.modo = ModoAtendimento.local,
  ]);

  final String nome;
  final List<String> especialidades;

  /// RN-97: no local, à distância ou os dois.
  final ModoAtendimento modo;

  ProfissaoEscolhida com(List<String> esp) =>
      ProfissaoEscolhida(nome, esp, modo);

  ProfissaoEscolhida comModo(ModoAtendimento m) =>
      ProfissaoEscolhida(nome, especialidades, m);
}

/// RN-157: situação do registro de uma profissão regulada.
enum StatusRegistro { emAnalise, conferido, naoEncontrado, suspenso }

/// Documento usado na verificação (lido pela foto; RN-156: a CNH serve
/// de registro para frete e motorista).
enum DocumentoVerificacao { rg, cnh }

/// RN-156 a RN-160: prazos e números de exemplo do registro.
abstract final class RegrasRegistro {
  /// RN-157: o Tatu confere em até 2 dias úteis (exemplo).
  static const diasUteisConferencia = 2;

  /// RN-160: confere de novo de tempos em tempos (exemplo).
  static const rechecarACada = Duration(days: 90);

  /// RN-160: e antes do vencimento (exemplo).
  static const antesDoVencimento = Duration(days: 30);

  static const ufs = [
    'AC',
    'AL',
    'AP',
    'AM',
    'BA',
    'CE',
    'DF',
    'ES',
    'GO',
    'MA',
    'MT',
    'MS',
    'MG',
    'PA',
    'PB',
    'PR',
    'PE',
    'PI',
    'RJ',
    'RN',
    'RS',
    'RO',
    'RR',
    'SC',
    'SP',
    'SE',
    'TO',
  ];
}

String _nomeComparavel(String s) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const para = 'aaaaaeeeeiiiiooooouuuuc';
  final b = StringBuffer();
  for (final ch in s.trim().toLowerCase().split('')) {
    final i = de.indexOf(ch);
    b.write(i < 0 ? ch : para[i]);
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ');
}

/// RN-156: registro informado para uma profissão regulada.
class RegistroProfissional {
  RegistroProfissional({
    required this.profissao,
    required this.conselho,
    required this.uf,
    required this.numero,
  });

  final String profissao;
  final String conselho;
  String uf;
  String numero;
  StatusRegistro status = StatusRegistro.emAnalise;

  /// Por que não conferiu (não achado, nome diferente, cancelado…).
  String? motivo;
  DateTime? conferidoEm;
  DateTime? validade;

  /// RN-159: "CREF 012345-G/SP".
  String get rotulo => '$conselho $numero/$uf';

  /// CNH ainda sem número (documento da verificação foi o RG).
  bool get faltaNumero => numero.trim().isEmpty;
}

enum TipoPix { cpf, celular, email, aleatoria }

extension TipoPixTexto on TipoPix {
  String get nome => switch (this) {
    TipoPix.cpf => 'CPF',
    TipoPix.celular => 'Celular',
    TipoPix.email => 'E-mail',
    TipoPix.aleatoria => 'Chave aleatória',
  };

  /// Dentro do campo: "Sua chave (celular)".
  String get rotulo => switch (this) {
    TipoPix.cpf => 'CPF',
    TipoPix.celular => 'celular',
    TipoPix.email => 'e-mail',
    TipoPix.aleatoria => 'chave aleatória',
  };
}

enum Verificacao { naoEnviada, emAnalise, refazer, reprovada, aprovada }

/// Avaliação que o profissional recebeu (prévia do perfil).
@immutable
class AvaliacaoRecebida {
  const AvaliacaoRecebida(
    this.cliente,
    this.servico,
    this.quando,
    this.texto, {
    this.nota = 5,
  });

  final String cliente;
  final String servico;
  final String quando;
  final String texto;
  final int nota;
}

/// Cadastro e estado do profissional. Versão simulada (sem backend).
class ProfissionalRepo extends ChangeNotifier {
  ProfissionalRepo() {
    restaurar();
  }

  String nome = '';
  String cpf = ''; // só dígitos

  /// Do documento (lido na verificação).
  String nascimento = '';
  String celular = ''; // só dígitos
  bool feminino = false;
  List<ProfissaoEscolhida> profissoes = [];
  TipoPix? pixTipo;
  String? pixChave;
  Verificacao verificacao = Verificacao.naoEnviada;

  /// Fotos da verificação (só câmera, nunca galeria).
  Uint8List? fotoFrente;
  Uint8List? fotoVerso;
  Uint8List? selfie;

  /// Abre a câmera do celular e devolve a foto (null se a pessoa
  /// desistir). Trocável nos testes.
  Future<Uint8List?> Function({required bool frontal}) tirarFoto =
      _tirarComCamera;

  /// O app sempre abre offline.
  bool online = false;

  /// RN-156/RN-157: registro de cada profissão regulada, pelo nome.
  final registros = <String, RegistroProfissional>{};

  /// Documento da verificação (mock: o app ainda não lê a foto).
  DocumentoVerificacao documentoVerificacao = DocumentoVerificacao.rg;

  /// RN-156: número da CNH lido no documento (quando foi a CNH).
  String? cnhDoDocumento;

  /// A dica "Pronta para começar?" já foi vista.
  bool dicaVista = false;

  /// Últimas visitas, a mais recente no fim (true = terminou sem serviço,
  /// só a visita cobrada).
  final List<bool> visitas = [];

  /// Visitas sem serviço entre as últimas [janelaVisitas] (só as depois
  /// da última pausa: quem volta começa do zero, RN-244).
  int get visitasSemServico => visitas
      .skip(_visitasDesde)
      .toList()
      .reversed
      .take(janelaVisitas)
      .where((v) => v)
      .length;

  /// RN-244: a partir de qual visita conta de novo (a da última pausa).
  int _visitasDesde = 0;

  /// RN-244: histórico das pausas da conta.
  final pausas = PausasConta();

  /// RN-244: só contam os eventos depois do início da última pausa.
  Iterable<DateTime> _depois(List<DateTime> l) {
    final d = pausas.contarDepois;
    return d == null ? l : l.where((x) => x.isAfter(d));
  }

  /// RN-255: "Cliente não apareceu" com clientes que não têm ausências
  /// com outros profissionais (os que contam para a pausa).
  final List<DateTime> naoApareceuSuspeitos = [];

  int get naoApareceuRecentes =>
      _depois(naoApareceuSuspeitos)
          .where((d) => clock.now().difference(d) < Limites.janelaNaoApareceu)
          .length;

  /// RN-81/RN-255: tocou em "Cliente não apareceu". [suspeito]: o cliente
  /// não tem ausências com outros profissionais (o servidor sabe).
  void registrarNaoApareceu({bool suspeito = true}) {
    if (suspeito) naoApareceuSuspeitos.add(clock.now());
    if (pausada) online = false;
    notifyListeners();
  }

  /// RN-244: o que pausaria a conta agora, com o motivo que a pessoa vê.
  (CausaPausa, String)? get _motivoPausa {
    if (naoApareceuRecentes >= Limites.naoApareceuSuspeitos) {
      // RN-255: ausências suspeitas.
      return (
        CausaPausa.naoApareceu,
        '$naoApareceuRecentes “Cliente não apareceu” em '
            '${Limites.janelaNaoApareceu.inDays} dias, com clientes que não '
            'faltaram com outros profissionais.',
      );
    }
    if (RegrasRetorno.pausaPorFaltas(
      _depois(faltasRetorno).toList(),
      clock.now(),
    )) {
      // RN-193: 3 faltas no retorno em 90 dias.
      return (
        CausaPausa.faltas,
        '$faltasRecentes faltas em retornos em '
            '${RegrasRetorno.janelaFaltas.inDays} dias.',
      );
    }
    if (sinaisSemEntregaRecentes >= RegrasDistancia.sinaisParaPausar) {
      // RN-106: sinais à distância sem entrega.
      return (
        CausaPausa.sinais,
        '$sinaisSemEntregaRecentes sinais sem entrega em '
            '${RegrasDistancia.janelaSinais.inDays} dias.',
      );
    }
    if (abandonosRecentes >= Prazos.abandonosParaPausar) {
      // RN-79: 3 abandonos em 30 dias.
      return (
        CausaPausa.abandonos,
        '$abandonosRecentes chamados abandonados em '
            '${Prazos.janelaAbandonos.inDays} dias.',
      );
    }
    if (visitasSemServico >= limiteVisitasSemServico) {
      // RN-63: muitas visitas sem serviço.
      return (
        CausaPausa.visitas,
        '$visitasSemServico das últimas $janelaVisitas visitas terminaram '
            'sem serviço.',
      );
    }
    return null;
  }

  /// RN-244: a pausa que vale agora (abre uma nova se algum limite foi
  /// passado). Nula = conta ativa.
  PausaConta? get pausa {
    final agora = clock.now();
    final a = pausas.atual(agora);
    if (a != null) return a;
    final m = _motivoPausa;
    if (m == null) return null;
    _visitasDesde = visitas.length;
    return pausas.abrir(agora, m.$1, m.$2);
  }

  /// RN-244: "Entendi" no aviso da pausa.
  void entenderPausa() {
    final p = pausa;
    if (p == null || p.entendida) return;
    p.entendida = true;
    notifyListeners();
  }

  /// RN-63: muitas visitas sem serviço pausaram a conta.
  bool get pausadaPorVisitas => pausa?.causa == CausaPausa.visitas;

  /// RN-77: chamados que ele aceitou e não foi (devolvidos à busca).
  final List<DateTime> abandonos = [];

  /// RN-79: abandonos dentro de [Prazos.janelaAbandonos].
  int get abandonosRecentes {
    final desde = clock.now().subtract(Prazos.janelaAbandonos);
    return _depois(abandonos).where((d) => d.isAfter(desde)).length;
  }

  /// RN-79: três abandonos em 30 dias pausaram a conta.
  bool get pausadaPorAbandonos => pausa?.causa == CausaPausa.abandonos;

  /// RN-106: sinais à distância que voltaram ao cliente sem entrega.
  final List<DateTime> sinaisSemEntrega = [];

  int get sinaisSemEntregaRecentes {
    final desde = clock.now().subtract(RegrasDistancia.janelaSinais);
    return _depois(sinaisSemEntrega).where((d) => d.isAfter(desde)).length;
  }

  /// RN-106: 3 sinais sem entrega em 30 dias pausaram a conta.
  bool get pausadaPorSinais => pausa?.causa == CausaPausa.sinais;

  /// RN-106: um sinal voltou ao cliente sem entrega.
  void registrarSinalSemEntrega() {
    sinaisSemEntrega.add(clock.now());
    if (pausada) online = false;
    notifyListeners();
  }

  /// Simula a conta pausada por sinais sem entrega (RN-106).
  void pausarPorSinaisParaDemo() {
    final agora = clock.now();
    sinaisSemEntrega
      ..clear()
      ..addAll([
        for (var i = 0; i < RegrasDistancia.sinaisParaPausar; i++)
          agora.subtract(Duration(days: 2 + i * 7)),
      ]);
    online = false;
    notifyListeners();
  }

  /// RN-193: faltas no retorno (não respondeu, não marcou, não veio,
  /// recusa ou "outro problema" derrubados na mediação).
  final List<DateTime> faltasRetorno = [];

  /// RN-193: 3 faltas em 90 dias (exemplo) pausaram a conta.
  bool get pausadaPorFaltas => pausa?.causa == CausaPausa.faltas;

  int get faltasRecentes =>
      _depois(faltasRetorno)
          .where((f) => clock.now().difference(f) < RegrasRetorno.janelaFaltas)
          .length;

  /// RN-192: dívida sem saldo, ligada à conta no Tatu (não é negativação).
  /// Enquanto houver, não recebe chamados nem abre outra conta.
  double divida = 0;

  bool get comDivida => divida > 0;

  /// RN-193: soma 1 falta.
  void registrarFalta() {
    faltasRetorno.add(clock.now());
    if (pausada) online = false;
    notifyListeners();
  }

  /// RN-192: desconto sem saldo vira dívida ligada à conta no Tatu
  /// (identificada pelo CPF, só dentro do Tatu).
  void registrarDivida(double valor) {
    if (valor <= 0) return;
    divida += valor;
    final doc = cpf.replaceAll(RegExp(r'\D'), '');
    if (doc.isNotEmpty) {
      provasServico.dividasPorCpf[doc] =
          (provasServico.dividasPorCpf[doc] ?? 0) + valor;
    }
    online = false;
    notifyListeners();
  }

  /// Conta pausada (por visitas sem serviço, abandonos, sinais, faltas no
  /// retorno, RN-244, ou dívida, RN-192): não fica online.
  bool get pausada => comDivida || pausa != null;

  /// RN-77: registra um abandono (chamado devolvido à busca).
  void registrarAbandono() {
    abandonos.add(clock.now());
    if (pausada) online = false;
    notifyListeners();
  }

  /// Simula a conta pausada por 3 abandonos em 30 dias (RN-79).
  void pausarPorAbandonosParaDemo() {
    final agora = clock.now();
    abandonos
      ..clear()
      ..addAll([
        agora.subtract(const Duration(days: 20)),
        agora.subtract(const Duration(days: 6)),
        agora.subtract(const Duration(hours: 2)),
      ]);
    online = false;
    notifyListeners();
  }

  void registrarVisita({required bool semServico}) {
    visitas.add(semServico);
    if (pausada) online = false;
    notifyListeners();
  }

  /// Simula a conta pausada (5 das últimas 8 visitas sem serviço).
  void pausarParaDemo() {
    visitas
      ..clear()
      ..addAll([false, true, false, true, false, true, true, true]);
    online = false;
    notifyListeners();
  }

  /// RN-356: até onde recebe chamados (uma das etapas da busca).
  int raioKm = RaioBusca.maior;
  String sobre = '';

  /// Texto da demonstração ([demo]).
  static const sobreDemo =
      'Encanadora com experiência em instalação, manutenção e reparo de '
      'sistemas hidráulicos residenciais e comerciais. Atendo casas, '
      'apartamentos e pequenos comércios.';

  String get primeiroNome => nome.trim().split(' ').first;
  bool get temPix => pixChave != null;

  /// Issue #168: a tela mostra só o guardado (RN-355: sem Pix nem CPF); o
  /// servidor ainda não disse se há chave.
  /// Também sem nada guardado e sem resposta (1ª vez, sem internet): nunca
  /// pedir o Pix sem saber se há um.
  bool get soGuardado => !onlineConfirmado || !guardados.pronto('profissional');
  String get profissaoPrincipal =>
      profissoes.isEmpty ? '' : profissoes.first.nome;

  /// "•••.456.789-••"
  String get cpfMascarado {
    // Issue #168: nunca um CPF inventado.
    if (cpf.isEmpty) return '';
    final d = cpf.padRight(11, '0');
    return '•••.${d.substring(3, 6)}.${d.substring(6, 9)}-••';
  }

  /// Volta ao começo (sem cadastro).
  /// RN-218: serviços que contam para os selos (no app, simulados; o
  /// servidor calcula).
  List<ServicoParaSelo> historicoSelos = [];

  /// RN-217/RN-218: os selos agora. Conta pausada perde todos. Só
  /// informam (RN-219): não entram em nada que decide chamados.
  Set<Selo> get selos => calcularSelos(
    servicos: historicoSelos,
    verificado: verificacao == Verificacao.aprovada,
    registroConferido: registros.values.any(
      (r) => r.status == StatusRegistro.conferido,
    ),
    ativa: !pausada,
  );

  void restaurar() {
    historicoSelos = [];
    _guardado = null;
    onlineConfirmado = true;
    nome = '';
    cpf = '';
    nascimento = '';
    celular = '';
    feminino = false;
    profissoes = [];
    _desligadas.clear();
    _profissoesSalvas = null;
    sobre = '';
    registros.clear();
    documentoVerificacao = DocumentoVerificacao.rg;
    cnhDoDocumento = null;
    pixTipo = null;
    pixChave = null;
    verificacao = Verificacao.naoEnviada;
    fotoFrente = null;
    fotoVerso = null;
    selfie = null;
    tirarFoto = _tirarComCamera;
    online = false;
    _vezOnline++;
    _pararPosicao();
    localizacaoSempre = false;
    dicaVista = _dicaNoAparelho;
    raioKm = RaioBusca.maior;
    visitas.clear();
    abandonos.clear();
    sinaisSemEntrega.clear();
    faltasRetorno.clear();
    naoApareceuSuspeitos.clear();
    pausas.limpar();
    _visitasDesde = 0;
    divida = 0;
    notifyListeners();
  }

  /// Cadastro pronto e aprovado (Luiza Vilela), para demonstrações.
  void demo({bool comPix = true, bool aprovada = true}) {
    nome = 'Luiza Vilela';
    cpf = '12345678909';
    nascimento = '12/04/1990';
    celular = '11977776666';
    feminino = true;
    profissoes = const [
      ProfissaoEscolhida('Encanador', [
        'Vazamentos',
        'Desentupimento',
        "Caixa d'água",
      ]),
      // RN-97: uma profissão à distância para a demonstração.
      ProfissaoEscolhida('Designer gráfico', [
        'Logo',
        'Identidade visual',
        'Posts para redes sociais',
      ], ModoAtendimento.distancia),
    ];
    _desligadas.clear();
    sobre = sobreDemo;
    pixTipo = comPix ? TipoPix.cpf : null;
    pixChave = comPix ? cpf : null;
    verificacao = aprovada ? Verificacao.aprovada : Verificacao.emAnalise;
    online = false;
    dicaVista = true;
    visitas.clear();
    abandonos.clear();
    sinaisSemEntrega.clear();
    pausas.limpar();
    _visitasDesde = 0;
    historicoSelos = historicoSelosDemo(clock.now());
    notifyListeners();
  }

  void salvarDados({
    required String nome,
    required String cpf,
    required String celular,
  }) {
    // Sem CAIXA ALTA ("MARIA" → "Maria").
    this.nome = nomeProprio(nome);
    this.cpf = soDigitos(cpf);
    this.celular = soDigitos(celular);
    notifyListeners();
  }

  void definirProfissoes(List<ProfissaoEscolhida> lista) {
    // RN-97: modo único do catálogo já vem marcado.
    profissoes = [for (final p in lista) comModoValido(p)];
    // Profissão que saiu leva o registro junto.
    registros.removeWhere((k, _) => !profissoes.any((p) => p.nome == k));
    notifyListeners();
  }

  /// #229 (RN-359): tira uma profissão (nunca a última). Quem salva é a
  /// tela, por [gravarProfissoes]; o servidor confere o limite.
  void removerProfissao(String nome) {
    if (profissoes.length <= 1) return;
    _desligadas.remove(nome);
    definirProfissoes([
      for (final p in profissoes)
        if (p.nome != nome) p,
    ]);
  }

  // ---------- Profissões reguladas (RN-156 a RN-160) ----------

  /// RN-156: a profissão exige registro?
  bool exigeRegistro(String profissao) =>
      profissoesReguladas.regulada(profissao);

  /// RN-157: só a profissão regulada com registro conferido recebe
  /// chamados; as livres recebem sempre.
  bool podeReceberChamadosDe(String profissao) =>
      !exigeRegistro(profissao) ||
      registros[profissao]?.status == StatusRegistro.conferido;

  /// RN-156: informa conselho, estado e número (sem foto). Fica em análise.
  RegistroProfissional enviarRegistro({
    required String profissao,
    required String conselho,
    required String uf,
    required String numero,
  }) {
    final r = RegistroProfissional(
      profissao: profissao,
      conselho: conselho,
      uf: uf,
      numero: numero.trim(),
    );
    registros[profissao] = r;
    notifyListeners();
    return r;
  }

  /// RN-156: CNH (frete, motorista): lida do documento da verificação; se
  /// o documento foi o RG, fica esperando o número.
  RegistroProfissional registrarCnh(String profissao) {
    final doc = documentoVerificacao == DocumentoVerificacao.cnh
        ? (cnhDoDocumento ?? '')
        : '';
    return enviarRegistro(
      profissao: profissao,
      conselho: 'CNH',
      uf: 'BR',
      numero: doc,
    );
  }

  /// RN-157/RN-158/RN-160: confere na consulta pública. O nome do
  /// registro precisa ser o mesmo do documento; cancelado, suspenso ou
  /// vencido não confere.
  Future<StatusRegistro> conferirRegistro(
    String profissao, {
    DateTime? agora,
  }) async {
    final r = registros[profissao];
    if (r == null || r.faltaNumero) return StatusRegistro.emAnalise;
    final c = consultaRegistro;
    if (c is ConsultaRegistroMock) c.nomePadrao = nome;
    final res = await c.consultar(
      conselho: r.conselho,
      uf: r.uf,
      numero: r.numero,
    );
    final hoje = agora ?? clock.now();
    if (!res.encontrado) {
      r
        ..status = StatusRegistro.naoEncontrado
        ..motivo = 'não encontrado';
    } else if (_nomeComparavel(res.nome ?? '') != _nomeComparavel(nome)) {
      r
        ..status = StatusRegistro.naoEncontrado
        ..motivo = 'nome diferente do documento';
    } else if (res.situacao != SituacaoRegistro.ativo ||
        (res.validade != null && res.validade!.isBefore(hoje))) {
      r
        ..status = StatusRegistro.suspenso
        ..motivo = res.situacao == SituacaoRegistro.ativo
            ? 'vencido'
            : res.situacao.name;
    } else {
      r
        ..status = StatusRegistro.conferido
        ..motivo = null
        ..conferidoEm = hoje
        ..validade = res.validade;
    }
    notifyListeners();
    return r.status;
  }

  /// RN-158: corrigir o número ou o estado volta para "em análise".
  void corrigirRegistro(
    String profissao, {
    required String uf,
    required String numero,
  }) {
    final r = registros[profissao];
    if (r == null) return;
    // Um registro novo, não o mesmo mudado: se o servidor não aceitar, o
    // antigo volta (issue #170).
    registros[profissao] = RegistroProfissional(
      profissao: profissao,
      conselho: r.conselho,
      uf: uf,
      numero: numero.trim(),
    );
    notifyListeners();
  }

  /// RN-160: registros conferidos que precisam de nova conferência
  /// (periódica ou perto do vencimento).
  List<RegistroProfissional> paraRechecar([DateTime? agora]) {
    final hoje = agora ?? clock.now();
    return [
      for (final r in registros.values)
        if (r.status == StatusRegistro.conferido &&
            ((r.conferidoEm != null &&
                    hoje.difference(r.conferidoEm!) >=
                        RegrasRegistro.rechecarACada) ||
                (r.validade != null &&
                    r.validade!.difference(hoje) <=
                        RegrasRegistro.antesDoVencimento)))
          r,
    ];
  }

  /// RN-160: confere de novo; cancelado, suspenso ou vencido pausa só
  /// aquela profissão.
  Future<void> rechecarRegistros([DateTime? agora]) async {
    for (final r in paraRechecar(agora)) {
      await conferirRegistro(r.profissao, agora: agora);
    }
  }

  /// RN-97: muda como atende numa profissão.
  void definirModo(String profissao, ModoAtendimento modo) {
    // RN-97: nunca um modo que o catálogo não permite.
    if (!modosPermitidos(profissao).contains(modo)) return;
    profissoes = [
      for (final p in profissoes) p.nome == profissao ? p.comModo(modo) : p,
    ];
    notifyListeners();
  }

  /// RN-11: profissões desligadas em "Receber chamados de" (as outras,
  /// também uma recém-adicionada, ficam ligadas).
  final _desligadas = <String>{};

  /// RN-157: profissão regulada sem registro conferido fica de fora.
  List<String> get chamadosDe => [
    for (final p in profissoes)
      if (!_desligadas.contains(p.nome) && podeReceberChamadosDe(p.nome))
        p.nome,
  ];

  /// Liga ou desliga uma profissão; pelo menos uma continua ligada.
  void alternarChamadosDe(String profissao) {
    final atual = chamadosDe;
    if (atual.contains(profissao)) {
      if (atual.length == 1) return;
      _desligadas.add(profissao);
    } else {
      _desligadas.remove(profissao);
    }
    notifyListeners();
    // Issue #170: sem internet, vai quando ela voltar (issue #169).
    if (noServidor) {
      filaAcoes.enviar(FilaAcoes.chamadosDe, 'receber_chamados_de', {
        'p_desligadas': [..._desligadas],
      });
    }
  }

  /// RN-11/RN-93: online, com [profissao] ligada e atendendo nesse modo.
  bool recebeChamadoDe(String profissao, {required bool distancia}) =>
      online &&
      profissoes.any(
        (p) =>
            p.nome == profissao &&
            chamadosDe.contains(p.nome) &&
            (distancia ? p.modo.remoto : p.modo.local),
      );

  /// Profissões ligadas em que atende no local / à distância (RN-93).
  bool get recebeNoLocal =>
      profissoes.any((p) => chamadosDe.contains(p.nome) && p.modo.local);
  bool get recebeDistancia =>
      profissoes.any((p) => chamadosDe.contains(p.nome) && p.modo.remoto);

  void definirEspecialidades(String profissao, List<String> esp) {
    profissoes = [
      for (final p in profissoes) p.nome == profissao ? p.com(esp) : p,
    ];
    notifyListeners();
  }

  void adicionarProfissao(ProfissaoEscolhida p) {
    profissoes = [...profissoes, comModoValido(p)];
    notifyListeners();
  }

  /// Simula a checagem do nome do dono da chave. Devolve o erro ou null.
  /// Regra do protótipo: celular diferente do cadastrado é de outra pessoa.
  String? conferirPix(TipoPix tipo, String chave) {
    final t = chave.trim();
    switch (tipo) {
      case TipoPix.cpf:
        return null;
      case TipoPix.celular:
        if (soDigitos(t).length != 11) return 'Digite o celular com DDD.';
        if (soDigitos(t) != celular) {
          return 'Essa chave está no nome de outra pessoa. '
              'Use uma chave em nome de $nome.';
        }
        return null;
      case TipoPix.email:
        return emailValido(t) ? null : 'Digite um e-mail válido.';
      case TipoPix.aleatoria:
        return t.length >= 8 ? null : 'Cole a chave aleatória completa.';
    }
  }

  void salvarPix(TipoPix tipo, String chave) {
    pixTipo = tipo;
    pixChave = tipo == TipoPix.cpf ? cpf : chave.trim();
    notifyListeners();
  }

  void enviarVerificacao() {
    verificacao = Verificacao.emAnalise;
    notifyListeners();
  }

  void definirVerificacao(Verificacao v) {
    verificacao = v;
    notifyListeners();
  }

  /// RN-10: só "Ficar offline" (no app ou no aviso fixo), a conta pausada
  /// ou suspensa e sair da conta deixam o profissional offline.
  void ficarOnline(bool v) {
    if (v && pausada) return;
    // Fase 3: online no servidor precisa da posição (entrarOnline).
    if (v && noServidor) {
      entrarOnline().ignore();
      return;
    }
    // Issue #191: a resposta de um "Ficar online" em curso não vale mais.
    if (!v) _vezOnline++;
    online = v;
    notifyListeners();
    if (v) return;
    _pararPosicao();
    if (!noServidor) return;
    _guardarOnline(false);
    // Issue #169: sem internet, o servidor fica sabendo assim que ela volta.
    filaAcoes.enviar(FilaAcoes.online, 'ficar_online', {'p_online': false});
  }

  void _pararPosicao() {
    _posicao?.cancel();
    _posicao = null;
    localizacaoFundo.desligar();
  }

  /// RN-337: o aparelho manda a localização com o app fechado ("Permitir
  /// sempre", só no Android).
  bool localizacaoSempre = false;

  /// RN-10: o app abre como ficou. Online no servidor ao abrir → volta
  /// online e manda a posição de novo; sem posição agora, continua online
  /// com a última conhecida (RN-337/RN-338).
  Future<void> retomarOnline() async {
    if (pausada || verificacao != Verificacao.aprovada) return;
    online = true;
    notifyListeners();
    if (!noServidor) return;
    await _mandarPosicao();
    await _manterPosicao();
  }

  /// Fase 3: enquanto online, manda a posição de novo de tempos em tempos
  /// (o servidor só conta quem mandou há pouco).
  Timer? _posicao;
  static const reenviarPosicao = Duration(minutes: 5);

  /// Muda a cada "Ficar online", "Ficar offline" e saída da conta: diz se
  /// a resposta que chegou ainda é a da última escolha.
  int _vezOnline = 0;

  /// RN-10: "Ficar online" pelo botão. Aparece online na hora (issue #191);
  /// a posição do aparelho (Fase 3) e o aceite do servidor (cadastro
  /// aprovado, RN-06) vêm por trás. Se um dos dois falha, volta como estava
  /// e devolve o erro.
  Future<String?> entrarOnline() async {
    if (pausada) return null;
    final antes = online;
    final vez = ++_vezOnline;
    online = true;
    notifyListeners();
    if (!noServidor) return null;
    String? erro;
    // Um "Ficar offline" que ainda não chegou sai antes: senão desfaria
    // este.
    if (!await filaAcoes.tentar()) {
      erro = const ErroSemConexao().mensagem;
    } else if (vez == _vezOnline) {
      final p = await pegarPosicao();
      if (vez == _vezOnline) {
        erro = p == null
            ? mensagensDoServidor['sem_localizacao']
            : await _enviarPosicao(p);
        if (vez != _vezOnline && !online && erro == null && noServidor) {
          // Tocou em "Ficar offline" com o envio no ar: o offline pode ter
          // chegado antes deste online.
          filaAcoes.enviar(FilaAcoes.online, 'ficar_online', {
            'p_online': false,
          });
        }
      }
    }
    if (vez != _vezOnline) return null;
    if (erro != null) {
      online = antes;
      notifyListeners();
      return erro;
    }
    online = true;
    _guardarOnline(true);
    notifyListeners();
    await _manterPosicao();
    // Issue #87/RN-336: chamados com o app fechado (pede a permissão na
    // 1ª vez).
    avisosPush.ativar(pedir: true).ignore();
    return null;
  }

  /// Enquanto online: a posição de novo a cada 5 min. Com "Permitir
  /// sempre" (Android), também com o app fechado, com o aviso fixo
  /// (RN-337); senão, só com o app aberto.
  Future<void> _manterPosicao() async {
    _pararPosicao();
    localizacaoSempre = await localizacaoFundo.temSempre();
    notifyListeners();
    if (!online) return;
    if (localizacaoSempre) {
      localizacaoFundo.ligar((p) {
        if (online) _atualizarPosicao(p).ignore();
      });
      return;
    }
    _posicao = Timer.periodic(reenviarPosicao, (t) {
      if (!online) return t.cancel();
      _mandarPosicao().ignore();
    });
  }

  Future<void> _mandarPosicao() async {
    final p = await pegarPosicao();
    if (p != null && online) await _atualizarPosicao(p);
  }

  /// #330: a posição de quem já está online. Nunca liga ninguém: só "Ficar
  /// online" ([_enviarPosicao]) faz isso. Falso do servidor = ficou offline
  /// em outro aparelho.
  Future<void> _atualizarPosicao(Posicao p) async {
    final vez = _vezOnline;
    final Object? r;
    try {
      r = await login.chamarFuncao('mandar_posicao', {
        'p_lat': p.lat,
        'p_lng': p.lng,
      });
    } on ErroLogin {
      return;
    }
    if (r == false && online && vez == _vezOnline) {
      online = false;
      _pararPosicao();
    }
    notifyListeners();
  }

  Future<String?> _enviarPosicao(Posicao p) async {
    try {
      await login.chamarFuncao('ficar_online', {
        'p_online': true,
        'p_lat': p.lat,
        'p_lng': p.lng,
      });
    } on ErroLogin catch (e) {
      return e.mensagem;
    }
    notifyListeners();
    return null;
  }

  // ---------- Servidor (Fase 2) ----------

  /// Logado pelo login de verdade: o cadastro vai para o servidor.
  bool get noServidor => login.ativo && conta.pessoaId != null;

  static const _verificacaoDoServidor = {
    'em_analise': Verificacao.emAnalise,
    'aprovada': Verificacao.aprovada,
    'recusada_corrigivel': Verificacao.refazer,
    'recusada_definitiva': Verificacao.reprovada,
  };

  /// O que vai para `salvar_cadastro_profissional`.
  Map<String, Object?> cadastroParaServidor() => {
    'p_pix_tipo': pixTipo?.name,
    'p_pix_chave': pixChave,
    'p_profissoes': [
      for (final p in profissoes)
        {
          'profissao': p.nome,
          'especialidades': p.especialidades,
          'modo': p.modo.name,
          'registro_conselho': registros[p.nome]?.conselho,
          'registro_uf': registros[p.nome]?.uf,
          'registro_numero': registros[p.nome]?.numero,
        },
    ],
  };

  /// Envia o cadastro para análise (RN-06). Sem servidor, nada a fazer.
  /// Verdadeiro se o servidor já aprovou (modo de teste "aprovar
  /// sozinho", `20261205000006_aprovar_sozinho.sql`).
  Future<bool> enviarAoServidor() async {
    if (!noServidor) return false;
    // RN-06/Fase 5: documento e selfie vão antes; falhou, nada é enviado.
    final fotos = await enviarFotosDaVerificacao();
    await login.chamarFuncao(
      'salvar_cadastro_profissional',
      cadastroParaServidor(),
    );
    _profissoesSalvas = _retratoProfissoes();
    if (fotos != null) {
      await login.chamarFuncao('registrar_verificacao', fotos);
    }
    // A situação que o servidor deu; a Home lê o cadastro novo (#216).
    await carregarDoServidor();
    return verificacao == Verificacao.aprovada;
  }

  /// Ao entrar ou abrir o app: o cadastro guardado no servidor (nada se
  /// a pessoa ainda não é profissional). Nome, CPF e celular vêm da conta.
  Future<void> carregarDoServidor() async {
    if (!noServidor) return;
    final j = await login.chamarFuncao('meu_cadastro_profissional');
    onlineConfirmado = true;
    if (j is! Map) {
      // Ainda não é profissional: o servidor respondeu, a Home sai do
      // esqueleto (#216).
      guardados.chegou('profissional');
      return notifyListeners();
    }
    lerDoServidor(Map<String, dynamic>.from(j));
    // RN-355: guarda só a situação, as profissões e se estava online
    // (nunca Pix, CPF nem documentos).
    _guardado = {
      'verificacao': j['verificacao'],
      'sobre': j['sobre'],
      'online': j['online'],
      'profissoes': [
        for (final p in (j['profissoes'] as List? ?? const []))
          if (p is Map)
            {
              'profissao': p['profissao'],
              'especialidades': p['especialidades'],
              'modo': p['modo'],
            },
      ],
    };
    guardados.chegou('profissional', _guardado);
    // As telas que só ouvem o profissional também saem do "só guardado".
    notifyListeners();
    // RN-10: o app abre como ficou (online se saiu online).
    if (j['online'] == true && !filaAcoes.tem(FilaAcoes.online)) {
      await retomarOnline();
    }
  }

  /// O que está guardado no celular (RN-355).
  Map<String, Object?>? _guardado;

  /// #330: reabrir mostra a última escolha, não a de quando o app abriu.
  void _guardarOnline(bool v) {
    final g = _guardado;
    if (g == null) return;
    guardados.chegou('profissional', _guardado = {...g, 'online': v});
  }

  /// RN-355 (2): falso = o online na tela veio do guardado e o botão
  /// espera o servidor confirmar.
  bool onlineConfirmado = true;

  /// Ao abrir com o guardado: aparece como estava, sem ligar nada.
  void mostrarOnlineGuardado(bool estava) {
    online = estava;
    onlineConfirmado = false;
    notifyListeners();
  }

  /// #217: quando o cadastro foi enviado e até quando vai a análise
  /// (entrada + 1 dia útil, calculado pelo servidor).
  DateTime? enviadoEm;
  DateTime? analiseAte;

  /// Preenche o cadastro com o JSON de `meu_cadastro_profissional`.
  /// #217: a análise acabou desde a última leitura (aprovado ou recusado
  /// de vez). A Home mostra a tela do resultado uma vez e limpa.
  Verificacao? analiseTerminou;

  void lerDoServidor(Map<String, dynamic> j) {
    final antes = verificacao;
    enviadoEm = DateTime.tryParse('${j['enviado_em']}')?.toLocal();
    analiseAte = DateTime.tryParse('${j['analise_ate']}')?.toLocal();
    nome = [conta.nome, conta.sobrenome].where((s) => s.isNotEmpty).join(' ');
    cpf = conta.cpf ?? '';
    celular = conta.celular ?? '';
    verificacao =
        _verificacaoDoServidor[j['verificacao']] ?? Verificacao.emAnalise;
    if ((antes == Verificacao.emAnalise || antes == Verificacao.refazer) &&
        (verificacao == Verificacao.aprovada ||
            verificacao == Verificacao.reprovada)) {
      analiseTerminou = verificacao;
    }
    final tipo = j['pix_tipo'] as String?;
    pixTipo = tipo == null
        ? null
        : TipoPix.values.firstWhere(
            (t) => t.name == tipo,
            orElse: () => TipoPix.cpf,
          );
    pixChave = j['chave_pix'] as String?;
    sobre = (j['sobre'] as String?) ?? '';
    registros.clear();
    profissoes = [
      for (final p in (j['profissoes'] as List? ?? const []))
        ProfissaoEscolhida(
          (p as Map)['profissao'] as String,
          [for (final e in (p['especialidades'] as List? ?? const [])) '$e'],
          ModoAtendimento.values.firstWhere(
            (m) => m.name == p['modo'],
            orElse: () => ModoAtendimento.local,
          ),
        ),
    ];
    for (final p in (j['profissoes'] as List? ?? const [])) {
      final m = p as Map;
      if (m['registro_conselho'] == null) continue;
      registros[m['profissao'] as String] =
          RegistroProfissional(
              profissao: m['profissao'] as String,
              conselho: m['registro_conselho'] as String,
              uf: (m['registro_uf'] as String?) ?? '',
              numero: (m['registro_numero'] as String?) ?? '',
            )
            // #181: o time decide pelo Painel do time.
            ..status = switch (m['situacao']) {
              'liberada' => StatusRegistro.conferido,
              'nao_encontrada' => StatusRegistro.naoEncontrado,
              'pausada' => StatusRegistro.suspenso,
              _ => StatusRegistro.emAnalise,
            };
    }
    // Uma troca de "Receber chamados de" ainda na fila vale mais que o que
    // o servidor tinha (issue #170).
    if (!filaAcoes.tem(FilaAcoes.chamadosDe)) {
      _desligadas
        ..clear()
        ..addAll([
          for (final p in (j['profissoes'] as List? ?? const []))
            if ((p as Map)['ativa'] == false) p['profissao'] as String,
        ]);
    }
    raioKm = RaioBusca.opcaoValida(
      (j['raio_km'] as num?)?.toInt() ?? RaioBusca.maior,
    );
    nascimento = dataBr(j['nascimento'] as String?);
    _profissoesSalvas = _retratoProfissoes();
    online = false;
    notifyListeners();
  }

  // ---------- Mudanças no Perfil (issue #170) ----------

  /// Manda a mudança antes de mostrá-la: falhou, lança [ErroLogin] e nada
  /// muda no app.
  Future<void> _salvarNoPerfil(Map<String, Object?> dados) async {
    if (!noServidor) return;
    await login.chamarFuncao('salvar_perfil_profissional', dados);
  }

  Future<void> gravarSobre(String texto) async {
    await _salvarNoPerfil({'p_sobre': texto.trim()});
    definirSobre(texto);
  }

  Future<void> gravarRaio(int km) async {
    await _salvarNoPerfil({'p_raio_km': km});
    definirRaio(km);
  }

  Future<void> gravarPix(TipoPix tipo, String chave) async {
    await _salvarNoPerfil({
      'p_pix_tipo': tipo.name,
      'p_pix_chave': tipo == TipoPix.cpf ? cpf : chave.trim(),
    });
    salvarPix(tipo, chave);
  }

  /// As profissões e os registros como o servidor os tem.
  ({
    String texto,
    List<ProfissaoEscolhida> profissoes,
    Map<String, RegistroProfissional> registros,
  })?
  _profissoesSalvas;

  ({
    String texto,
    List<ProfissaoEscolhida> profissoes,
    Map<String, RegistroProfissional> registros,
  })
  _retratoProfissoes() => (
    texto: jsonEncode(cadastroParaServidor()['p_profissoes']),
    profissoes: [...profissoes],
    registros: {...registros},
  );

  /// Profissões, especialidades, modo ou registro mudaram e ainda não
  /// foram para o servidor.
  bool get profissoesPorSalvar =>
      noServidor &&
      !soGuardado &&
      _profissoesSalvas != null &&
      _profissoesSalvas!.texto != _retratoProfissoes().texto;

  /// Salva as profissões editadas no Perfil. Falhou: voltam a ser as do
  /// servidor e o erro segue para a tela.
  Future<void> gravarProfissoes() async {
    if (!profissoesPorSalvar) return;
    final novas = _retratoProfissoes();
    try {
      await _salvarNoPerfil({
        'p_profissoes': cadastroParaServidor()['p_profissoes'],
      });
      _profissoesSalvas = novas;
    } on ErroLogin {
      if (_profissoesSalvas case final antes?) {
        profissoes = [...antes.profissoes];
        registros
          ..clear()
          ..addAll(antes.registros);
      }
      notifyListeners();
      rethrow;
    }
  }

  void verDica() {
    if (dicaVista) return;
    dicaVista = true;
    guardaDica.marcar().ignore();
    if (guardaDica is! GuardaDicaNenhuma) _dicaNoAparelho = true;
    notifyListeners();
  }

  /// A dica já foi vista neste aparelho (issue #165); sair da conta não a
  /// traz de volta.
  bool _dicaNoAparelho = false;

  /// Ao abrir o app, antes da 1ª tela.
  Future<void> carregarDica() async {
    try {
      _dicaNoAparelho = await guardaDica.vista();
    } catch (_) {
      _dicaNoAparelho = false; // sem onde ler: mostra
    }
    dicaVista = _dicaNoAparelho;
    notifyListeners();
  }

  void definirSobre(String texto) {
    sobre = texto.trim();
    notifyListeners();
  }

  void definirRaio(int km) {
    raioKm = km;
    notifyListeners();
  }
}

/// A câmera foi negada nas permissões do celular.
class CameraDoDocumentoNegada implements Exception {}

Future<Uint8List?> _tirarComCamera({required bool frontal}) async {
  try {
    final arquivo = await ImagePicker().pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: frontal ? CameraDevice.front : CameraDevice.rear,
      // Selfie menor: o fornecedor aceita até 2 MB (#200).
      maxWidth: frontal ? 1000 : 1600,
      imageQuality: frontal ? 85 : null,
    );
    return await arquivo?.readAsBytes();
  } on Exception catch (e) {
    if ('$e'.contains('access_denied')) throw CameraDoDocumentoNegada();
    rethrow;
  }
}

/// CPF com dígitos verificadores certos.
bool cpfValido(String texto) {
  final d = soDigitos(texto);
  if (d.length != 11 || RegExp(r'^(\d)\1{10}$').hasMatch(d)) return false;
  int digito(int n) {
    var soma = 0;
    for (var i = 0; i < n; i++) {
      soma += int.parse(d[i]) * (n + 1 - i);
    }
    final r = (soma * 10) % 11;
    return r == 10 ? 0 : r;
  }

  return digito(9) == int.parse(d[9]) && digito(10) == int.parse(d[10]);
}

/// Instância única usada pelo app enquanto não há backend.
final profissional = ProfissionalRepo();
