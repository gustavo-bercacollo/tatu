import '../../../data/duas_telas/ponte.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../data/atendimento_profissional.dart';
import '../../../data/espera_cliente.dart';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../data/base_tecnica.dart';
import '../../../data/profissional.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/servico_profissional.dart';
import '../../../shared/widgets/icone_profissao.dart';
import '../../../shared/widgets/folha.dart';
import '../../../shared/widgets/mapa_falso.dart';
import '../cadastro/especialidades_page.dart' show EtiquetaCinza;
import 'chat_profissional_page.dart';
import 'toque_chamado.dart';
import '../../../shared/widgets/avatar_iniciais.dart';
import '../../../shared/widgets/miniatura_anexo.dart';

/// P22 · Novo chamado: painel sobre o mapa, com a contagem para aceitar.
/// Sem resposta até o fim da contagem, o chamado passa para outro.
class NovoChamadoPage extends StatefulWidget {
  const NovoChamadoPage({
    super.key,
    this.chamado = chamadoExemplo,
    this.restante,
    this.idRemoto,
  });

  /// Modo duas telas: o chamado veio da janela do cliente.
  final String? idRemoto;

  final ChamadoNovo chamado;

  /// Segundos que faltam ao abrir (para os testes); nulo =
  /// o prazo inteiro do chamado ([ChamadoNovo.segundos]).
  final int? restante;

  /// RN-340: o cliente cancelou ou outro profissional aceitou.
  static const textoIndisponivel = 'Este chamado não está mais disponível';

  @override
  State<NovoChamadoPage> createState() => _NovoChamadoPageState();
}

class _NovoChamadoPageState extends State<NovoChamadoPage> {
  late int _restante = widget.restante ?? widget.chamado.segundos;
  Timer? _timer;
  StreamSubscription<Recado>? _saiu;
  final _toque = ToqueChamado();

