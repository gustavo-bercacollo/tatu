import '../../../data/contatos_servidor.dart';
import '../../../data/sugestoes_tatu.dart' show ModoConta;
import '../../entrada/enviar_sugestao_page.dart';
import '../../entrada/dicas/dicas_page.dart' show itemDicasTatu;

import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/guardado/guardados.dart';
import '../../../shared/widgets/esqueleto.dart';
import '../../../data/fotos_trabalho.dart';
import '../../../data/ajuda.dart';
import '../../../data/notificacoes_profissional.dart';
import '../../../data/perfil.dart';
import '../../../data/avaliacoes_profissional.dart';
import '../../../data/navegacao.dart';
import '../../../data/profissional.dart';
import '../../../data/seguranca.dart';
import '../../../shared/widgets/avatar_usuario.dart';
import '../../../shared/widgets/back_circle_button.dart';
import '../../cliente/ajuda/ajuda_page.dart';
import '../../cliente/foto/foto_perfil_sheet.dart';
import '../../../shared/widgets/lista_agrupada.dart';
import '../../cliente/home_page.dart';
import '../cadastro/pix_page.dart';
import '../cadastro/profissoes_page.dart';
import '../cadastro/resultado_page.dart';
import '../home/home_profissional_page.dart';
import 'dados_conta_profissional_page.dart';
import 'fotos_trabalho_page.dart';
import '../servico/rota.dart';
import '../../entrada/seguranca.dart';
import 'avaliacoes_profissional_page.dart';
import 'notificacoes_profissional_page.dart';
import 'preferencias_atendimento_page.dart';
import 'previa_page.dart';
import 'regiao_page.dart';
import 'sobre_page.dart';
import 'seus_selos_page.dart';
import '../../cliente/privacidade/privacidade_page.dart';
import '../../cliente/perfil_page.dart' show sairDaConta;
import '../../../shared/widgets/grupo_cartao.dart' show CartaoBotao;

/// P31 · Perfil do profissional.
class PerfilProfissionalPage extends StatelessWidget {
  const PerfilProfissionalPage({super.key});

