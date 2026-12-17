import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:tatu_comum/tema/tatu_colors.dart';
import 'package:tatu_comum/tema/tatu_medidas.dart';
import 'package:tatu_comum/tema/tatu_texto.dart';

import '../medidas_painel.dart';

/// "tatu" + "Painel do time" (marca só com o nome, como no app).
class MarcaPainel extends StatelessWidget {
  const MarcaPainel({super.key, this.centro = false});
  final bool centro;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: centro
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.start,
    children: [
      const Text(
        'tatu',
        style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700),
      ),
      Text('Painel do time', style: TatuTexto.nota),
    ],
  );
}

class CaixaErro extends StatelessWidget {
  const CaixaErro(this.texto, {super.key});
  final String texto;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(TatuMedidas.entreItens),
    decoration: BoxDecoration(
      color: TatuColors.dangerSoft,
      borderRadius: BorderRadius.circular(TatuMedidas.raioCaixa),
    ),
    child: Text(
      texto,
      textAlign: TextAlign.center,
      style: TatuTexto.nota.copyWith(color: TatuColors.dangerTexto),
    ),
  );
}

/// Etiqueta laranja do motivo.
class EtiquetaMotivo extends StatelessWidget {
  const EtiquetaMotivo(this.texto, {super.key});
  final String texto;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: TatuColors.warningSoft,
      borderRadius: BorderRadius.circular(TatuMedidas.raioSegmento),
    ),
    child: Text(
      texto,
      style: TatuTexto.selo.copyWith(color: TatuColors.warningTexto),
    ),
  );
}

class Iniciais extends StatelessWidget {
  const Iniciais(this.nome, {super.key});
  final String nome;

  @override
  Widget build(BuildContext context) {
    final p = nome
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    final ini = p.isEmpty
        ? '?'
        : (p.first[0] + (p.length > 1 ? p.last[0] : '')).toUpperCase();
    return CircleAvatar(
      radius: MedidasPainel.avatarLinha / 2,
      backgroundColor: TatuColors.circle,
      child: Text(
        ini,
        style: TatuTexto.selo.copyWith(color: TatuColors.textPrimary),
      ),
    );
  }
}

/// Moldura com o menu lateral (só "Revisão" por enquanto; outras seções,
/// como suporte e reembolsos, entram aqui depois).
class MolduraPainel extends StatelessWidget {
  const MolduraPainel({
    super.key,
    required this.nome,
    required this.sair,
    required this.esperando,
    required this.filho,
  });
  final String nome;
  final VoidCallback sair;
  final int esperando;
  final Widget filho;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: TatuColors.surfaceGrouped,
    body: Row(
      children: [
        Container(
          width: MedidasPainel.larguraMenu,
          color: TatuColors.bg,
          padding: const EdgeInsets.all(TatuMedidas.margemCadastro),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const MarcaPainel(),
              const SizedBox(height: TatuMedidas.entreSecoes),
              Container(
                height: TatuMedidas.alturaBotaoMenor,
                padding: const EdgeInsets.symmetric(
                  horizontal: TatuMedidas.entreItens,
                ),
                decoration: BoxDecoration(
                  color: TatuColors.surfaceGrouped,
                  borderRadius: BorderRadius.circular(TatuMedidas.raioSegmento),
                ),
                child: Row(
                  children: [
                    const Icon(TablerIcons.face_id, size: 18),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text('Revisão', style: TatuTexto.selo),
                    ),
                    if (esperando > 0)
                      CircleAvatar(
                        radius: 10,
                        backgroundColor: TatuColors.action,
                        child: Text(
                          '$esperando',
                          style: TatuTexto.legenda.copyWith(
                            color: TatuColors.onAction,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  Iniciais(nome),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(nome, style: TatuTexto.selo),
                        Text('Time do Tatu', style: TatuTexto.legenda),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Sair',
                    onPressed: sair,
                    icon: const Icon(
                      TablerIcons.logout,
                      color: TatuColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(child: filho),
      ],
    ),
  );
}
