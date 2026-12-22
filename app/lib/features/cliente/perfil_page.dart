import '../../data/contatos_servidor.dart';
import 'home_page.dart';
import '../../shared/widgets/esqueleto.dart';
import '../../data/sugestoes_tatu.dart' show ModoConta;
import '../entrada/enviar_sugestao_page.dart';
import '../entrada/dicas/dicas_page.dart' show itemDicasTatu;

import 'package:flutter/material.dart';

import '../../data/guardado/guardados.dart';
import '../../data/seguranca.dart';
import '../../shared/widgets/aviso_topo.dart';
import '../entrada/seguranca.dart';
import 'preferencias_cliente_page.dart';
import 'verificar_identidade_page.dart';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../profissional/trocar_modo.dart';
import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import '../../data/avaliacoes.dart';
import '../../data/avisos_push.dart';
import '../../data/conta.dart';
import '../../data/login.dart';
import '../../data/profissional.dart';
import '../../data/canal_tatu.dart';
import '../../data/enderecos.dart';
import '../../data/plano_fixo.dart';
import '../../data/conversas.dart';
import '../../data/conversas_profissional.dart';
import '../../data/foto_perfil.dart';
import '../../data/meus_retornos.dart';
import '../../data/retorno.dart';
import '../../shared/widgets/cartao_retorno.dart' show esquecerFotosDoRetorno;
import '../../data/notificacoes.dart';
import '../../data/notificacoes_profissional.dart';
import '../../data/pagamentos.dart';
import '../../data/pedidos.dart';
import '../../shared/widgets/abas_cliente.dart';
import '../../shared/widgets/avatar_usuario.dart';
import '../../shared/widgets/grupo_cartao.dart';
import '../../shared/widgets/lista_agrupada.dart';
import 'abas.dart';
import 'ajuda/ajuda_page.dart';
import 'avaliacoes/minhas_avaliacoes_page.dart';
import 'conta/dados_conta_page.dart';
import 'endereco/enderecos_page.dart';
import 'foto/foto_perfil_sheet.dart';
import 'notificacoes/notificacoes_page.dart';
import 'pagamento/pagamento_page.dart';
import 'privacidade/privacidade_page.dart';
import '../../data/escolha_cliente.dart';
import '../../data/duas_telas/ponte.dart';
import '../../data/pedido_servidor.dart';
import '../../data/ganhos.dart';

/// Perfil do cliente: dados, troca de modo e atalhos da conta.
class PerfilClientePage extends StatelessWidget {
  const PerfilClientePage({super.key});

