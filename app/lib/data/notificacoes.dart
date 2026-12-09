import 'package:flutter/foundation.dart';

/// Um tipo de aviso que a pessoa pode ligar ou desligar.
@immutable
class TipoAviso {
  const TipoAviso(this.id, this.titulo, this.detalhe, {this.dePedido = false});

  final String id;
  final String titulo;
  final String detalhe;

  /// Aviso sobre o pedido em andamento: desligar pede confirmação.
  final bool dePedido;
}

const avisosDePedido = [
  TipoAviso(
    'aceitou',
    'Profissional aceitou',
    'Quando alguém aceitar seu pedido',
    dePedido: true,
  ),
  TipoAviso(
    'caminho',
    'A caminho e chegada',
    'Quando o profissional sair e chegar',
    dePedido: true,
  ),
  TipoAviso(
    'mensagens',
    'Mensagens',
    'Novas mensagens no chat',
    dePedido: true,
  ),
  TipoAviso(
    'pagamento',
    'Valor e pagamento',
    'Propostas, cobranças e recibos',
    dePedido: true,
  ),
];

const avisosExtras = [
  TipoAviso('novidades', 'Novidades do Tatu', 'Dicas e promoções'),
  TipoAviso('avaliar', 'Lembrete para avaliar', 'Depois de cada serviço'),
];

/// Lê as escolhas que vieram do servidor (só ids conhecidos e valores
/// verdadeiro/falso; o resto fica como está).
void lerAvisos(Map<String, bool> destino, Object? avisos) {
  if (avisos is! Map) return;
  for (final e in avisos.entries) {
    final v = e.value;
    if (destino.containsKey(e.key) && v is bool) destino[e.key as String] = v;
  }
}

/// Preferências de notificação do cliente. As escolhas ficam na conta
/// (issue #82, `20261208000006_notificacoes.sql`); a permissão do celular
/// fica no aparelho.
class NotificacoesRepo extends ChangeNotifier {
  NotificacoesRepo() {
    restaurar();
  }

  /// Avisa o servidor de cada mudança (ligado só no app de verdade).
  static void Function(Map<String, Object?> dados)? aoMudar;

  late Map<String, bool> _ligado;

  /// O que vai para o servidor.
  Map<String, Object?> toJson() => {'avisos': Map.of(_ligado)};

  /// Ao entrar ou abrir o app: as escolhas guardadas na conta.
  void doServidor(Object? j) {
    if (j is! Map) return;
    lerAvisos(_ligado, j['avisos']);
    notifyListeners();
  }

  /// Ao sair da conta: escolhas no padrão (a permissão do celular fica).
  void voltarAoPadrao() {
    _ligado = _padrao();
    notifyListeners();
  }

  static Map<String, bool> _padrao() => {
    for (final a in avisosDePedido) a.id: true,
    'novidades': false,
    'avaliar': true,
  };

  void _mudou() {
    notifyListeners();
    aoMudar?.call(toJson());
  }

  /// Permissão de notificação no celular (Ajustes do sistema).
  bool permitidoNoCelular = true;

  bool ligado(String id) => permitidoNoCelular && (_ligado[id] ?? false);

  /// Resumo para o Perfil.
  bool get ativas =>
      permitidoNoCelular && avisosDePedido.any((a) => _ligado[a.id] ?? false);

  void restaurar() {
    _ligado = _padrao();
    permitidoNoCelular = true;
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

  /// Simula a pessoa negar notificações nos Ajustes do celular.
  void negarNoCelular() {
    permitidoNoCelular = false;
    notifyListeners();
  }

  /// O que o aparelho permite de verdade (issue #87).
  void definirPermissao(bool permitido) {
    if (permitidoNoCelular == permitido) return;
    permitidoNoCelular = permitido;
    notifyListeners();
  }
}

/// Instância única usada pelo app enquanto não há backend.
final notificacoes = NotificacoesRepo();