  void _emBreve(BuildContext context, String o) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('$o: em breve')));

  void _abrir(BuildContext context, Widget tela) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => tela));

  Future<void> _trocarParaCliente(BuildContext context) async {
    if (!await podeTrocarParaCliente(context) || !context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HomeClientePage()),
      (_) => false,
    );
  }

  String get _verificacao => switch (profissional.verificacao) {
    Verificacao.aprovada => 'Aprovada',
    Verificacao.emAnalise => 'Em análise',
    Verificacao.refazer => 'Refazer foto',
    Verificacao.reprovada => 'Não aprovada',
    Verificacao.naoEnviada => 'Pendente',
  };

  Widget? get _telaVerificacao => switch (profissional.verificacao) {
    Verificacao.emAnalise => const EmAnalisePage(),
    Verificacao.refazer => const RefazerFotoPage(),
    Verificacao.reprovada => const ReprovadoPage(),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        profissional,
        fotosTrabalho,
        perfil,
        notificacoesProfissional,
        navegacao,
        seguranca,
        avaliacoesProfissional,
        guardados,
      ]),
      builder: (context, _) {
        final p = profissional;
        return Scaffold(
          backgroundColor: TatuColors.surfaceGrouped,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: TatuMedidas.larguraMax,
                ),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    TatuMedidas.margem,
                    TatuMedidas.topo,
                    TatuMedidas.margem,
                    TatuMedidas.base,
                  ),
                  children: [
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: BackCircleButton(),
                    ),
                    // Issue #164 (RN-355): 1ª vez, sem nada guardado: foto,
                    // nome e nota em cinza, com brilho.
                    if (!guardados.pronto('profissional')) ...[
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
                    ] else ...[
                      Center(
                        child: Semantics(
                          button: true,
                          label: 'Foto do perfil',
                          child: GestureDetector(
                            onTap: () => trocarFotoDoPerfil(context),
                            child: AvatarUsuario(
                              nome: p.nome,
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
                              p.nome,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ),
                          if (p.verificacao == Verificacao.aprovada) ...[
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
                      // Issue #171: a nota é a das avaliações de verdade;
                      // sem nenhuma, nada de número.
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (!avaliacoesProfissional.vazio)
                            const Icon(
                              TablerIcons.star_filled,
                              size: 14,
                              color: TatuColors.warning,
                            ),
                          if (!avaliacoesProfissional.vazio)
                            const SizedBox(width: 6),
                          Text(
                            avaliacoesProfissional.vazio
                                ? 'Novo no Tatu'
                                : '${avaliacoesProfissional.media.toStringAsFixed(1).replaceAll('.', ',')}'
                                      ' · ${avaliacoesProfissional.total}'
                                      ' ${avaliacoesProfissional.total == 1 ? 'avaliação' : 'avaliações'}',
                            style: TatuTexto.detalhe,
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 26),
                    FilledButton.icon(
                      onPressed: () => _abrir(context, const PreviaPage()),
                      icon: const Icon(TablerIcons.eye, size: 20),
                      label: const Text('Ver como o cliente vê'),
                    ),
                    const SizedBox(height: TatuMedidas.entreSecoes),
                    GrupoLista(
                      titulo: 'Modo',
                      itens: [
                        ItemLista(
                          icone: TablerIcons.refresh,
                          texto: 'Trocar para modo cliente',
                          onTap: () => _trocarParaCliente(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: TatuMedidas.entreSecoes),
                    GrupoLista(
                      titulo: 'Seu perfil',
                      itens: [
                        ItemLista(
                          icone: TablerIcons.star,
                          texto: 'Minhas avaliações',
                          valor: avaliacoesProfissional.vazio
                              ? null
                              : avaliacoesProfissional.media
                                    .toStringAsFixed(1)
                                    .replaceAll('.', ','),
                          onTap: () => _abrir(
                            context,
                            const AvaliacoesProfissionalPage(),
                          ),
                        ),
                        // P85 · RN-219: selos de confiança.
                        ItemLista(
                          icone: TablerIcons.rosette,
                          texto: 'Seus selos',
                          valor: '${p.selos.length}',
                          onTap: () => _abrir(context, const SeusSelosPage()),
                        ),
                        ItemLista(
                          icone: TablerIcons.tools,
                          texto: 'Profissões',
                          valor: p.profissoes.length > 1
                              ? p.profissoes.first.nome
                              : p.profissoes.map((e) => e.nome).join(', '),
                          // O "+2" fica mesmo quando o nome é cortado.
                          valorSufixo: p.profissoes.length > 1
                              ? ' +${p.profissoes.length - 1}'
                              : null,
                          onTap: () => _abrir(
                            context,
                            const ProfissoesPage(doPerfil: true),
                          ),
                        ),
                        ItemLista(
                          icone: TablerIcons.photo,
                          texto: 'Fotos de trabalhos',
                          valor: '${fotosTrabalho.fotos.length}',
                          onTap: () =>
                              _abrir(context, const FotosTrabalhoPage()),
                        ),
                        ItemLista(
                          icone: TablerIcons.user,
                          texto: 'Sobre você',
                          onTap: () => _abrir(context, const SobrePage()),
                        ),
                        ItemLista(
                          icone: TablerIcons.map_pin,
                          texto: 'Região de atendimento',
                          // Issue #170: a região só vem do servidor.
                          valor: p.soGuardado ? null : 'até ${p.raioKm} km',
                          onTap: () => _abrir(context, const RegiaoPage()),
                        ),
                      ],
                    ),
                    const SizedBox(height: TatuMedidas.entreSecoes),
                    GrupoLista(
                      titulo: 'Conta',
                      itens: [
                        ItemLista(
                          icone: TablerIcons.wallet,
                          texto: 'Onde receber',
                          valor: p.temPix
                              ? 'Pix · ${p.pixTipo!.nome}'
                              : p.soGuardado
                              ? null
                              : 'Cadastrar',
                          onTap: () =>
                              _abrir(context, const PixPage(doPerfil: true)),
                        ),
                        ItemLista(
                          icone: TablerIcons.rosette_discount_check,
                          texto: 'Verificação',
                          valor: _verificacao,
                          onTap: () {
                            final tela = _telaVerificacao;
                            tela == null
                                ? _emBreve(context, 'Verificação')
                                : _abrir(context, tela);
                          },
                        ),
                        ItemLista(
                          icone: TablerIcons.bell,
                          texto: 'Notificações',
                          valor: notificacoesProfissional.ativas
                              ? 'Ativadas'
                              : 'Desativadas',
                          onTap: () => abrirNotificacoesProfissional(context),
                        ),
                        ItemLista(
                          icone: TablerIcons.navigation,
                          texto: 'App de navegação',
                          valor: navegacao.preferido.nome,
                          onTap: () =>
                              _abrir(context, const AppNavegacaoPage()),
                        ),
                        ItemLista(
                          icone: TablerIcons.shield_check,
                          texto: 'Contatos de confiança',
                          valor: quantosContatos,
                          onTap: () =>
                              _abrir(context, const ContatosConfiancaPage()),
                        ),
                        ItemLista(
                          icone: TablerIcons.user_check,
                          texto: 'Preferências de atendimento',
                          onTap: () => _abrir(
                            context,
                            const PreferenciasAtendimentoPage(),
                          ),
                        ),
                        ItemLista(
                          icone: TablerIcons.user_circle,
                          texto: 'Dados da conta',
                          onTap: () => _abrir(
                            context,
                            const DadosContaProfissionalPage(),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: TatuMedidas.entreSecoes),
                    GrupoLista(
                      itens: [
                        // RN-326: "Dicas Tatu" logo acima de "Ajuda".
                        itemDicasTatu(context, doCliente: false),
                        ItemLista(
                          icone: TablerIcons.help_circle,
                          texto: 'Ajuda',
                          onTap: () => _abrir(
                            context,
                            const AjudaPage(conteudo: conteudoProfissional),
                          ),
                        ),
                        // RN-173: sugestão ao Tatu (mesmas telas).
                        ItemLista(
                          icone: TablerIcons.bulb,
                          texto: 'Enviar sugestão',
                          onTap: () => _abrir(
                            context,
                            EnviarSugestaoPage(
                              conta: profissional.nome,
                              modo: ModoConta.profissional,
                            ),
                          ),
                        ),
                        ItemLista(
                          icone: TablerIcons.shield_lock,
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
      },
    );
  }
}
