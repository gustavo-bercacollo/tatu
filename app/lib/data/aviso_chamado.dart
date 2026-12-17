import 'package:flutter/foundation.dart';

import 'notificacoes_profissional.dart';

/// O aviso do chamado com o app fechado (RN-336, RN-339 a RN-341).
///
/// No Android, o app monta o próprio aviso no tipo "Chamados" (som do
/// chamado repetindo, vibração longa, botões "Ver chamado" e "Recusar",
/// some em 45 s): o servidor manda o chamado só com dados
/// (`enviar-avisos`). A implementação do Android fica em
/// `aviso_chamado_android.dart`; nos testes, no navegador e no iPhone (por
/// enquanto) vale [SemAvisoChamado].
abstract class AvisoChamado {
  /// Cria (ou troca) o tipo "Chamados" com o som e a vibração escolhidos em
  /// "Som do novo chamado" e com "Quanto tempo tocar" (RN-339). Chamado ao
  /// abrir o app e a cada mudança.
  Future<void> prepararCanal(
    SomChamado som, {
    required bool vibrar,
    required TocarChamado tocar,
  });

  /// RN-341: o celular está silenciando os chamados do Tatu (notificações
  /// do app ou o tipo "Chamados" desligados)?
  Future<bool> silenciado();

  /// RN-341: mostra no próprio celular um aviso igual ao de um chamado.
  Future<void> testar();

  /// Abre os ajustes de notificação do Tatu no celular.
  Future<void> abrirAjustes();

  /// O pedido do aviso de chamado que abriu o app ("Ver chamado"), se foi
  /// assim que ele abriu. Lido uma vez.
  Future<String?> pedidoQueAbriu();
}

/// Sem aviso próprio (testes, navegador, iPhone por enquanto).
class SemAvisoChamado implements AvisoChamado {
  @override
  Future<void> prepararCanal(
    SomChamado som, {
    required bool vibrar,
    required TocarChamado tocar,
  }) async {}

  @override
  Future<bool> silenciado() async => false;

  @override
  Future<void> testar() async {}

  @override
  Future<void> abrirAjustes() async {}

  @override
  Future<String?> pedidoQueAbriu() async => null;
}

/// O aviso em uso (o do Android em `app_real.dart`; trocado nos testes).
AvisoChamado avisoChamado = SemAvisoChamado();

/// Dá para testar o aviso de verdade neste aparelho (o botão "Testar som
/// do chamado" só aparece onde existe o tipo "Chamados").
bool get temAvisoChamado => avisoChamado is! SemAvisoChamado;

/// RN-340: o app abriu por "Ver chamado", mas o chamado já não está
/// disponível. A Home do profissional mostra "Este chamado não está mais
/// disponível".
final chamadoIndisponivel = ValueNotifier<int>(0);

/// #181: aviso que chegou com o app na frente (o Android chama). O app
/// relê o cadastro quando é do registro ou do cadastro.
void Function(Map<String, dynamic> dados)? avisoNaFrente;

/// Pedido que abriu o app pelo aviso, à espera da 1ª leitura dos chamados.
String? pedidoDoAviso;

/// RN-340: depois da 1ª leitura dos chamados, confere se o chamado do
/// aviso que abriu o app ainda está lá.
void conferirChamadoDoAviso(Iterable<String> disponiveis) {
  final p = pedidoDoAviso;
  if (p == null) return;
  pedidoDoAviso = null;
  if (!disponiveis.contains(p)) chamadoIndisponivel.value++;
}
