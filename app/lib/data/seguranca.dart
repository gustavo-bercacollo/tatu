import 'dart:async';

import 'package:flutter/foundation.dart';

import '../shared/formatadores.dart';
import 'conta.dart';
import 'pedido_servidor.dart' show pedidoEmConversa;
import 'pedidos.dart';
import 'servico_profissional.dart';
import 'exemplos.dart';

/// O atendimento em curso, do ponto de vista de quem usa o app
/// (cliente ou profissional): quem é a outra pessoa e onde é.
@immutable
class Atendimento {
  const Atendimento({
    required this.doCliente,
    required this.outro,
    required this.outroFeminino,
    required this.rua,
    this.complemento = '',
    this.bairro = 'Jardim Primavera, São Paulo',
    this.celularOutro = '(11) 9••••-7777',
    this.pedido = 'TT-48213',
    this.chegouAs = '',
    this.descricao = '',
    this.idServidor,
  });

  /// O número do pedido no servidor (nulo = o servidor acha o aberto).
  final String? idServidor;

  /// Quem usa o app é o cliente (senão, o profissional).
  final bool doCliente;

  /// Nome da outra pessoa (cliente ou profissional).
  final String outro;
  final bool outroFeminino;
  final String rua;
  final String complemento;
  final String bairro;
  final String celularOutro;
  final String pedido;

  /// Hora em que o profissional chegou (vazio = ainda não).
  final String chegouAs;
  final String descricao;

  String get primeiroNome => outro.split(' ').first;

  /// "a cliente", "o profissional"…
  String get papel => doCliente
      ? (outroFeminino ? 'a profissional' : 'o profissional')
      : (outroFeminino ? 'a cliente' : 'o cliente');

  static const exemplo = Atendimento(
    doCliente: false,
    outro: 'Ana Martins',
    outroFeminino: true,
    rua: 'Rua das Flores, 120',
    complemento: 'Apto 4',
    chegouAs: '14:32',
  );

  factory Atendimento.doServico(ServicoAceito s, {String chegouAs = ''}) =>
      Atendimento(
        doCliente: false,
        outro: s.cliente,
        outroFeminino: s.feminino,
        rua: s.rua,
        complemento: s.referencia.split(' · ').first,
        bairro: s.bairro,
        celularOutro: s.celularCliente,
        pedido: s.pedido,
        chegouAs: chegouAs,
        descricao: s.descricao,
        idServidor: pedidoEmConversa,
      );

  factory Atendimento.doPedido(PedidoAndamento p) => Atendimento(
    doCliente: true,
    outro: p.profissional,
    outroFeminino: p.feminino,
    rua: p.endereco,
    bairro: Exemplos.ligados ? 'Jardim Primavera, São Paulo' : '',
    celularOutro: Exemplos.ligados ? '(11) 9••••-4321' : '',
    pedido: Exemplos.ligados ? 'TT-48213' : '',
    descricao: p.descricao,
    idServidor: p.idServidor,
  );
}

/// Como o cliente se identifica (só o Tatu vê).
enum Identidade { naoInformado, mulher, homem, outro, prefiroNaoDizer }

extension IdentidadeTexto on Identidade {
  String get nome => switch (this) {
    Identidade.naoInformado => 'Não informado',
    Identidade.mulher => 'Mulher',
    Identidade.homem => 'Homem',
    Identidade.outro => 'Outro',
    Identidade.prefiroNaoDizer => 'Prefiro não dizer',
  };
}

/// "Quem é?" na folha "Adicionar contato" (RN-329). Na lista e no
/// servidor, em minúsculas ("irmã").
const relacoesContato = [
  'Mãe',
  'Pai',
  'Irmã',
  'Irmão',
  'Cônjuge',
  'Amiga',
  'Amigo',
  'Outro',
];

/// Pessoa que recebe o alerta silencioso (RN-52, RN-53). Do contato o
/// Tatu guarda só nome, celular e relação (RN-330).
@immutable
class ContatoConfianca {
  const ContatoConfianca({
    this.id = '',
    required this.nome,
    required this.relacao,
    required this.celular,
    this.smsEnviadoEm,
  });

  /// Id no servidor (vazio nos exemplos).
  final String id;

  final String nome;

  /// "irmã", "marido"…
  final String relacao;

  /// DDD + 9 dígitos, sem máscara: "11988881234".
  final String celular;

  /// Quando o SMS da RN-330 saiu (nulo = não saiu).
  final DateTime? smsEnviadoEm;

