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

/// #268 (RN-361): gestor vê a aba Dashboard no menu. Só esconde o botão:
/// quem barra os números é o servidor.
class AcessoPainel extends InheritedWidget {
  const AcessoPainel({super.key, required this.gestor, required super.child});
  final bool gestor;

  static bool ehGestor(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AcessoPainel>()?.gestor ??
      false;

  @override
  bool updateShouldNotify(AcessoPainel antigo) => gestor != antigo.gestor;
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
    this.secao = 'revisao',
    this.irPara,
    this.suporte = 0,
    this.registros = 0,
    this.sugestoes = 0,
    this.profissoes = 0,
    this.retornos = 0,
  });
  final String nome;
  final VoidCallback sair;
  final int esperando;
  final Widget filho;

  /// #225: seção aberta (revisao ou suporte) e a troca pelo menu.
  final String secao;
  final ValueChanged<String>? irPara;

  /// Casos de suporte esperando resposta.
  final int suporte;

  /// #181: registros esperando conferência.
  final int registros;

  /// #231: sugestões novas (não lidas).
  final int sugestoes;

  /// #296: retornos esperando o Tatu.
  final int retornos;

  /// #233: profissões sugeridas esperando decisão.
  final int profissoes;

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
              if (AcessoPainel.ehGestor(context)) ...[
                _ItemMenu(
                  icone: TablerIcons.chart_bar,
                  texto: 'Dashboard',
                  ativo: secao == 'dashboard',
                  numero: 0,
                  tocar: irPara == null ? null : () => irPara!('dashboard'),
                ),
                const SizedBox(height: 6),
              ],
              _ItemMenu(
                icone: TablerIcons.face_id,
                texto: 'Revisão',
                ativo: secao == 'revisao',
                numero: esperando,
                tocar: irPara == null ? null : () => irPara!('revisao'),
              ),
              const SizedBox(height: 6),
              _ItemMenu(
                icone: TablerIcons.message_circle,
                texto: 'Suporte',
                ativo: secao == 'suporte',
                numero: suporte,
                tocar: irPara == null ? null : () => irPara!('suporte'),
              ),
              const SizedBox(height: 6),
              _ItemMenu(
                icone: TablerIcons.scale,
                texto: 'Retornos',
                ativo: secao == 'retornos',
                numero: retornos,
                tocar: irPara == null ? null : () => irPara!('retornos'),
              ),
              const SizedBox(height: 6),
              _ItemMenu(
                icone: TablerIcons.certificate,
                texto: 'Registros',
                ativo: secao == 'registros',
                numero: registros,
                tocar: irPara == null ? null : () => irPara!('registros'),
              ),
              const SizedBox(height: 6),
              _ItemMenu(
                icone: TablerIcons.bulb,
                texto: 'Sugestões',
                ativo: secao == 'sugestoes',
                numero: sugestoes,
                tocar: irPara == null ? null : () => irPara!('sugestoes'),
              ),
              const SizedBox(height: 6),
              _ItemMenu(
                icone: TablerIcons.briefcase,
                texto: 'Profissões',
                ativo: secao == 'profissoes',
                numero: profissoes,
                tocar: irPara == null ? null : () => irPara!('profissoes'),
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

/// Item do menu lateral (#225: Revisão e Suporte).
class _ItemMenu extends StatelessWidget {
  const _ItemMenu({
    required this.icone,
    required this.texto,
    required this.ativo,
    required this.numero,
    required this.tocar,
  });
  final IconData icone;
  final String texto;
  final bool ativo;
  final int numero;
  final VoidCallback? tocar;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: tocar,
    borderRadius: BorderRadius.circular(TatuMedidas.raioSegmento),
    child: Container(
      height: TatuMedidas.alturaBotaoMenor,
      padding: const EdgeInsets.symmetric(horizontal: TatuMedidas.entreItens),
      decoration: BoxDecoration(
        color: ativo ? TatuColors.surfaceGrouped : null,
        borderRadius: BorderRadius.circular(TatuMedidas.raioSegmento),
      ),
      child: Row(
        children: [
          Icon(
            icone,
            size: 18,
            color: ativo ? TatuColors.textPrimary : TatuColors.textSecondary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              texto,
              style: ativo
                  ? TatuTexto.selo
                  : TatuTexto.selo.copyWith(color: TatuColors.textSecondary),
            ),
          ),
          if (numero > 0)
            CircleAvatar(
              radius: 10,
              backgroundColor: TatuColors.action,
              child: Text(
                '$numero',
                style: TatuTexto.legenda.copyWith(color: TatuColors.onAction),
              ),
            ),
        ],
      ),
    ),
  );
}
