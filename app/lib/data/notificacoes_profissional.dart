import 'package:flutter/foundation.dart';

import 'notificacoes.dart';

/// Avisos sobre os chamados (o "novo chamado" pede confirmação para
/// desligar).
const avisosDeChamado = [
  TipoAviso(
    'novo',
    'Novo chamado',
    'Quando um cliente perto chamar',
    dePedido: true,
  ),
  TipoAviso('respondeu', 'Cliente respondeu', 'Mensagens no chat'),
  TipoAviso(
    'valor',
    'Valor aceito ou nova proposta',
    'Andamento da negociação',
  ),
];

const avisosDeGanhos = [
  TipoAviso(
    'pagamento',
    'Pagamento recebido',
    'Quando o Pix cair na sua conta',
  ),
];

const avisosExtrasProfissional = [
  TipoAviso('resumo', 'Resumo semanal de ganhos', 'Toda segunda-feira'),
  TipoAviso('dicas', 'Dicas e novidades', 'Como receber mais chamados'),
];

/// Som que toca quando chega um chamado.
enum SomChamado { alerta, sino, buzina, padrao }

/// RN-339: "Quanto tempo tocar" o aviso do chamado.
enum TocarChamado {
  /// Durante todo o tempo do chamado (RN-18), até o profissional agir.
  ateResponder('Até eu responder'),

  /// Só nos primeiros 30 segundos; depois, em silêncio.
  soNoComeco('Só no começo (30 s)');

  const TocarChamado(this.texto);
  final String texto;
}

extension SomChamadoTexto on SomChamado {
  String get nome => switch (this) {
    SomChamado.alerta => 'Alerta Tatu',
    SomChamado.sino => 'Sino',
    SomChamado.buzina => 'Buzina',
    SomChamado.padrao => 'Padrão do celular',
  };

  /// Arquivo em assets/sons/.
  String get arquivo => switch (this) {
    SomChamado.alerta => 'sons/chamado.wav',
    SomChamado.sino => 'sons/sino.wav',
    SomChamado.buzina => 'sons/buzina.wav',
    SomChamado.padrao => 'sons/padrao.wav',
  };
}

/// Notificações do profissional. As escolhas, o som e a vibração ficam
/// na conta (issue #82); a permissão do celular fica no aparelho.
class NotificacoesProfissionalRepo extends ChangeNotifier {
  NotificacoesProfissionalRepo() {
    restaurar();
  }

  /// Avisa o servidor de cada mudança (ligado só no app de verdade).
  static void Function(Map<String, Object?> dados)? aoMudar;

  late Map<String, bool> _ligado;

  /// O que vai para o servidor.
  Map<String, Object?> toJson() => {
    'avisos': Map.of(_ligado),
    'som': som.name,
    'vibrar': vibrar,
    'tocar': tocar.name,
  };

  /// Ao entrar ou abrir o app: as escolhas guardadas na conta.
  void doServidor(Object? j) {
    if (j is! Map) return;
    lerAvisos(_ligado, j['avisos']);
    for (final s in SomChamado.values) {
      if (s.name == j['som']) som = s;
    }
    if (j['vibrar'] case final bool v) vibrar = v;
    for (final t in TocarChamado.values) {
      if (t.name == j['tocar']) tocar = t;
    }
    notifyListeners();
  }

  /// Ao sair da conta: escolhas no padrão (a permissão do celular fica).
  void voltarAoPadrao() {
    _ligado = _padrao();
    som = SomChamado.alerta;
    vibrar = true;
    tocar = TocarChamado.ateResponder;
    notifyListeners();
  }

  static Map<String, bool> _padrao() => {
    for (final a in [...avisosDeChamado, ...avisosDeGanhos]) a.id: true,
    for (final a in avisosExtrasProfissional) a.id: false,
  };

  void _mudou() {
    notifyListeners();
    aoMudar?.call(toJson());
  }

  /// Já mostramos o pedido de permissão ("Não perca nenhum chamado").
  bool perguntado = false;

  /// Permissão de notificação no celular (Ajustes do sistema).
  bool permitidoNoCelular = true;

  SomChamado som = SomChamado.alerta;
  bool vibrar = true;

  /// RN-339: "Quanto tempo tocar".
  TocarChamado tocar = TocarChamado.ateResponder;

  bool ligado(String id) => permitidoNoCelular && (_ligado[id] ?? false);

  /// Resumo para o Perfil.
  bool get ativas => permitidoNoCelular && ligado('novo');

  void restaurar() {
    _ligado = _padrao();
    perguntado = false;
    permitidoNoCelular = true;
    som = SomChamado.alerta;
    vibrar = true;
    tocar = TocarChamado.ateResponder;
    notifyListeners();
  }

  void definir(String id, bool valor) {
    _ligado[id] = valor;
    _mudou();
  }

  void ativarTodas() {
    _ligado.updateAll((_, _) => true);
    _mudou();
  }

  /// Resposta ao pedido de permissão.
  void responderPermissao({required bool permitiu}) {
    perguntado = true;
    permitidoNoCelular = permitiu;
    notifyListeners();
  }

  /// Simula a pessoa negar notificações nos Ajustes do celular.
  void negarNoCelular() {
    perguntado = true;
    permitidoNoCelular = false;
    notifyListeners();
  }

  void escolherSom(SomChamado s) {
    som = s;
    _mudou();
  }

  void definirVibrar(bool v) {
    vibrar = v;
    _mudou();
  }

  void escolherTocar(TocarChamado t) {
    tocar = t;
    _mudou();
  }
}

/// Instância única usada pelo app enquanto não há backend.
final notificacoesProfissional = NotificacoesProfissionalRepo();