  String get primeiroNome => nome.trim().split(' ').first;

  /// Na lista: "(11) 9••••-1234".
  String get celularMascarado => celular.length == 11
      ? '(${celular.substring(0, 2)}) 9••••-${celular.substring(7)}'
      : celular;

  /// Pela relação: mãe, irmã, amiga são femininas; pai, irmão, amigo,
  /// masculinas; cônjuge e outro não dizem (nulo).
  bool? get feminino => switch (relacao) {
    'mãe' || 'irmã' || 'amiga' || 'esposa' => true,
    'pai' || 'irmão' || 'amigo' || 'marido' => false,
    _ => null,
  };

  /// Selo "SMS enviado" (tela 64) nas primeiras 24 h.
  bool get smsRecente =>
      smsEnviadoEm != null &&
      DateTime.now().difference(smsEnviadoEm!) < const Duration(hours: 24);

  static ContatoConfianca? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'], nome = j['nome'], cel = j['celular'];
    final rel = j['relacao'];
    if (id is! String || nome is! String || cel is! String || rel is! String) {
      return null;
    }
    final sms = j['sms_enviado_em'];
    return ContatoConfianca(
      id: id,
      nome: nome,
      relacao: rel,
      celular: cel,
      smsEnviadoEm: sms is String ? DateTime.tryParse(sms)?.toLocal() : null,
    );
  }
}

/// Erro ao adicionar um contato, com o texto da tela (RN-329).
class ErroContato implements Exception {
  const ErroContato(this.mensagem);
  final String mensagem;
}

/// Os 11 dígitos de um celular (aceita máscara e +55).
String celularSoDigitos(String texto) {
  final d = soDigitos(texto);
  return d.length > 11 ? d.substring(d.length - 11) : d;
}

/// Celular do Brasil: DDD (sem zero) + 9 + 8 dígitos.
bool celularValido(String digitos) =>
    RegExp(r'^[1-9]{2}9[0-9]{8}$').hasMatch(digitos);

/// #333: em que ponto está o alerta silencioso. Só [enviado] quer dizer que
/// o Tatu recebeu.
enum EstadoAlerta { nenhum, enviando, enviado, naoSaiu }

class _Alerta {
  _Alerta(this.pedido, this.outro);
  String? pedido;

  /// A outra pessoa do atendimento (o alerta não passa para o próximo).
  String? outro;
  String? id;
  EstadoAlerta estado = EstadoAlerta.enviando;
  Timer? tentar;
}

/// Segurança do cliente e do profissional durante o atendimento.
class SegurancaRepo extends ChangeNotifier {
  SegurancaRepo() {
    restaurar();
    // No app, a dica do escudo aparece na 1ª vez de cada modo.
    dicaEscudoCliente = false;
    dicaEscudoProfissional = false;
  }

  /// Já mostrou a dica "Botão de segurança" neste modo.
  bool dicaEscudoCliente = true;
  bool dicaEscudoProfissional = true;

  bool dicaEscudoVista({required bool cliente}) =>
      cliente ? dicaEscudoCliente : dicaEscudoProfissional;

  void verDicaEscudo({required bool cliente}) {
    if (cliente) {
      dicaEscudoCliente = true;
    } else {
      dicaEscudoProfissional = true;
    }
  }

  /// Para a demo e as capturas: mostra a dica de novo.
  void mostrarDicaEscudo() {
    dicaEscudoCliente = false;
    dicaEscudoProfissional = false;
  }

  static const maxContatos = 5;

  /// Servidor (app de verdade): adiciona e manda o SMS (RN-330); devolve
  /// o contato salvo. Nulo (testes, sem conta) = só no aparelho.
  static Future<ContatoConfianca?> Function(
    String nome,
    String celular,
    String relacao,
  )?
  aoAdicionar;

  /// Servidor: apaga o contato (RN-330).
  static void Function(String id)? aoRemover;

