import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../core/theme/tatu_theme.dart';
import '../../../data/conversas.dart';
import '../../../data/retorno.dart';
import '../../../data/retorno_acoes.dart';
import '../../../shared/formatadores.dart';
import '../../../shared/widgets/avatar_iniciais.dart';
import '../../../shared/widgets/linha_do_tempo.dart';
import '../../../shared/widgets/opcao_selecionavel.dart';
import '../../../shared/widgets/tela_interna.dart';
import '../mensagens/chat_page.dart';
import 'retorno_cliente.dart';

/// "amanhã, 17:33".
String quandoPrazo(DateTime d) =>
    '${nomeDoDia(d, clock.now()).toLowerCase()}, '
    '${d.hour.toString().padLeft(2, '0')}:'
    '${d.minute.toString().padLeft(2, '0')}';

/// C2 a C7 · RN-262 a RN-266: o caso do "Algo errado" do lado do cliente,
/// em "Serviço concluído". Uma tela só, que muda com a situação.
class CasoClientePage extends StatelessWidget {
  const CasoClientePage({super.key, required this.retorno});

  final PedidoRetorno retorno;

  @override
  Widget build(BuildContext context) => TelaInterna(
    titulo: 'Serviço concluído',
    fundoCinza: true,
    corpo: CasoClienteCorpo(retorno: retorno),
  );
}

class CasoClienteCorpo extends StatelessWidget {
  const CasoClienteCorpo({super.key, required this.retorno, this.onMensagem});

  final PedidoRetorno retorno;

  /// "Mensagem" (nulo: abre o chat do profissional).
  final VoidCallback? onMensagem;

