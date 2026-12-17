import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../core/theme/tatu_theme.dart';
import '../../../data/conexao.dart';
import '../../../data/profissional.dart';
import '../../../shared/salvar_ou_avisar.dart';
import '../../../shared/widgets/icone_profissao.dart';
import '../../../data/sugestoes_profissao.dart';
import '../../../shared/widgets/cadastro_scaffold.dart';
import '../../../shared/widgets/folha.dart';
import '../../../shared/widgets/grupo_cartao.dart';
import '../../../shared/widgets/opcao_selecionavel.dart';
import 'como_atende_page.dart';
import 'especialidades_page.dart';
import 'pix_page.dart';
import 'servicos_page.dart';
import 'registro_page.dart';

/// P06 · Passo 2: resumo das profissões, com "Editar" e "Adicionar outra".
/// Com [doPerfil], vem do Perfil: o botão é "Pronto" e só volta.
class ProfissoesPage extends StatefulWidget {
  const ProfissoesPage({super.key, this.doPerfil = false});

  final bool doPerfil;

  @override
  State<ProfissoesPage> createState() => _ProfissoesPageState();
}

class _ProfissoesPageState extends State<ProfissoesPage> {
  bool get doPerfil => widget.doPerfil;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    // #233: situação das profissões sugeridas, vinda do Painel do time.
    sugestoesProfissao.carregar(profissional.nome).catchError((_) {});
  }

  /// Issue #170: a edição passa por várias telas (especialidades, como
  /// atende, registro). Ao voltar para esta, o que mudou vai ao servidor.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final naFrente = ModalRoute.isCurrentOf(context) ?? true;
    if (!doPerfil || !naFrente || _salvando) return;
    if (!profissional.profissoesPorSalvar) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _salvar());
  }

  Future<void> _salvar() async {
    if (!mounted || _salvando) return;
    setState(() => _salvando = true);
    await salvarOuAvisar(context, profissional.gravarProfissoes);
    if (mounted) setState(() => _salvando = false);
  }

  /// #229 (RN-359): confirma e salva; o servidor barra além de 3 mudanças
  /// em 30 dias (aí a profissão volta).
  Future<void> _remover(String nome) async {
    if (_salvando) return;
    if (conexao.semInternet) {
      avisarErro(context, 'Sem internet. Mude quando ela voltar.');
      return;
    }
    final sim = await confirmar(
      context,
      titulo: 'Remover $nome?',
      texto:
          'Você deixa de receber chamados de $nome. As avaliações que já '
          'recebeu continuam no seu perfil.',
      nota: 'Dá para mudar suas profissões até 3 vezes a cada 30 dias.',
      confirmar: 'Remover',
      perigo: true,
      destacarCancelar: true,
    );
    if (!sim || !mounted) return;
    profissional.removerProfissao(nome);
    await _salvar();
  }

  /// No Perfil, só edita com as profissões de verdade na mão (o registro
  /// não fica guardado no celular).
  void _abrir(Widget tela) {
    if (_salvando) return;
    if (doPerfil && (profissional.soGuardado || conexao.semInternet)) {
      avisarErro(context, 'Sem internet. Mude quando ela voltar.');
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => tela));
  }

  void _seguir(BuildContext context) {
    if (doPerfil) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const PixPage()));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([profissional, sugestoesProfissao]),
      builder: (context, _) {
        final lista = profissional.profissoes;
        final sugestoes = sugestoesProfissao.de(profissional.nome);
        // RN-07: profissão sem lista no catálogo fica completa sem
        // especialidade.
        final completas = lista.every(
          (p) =>
              p.especialidades.isNotEmpty || especialidadesDe(p.nome).isEmpty,
        );
        return CadastroScaffold(
          passo: doPerfil ? null : 2,
          titulo: 'Suas profissões',
          subtitulo: 'Você só recebe chamados das profissões que adicionar.',
          botao: _salvando
              ? 'Salvando…'
              : doPerfil
              ? 'Pronto'
              : 'Continuar',
          onBotao: lista.isNotEmpty && completas && !_salvando
              ? () => _seguir(context)
              : null,
          children: [
            for (var i = 0; i < lista.length; i++) ...[
              _CartaoProfissao(
                profissao: lista[i],
                onEditar: () =>
                    _abrir(EspecialidadesPage(indice: i, edicao: true)),
                onModo: () => _abrir(ComoAtendePage(indice: i, edicao: true)),
                // #229 (RN-359): no Perfil, com mais de uma.
                onRemover: doPerfil && lista.length > 1
                    ? () => _remover(lista[i].nome)
                    : null,
              ),
              const SizedBox(height: TatuMedidas.entreItens),
            ],
            // RN-157: prazo da conferência do registro.
            if (profissional.registros.values.any(
              (r) => r.status == StatusRegistro.emAnalise && !r.faltaNumero,
            )) ...[
              Text(
                'Conferimos em até ${RegrasRegistro.diasUteisConferencia} '
                'dias úteis.',
                style: TatuTexto.nota,
              ),
              const SizedBox(height: TatuMedidas.entreItens + 4),
            ],
            // RN-162: profissões sugeridas ao Tatu ficam em análise aqui.
            if (sugestoes.isNotEmpty) ...[
              GrupoCartao(
                titulo: 'Sugestões',
                nota:
                    'Analisamos em até ${RegrasSugestao.diasUteis} dias úteis.',
                linhas: [
                  for (final s in sugestoes)
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: TatuMedidas.alturaLinha,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    s.nome,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                switch (s.status) {
                                  StatusSugestao.emAnalise =>
                                    const EtiquetaCinza(
                                      icone: TablerIcons.clock,
                                      texto: 'Em análise',
                                    ),
                                  StatusSugestao.aprovada =>
                                    const EtiquetaCinza(
                                      icone: TablerIcons.check,
                                      texto: 'Aprovada',
                                      verde: true,
                                    ),
                                  StatusSugestao.recusada =>
                                    const EtiquetaCinza(
                                      icone: TablerIcons.x,
                                      texto: 'Não entrou',
                                    ),
                                },
                              ],
                            ),
                            // #233: o que acontece depois.
                            if (s.status == StatusSugestao.aprovada)
                              const Text(
                                'Entra no app na próxima atualização.',
                                style: TatuTexto.nota,
                              ),
                            if (s.status == StatusSugestao.recusada &&
                                s.motivo != null)
                              Text(s.motivo!, style: TatuTexto.nota),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: TatuMedidas.entreItens + 4),
            ],
            if (lista.length < maxProfissoes)
              OutlinedButton.icon(
                onPressed: () =>
                    _abrir(const ServicosProfissionalPage(adicionar: true)),
                icon: const Icon(TablerIcons.plus, size: 18),
                label: const Text('Adicionar outra profissão'),
                style: tatuBotaoContorno(),
              ),
            const SizedBox(height: TatuMedidas.entreItens),
            Text(
              '${lista.length} de $maxProfissoes '
              '${lista.length == 1 ? 'profissão' : 'profissões'}',
              textAlign: TextAlign.center,
              style: TatuTexto.nota,
            ),
          ],
        );
      },
    );
  }
}

