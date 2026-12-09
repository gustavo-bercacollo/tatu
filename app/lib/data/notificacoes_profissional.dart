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
  };

  /// Ao entrar ou abrir o app: as escolhas guardadas na conta.
  void doServidor(Object? j) {
    if (j is! Map) return;
    lerAvisos(_ligado, j['avisos']);
    for (final s in SomChamado.values) {
      if (s.name == j['som']) som = s;
    }
    if (j['vibrar'] case final bool v) vibrar = v;
    notifyListeners();
  }

  /// Ao sair da conta: escolhas no padrão (a permissão do celular fica).
  void voltarAoPadrao() {
    _ligado = _padrao();
    som = SomChamado.alerta;
    vibrar = true;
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

  bool ligado(String id) => permitidoNoCelular && (_ligado[id] ?? false);

  /// Resumo para o Perfil.
  bool get ativas => permitidoNoCelular && ligado('novo');

  void restaurar() {
    _ligado = _padrao();
    perguntado = false;
    permitidoNoCelular = true;
    som = SomChamado.alerta;
    vibrar = true;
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
}

/// Instância única usada pelo app enquanto não há backend.
final notificacoesProfissional = NotificacoesProfissionalRepo();