  @override
  Widget build(BuildContext context) {
    void emBreve(String o) => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('$o: em breve')));

    return ListenableBuilder(
      listenable: Listenable.merge([
        conta,
        enderecos,
        pagamentos,
        notificacoes,
        seguranca,
        avaliacoes,
        pedidos,
        guardados,
      ]),
      builder: (context, _) => _tela(context, emBreve),
    );
  }

  Widget _tela(BuildContext context, void Function(String) emBreve) {
    return Scaffold(
      backgroundColor: TatuColors.surfaceGrouped,
      bottomNavigationBar: const AbasDoCliente(ativa: AbaCliente.inicio),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: TatuMedidas.larguraMax),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                TatuMedidas.margem,
                26,
                TatuMedidas.margem,
                TatuMedidas.base,
              ),
              children: [
                // RN-355: 1ª vez, ainda sem a conta: foto e nome em cinza.
                if (!guardados.pronto('perfil')) ...[
                  const Center(
                    child: BlocoEsqueleto(
                      altura: TatuMedidas.avatarPerfil,
                      redondo: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Center(
                    child: FractionallySizedBox(
                      widthFactor: 0.5,
                      child: BlocoEsqueleto(),
                    ),
                  ),
                ] else
                  Center(
                    child: Semantics(
                      button: true,
                      label: 'Foto do perfil',
                      child: GestureDetector(
                        onTap: () => trocarFotoDoPerfil(context),
                        child: AvatarUsuario(
                          tamanho: TatuMedidas.avatarPerfil,
                          camera: true,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        conta.nomeCompleto,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                    // Selo só com a identidade verificada de verdade.
                    if (seguranca.identidadeVerificada) ...[
                      const SizedBox(width: 8),
                      const Icon(
                        TablerIcons.circle_check_filled,
                        size: 20,
                        color: TatuColors.verified,
                        semanticLabel: 'Verificado',
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                // Nota e pedidos da conta (servidor); conta nova: nada
                // inventado.
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (avaliacoes.total > 0) ...[
                      const Icon(
                        TablerIcons.star_filled,
                        size: 14,
                        color: TatuColors.warning,
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(resumoDoCliente(), style: TatuTexto.detalhe),
                  ],
                ),
                const SizedBox(height: 26),
                GrupoLista(
                  titulo: 'Modo',
                  itens: [
                    ItemLista(
                      icone: TablerIcons.refresh,
                      texto: 'Trocar para modo profissional',
                      onTap: () => trocarParaModoProfissional(context),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                GrupoLista(
                  titulo: 'Pedido rápido',
                  itens: [
                    ItemLista(
                      icone: TablerIcons.map_pin,
                      texto: 'Endereços',
                      valor: enderecos.salvos.isEmpty
                          ? null
                          : enderecos.atual?.nome,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const EnderecosPage(),
                        ),
                      ),
                    ),
                    ItemLista(
                      icone: TablerIcons.credit_card,
                      texto: 'Pagamento',
                      valor: pagamentos.padrao?.curto ?? 'Adicionar',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const PagamentoPage(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                GrupoLista(
                  titulo: 'Conta',
                  itens: [
                    ItemLista(
                      icone: TablerIcons.star,
                      texto: 'Minhas avaliações',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const MinhasAvaliacoesPage(),
                        ),
                      ),
                    ),
                    ItemLista(
                      icone: TablerIcons.bell,
                      texto: 'Notificações',
                      valor: notificacoes.ativas ? 'Ativadas' : 'Desativadas',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const NotificacoesPage(),
                        ),
                      ),
                    ),
                    ItemLista(
                      icone: TablerIcons.shield_check,
                      texto: 'Contatos de confiança',
                      valor: quantosContatos,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const ContatosConfiancaPage(),
                        ),
                      ),
                    ),
                    ItemLista(
                      icone: TablerIcons.rosette_discount_check,
                      texto: 'Verificar identidade',
                      valor: seguranca.identidadeVerificada
                          ? 'Verificada'
                          : 'Verificar',
                      onTap: () => seguranca.identidadeVerificada
                          ? mostrarAvisoTopo(
                              context,
                              titulo: 'Identidade verificada',
                              texto: 'Você já fez a verificação.',
                            )
                          : Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const VerificarIdentidadePage(
                                  paraPreferencia: false,
                                ),
                              ),
                            ),
                    ),
                    ItemLista(
                      icone: TablerIcons.user_check,
                      texto: 'Preferências de atendimento',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const PreferenciasClientePage(),
                        ),
                      ),
                    ),
                    ItemLista(
                      icone: TablerIcons.user,
                      texto: 'Dados da conta',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const DadosContaPage(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                GrupoLista(
                  itens: [
                    // RN-326: "Dicas Tatu" logo acima de "Ajuda".
                    itemDicasTatu(context, doCliente: true),
                    ItemLista(
                      icone: TablerIcons.help_circle,
                      texto: 'Ajuda',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const AjudaPage()),
                      ),
                    ),
                    // RN-173: sugestão ao Tatu.
                    ItemLista(
                      icone: TablerIcons.bulb,
                      texto: 'Enviar sugestão',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => EnviarSugestaoPage(
                            conta: conta.nome,
                            modo: ModoConta.cliente,
                          ),
                        ),
                      ),
                    ),
                    ItemLista(
                      icone: TablerIcons.lock,
                      texto: 'Privacidade e termos',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const PrivacidadePage(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                CartaoBotao(
                  texto: 'Sair da conta',
                  onTap: () => sairDaConta(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "4,8 · 23 pedidos", "1 pedido" ou "Nenhum pedido ainda".
String resumoDoCliente() {
  final n = pedidos.concluidos.length;
  final qtd = switch (n) {
    0 => 'Nenhum pedido ainda',
    1 => '1 pedido',
    _ => '$n pedidos',
  };
  if (avaliacoes.total == 0) return qtd;
  final nota = avaliacoes.media.toStringAsFixed(1).replaceAll('.', ',');
  return '$nota · $qtd';
}

/// "Sair da conta" (Perfil do cliente e do profissional). RN-271: volta
/// para a Home do cliente, sem conta.
void sairDaConta(BuildContext context) {
  // RN-10: sair da conta deixa o profissional offline (antes de esquecer a
  // conta, para o servidor saber).
  if (profissional.online) profissional.ficarOnline(false);
  conta.semConta();
  // RN-355: tudo o que a conta guardou no aparelho sai (cofre, rascunhos
  // e fotos já vistas).
  guardados.esquecer().ignore();
  profissional.restaurar();
  // A busca em segundo plano e o pedido em escolha são da conta: sem isso a
  // faixa "Procurando…" ficava na Home sem conta. A busca segue no
  // servidor e volta ao entrar de novo (RN-343).
  pedidos.esquecerBuscas();
  escolhaCliente.limpar();
  if (ponte case final PonteServidor p) p.esquecerConta();
  // Os endereços e o canal do Tatu são da conta (voltam ao entrar).
  enderecos.limpar();
  canalTatu.cliente.limpar();
  canalTatu.profissional.limpar();
  // #82: as escolhas de notificação são da conta (voltam ao entrar).
  notificacoes.voltarAoPadrao();
  notificacoesProfissional.voltarAoPadrao();
  // RN-330: os contatos de confiança também (voltam ao entrar).
  if (SegurancaRepo.aoAdicionar != null) seguranca.doServidor(const []);
  planosFixos.restaurar();
  // Os retornos também são da conta (#94); sem servidor, volta o exemplo.
  if (!meusRetornos.ligado) {
    retornos.restaurar();
  } else {
    meusRetornos.limpar();
    esquecerFotosDoRetorno();
    retornos.limpar();
    // Issue #95: as conversas também são da conta (voltam ao entrar).
    conversas.limpar();
    conversasProfissional.limpar();
    ganhos.limpar();
    // Pedidos em andamento e concluídos também são da conta.
    pedidos.limpar();
    // RN-05: as fotos das outras pessoas não ficam no aparelho.
    esquecerFotosDePerfil();
  }
  // Fase 1: encerra a sessão guardada no aparelho. Antes, o aparelho para
  // de receber os avisos desta conta (issue #87).
  avisosPush.esquecer().whenComplete(login.sair).ignore();
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const HomeClientePage()),
    (_) => false,
  );
}