  void _mensagem(BuildContext context) {
    if (onMensagem != null) return onMensagem!();
    final c = conversas.conversas
        .where((c) => c.nome == retorno.profissional)
        .firstOrNull;
    if (c == null) return;
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => ChatPage(conversa: c)));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: retornos,
    builder: (context, _) => _tela(context),
  );

  Widget _tela(BuildContext context) {
    final r = retorno;
    final nome = r.primeiroProfissional;
    final a = r.profissionalFeminino ? 'A' : 'O';
    final ela = r.profissionalFeminino ? 'Ela' : 'Ele';
    final valorRetido = r.retido
        ? 'Valor retido · não foi cobrado'
        : 'Repasses presos até resolver';
    final mensagem = FilledButton.icon(
      style: tatuBotaoSecundario(),
      onPressed: () => _mensagem(context),
      icon: const Icon(TablerIcons.message_circle, size: 20),
      label: const Text('Mensagem'),
    );
    final ok = FilledButton(
      onPressed: () => Navigator.of(context).maybePop(),
      child: const Text('Ok'),
    );
    Widget devolvido(String linha) => _Tela(
      icone: TablerIcons.shield_check,
      titulo: 'Devolvemos ${reais(r.valorServico)}',
      texto: 'No seu cartão em até 7 dias.',
      retorno: r,
      linhaIcone: TablerIcons.check,
      linha: linha,
      rodape: [ok],
    );

    switch (r.situacao) {
      case SituacaoRetorno.aguardando:
        final ate = quandoPrazo(r.respondaAte);
        return _Tela(
          aviso: true,
          icone: TablerIcons.clock,
          titulo: 'Enviado para ${r.oProfissional}',
          texto: '$ela responde até $ate.',
          retorno: r,
          linhaIcone: TablerIcons.lock,
          linha: valorRetido,
          depois: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: TatuColors.bg,
              borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
            ),
            child: LinhaDoTempo(
              etapas: [
                'Você avisou o problema',
                '$a $nome responde\nVolta e arruma, devolve ou não concorda',
                'Sem resposta até $ate\nO valor volta para você sozinho',
              ],
              feitas: 1,
            ),
          ),
          rodape: [mensagem],
        );
      case SituacaoRetorno.aceito when r.marcadoPara != null:
        return _Tela(
          icone: TablerIcons.calendar,
          titulo: quandoRetorno(r.marcadoPara!),
          texto: 'Sem custo. Na hora, passe o código ${r.codigo}.',
          retorno: r,
          linhaIcone: TablerIcons.lock,
          linha: valorRetido,
          rodape: [
            mensagem,
            if (retornos.podeRemarcar(r, cliente: true))
              Center(
                child: LinkAzul(
                  'Remarcar',
                  onTap: () => remarcarRetorno(context, r, cliente: true),
                ),
              ),
          ],
        );
      case SituacaoRetorno.aceito when r.horarios.isEmpty:
        return _Tela(
          icone: TablerIcons.refresh,
          titulo: '$a $nome vai voltar e arrumar',
          texto: 'Sem custo. Escolha o melhor horário.',
          retorno: r,
          linhaIcone: TablerIcons.lock,
          linha: valorRetido,
          rodape: [
            FilledButton(
              onPressed: () => escolherHorariosDaVolta(context, r),
              child: const Text('Escolher horário'),
            ),
            const SizedBox(height: TatuMedidas.entreItens),
            Center(
              child: LinkAzul(
                'Prefiro o dinheiro de volta',
                onTap: () => retornos.preferirDinheiro(r),
              ),
            ),
          ],
        );
      case SituacaoRetorno.aceito:
        return _Tela(
          aviso: true,
          icone: TablerIcons.clock,
          titulo: '$a $nome vai escolher o horário',
          texto: 'Você marcou: ${r.horarios.map(textoOpcaoCurto).join(', ')}.',
          retorno: r,
          linhaIcone: TablerIcons.lock,
          linha: valorRetido,
          rodape: [mensagem],
        );
      case SituacaoRetorno.dinheiroPedido:
        return _Tela(
          aviso: true,
          icone: TablerIcons.clock,
          titulo: 'Enviado para ${r.oProfissional}',
          texto:
              '$ela devolve o dinheiro ou não concorda até '
              '${quandoPrazo(r.dinheiroAte!)}.',
          retorno: r,
          linhaIcone: TablerIcons.lock,
          linha: valorRetido,
          rodape: [mensagem],
        );
      case SituacaoRetorno.feito:
        return _Tela(
          icone: TablerIcons.refresh,
          titulo: 'Resolveu?',
          texto: '$a $nome voltou. O problema foi resolvido?',
          retorno: r,
          linhaIcone: TablerIcons.lock,
          linha: valorRetido,
          rodape: [
            FilledButton(
              onPressed: () => retornos.resolveu(r, true),
              child: const Text('Sim'),
            ),
            const SizedBox(height: 10),
            FilledButton(
              style: tatuBotaoSecundario(),
              onPressed: () => retornos.resolveu(r, false),
              child: const Text('Não'),
            ),
          ],
        );
      case SituacaoRetorno.emMediacao:
        return _Tela(
          aviso: true,
          icone: TablerIcons.shield_check,
          titulo: r.motivoMediacao == MotivoMediacao.naoConcordou
              ? '$a $nome não concordou'
              : 'O Tatu vai decidir',
          texto:
              'O Tatu olha as fotos e a conversa\ne decide em até '
              '${RegrasRetorno.mediacaoDiasUteis} dias úteis.',
          retorno: r,
          linhaIcone: TablerIcons.lock,
          linha: valorRetido,
          nota: avisoDecisao,
          rodape: [mensagem],
        );
      case SituacaoRetorno.devolvido:
        return devolvido('$a $nome devolveu o valor do serviço');
      case SituacaoRetorno.resolvidoAutomatico:
        return devolvido(switch (r.falha) {
          FalhaProfissional.naoVeio => '$a $nome não veio',
          FalhaProfissional.semHorarioQueSirva => 'Nenhum horário serviu',
          FalhaProfissional.suspenso => '$a $nome não atende mais pelo Tatu',
          _ => '$a $nome não respondeu no prazo',
        });
      case SituacaoRetorno.cumpridoAusente:
        return _Tela(
          aviso: true,
          icone: TablerIcons.calendar,
          titulo: 'Você não estava no horário',
          texto: 'O caso foi encerrado.',
          retorno: r,
          linhaIcone: TablerIcons.check,
          linha: 'O valor foi para ${r.oProfissional}',
          rodape: [ok],
        );
      case SituacaoRetorno.encerrado:
        return switch (r.decisao) {
          DecisaoMediacao.temDefeito => _Tela(
            icone: TablerIcons.shield_check,
            titulo: 'Devolvemos ${reais(r.valorServico)}',
            texto: 'No seu cartão em até 7 dias.',
            retorno: r,
            linhaIcone: TablerIcons.check,
            linha: 'O Tatu encontrou o defeito',
            nota: avisoDecisao,
            rodape: [ok],
          ),
          DecisaoMediacao.naoDaParaSaber => _Tela(
            icone: TablerIcons.shield_check,
            titulo: 'Devolvemos ${reais(r.valorServico * 0.5)}',
            texto:
                'As provas não mostraram com certeza\no que aconteceu. '
                'Dividimos meio a meio.',
            retorno: r,
            linhaIcone: TablerIcons.check,
            linha: 'Ninguém foi punido',
            nota: avisoDecisao,
            rodape: [ok],
          ),
          DecisaoMediacao.semDefeito => _Tela(
            icone: TablerIcons.shield_check,
            titulo: 'Não encontramos defeito',
            texto:
                'Pelas fotos e pela conversa, o serviço\nficou como o '
                'combinado.',
            retorno: r,
            linhaIcone: TablerIcons.check,
            linha: 'O valor foi para ${r.oProfissional}',
            nota: avisoDecisao,
            rodape: [ok],
          ),
          null => _Tela(
            icone: TablerIcons.check,
            titulo: 'Caso encerrado',
            texto: 'O valor foi para ${r.oProfissional}.',
            retorno: r,
            linhaIcone: TablerIcons.check,
            linha: 'Dúvidas? Fale com a Ajuda',
            rodape: [ok],
          ),
        };
    }
  }
}

