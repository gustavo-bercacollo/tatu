import 'package:flutter/material.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/pedidos.dart';
import '../../../data/retorno.dart';
import '../../../shared/widgets/cadastro_scaffold.dart';
import '../../../shared/widgets/campo_texto_longo.dart';
import '../../../shared/widgets/opcao_selecionavel.dart';
import '../../../shared/widgets/retorno.dart';
import '../../entrada/camera_prova_page.dart';
import '../retorno/caso_page.dart';
import '../retorno/retorno_cliente.dart';

/// Motivos para contestar um serviço.
const motivosContestacao = motivosAlgoErrado;

/// C1 · RN-262: "O que deu errado?", igual nas primeiras 24 horas e no
/// prazo de retorno: motivo, fotos só pela câmera e texto opcional. Vai
/// primeiro para o profissional.
class ContestarServicoPage extends StatefulWidget {
  const ContestarServicoPage({
    super.key,
    this.aoEnviar,
    this.pedido,
    this.andamento,
    this.nome,
  });

  /// RN-31/RN-172: só ao enviar o valor fica retido e a confirmação
  /// pendente sai da Home e da Atividade. Voltar não muda nada.
  final VoidCallback? aoEnviar;

  /// Serviço já concluído.
  final PedidoConcluido? pedido;

  /// Serviço esperando a confirmação do cliente.
  final PedidoAndamento? andamento;

  /// "Luiza".
  final String? nome;

  @override
  State<ContestarServicoPage> createState() => _ContestarServicoPageState();
}

class _ContestarServicoPageState extends State<ContestarServicoPage> {
  int _motivo = 0;
  final _fotos = <FotoProva>[];
  final _texto = TextEditingController();

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  String get _nome =>
      widget.nome ??
      widget.pedido?.primeiroNome ??
      widget.andamento?.primeiroNome ??
      'Luiza';

  bool get _feminino =>
      widget.pedido?.feminino ??
      widget.andamento?.profissao.endsWith('a') ??
      true;

  String get _aNome => '${_feminino ? 'a' : 'o'} $_nome';

  Future<void> _camera() async {
    final f = await tirarFotoProva(context);
    if (f != null && mounted) setState(() => _fotos.add(f));
  }

  void _enviar() {
    widget.aoEnviar?.call();
    final motivo = motivosContestacao[_motivo];
    final texto = _texto.text.trim();
    final p = widget.pedido;
    final a = widget.andamento;
    final PedidoRetorno? r;
    if (p != null) {
      r = pedirRetornoCliente(
        p,
        descricao: texto.isEmpty ? motivo : texto,
        fotos: _fotos,
        motivo: motivo,
      );
    } else if (a != null) {
      r = pedirRetornoDoAndamento(
        a,
        descricao: texto.isEmpty ? motivo : texto,
        fotos: _fotos,
        motivo: motivo,
      );
    } else {
      r = null;
    }
    final nav = Navigator.of(context);
    if (r == null || a != null) {
      // A tela do pedido (por baixo) já mostra "Enviado para…".
      nav.pop();
      return;
    }
    nav.pushReplacement(
      MaterialPageRoute(builder: (_) => CasoClientePage(retorno: r!)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CadastroScaffold(
      titulo: 'O que deu errado?',
      subtitulo:
          'Vai primeiro para $_aNome. O valor fica retido até resolver.',
      botao: 'Enviar para $_aNome',
      onBotao: _enviar,
      children: [
        const Text('O QUE ACONTECEU', style: TatuTexto.secao),
        const SizedBox(height: 8),
        Material(
          color: TatuColors.surfaceGrouped,
          borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (i, motivo) in motivosContestacao.indexed) ...[
                if (i > 0) const Divider(height: 1, indent: 54),
                Semantics(
                  button: true,
                  selected: i == _motivo,
                  child: InkWell(
                    onTap: () => setState(() => _motivo = i),
                    child: SizedBox(
                      height: TatuMedidas.alturaLinha,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Row(
                          children: [
                            BolinhaEscolha(selecionado: i == _motivo),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                motivo,
                                style: const TextStyle(fontSize: 16),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: TatuMedidas.entreSecoes),
        const Text(
          'FOTOS DO PROBLEMA · SÓ PELA CÂMERA',
          style: TatuTexto.secao,
        ),
        const SizedBox(height: 8),
        FotosProva(fotos: _fotos, onCamera: _camera),
        const SizedBox(height: TatuMedidas.entreItens),
        CampoTextoLongo(
          controller: _texto,
          hint: 'Conte o que aconteceu (opcional)',
          onChanged: (_) {},
        ),
      ],
    );
  }
}
