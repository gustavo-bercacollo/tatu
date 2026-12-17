import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/profissional.dart';
import '../../../shared/widgets/folha.dart';
import '../../../shared/widgets/grupo_cartao.dart';
import '../../../shared/widgets/icone_profissao.dart';

/// RN-11: "Encanador e Designer"; com 3 ou mais, "Encanador, Eletricista e
/// mais 1".
String resumoProfissoes(List<String> nomes) => switch (nomes.length) {
  0 => '',
  1 => nomes.single,
  2 => '${nomes[0]} e ${nomes[1]}',
  _ => '${nomes[0]}, ${nomes[1]} e mais ${nomes.length - 2}',
};

/// RN-97: onde atende, para a folha "Receber chamados de".
String ondeAtende(ModoAtendimento m) => switch (m) {
  ModoAtendimento.local => 'No local · perto de você',
  ModoAtendimento.distancia => 'À distância · qualquer cidade',
  ModoAtendimento.ambos => 'No local e à distância',
};

/// #181 (RN-157/RN-160): por que uma profissão regulada não liga ainda.
String? motivoTravada(String profissao) {
  if (!profissional.exigeRegistro(profissao)) return null;
  return switch (profissional.registros[profissao]?.status) {
    StatusRegistro.conferido => null,
    StatusRegistro.emAnalise => 'Em análise · conferindo seu registro',
    StatusRegistro.naoEncontrado =>
      'Registro não encontrado · corrija no Perfil',
    StatusRegistro.suspenso => 'Registro pausado · confira no Perfil',
    null => 'Falta o registro · informe no Perfil',
  };
}

/// P20b/P21c · RN-11: linha cinza do painel do Início com as profissões
/// em que recebe chamados (só com mais de uma). Abre a folha P21d.
class LinhaProfissoes extends StatelessWidget {
  const LinhaProfissoes({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    // A folha muda as chaves na hora: a linha acompanha.
    listenable: profissional,
    builder: (context, _) => _linha(context),
  );

  Widget _linha(BuildContext context) {
    final ligadas = profissional.chamadosDe;
    final icones = ligadas.take(3).toList();
    return Semantics(
      button: true,
      label: 'Receber chamados de ${resumoProfissoes(ligadas)}',
      excludeSemantics: true,
      child: Material(
        color: TatuColors.surfaceGrouped,
        borderRadius: BorderRadius.circular(TatuMedidas.raioCampo),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => escolherChamados(context),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: TatuMedidas.alturaLinha,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                children: [
                  SizedBox(
                    width:
                        TatuMedidas.iconeProfissaoLinha +
                        (icones.length - 1) *
                            (TatuMedidas.iconeProfissaoLinha - 6),
                    height: TatuMedidas.iconeProfissaoLinha,
                    child: Stack(
                      children: [
                        for (var i = 0; i < icones.length; i++)
                          Positioned(
                            left: i * (TatuMedidas.iconeProfissaoLinha - 6),
                            child: _IconeRedondo(icones[i]),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      resumoProfissoes(ligadas),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const Icon(
                    TablerIcons.chevron_right,
                    size: 20,
                    color: TatuColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IconeRedondo extends StatelessWidget {
  const _IconeRedondo(this.profissao);

  final String profissao;

  @override
  Widget build(BuildContext context) => Container(
    width: TatuMedidas.iconeProfissaoLinha,
    height: TatuMedidas.iconeProfissaoLinha,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: TatuColors.bg,
      shape: BoxShape.circle,
      border: Border.all(color: TatuColors.surfaceGrouped, width: 1.5),
    ),
    child: IconeProfissao(profissao),
  );
}

/// P21d · RN-11: "Receber chamados de": uma chave por profissão. Vale na
/// hora, também online; a última ligada não desliga.
Future<void> escolherChamados(BuildContext context) => mostrarFolha<void>(
  context,
  builder: (ctx) => ListenableBuilder(
    listenable: profissional,
    builder: (ctx, _) {
      final p = profissional;
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            TatuMedidas.margem,
            10,
            TatuMedidas.margem,
            TatuMedidas.base,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AlcaFolha(),
              const SizedBox(height: 22),
              const Text('Receber chamados de', style: TatuTexto.tituloFolha),
              const SizedBox(height: 4),
              const Text(
                'Mude quando quiser. Vale na hora.',
                style: TatuTexto.detalhe,
              ),
              const SizedBox(height: TatuMedidas.entreItens + 4),
              GrupoCartao(
                fundo: TatuColors.surfaceGrouped,
                inicioDivisor: 68,
                linhas: [
                  for (final pr in p.profissoes)
                    LinhaInterruptor(
                      icone: IconeProfissaoCirculo(
                        pr.nome,
                        fundo: TatuColors.bg,
                      ),
                      texto: pr.nome,
                      detalhe: motivoTravada(pr.nome) ?? ondeAtende(pr.modo),
                      valor: p.chamadosDe.contains(pr.nome),
                      // #181: regulada sem registro conferido fica apagada,
                      // com o motivo embaixo.
                      habilitado: motivoTravada(pr.nome) == null,
                      onMudar: (_) => p.alternarChamadosDe(pr.nome),
                    ),
                ],
              ),
              const SizedBox(height: TatuMedidas.entreSecoes),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Pronto'),
              ),
            ],
          ),
        ),
      );
    },
  ),
);
