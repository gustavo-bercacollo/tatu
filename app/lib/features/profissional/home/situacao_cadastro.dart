import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/conversa_servidor.dart' show horaDe;
import '../../../data/profissional.dart';

/// #217 (H1/H2): o cadastro ainda não libera chamados. Em análise ou
/// faltando algo da pessoa: o Início mostra isso, nunca uma barra de aviso.
bool cadastroEsperando(Verificacao v) =>
    v == Verificacao.emAnalise || v == Verificacao.refazer;

/// "hoje, 18:40", "amanhã, 18:40" ou "seg., 21/12, 18:40".
String diaEHora(DateTime d, {DateTime? agora}) {
  final hoje = DateUtils.dateOnly(agora ?? DateTime.now());
  final dia = DateUtils.dateOnly(d);
  final diferenca = dia.difference(hoje).inDays;
  final nome = switch (diferenca) {
    0 => 'hoje',
    1 => 'amanhã',
    -1 => 'ontem',
    _ =>
      '${const ['seg.', 'ter.', 'qua.', 'qui.', 'sex.', 'sáb.', 'dom.'][d.weekday - 1]}'
          ', ${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}',
  };
  return '$nome, ${horaDe(d)}';
}

/// Título e texto da folha do Início.
(String, String) textosSituacao(Verificacao v) => v == Verificacao.refazer
    ? ('Precisamos de outra selfie', 'A foto não ficou boa. Leva só 1 minuto.')
    : (
        'Cadastro em análise',
        'Uma pessoa do Tatu confere em até 1 dia útil. '
            'Avisamos assim que terminar.',
      );

/// Acompanhamento em 3 etapas, num cartão cinza.
class AcompanhamentoCadastro extends StatelessWidget {
  const AcompanhamentoCadastro({super.key, required this.verificacao});

  final Verificacao verificacao;

  @override
  Widget build(BuildContext context) {
    final p = profissional;
    final refazer = verificacao == Verificacao.refazer;
    return Container(
      padding: const EdgeInsets.all(TatuMedidas.entreItens + 4),
      decoration: BoxDecoration(
        color: TatuColors.surfaceGrouped,
        borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
      ),
      child: Column(
        children: [
          _Etapa(
            estado: _Estado.feita,
            titulo: 'Cadastro enviado',
            detalhe: p.enviadoEm == null ? null : diaEHora(p.enviadoEm!),
            linhaDepois: true,
          ),
          _Etapa(
            estado: refazer ? _Estado.falta : _Estado.agora,
            titulo: refazer ? 'Nova selfie' : 'Conferindo sua identidade',
            detalhe: refazer
                ? 'agora'
                : p.analiseAte == null
                ? null
                : 'até ${diaEHora(p.analiseAte!)}',
            linhaDepois: true,
          ),
          const _Etapa(
            estado: _Estado.depois,
            titulo: 'Liberado para receber chamados',
          ),
        ],
      ),
    );
  }
}

enum _Estado { feita, agora, falta, depois }

class _Etapa extends StatelessWidget {
  const _Etapa({
    required this.estado,
    required this.titulo,
    this.detalhe,
    this.linhaDepois = false,
  });

  final _Estado estado;
  final String titulo;
  final String? detalhe;
  final bool linhaDepois;

  static const _bola = 22.0;

  @override
  Widget build(BuildContext context) {
    final depois = estado == _Estado.depois;
    final bola = switch (estado) {
      _Estado.feita => const _Bola(
        cor: TatuColors.onlineTexto,
        icone: TablerIcons.check,
      ),
      _Estado.agora => const _Bola(cor: TatuColors.warning, aro: true),
      _Estado.falta => const _Bola(
        cor: TatuColors.warning,
        icone: TablerIcons.exclamation_mark,
      ),
      _Estado.depois => const _Bola(cor: null),
    };
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: _bola,
            child: Column(
              children: [
                bola,
                if (linhaDepois)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: estado == _Estado.feita
                          ? TatuColors.onlineTexto
                          : TatuColors.contornoClaro,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: TatuMedidas.entreItens),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                top: 1,
                bottom: linhaDepois ? TatuMedidas.entreItens : 0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: TatuTexto.corpo.copyWith(
                      fontWeight: estado == _Estado.feita || depois
                          ? FontWeight.w400
                          : FontWeight.w600,
                      color: depois ? TatuColors.textSecondary : null,
                    ),
                  ),
                  if (detalhe case final d?)
                    Text(
                      d,
                      style: TatuTexto.nota.copyWith(
                        color: estado == _Estado.feita
                            ? null
                            : TatuColors.warningTexto,
                        fontWeight: estado == _Estado.feita
                            ? null
                            : FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bola extends StatelessWidget {
  const _Bola({required this.cor, this.icone, this.aro = false});

  final Color? cor;
  final IconData? icone;
  final bool aro;

  @override
  Widget build(BuildContext context) {
    final vazia = cor == null;
    return Container(
      width: _Etapa._bola,
      height: _Etapa._bola,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: aro ? TatuColors.warningSoft : (vazia ? null : cor),
        border: vazia
            ? Border.all(color: TatuColors.contornoClaro, width: 2)
            : null,
      ),
      child: aro
          ? Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(shape: BoxShape.circle, color: cor),
            )
          : icone == null
          ? null
          : Icon(icone, size: 14, color: TatuColors.bg),
    );
  }
}
