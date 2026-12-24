import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/avaliacoes_de_clientes.dart';
import '../../../data/avaliacoes_servidor.dart';
import '../../../data/conversas_profissional.dart';
import '../../../data/foto_perfil.dart';
import '../../../data/pedido_servidor.dart' show pedidoEmConversa;
import '../../../data/servico_profissional.dart';
import '../../../shared/formatadores.dart';
import '../../../shared/widgets/avatar_iniciais.dart';
import '../../../shared/widgets/aviso_topo.dart';
import '../../../shared/widgets/estrelas.dart';
import '../../../shared/widgets/tatu_chip.dart';
import '../../../shared/campo_texto.dart';
import '../../../data/prazos.dart';

/// P28 · RN-41: "Pagamento confirmado" e "Como foi com a Ana?": nota,
/// elogios e comentário opcional. Depois da confirmação do cliente
/// (RN-171), o profissional também avalia.
class AvaliarClientePage extends StatefulWidget {
  const AvaliarClientePage({
    super.key,
    required this.servico,
    required this.liquido,
    this.idPedido,
    this.foto,
  });

  /// Foto do cliente (nulo = a da conversa com ele).
  final FotoPerfil? foto;

  /// O pedido no servidor; nulo = o do atendimento de agora.
  final String? idPedido;

  final ServicoAceito servico;

  /// O que caiu (ou vai cair) no Pix.
  final double liquido;

  @override
  State<AvaliarClientePage> createState() => _AvaliarClientePageState();
}

class _AvaliarClientePageState extends State<AvaliarClientePage> {
  int _nota = 0;
  final _elogios = <String>{};
  final _comentario = TextEditingController();

  /// Esperando o servidor (não envia duas vezes).
  bool _enviando = false;

  @override
  void dispose() {
    _comentario.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    final s = widget.servico;
    // Fase 6/RN-41: no app de verdade a avaliação vai para o servidor.
    if (widget.idPedido ?? pedidoEmConversa case final id?) {
      if (_enviando) return;
      setState(() => _enviando = true);
      final erro = await avaliarNoServidor(
        id,
        nota: _nota,
        elogios: _elogios.toList(),
        comentario: _comentario.text.trim(),
      );
      if (!mounted) return;
      setState(() => _enviando = false);
      if (erro != null) {
        mostrarAvisoTopo(
          context,
          tipo: TipoAvisoTopo.erro,
          titulo: 'Não deu para enviar',
          texto: erro,
        );
        return;
      }
      // "Avaliar cliente" some em Detalhes do chamado.
      carregarServicos().catchError((Object _) {}).ignore();
    }
    avaliacoesDeClientes.avaliar(
      AvaliacaoDoCliente(
        cliente: s.cliente,
        nota: _nota,
        elogios: _elogios.toList(),
        comentario: _comentario.text.trim(),
      ),
    );
    mostrarAvisoTopo(
      context,
      tipo: TipoAvisoTopo.certo,
      titulo: 'Avaliação enviada',
    );
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.servico;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: TatuMedidas.larguraMax),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                TatuMedidas.margem,
                TatuMedidas.entreSecoes,
                TatuMedidas.margem,
                TatuMedidas.base,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ListView(
                      children: [
                        const SizedBox(height: TatuMedidas.entreSecoes),
                        Center(
                          child: Container(
                            width: 68,
                            height: 68,
                            decoration: const BoxDecoration(
                              color: TatuColors.online,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              TablerIcons.check,
                              size: 34,
                              color: TatuColors.onAction,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Pagamento confirmado',
                          textAlign: TextAlign.center,
                          style: TatuTexto.tituloFolha,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          // RN-35: o dinheiro cai depois das 24 horas.
                          '${reais(widget.liquido)} no seu Pix em '
                          '${Prazos.repasse.inHours} horas',
                          textAlign: TextAlign.center,
                          style: TatuTexto.detalhe,
                        ),
                        const SizedBox(height: TatuMedidas.entreSecoes),
                        const Divider(height: 1, color: TatuColors.hairline),
                        const SizedBox(height: TatuMedidas.entreSecoes),
                        Center(
                          child: AvatarIniciais(
                            nome: s.cliente,
                            tamanho: 64,
                            foto:
                                widget.foto ??
                                conversasProfissional.fotoDe(s.cliente),
                          ),
                        ),
                        const SizedBox(height: TatuMedidas.entreItens),
                        Text(
                          'Como foi com ${s.feminino ? 'a' : 'o'} '
                          '${s.primeiroNome}?',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: TatuMedidas.entreItens + 4),
                        Center(
                          child: EstrelasEscolha(
                            nota: _nota,
                            onMudar: (n) => setState(() => _nota = n),
                          ),
                        ),
                        const SizedBox(height: TatuMedidas.entreSecoes),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final e in elogiosDoCliente(
                              feminino: s.feminino,
                            ))
                              TatuChip(
                                label: e,
                                selecionado: _elogios.contains(e),
                                onTap: () => setState(
                                  () => _elogios.contains(e)
                                      ? _elogios.remove(e)
                                      : _elogios.add(e),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: TatuMedidas.entreItens),
                        Container(
                          height: 90,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: TatuColors.fill,
                            borderRadius: BorderRadius.circular(
                              TatuMedidas.raioCampo,
                            ),
                          ),
                          child: TextField(
                            controller: _comentario,
                            // RN-354: texto livre, com corretor.
                            spellCheckConfiguration: CampoTexto.livre.correcao,
                            autocorrect: CampoTexto.livre.autocorrige,
                            enableSuggestions: CampoTexto.livre.sugestoes,
                            maxLines: null,
                            expands: true,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: const InputDecoration(
                              hintText: 'Comentário (opcional)',
                              hintStyle: TextStyle(
                                color: TatuColors.textSecondary,
                              ),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                              isCollapsed: true,
                              contentPadding: EdgeInsets.only(top: 14),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // RN-41: a nota é obrigatória; o resto é opcional.
                  FilledButton(
                    onPressed: _nota == 0 || _enviando ? null : _enviar,
                    child: const Text('Enviar avaliação'),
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