  /// RN-329: confere, adiciona e devolve o contato. Erro vira
  /// [ErroContato] com o texto da tela.
  Future<ContatoConfianca> adicionar({
    required String nome,
    required String celular,
    required String relacao,
  }) async {
    final cel = celularSoDigitos(celular);
    final rel = relacao.toLowerCase();
    if (!celularValido(cel)) throw const ErroContato('Confira o número');
    final meu = conta.celular;
    if (meu != null && celularSoDigitos(meu) == cel) {
      throw const ErroContato('Use o celular de outra pessoa');
    }
    for (final c in contatos) {
      if (c.celular == cel) {
        final artigo = switch (c.feminino) {
          true => 'A ',
          false => 'O ',
          null => '',
        };
        throw ErroContato('$artigo${c.primeiroNome} já está nos seus contatos');
      }
    }
    if (contatos.length >= maxContatos) {
      throw const ErroContato('Você já tem 5 contatos.');
    }
    final doServidor = await aoAdicionar?.call(nome.trim(), cel, rel);
    final novo =
        doServidor ??
        ContatoConfianca(
          id: 'local-${DateTime.now().microsecondsSinceEpoch}',
          nome: nome.trim(),
          relacao: rel,
          celular: cel,
          smsEnviadoEm: DateTime.now(),
        );
    contatos = [...contatos, novo];
    notifyListeners();
    return novo;
  }

  /// Ao entrar ou abrir o app: os contatos da conta.
  void doServidor(List<ContatoConfianca> lista) {
    contatos = List.unmodifiable(lista);
    notifyListeners();
  }

  late List<ContatoConfianca> contatos;

  /// Contatos acompanham todo atendimento ao vivo, não só no alerta.
  bool compartilharTudo = true;

  /// #134: os contatos de confiança recebem o alerta e o acompanhamento por
  /// SMS? Enquanto não, nenhuma tela pode dizer que eles foram avisados.
  static bool contatosRecebem = false;

  /// Servidor (#333): dispara o alerta e devolve o número dele; nulo = não
  /// chegou. Sem isto (testes), o alerta nunca sai.
  static Future<String?> Function(bool cliente, String? pedido)? aoAlertar;

  /// O servidor recebeu o alerta (começa a mandar a posição).
  static void Function(String id)? aoAlertaSair;
  static void Function(String id)? aoEncerrarAlerta;

  /// Servidor (#334, RN-55): encerra o atendimento, bloqueia a outra pessoa
  /// e avisa o time. Sem internet, sai quando ela voltar.
  static void Function(bool cliente, String? pedido)? aoSair;

  /// A saída ainda não chegou ao Tatu (sem internet)?
  static bool Function(bool cliente, String? pedido) saidaEsperando = (_, _) =>
      false;

  /// De quanto em quanto tempo tenta de novo o alerta que não saiu.
  static Duration tentarDeNovo = const Duration(seconds: 5);

  /// Alerta silencioso disparado no atendimento atual, separado por modo
  /// (chave: é cliente). Acaba junto com o atendimento.
  final _alertas = <bool, _Alerta>{};
  bool get alertaCliente => _alertas.containsKey(true);
  bool get alertaProfissional => _alertas.containsKey(false);

  bool alertaAtivoPara({required bool cliente}) =>
      _alertas.containsKey(cliente);

  EstadoAlerta estadoAlerta({required bool cliente}) =>
      _alertas[cliente]?.estado ?? EstadoAlerta.nenhum;

  bool alertaVale(String id) => _alertas.values.any((a) => a.id == id);

  /// Preferências do cliente: como se identifica e se prefere
  /// profissionais mulheres (só para quem se identifica como mulher).
  Identidade identidade = Identidade.naoInformado;
  bool preferirMulheres = false;

  /// #203 (RN-59): selfie da cliente aprovada (selo "Cliente verificada").
  bool identidadeVerificada = false;

  /// O servidor disse se a conta já tem a identidade conferida.
  void definirIdentidadeVerificada(bool v) {
    if (v == identidadeVerificada) return;
    identidadeVerificada = v;
    notifyListeners();
  }

  /// Com [ligarPreferencia], veio do "Preferir profissionais mulheres"
  /// e já liga a preferência.
  void verificarIdentidade({bool ligarPreferencia = false}) {
    identidadeVerificada = true;
    if (ligarPreferencia) {
      identidade = Identidade.mulher;
      preferirMulheres = true;
    }
    notifyListeners();
  }

  /// Preferências de atendimento: só clientes mulheres (para
  /// profissionais mulheres) e só clientes verificados.
  bool soMulheres = false;
  bool soVerificados = false;

  /// Fase real: sem contatos de confiança até a pessoa cadastrar.
  void limpar() {
    restaurar();
    contatos = const [];
  }

