import 'package:flutter/material.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/profissional.dart';
import '../../../data/raio_busca.dart';
import '../../../shared/salvar_ou_avisar.dart';
import '../../../shared/widgets/aviso_topo.dart';
import '../../../shared/widgets/back_circle_button.dart';
import '../../../shared/widgets/esqueleto.dart';
import '../../../shared/widgets/mapa_falso.dart';
import '../../../shared/widgets/tela_interna.dart';

/// RN-356: região de atendimento: até onde o profissional aceita ir. As
/// opções são as etapas da busca (RN-19, da configuração do servidor).
/// Só o profissional configura raio; o cliente nunca.
class RegiaoPage extends StatefulWidget {
  const RegiaoPage({super.key});

  @override
  State<RegiaoPage> createState() => _RegiaoPageState();
}

class _RegiaoPageState extends State<RegiaoPage> {
  // Lido só quando já chegou do servidor (issue #170).
  late int _i = _opcoes.indexOf(RaioBusca.opcaoValida(profissional.raioKm));
  final _opcoes = RaioBusca.etapas;
  int get _km => _opcoes[_i];
  bool _salvando = false;

  Future<void> _salvar() async {
    setState(() => _salvando = true);
    final salvou = await salvarOuAvisar(
      context,
      () => profissional.gravarRaio(_km),
    );
    if (!mounted) return;
    setState(() => _salvando = false);
    if (!salvou) return;
    Navigator.of(context).pop();
    mostrarAvisoTopo(
      context,
      tipo: TipoAvisoTopo.certo,
      titulo: 'Região salva',
      texto: 'Você recebe chamados até $_km km.',
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: profissional,
    builder: (context, _) => profissional.soGuardado
        ? const TelaInterna(
            titulo: 'Região de atendimento',
            corpo: AindaNaoChegou(
              texto: 'Sua região aparece aqui\nquando ela voltar.',
            ),
          )
        : _conteudo(context),
  );

  Widget _conteudo(BuildContext context) {
    const margem = EdgeInsets.symmetric(horizontal: TatuMedidas.margemCadastro);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: TatuMedidas.larguraMax),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(
                    TatuMedidas.margemCadastro,
                    TatuMedidas.topo,
                    TatuMedidas.margemCadastro,
                    0,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: BackCircleButton(),
                  ),
                ),
                const SizedBox(height: 28),
                const Padding(
                  padding: margem,
                  child: Text(
                    'Região de atendimento',
                    style: TextStyle(
                      fontSize: 30,
                      height: 36 / 30,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const Padding(
                  padding: margem,
                  child: Text(
                    'Até onde você aceita ir. Quanto maior, mais chamados.',
                    style: TextStyle(
                      fontSize: 16,
                      height: 22 / 16,
                      color: TatuColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: TatuMedidas.entreSecoes),
                SizedBox(
                  height: 230,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const Positioned.fill(
                        child: CustomPaint(painter: MapaFalso()),
                      ),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        // Cresce por opção, não por km (20 km caberia mal).
                        width:
                            80.0 + _i * 140 / (_opcoes.length - 1).clamp(1, 99),
                        height:
                            80.0 + _i * 140 / (_opcoes.length - 1).clamp(1, 99),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: TatuColors.verified.withValues(alpha: 0.12),
                          border: Border.all(
                            color: TatuColors.verified.withValues(alpha: 0.45),
                            width: 1.5,
                          ),
                        ),
                      ),
                      Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: TatuColors.action,
                          border: Border.all(color: TatuColors.bg, width: 4),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: TatuMedidas.entreSecoes),
                Padding(
                  padding: margem,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Expanded(
                        child: Text(
                          'Distância máxima',
                          style: TatuTexto.detalhe,
                        ),
                      ),
                      Text(
                        '$_km km',
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: TatuColors.action,
                      inactiveTrackColor: TatuColors.trilho,
                      thumbColor: TatuColors.bg,
                      overlayColor: TatuColors.fill,
                      trackHeight: 4,
                    ),
                    child: Slider(
                      value: _i.toDouble(),
                      max: (_opcoes.length - 1).toDouble(),
                      divisions: _opcoes.length - 1,
                      label: '$_km km',
                      semanticFormatterCallback: (v) =>
                          '${_opcoes[v.round()]} km',
                      onChanged: _salvando
                          ? null
                          : (v) => setState(() => _i = v.round()),
                    ),
                  ),
                ),
                Padding(
                  padding: margem,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final o in _opcoes)
                        Text('$o km', style: TatuTexto.nota),
                    ],
                  ),
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    TatuMedidas.margemCadastro,
                    16,
                    TatuMedidas.margemCadastro,
                    TatuMedidas.base,
                  ),
                  child: FilledButton(
                    onPressed: _salvando ? null : _salvar,
                    child: Text(_salvando ? 'Salvando…' : 'Salvar'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
