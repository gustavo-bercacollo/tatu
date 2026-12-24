import 'package:flutter/material.dart';
import 'package:tatu_comum/tema/tatu_colors.dart';
import 'package:tatu_comum/tema/tatu_medidas.dart';
import 'package:tatu_comum/tema/tatu_texto.dart';
import 'package:url_launcher/url_launcher.dart';

import '../dados/revisao.dart';
import '../medidas_painel.dart';

/// Abre o mapa (trocado nos testes).
Future<void> Function(Uri) abrirMapa = (u) async {
  await launchUrl(u, webOnlyWindowName: '_blank');
};

/// #333 (RN-52): um alerta silencioso, em cima da fila do Suporte. Mostra
/// tudo o que o time precisa para agir sem procurar.
class CaixaAlerta extends StatelessWidget {
  const CaixaAlerta({
    super.key,
    required this.alerta,
    required this.agora,
    required this.tratar,
  });

  final AlertaPainel alerta;
  final DateTime agora;
  final VoidCallback tratar;

  @override
  Widget build(BuildContext context) {
    final a = alerta;
    final outro = a.modo == 'cliente' ? 'Profissional' : 'Cliente';
    return Container(
      padding: const EdgeInsets.all(TatuMedidas.margem),
      decoration: BoxDecoration(
        color: TatuColors.dangerSoft,
        borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${a.saida ? 'Saiu por segurança' : 'Alerta silencioso'} · ${a.nome}',
                  style: TatuTexto.tituloFolha.copyWith(
                    color: TatuColors.dangerTexto,
                  ),
                ),
                const SizedBox(height: 4),
                for (final linha in [
                  '${nomeModo(a.modo)} · celular ${a.celular ?? 'não informado'}'
                      ' · ${haQuanto(a.criadoEm, agora)}',
                  if (a.outroNome != null)
                    '$outro: ${a.outroNome} · celular '
                        '${a.outroCelular ?? 'não informado'}',
                  if ((a.endereco ?? '').isNotEmpty)
                    'Atendimento: ${a.endereco}'
                        '${a.profissao == null ? '' : ' · ${a.profissao}'}',
                  if (a.saida)
                    'O atendimento foi encerrado e os dois não se encontram '
                        'mais pelo Tatu. Fale com ${a.nome} para saber se '
                        'está bem.'
                  else
                    a.posicaoEm == null
                        ? 'Sem posição do celular.'
                        : 'Posição do celular: ${haQuanto(a.posicaoEm!, agora)}',
                  if (!a.saida && a.encerradoEm != null)
                    'O alerta foi encerrado no app '
                        '${haQuanto(a.encerradoEm!, agora)}. Confirme se a '
                        'pessoa está bem.',
                ])
                  Text(linha, style: TatuTexto.corpo),
              ],
            ),
          ),
          const SizedBox(width: TatuMedidas.entreItens),
          SizedBox(
            width: MedidasPainel.larguraBotaoLado,
            child: Column(
              children: [
                if (a.mapa case final m?) ...[
                  FilledButton(
                    onPressed: () => abrirMapa(m),
                    child: const Text('Ver no mapa'),
                  ),
                  const SizedBox(height: TatuMedidas.entreItens),
                ],
                OutlinedButton(
                  onPressed: tratar,
                  child: const Text('Já tratei'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