  void restaurar() {
    contatos = const [
      ContatoConfianca(
        id: 'demo-mariana',
        nome: 'Mariana Souza',
        relacao: 'irmã',
        celular: '11988881234',
      ),
      ContatoConfianca(
        id: 'demo-joao',
        nome: 'João Vieira',
        relacao: 'marido',
        celular: '11977775678',
      ),
    ];
    compartilharTudo = true;
    esquecerAlertas();
    dicaEscudoCliente = true;
    dicaEscudoProfissional = true;
    identidade = Identidade.naoInformado;
    preferirMulheres = false;
    identidadeVerificada = false;
    soMulheres = false;
    soVerificados = false;
    notifyListeners();
  }

  void definirSoMulheres(bool v) {
    soMulheres = v;
    notifyListeners();
  }

  void definirSoVerificados(bool v) {
    soVerificados = v;
    notifyListeners();
  }

  /// RN-51/RN-52: dispara o alerta. Verdadeiro só quando o servidor
  /// confirmou que recebeu; se não saiu, continua tentando sozinho até a
  /// pessoa encerrar. Tocar de novo pede de novo (o servidor não repete o
  /// que o time ainda não tratou).
  Future<bool> acionarAlerta({
    required bool cliente,
    String? pedido,
    String? outro,
  }) {
    final a = _alertas[cliente] ??= _Alerta(pedido, outro);
    a.pedido ??= pedido;
    a.outro ??= outro;
    if (a.estado != EstadoAlerta.enviado) a.estado = EstadoAlerta.enviando;
    notifyListeners();
    return _mandarAlerta(cliente, a);
  }

  Future<bool> _mandarAlerta(bool cliente, _Alerta a) async {
    a.tentar?.cancel();
    String? id;
    try {
      id = await aoAlertar?.call(cliente, a.pedido);
    } catch (_) {
      // Não saiu.
    }
    if (_alertas[cliente] != a) {
      // Encerrado enquanto saía: o servidor também precisa saber.
      if (id != null && !alertaVale(id)) aoEncerrarAlerta?.call(id);
      return false;
    }
    if (id == null) {
      a.estado = EstadoAlerta.naoSaiu;
      if (aoAlertar != null) {
        a.tentar?.cancel();
        a.tentar = Timer(
          tentarDeNovo,
          () => _mandarAlerta(cliente, a).ignore(),
        );
      }
    } else {
      a.tentar?.cancel();
      a
        ..id = id
        ..estado = EstadoAlerta.enviado;
      aoAlertaSair?.call(id);
    }
    notifyListeners();
    return id != null;
  }

  /// Ao abrir o app: o alerta que o servidor diz que continua valendo.
  void retomarAlerta(String id, {required bool cliente}) {
    if (_alertas.containsKey(cliente)) return;
    _alertas[cliente] = _Alerta(null, null)
      ..id = id
      ..estado = EstadoAlerta.enviado;
    aoAlertaSair?.call(id);
    notifyListeners();
  }

  /// O time já tratou (ou passou do tempo): o servidor disse para parar.
  void alertaAcabou(String id) {
    _alertas.removeWhere((_, a) => a.id == id);
    notifyListeners();
  }

  /// Saiu da conta: os alertas dela saem da tela (o servidor e o time
  /// continuam com eles).
  void esquecerAlertas() {
    for (final a in _alertas.values) {
      a.tentar?.cancel();
    }
    _alertas.clear();
  }

  /// Atendimento novo do profissional: o alerta do anterior não continua,
  /// mas reabrir a tela do mesmo atendimento não apaga o dele.
  void atendimentoNovo({required String outro}) {
    final a = _alertas[false];
    if (a == null || a.outro == null || a.outro == outro) return;
    encerrarAlerta(cliente: false);
  }

  /// Fim do atendimento: o alerta não passa para o próximo pedido.
  void encerrarAlerta({required bool cliente}) {
    final a = _alertas.remove(cliente);
    if (a == null) return;
    a.tentar?.cancel();
    if (a.id case final id?) aoEncerrarAlerta?.call(id);
    notifyListeners();
  }

  void definirIdentidade(Identidade i) {
    identidade = i;
    if (i != Identidade.mulher) preferirMulheres = false;
    notifyListeners();
  }

  void definirPreferirMulheres(bool v) {
    preferirMulheres = v && identidade == Identidade.mulher;
    notifyListeners();
  }

  void remover(ContatoConfianca c) {
    contatos = [
      for (final x in contatos)
        if (x != c) x,
    ];
    notifyListeners();
    if (c.id.isNotEmpty) aoRemover?.call(c.id);
  }

  void definirCompartilhar(bool v) {
    compartilharTudo = v;
    notifyListeners();
  }
}

final seguranca = SegurancaRepo();