class _Tela extends StatelessWidget {
  const _Tela({
    required this.icone,
    required this.titulo,
    required this.texto,
    required this.retorno,
    required this.linhaIcone,
    required this.linha,
    required this.rodape,
    this.aviso = false,
    this.depois,
    this.nota,
  });

  final IconData icone;
  final bool aviso;
  final String titulo;
  final String texto;
  final PedidoRetorno retorno;
  final IconData linhaIcone;
  final String linha;
  final Widget? depois;
  final String? nota;
  final List<Widget> rodape;

  @override
  Widget build(BuildContext context) {
    final r = retorno;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(top: 40),
            children: [
              Center(
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: aviso ? TatuColors.warningSoft : TatuColors.bg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icone,
                    size: 38,
                    color: aviso
                        ? TatuColors.warningTexto
                        : TatuColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                titulo,
                textAlign: TextAlign.center,
                style: TatuTexto.tituloFolha,
              ),
              const SizedBox(height: 6),
              Text(
                texto,
                textAlign: TextAlign.center,
                style: TatuTexto.detalhe,
              ),
              const SizedBox(height: TatuMedidas.entreSecoes),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: TatuColors.bg,
                  borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        AvatarIniciais(nome: r.profissional, tamanho: 44),
                        const SizedBox(width: TatuMedidas.entreItens),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                r.profissional,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(r.servicoNome, style: TatuTexto.nota),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Divider(height: 1, color: TatuColors.hairline),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          linhaIcone,
                          size: 18,
                          color: TatuColors.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            linha,
                            style: const TextStyle(fontSize: 14),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (depois != null) ...[
                const SizedBox(height: TatuMedidas.entreItens),
                depois!,
              ],
              if (nota != null) ...[
                const SizedBox(height: TatuMedidas.entreSecoes),
                Text(nota!, textAlign: TextAlign.center, style: TatuTexto.nota),
              ],
              const SizedBox(height: TatuMedidas.entreSecoes),
            ],
          ),
        ),
        ...rodape,
        const SizedBox(height: TatuMedidas.base),
      ],
    );
  }
}
