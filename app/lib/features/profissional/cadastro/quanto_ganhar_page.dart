import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/regiao.dart';
import '../../../shared/widgets/cadastro_scaffold.dart';
import '../../../shared/widgets/folha.dart';
import '../../../shared/widgets/icone_profissao.dart';
import '../../../shared/widgets/tatu_chip.dart';
import '../../cliente/outros/outros_servicos_sheet.dart';
import 'dados_page.dart';

const _profissoes = ['Encanador', 'Eletricista', 'Diarista', 'Pintor'];

/// RN-276: "Quanto você pode ganhar no Tatu?", antes do cadastro. Só
/// números agregados e pedidos sem nada que identifique o cliente
/// (RN-278).
class QuantoGanharPage extends StatefulWidget {
  const QuantoGanharPage({super.key});

  @override
  State<QuantoGanharPage> createState() => _QuantoGanharPageState();
}

class _QuantoGanharPageState extends State<QuantoGanharPage> {
  String _profissao = _profissoes.first;

  Future<void> _outros() async {
    final s = await escolherOutroServico(context);
    if (s != null && mounted) setState(() => _profissao = s);
  }

  @override
  Widget build(BuildContext context) {
    final d = regiao.demanda(_profissao);
    final opcoes = [
      ..._profissoes,
      if (!_profissoes.contains(_profissao)) _profissao,
    ];
    return CadastroScaffold(
      titulo: 'Quanto você pode ganhar no Tatu?',
      subtitulo: regiao.bairro.isEmpty
          ? 'Na sua região'
          : '${regiao.bairro} e arredores',
      botao: 'Quero atender esses pedidos',
      onBotao: () => abrirTresPassos(context),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in opcoes)
              TatuChip(
                label: p,
                selecionado: p == _profissao,
                onTap: () => setState(() => _profissao = p),
              ),
            TatuChip(label: 'Outros', seletor: true, onTap: _outros),
          ],
        ),
        const SizedBox(height: TatuMedidas.entreItens + 4),
        if (d.poucosDados)
          Text(
            regiao.bairro.isEmpty
                ? 'Seja um dos primeiros ${_profissao.toLowerCase()} da região'
                : 'Seja um dos primeiros ${_profissao.toLowerCase()} de '
                      '${regiao.bairro}',
            style: TatuTexto.tituloFolha,
          )
        else ...[
          Row(
            spacing: TatuMedidas.entreItens,
            children: [
              Expanded(
                child: _Numero('${d.pedidosSemana}', 'pedidos esta semana'),
              ),
              Expanded(
                child: _Numero('R\$ ${d.valorMedio}', 'em média por serviço'),
              ),
            ],
          ),
          const SizedBox(height: TatuMedidas.entreItens + 4),
          const Row(
            children: [
              SizedBox(
                width: 8,
                height: 8,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: TatuColors.online,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              SizedBox(width: 10),
              Text(
                'Pedidos agora',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Material(
            color: TatuColors.surfaceGrouped,
            borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
            child: Column(
              children: [
                for (final (i, p) in d.agora.indexed) ...[
                  if (i > 0) const Divider(height: 1, indent: 64),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        IconeProfissaoCirculo(_profissao),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.tipo,
                                style: const TextStyle(fontSize: 16),
                              ),
                              Text(
                                '${p.bairro} · há ${p.haMinutos} min',
                                style: TatuTexto.nota,
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          TablerIcons.lock,
                          size: 20,
                          color: TatuColors.textDisabled,
                          semanticLabel: 'Bloqueado',
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Numero extends StatelessWidget {
  const _Numero(this.valor, this.rotulo);

  final String valor;
  final String rotulo;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: TatuColors.surfaceGrouped,
      borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          valor,
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
        ),
        Text(rotulo, style: TatuTexto.nota),
      ],
    ),
  );
}

/// RN-277: folha "3 passos para receber pedidos".
Future<void> abrirTresPassos(BuildContext context) async {
  final comecar = await mostrarFolha<bool>(
    context,
    builder: (ctx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          TatuMedidas.margemCadastro,
          10,
          TatuMedidas.margemCadastro,
          TatuMedidas.base,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AlcaFolha(),
            const SizedBox(height: TatuMedidas.entreSecoes),
            const Text(
              '3 passos para receber pedidos',
              style: TatuTexto.tituloFolha,
            ),
            const SizedBox(height: TatuMedidas.entreSecoes),
            const _Passo(
              TablerIcons.phone,
              'Seu celular',
              'Com código, sem senha',
            ),
            const _Passo(
              TablerIcons.user,
              'Documento e selfie',
              'Protege você e o cliente · 2 min',
            ),
            const _Passo(
              TablerIcons.wallet,
              'Sua chave Pix',
              'Só no primeiro recebimento',
              depois: true,
            ),
            const SizedBox(height: TatuMedidas.entreItens),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Começar'),
            ),
          ],
        ),
      ),
    ),
  );
  if (comecar != true || !context.mounted) return;
  await Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => const DadosProfissionalPage()));
}

class _Passo extends StatelessWidget {
  const _Passo(this.icone, this.titulo, this.texto, {this.depois = false});

  final IconData icone;
  final String titulo;
  final String texto;
  final bool depois;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: TatuMedidas.entreSecoes),
    child: Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
            color: TatuColors.surfaceGrouped,
            shape: BoxShape.circle,
          ),
          child: Icon(icone, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(texto, style: TatuTexto.nota),
            ],
          ),
        ),
        if (depois)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: const ShapeDecoration(
              color: TatuColors.fill,
              shape: StadiumBorder(),
            ),
            child: const Text('depois', style: TatuTexto.nota),
          ),
      ],
    ),
  );
}