class _CartaoProfissao extends StatelessWidget {
  const _CartaoProfissao({
    required this.profissao,
    required this.onEditar,
    required this.onModo,
    this.onRemover,
  });

  final ProfissaoEscolhida profissao;
  final VoidCallback onEditar;

  /// #229: nulo esconde o "Remover".
  final VoidCallback? onRemover;

  /// RN-97: muda como atende (no local, à distância ou os dois).
  final VoidCallback onModo;

  @override
  Widget build(BuildContext context) {
    final esp = profissao.especialidades;
    // RN-07: profissão sem lista no catálogo não pede especialidade.
    final falta = esp.isEmpty && especialidadesDe(profissao.nome).isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: TatuColors.fill,
        borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
      ),
      child: Row(
        children: [
          // RN-227: ícone da profissão.
          IconeProfissaoCirculo(profissao.nome, fundo: TatuColors.bg),
          const SizedBox(width: TatuMedidas.entreItens),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profissao.nome,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  falta
                      ? 'Escolha as especialidades'
                      : esp.isEmpty
                      ? 'Sem especialidades'
                      : esp.join(' · '),
                  style: falta
                      ? TatuTexto.nota.copyWith(color: TatuColors.warningTexto)
                      : TatuTexto.nota,
                ),
                // RN-157/RN-159: situação do registro desta profissão.
                if (profissional.registros[profissao.nome] case final r?) ...[
                  const SizedBox(height: 8),
                  SeloRegistro(
                    registro: r,
                    onTap: switch (r.status) {
                      StatusRegistro.naoEncontrado =>
                        () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => RegistroNaoEncontradoPage(
                              profissao: profissao.nome,
                            ),
                          ),
                        ),
                      StatusRegistro.emAnalise when r.faltaNumero =>
                        () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (ctx) => RegistroProfissionalPage(
                              profissao: profissao.nome,
                              passo: null,
                              onEnviar: () => Navigator.of(ctx).pop(),
                            ),
                          ),
                        ),
                      _ => null,
                    },
                  ),
                ],
                const SizedBox(height: 4),
                // RN-97: só dá para mudar quando o catálogo permite mais
                // de um modo.
                if (modoUnico(profissao.nome) != null)
                  Text(
                    'Atende: ${profissao.modo.nome.toLowerCase()}',
                    style: TatuTexto.nota,
                  )
                else
                  GestureDetector(
                    onTap: onModo,
                    behavior: HitTestBehavior.opaque,
                    child: Text(
                      'Atende: ${profissao.modo.nome.toLowerCase()} · Mudar',
                      style: TatuTexto.nota.copyWith(
                        color: TatuColors.verified,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                if (onRemover != null) ...[
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: onRemover,
                    behavior: HitTestBehavior.opaque,
                    child: Text(
                      'Remover',
                      style: TatuTexto.nota.copyWith(
                        color: TatuColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          LinkAzul('Editar', onTap: onEditar),
        ],
      ),
    );
  }
}
