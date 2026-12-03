import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/retorno.dart';
import '../../../data/retorno_acoes.dart';
import '../../../shared/formatadores.dart';
import '../../../shared/widgets/campo_texto_longo.dart';
import '../../../shared/widgets/folha.dart';
import '../../../shared/widgets/nota_icone.dart';
import '../../../shared/widgets/retorno.dart';
import '../../../shared/widgets/tela_interna.dart';
import '../../cliente/retorno/caso_page.dart' show quandoPrazo;
import '../../entrada/camera_prova_page.dart';
import 'retorno_profissional.dart';

/// W1 · RN-263: "A [cliente] disse que algo deu errado": 48 horas para
/// Volto e arrumo, Devolvo o dinheiro ou Não concordo.
class CasoProPage extends StatelessWidget {
  const CasoProPage({super.key, required this.retorno});

  final PedidoRetorno retorno;

  @override
  Widget build(BuildContext context) => TelaInterna(
    titulo: '',
    corpo: ListenableBuilder(
      listenable: retornos,
      builder: (context, _) => _corpo(context),
    ),
  );

  Widget _corpo(BuildContext context) {
    final r = retorno;
    final cliente = r.primeiroCliente;
    final a = r.clienteFeminina ? 'a' : 'o';
    final dinheiro = r.situacao == SituacaoRetorno.dinheiroPedido;
    final responder = r.situacao == SituacaoRetorno.aguardando || dinheiro;
    final ate = dinheiro ? r.dinheiroAte : r.respondaAte;
    return ListView(
      padding: const EdgeInsets.only(bottom: TatuMedidas.base),
      children: [
        Text(
          dinheiro
              ? '${a.toUpperCase()} $cliente prefere o dinheiro de volta'
              : '${a.toUpperCase()} $cliente disse que algo deu errado',
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
            height: 1.2,
          ),
        ),
        if (responder) ...[
          const SizedBox(height: TatuMedidas.entreItens),
          Row(
            children: [
              const Icon(
                TablerIcons.clock,
                size: 18,
                color: TatuColors.warningTexto,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Responda até ${quandoPrazo(ate!)}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: TatuColors.warningTexto,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Sem resposta, o valor volta para $a $cliente.',
            style: TatuTexto.nota,
          ),
        ],
        const SizedBox(height: TatuMedidas.entreItens + 4),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: TatuColors.surfaceGrouped,
            borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                r.motivo ?? 'O problema voltou',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (r.descricao != r.motivo) ...[
                const SizedBox(height: 4),
                Text('“${r.descricao}”', style: const TextStyle(fontSize: 15)),
              ],
              if (r.fotos.isNotEmpty) ...[
                const SizedBox(height: TatuMedidas.entreItens),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (final f in r.fotos) MiniaturaProva(foto: f)],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: TatuMedidas.entreSecoes),
        if (responder) ...[
          const Text('O QUE VOCÊ FAZ?', style: TatuTexto.secao),
          const SizedBox(height: 8),
          Material(
            color: TatuColors.surfaceGrouped,
            borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                if (!dinheiro) ...[
                  _Opcao(
                    icone: TablerIcons.refresh,
                    titulo: 'Volto e arrumo',
                    detalhe: 'Sem custo · você marca o horário',
                    onTap: () => retornos.voltoEArrumo(r),
                  ),
                  const Divider(height: 1, indent: 68),
                ],
                _Opcao(
                  icone: TablerIcons.wallet,
                  titulo: 'Devolvo o dinheiro',
                  detalhe: '${reais(r.valorServico)} voltam para $a $cliente',
                  onTap: () => _devolver(context),
                ),
                const Divider(height: 1, indent: 68),
                _Opcao(
                  icone: TablerIcons.x,
                  titulo: 'Não concordo',
                  detalhe: 'O Tatu decide pelas fotos e pela conversa',
                  onTap: () => naoConcordar(context, r),
                ),
              ],
            ),
          ),
        ] else
          ...secaoAndamentoPro(context, r),
      ],
    );
  }

  Future<void> _devolver(BuildContext context) async {
    final r = retorno;
    final a = r.clienteFeminina ? 'a' : 'o';
    final sim = await confirmar(
      context,
      titulo: 'Devolver ${reais(r.valorServico)}?',
      texto:
          'O valor do serviço volta para $a ${r.primeiroCliente} e o caso '
          'acaba.',
      confirmar: 'Devolver o dinheiro',
      cancelar: 'Voltar',
      iconeAviso: false,
    );
    if (sim) devolverDinheiro(r);
  }
}

class _Opcao extends StatelessWidget {
  const _Opcao({
    required this.icone,
    required this.titulo,
    required this.detalhe,
    required this.onTap,
  });

  final IconData icone;
  final String titulo;
  final String detalhe;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: TatuColors.bg,
              shape: BoxShape.circle,
            ),
            child: Icon(icone, size: 22),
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
                Text(detalhe, style: TatuTexto.nota),
              ],
            ),
          ),
          const Icon(
            TablerIcons.chevron_right,
            size: 18,
            color: TatuColors.chevron,
          ),
        ],
      ),
    ),
  );
}

/// W2 · RN-267: folha "Por que está tudo certo?".
Future<void> naoConcordar(BuildContext context, PedidoRetorno r) =>
    mostrarFolha<void>(context, builder: (_) => _FolhaNaoConcordo(retorno: r));

class _FolhaNaoConcordo extends StatefulWidget {
  const _FolhaNaoConcordo({required this.retorno});

  final PedidoRetorno retorno;

  @override
  State<_FolhaNaoConcordo> createState() => _FolhaNaoConcordoState();
}

class _FolhaNaoConcordoState extends State<_FolhaNaoConcordo> {
  final _texto = TextEditingController();
  FotoProva? _foto;

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  Future<void> _camera() async {
    final f = await tirarFotoProva(context);
    if (f != null && mounted) setState(() => _foto = f);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.retorno;
    final a = r.clienteFeminina ? 'a' : 'o';
    final cliente = r.primeiroCliente;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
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
                'Por que está tudo certo?',
                style: TatuTexto.tituloFolha,
              ),
              const SizedBox(height: 4),
              const Text(
                'O Tatu decide pelas fotos e pela conversa.',
                style: TatuTexto.corpo,
              ),
              const SizedBox(height: TatuMedidas.entreItens),
              CampoTextoLongo(
                controller: _texto,
                hint: 'Ex.: a tomada ficou firme, $a $cliente mexeu depois…',
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: TatuMedidas.entreItens),
              FotosProva(fotos: [?_foto], onCamera: _camera, maximo: 1),
              const SizedBox(height: 4),
              const Text(
                'Foto do serviço agora (opcional)',
                style: TatuTexto.nota,
              ),
              const SizedBox(height: TatuMedidas.entreItens),
              CaixaAviso(
                'Se o Tatu achar defeito, o valor volta para $a $cliente e '
                'você leva 1 falta.',
              ),
              const SizedBox(height: TatuMedidas.entreItens),
              FilledButton(
                onPressed: _texto.text.trim().isEmpty
                    ? null
                    : () {
                        retornos.naoConcordo(r, _texto.text, foto: _foto);
                        Navigator.of(context).pop();
                      },
                child: const Text('Enviar ao Tatu'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