  @override
  void initState() {
    super.initState();
    _toque.tocar();
    _saiu = ponte?.recados.listen((r) {
      if (r['tipo'] != 'chamado_saiu' || r['id'] != widget.idRemoto) return;
      if (!mounted || widget.idRemoto == null) return;
      _timer?.cancel();
      _toque.parar();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text(NovoChamadoPage.textoIndisponivel)),
        );
      final nav = Navigator.of(context);
      final rota = ModalRoute.of(context);
      nav.popUntil((r) => r == rota);
      nav.maybePop();
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_restante <= 1) {
        _timer?.cancel();
        // Passou para outro profissional; fecha também a foto em tela
        // cheia, se estiver aberta (RN-310).
        final nav = Navigator.of(context);
        final rota = ModalRoute.of(context);
        nav.popUntil((r) => r == rota);
        nav.maybePop();
      } else {
        setState(() => _restante--);
      }
    });
  }

  @override
  void dispose() {
    _toque.parar();
    _timer?.cancel();
    _saiu?.cancel();
    super.dispose();
  }

  void _aceitar() {
    // RN-18: só o 1º aceite vale; os outros veem "Outro profissional
    // aceitou".
    final c = widget.chamado;
    final id = '${c.cliente}:${c.titulo}:${c.rua}';
    if (!aceitesChamado.aceitar(id, profissional.nome)) {
      _timer?.cancel();
      _toque.parar();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text(AceitesChamado.textoOutroAceitou)),
        );
      Navigator.of(context).maybePop();
      return;
    }
    registroAtendimentos.registrar(id, 'aceito', quem: 'profissional');
    if (widget.idRemoto case final remoto?) {
      ponte?.enviar({'tipo': 'aceito', 'id': remoto});
    }
    // RN-302: o chat ainda não abre; a Home mostra "Aguardando a [cliente]"
    // até o cliente escolher. No "Pedir de novo" (RN-178) o cliente já
    // escolheu esta pessoa: vai direto ao chat. No app de verdade (#270),
    // o chat abre assim que o servidor confirma a escolha.
    if (!c.pediuDeNovo || widget.idRemoto != null) {
      _timer?.cancel();
      _toque.parar();
      esperaCliente.comecar(c, idRemoto: widget.idRemoto);
      Navigator.of(context).maybePop();
      return;
    }
    atendimentoProfissional.aceitar(widget.chamado);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ChatProfissionalPage(
          chamado: widget.chamado,
          // A mesma 1ª mensagem que o cliente vê.
          mensagens: widget.idRemoto == null
              ? null
              : const [('Oi! Aceitei seu pedido. Posso ir agora.', true)],
        ),
      ),
    );
  }

  void _recusar() {
    if (widget.idRemoto case final remoto?) {
      ponte?.enviar({'tipo': 'recusou', 'id': remoto});
    }
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.chamado;
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: MapaFalso())),
          const Positioned.fill(child: ColoredBox(color: TatuColors.scrim)),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              constraints: BoxConstraints(
                maxWidth: TatuMedidas.larguraMax,
                maxHeight: MediaQuery.sizeOf(context).height * 0.92,
              ),
              decoration: const BoxDecoration(
                color: TatuColors.bg,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(TatuMedidas.raioFolha),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    TatuMedidas.margem,
                    10,
                    TatuMedidas.margem,
                    TatuMedidas.entreItens,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const AlcaFolha(),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          const Expanded(
                            child: Text('NOVO CHAMADO', style: TatuTexto.secao),
                          ),
                          _Contagem(restante: _restante, total: c.segundos),
                        ],
                      ),
                      // Descrição longa ou muitas fotos: o meio rola e os
                      // botões ficam sempre à vista.
                      Flexible(
                        child: SingleChildScrollView(
                          child: _Pedido(chamado: c),
                        ),
                      ),
                      // RN-177/RN-178: só dele por 2 min; depois, para
                      // os outros por perto, como um pedido normal.
                      if (c.pediuDeNovo) ...[
                        const SizedBox(height: 6),
                        const Text(
                          'Só para você por 2 min. Depois vai para outros.',
                          textAlign: TextAlign.center,
                          style: TatuTexto.nota,
                        ),
                      ],
                      const SizedBox(height: TatuMedidas.entreItens),
                      FilledButton(
                        onPressed: _aceitar,
                        child: const Text('Aceitar chamado'),
                      ),
                      TextButton(
                        onPressed: _recusar,
                        style: TextButton.styleFrom(
                          foregroundColor: TatuColors.textSecondary,
                          textStyle: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: const Text('Recusar'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// P22 · RN-310: o que o profissional vê antes de aceitar. Nunca o
/// endereço exato (RN-28), o sobrenome nem o telefone do cliente.
class _Pedido extends StatelessWidget {
  const _Pedido({required this.chamado});

  final ChamadoNovo chamado;

  @override
  Widget build(BuildContext context) {
    final c = chamado;
    final km = c.distanciaKm.toStringAsFixed(1).replaceAll('.', ',');
    // Fase 3b: sem estimativa da plataforma ainda (0), não aparece.
    final estimativa = c.estimativaMax == 0
        ? ''
        : 'Estimativa R\$ ${c.estimativaMin} a R\$ ${c.estimativaMax}';
    final rodape = [
      if (!c.distancia) 'Endereço depois do valor',
      if (estimativa.isNotEmpty) estimativa,
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
        Row(
          children: [
            // RN-227: 40 px em cards.
            IconeProfissaoCirculo(c.profissao),
            const SizedBox(width: TatuMedidas.entreItens),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.profissao.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                      color: TatuColors.onlineTexto,
                    ),
                  ),
                  Text(c.titulo, style: TatuTexto.tituloFolha),
                ],
              ),
            ),
          ],
        ),
        // RN-178: o cliente pediu este profissional de novo.
        if (c.pediuDeNovoEm case final dia?) ...[
          const SizedBox(height: TatuMedidas.entreItens),
          Align(
            alignment: Alignment.centerLeft,
            child: EtiquetaCinza(
              icone: TablerIcons.refresh,
              texto:
                  'Pediu você de novo · atendeu '
                  '${c.feminino ? 'a' : 'o'} ${c.primeiroNome} em $dia',
              verde: true,
            ),
          ),
        ],
        // A descrição inteira, como a pessoa escreveu (ou o texto do áudio).
        if (c.descricao.isNotEmpty) ...[
          const SizedBox(height: TatuMedidas.entreItens + 4),
          Text(c.descricao, style: const TextStyle(fontSize: 16, height: 1.35)),
        ],
        // RN-139: fotos e arquivos; um toque abre em tela cheia.
        if (c.anexos.isNotEmpty) ...[
          const SizedBox(height: TatuMedidas.entreItens + 4),
          MiniaturasPedido(anexos: c.anexos),
        ],
        if (c.distancia) ...[
          // RN-93/RN-95: chamado à distância, sem visita.
          const SizedBox(height: TatuMedidas.entreItens),
          const Align(
            alignment: Alignment.centerLeft,
            child: EtiquetaCinza(
              icone: TablerIcons.world,
              texto: 'À distância',
            ),
          ),
        ],
        const SizedBox(height: TatuMedidas.entreItens + 6),
        const Divider(height: 1),
        IntrinsicHeight(
          child: Row(
            children: [
              if (c.distancia)
                const _Dado('Sem visita', 'tudo pelo chat')
              else ...[
                _Dado('${c.minutos} min', '$km km'),
                const _Separador(),
                _Dado(c.bairro, 'bairro'),
              ],
              const _Separador(),
              c.urgente
                  ? const _Dado('Urgente', 'hoje')
                  : const _Dado('Sem pressa', 'combinar'),
            ],
          ),
        ),
        const Divider(height: 1),
        const SizedBox(height: TatuMedidas.entreItens + 4),
        _Cliente(chamado: c),
        const SizedBox(height: TatuMedidas.entreSecoes),
        if (rodape.isNotEmpty)
          Text(rodape, textAlign: TextAlign.center, style: TatuTexto.nota),
      ],
    );
  }
}

