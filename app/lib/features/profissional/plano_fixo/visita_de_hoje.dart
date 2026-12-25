import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../core/theme/tatu_theme.dart';
import '../../../data/ajuda.dart';
import '../../../data/deslocamento.dart' show minSeg;
import '../../../data/limites.dart';
import '../../../data/login.dart';
import '../../../data/pagamento.dart' show PagamentoTeste;
import '../../../data/plano_fixo.dart';
import '../../../data/planos_servidor.dart';
import '../../../data/prazos.dart';
import '../../../data/servico_profissional.dart';
import '../../../shared/salvar_ou_avisar.dart';
import '../../../shared/widgets/cartao_retorno.dart' show CampoCodigoRetorno;
import '../../../shared/widgets/folha.dart';
import '../../../shared/widgets/linha_do_tempo.dart';
import '../../cliente/ajuda/abrir_ajuda.dart';
import '../../cliente/plano_fixo/plano_fixo.dart';
import '../servico/rota.dart';

/// "A caminho", "Na porta" ou "Em serviço · 25 min" (P150).
String textoVisitaAndando(VisitaPlano v) {
  if (v.situacao != SituacaoVisita.emServico) {
    return v.naPorta ? 'Na porta' : 'A caminho';
  }
  final desde = v.iniciadoEm;
  if (desde == null) return 'Em serviço';
  final min = clock.now().difference(desde).inMinutes;
  return min < 1 ? 'Em serviço' : 'Em serviço · $min min';
}

/// #147 · RN-206: o dia da visita do lado do profissional: "Estou a
/// caminho", "Cheguei", o código da porta (RN-39) e "Concluir visita". Cada
/// passo só vale depois que o servidor aceita.
class CartaoVisitaDeHoje extends StatefulWidget {
  const CartaoVisitaDeHoje({
    super.key,
    required this.plano,
    required this.visita,
    required this.onNaoVou,
    required this.onConcluida,
  });

  final PlanoFixo plano;
  final VisitaPlano visita;

  /// RN-147: "Não vou nesta semana" (também já a caminho).
  final VoidCallback onNaoVou;

  /// O servidor aceitou a conclusão (este cartão já saiu da tela).
  final VoidCallback onConcluida;

  @override
  State<CartaoVisitaDeHoje> createState() => _CartaoVisitaDeHojeState();
}

class _CartaoVisitaDeHojeState extends State<CartaoVisitaDeHoje> {
  bool _enviando = false;
  late final Timer _relogio;

  PlanoFixo get _p => widget.plano;
  VisitaPlano get _v => widget.visita;

  @override
  void initState() {
    super.initState();
    // A espera na porta e o tempo de serviço correm na tela.
    _relogio = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_v.naPorta || _v.situacao == SituacaoVisita.emServico) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _relogio.cancel();
    super.dispose();
  }

  Future<bool> _passo(PassoVisita passo, {String? codigo}) async {
    if (_enviando) return false;
    setState(() => _enviando = true);
    try {
      return await agirNaVisita(_v, passo, codigo: codigo);
    } on ErroLogin catch (e) {
      if (mounted) avisarErro(context, e.mensagem);
      return false;
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _cheguei() async {
    // RN-38: só perto do endereço; sem resposta do GPS, libera.
    final metros = posicaoDaVisita.metrosDe(_v);
    if (metros != null &&
        metros > Limites.raioEsperaMetros &&
        !PagamentoTeste.ligado) {
      return avisarErro(context, '“Cheguei” libera quando você estiver perto.');
    }
    await _passo(PassoVisita.cheguei);
  }

  Future<void> _concluir() async {
    final sim = await confirmar(
      context,
      titulo: 'Concluir a visita?',
      texto:
          'Ela fica como feita para você e para '
          '${_p.clienteFeminina ? 'a' : 'o'} ${_p.primeiroCliente}.',
      confirmar: 'Concluir visita',
      cancelar: 'Voltar',
      iconeAviso: false,
    );
    if (!sim || !mounted) return;
    final avisar = widget.onConcluida;
    if (await _passo(PassoVisita.concluir)) avisar();
  }

  Widget _botao(String texto, VoidCallback aoTocar) =>
      FilledButton(onPressed: _enviando ? null : aoTocar, child: Text(texto));

  Widget _link(String texto, VoidCallback aoTocar) => Center(
    child: TextButton(
      onPressed: _enviando ? null : aoTocar,
      child: Text(
        texto,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: TatuColors.verified,
        ),
      ),
    ),
  );

  List<Widget> _acoes() {
    final v = _v;
    final cliente = '${_p.clienteFeminina ? 'a' : 'o'} ${_p.primeiroCliente}';
    const vao = SizedBox(height: TatuMedidas.entreItens);
    if (v.situacao == SituacaoVisita.agendada) {
      return [
        _botao('Estou a caminho', () => _passo(PassoVisita.sair)),
        _link('Não vou nesta semana', widget.onNaoVou),
      ];
    }
    if (v.situacao == SituacaoVisita.emServico) {
      return [_botao('Concluir visita', _concluir)];
    }
    if (!v.naPorta) {
      return [
        _botao('Cheguei', _cheguei),
        vao,
        FilledButton.icon(
          style: tatuBotaoSecundario(),
          onPressed: () => abrirRota(
            context,
            ServicoAceito(
              cliente: _p.cliente,
              rua: [
                _p.endereco,
                if (_p.cidade.isNotEmpty) _p.cidade,
              ].join(', '),
              referencia: _p.complemento,
            ),
          ),
          icon: const Icon(TablerIcons.route, size: 20),
          label: const Text('Abrir rota'),
        ),
        _link('Não consigo mais ir', widget.onNaoVou),
      ];
    }
    // RN-81: a espera na porta.
    final falta = Prazos.esperaCliente - clock.now().difference(v.chegouEm!);
    final bloqueado = v.codigoErros >= RegrasPlanoFixo.maxErrosCodigo;
    return [
      Text(
        'Peça o código ${_p.clienteFeminina ? 'à' : 'ao'} '
        '${_p.primeiroCliente}',
        textAlign: TextAlign.center,
        style: TatuTexto.detalhe,
      ),
      vao,
      CampoCodigoRetorno(
        comQuem: 'com $cliente',
        errado: v.codigoErros > 0,
        bloqueado: bloqueado,
        onPronto: _enviando
            ? null
            : (c) => _passo(PassoVisita.codigo, codigo: c),
      ),
      if (bloqueado)
        _link(
          'Falar com o suporte',
          () => abrirSuporte(context, conteudoProfissional),
        ),
      vao,
      if (falta > Duration.zero)
        Text(
          'Ninguém atende? Espere mais ${minSeg(falta)}.',
          textAlign: TextAlign.center,
          style: TatuTexto.nota,
        )
      else
        _link('Ninguém atende', () => _passo(PassoVisita.ninguemAtende)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final v = _v;
    return CartaoPlano(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            v.andando ? textoVisitaAndando(v) : visitaTexto(p, v),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            [
              p.endereco,
              if (p.complemento.isNotEmpty) p.complemento,
            ].join(' · '),
            style: TatuTexto.nota,
          ),
          if (v.andando) ...[
            const SizedBox(height: TatuMedidas.entreSecoes - 4),
            SizedBox(
              height: TatuMedidas.progressoCartao,
              child: LinhaDoTempoHorizontal(
                etapas: etapasVisitaPlano,
                feitas: v.situacao == SituacaoVisita.emServico ? 3 : 2,
              ),
            ),
          ],
          const SizedBox(height: TatuMedidas.entreItens + 4),
          ..._acoes(),
        ],
      ),
    );
  }
}