/// RN-310: inicial, primeiro nome, nota e pedidos no Tatu.
class _Cliente extends StatelessWidget {
  const _Cliente({required this.chamado});

  final ChamadoNovo chamado;

  @override
  Widget build(BuildContext context) {
    final c = chamado;
    final nota = c.notaCliente.toStringAsFixed(1).replaceAll('.', ',');
    final pedidos = switch (c.pedidosCliente) {
      0 => 'Primeiro pedido no Tatu',
      1 => '1 pedido no Tatu',
      final n => '$n pedidos no Tatu',
    };
    return Row(
      children: [
        AvatarIniciais(nome: c.primeiroNome, foto: c.fotoCliente),
        const SizedBox(width: TatuMedidas.entreItens),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                c.primeiroNome,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                c.notaCliente > 0 ? '$nota ★ · $pedidos' : pedidos,
                style: TatuTexto.nota,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Separador extends StatelessWidget {
  const _Separador();

  @override
  Widget build(BuildContext context) =>
      const VerticalDivider(width: 1, indent: 12, endIndent: 12);
}

/// Anel com os segundos que faltam para aceitar.
class _Contagem extends StatelessWidget {
  const _Contagem({required this.restante, required this.total});

  final int restante;
  final int total;

  /// "25s" ou, com 1 minuto ou mais, "1:21".
  String get _texto => restante < 60
      ? '${restante}s'
      : '${restante ~/ 60}:${(restante % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Faltam $restante segundos para aceitar',
      child: SizedBox(
        width: 44,
        height: 44,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: CircularProgressIndicator(
                value: restante / total,
                strokeWidth: 3.5,
                strokeCap: StrokeCap.round,
                color: TatuColors.action,
                backgroundColor: TatuColors.trilho,
              ),
            ),
            ExcludeSemantics(
              child: Text(
                _texto,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Dado extends StatelessWidget {
  const _Dado(this.valor, this.rotulo);

  final String valor;
  final String rotulo;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              valor,
              maxLines: 1,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(rotulo, maxLines: 1, style: TatuTexto.nota),
          ),
        ],
      ),
    ),
  );
}
