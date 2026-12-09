import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/ajuda.dart';
import '../../../data/conta.dart';
import '../../../data/profissional.dart';
import '../../../data/suporte.dart';
import '../../../shared/widgets/back_circle_button.dart';
import '../../../shared/widgets/chat.dart';
import '../../../shared/widgets/tatu_chip.dart';
import 'ajuda_page.dart';

/// Chat com o suporte do Tatu. Com [pedido], mostra o pedido no topo.
///
/// RN-331: começa com o assistente virtual, que se apresenta como tal;
/// "Falar com uma pessoa" fica sempre no topo enquanto é ele. RN-333: cada
/// resposta do assistente termina com "Resolveu? Sim · Não"; "Não" passa o
/// caso a uma pessoa do Tatu. As respostas são simuladas
/// (`data/suporte.dart`).
class ChatSuportePage extends StatefulWidget {
  const ChatSuportePage({
    super.key,
    this.pedido,
    this.conteudo = conteudoCliente,
  });

  final PedidoRecente? pedido;
  final ConteudoAjuda conteudo;

  @override
  State<ChatSuportePage> createState() => _ChatSuportePageState();
}

class _Mensagem {
  const _Mensagem(this.texto, {this.minha = false, this.nota = false});

  final String texto;
  final bool minha;

  /// Nota cinza no meio da conversa (ex.: "Rafael entrou na conversa").
  final bool nota;
}

class _ChatSuportePageState extends State<ChatSuportePage> {
  final _campo = TextEditingController();
  final _rolagem = ScrollController();
  Timer? _resposta;
  late final List<_Mensagem> _mensagens = [
    _Mensagem(
      'Oi${_nome.isEmpty ? '' : ', $_nome'}! Sou o assistente virtual '
      'do Tatu.',
    ),
    _Mensagem(
      widget.pedido == null
          ? 'Como posso ajudar?'
          : widget.pedido!.saudacao ??
                'Vi seu pedido com a ${widget.pedido!.profissional}. '
                    'Como ajudo?',
    ),
  ];

  /// Uma pessoa do Tatu assumiu o caso.
  bool _comPessoa = false;

  /// "Resolveu? Sim · Não" depois da última resposta do assistente.
  bool _perguntarResolveu = false;

  String get _nome =>
      widget.conteudo.profissional ? profissional.primeiroNome : conta.nome;

  @override
  void dispose() {
    _resposta?.cancel();
    _campo.dispose();
    _rolagem.dispose();
    super.dispose();
  }

  /// Mensagem nova fica à vista (embaixo).
  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_rolagem.hasClients) {
        _rolagem.jumpTo(_rolagem.position.maxScrollExtent);
      }
    });
  }

  void _depois(VoidCallback f) {
    _resposta?.cancel();
    _resposta = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(f);
    });
  }

  void _enviar() {
    final texto = _campo.text.trim();
    if (texto.isEmpty) return;
    setState(() {
      _mensagens.add(_Mensagem(texto, minha: true));
      _perguntarResolveu = false;
    });
    _campo.clear();
    if (_comPessoa) return; // a pessoa responde no tempo dela
    _depois(() {
      _mensagens.add(_Mensagem(suporte.responder(texto, widget.conteudo)));
      _perguntarResolveu = true;
    });
  }

  /// RN-331/RN-333: "Falar com uma pessoa" ou "Resolveu?" → Não.
  void _chamarPessoa() {
    if (_comPessoa) return;
    setState(() {
      _comPessoa = true;
      _perguntarResolveu = false;
      _mensagens.add(
        _Mensagem(
          'Chamamos uma pessoa do Tatu. Ela já recebe esta conversa.',
          nota: true,
        ),
      );
    });
    _depois(() {
      _mensagens
        ..add(_Mensagem('${suporte.pessoa} entrou na conversa.', nota: true))
        ..add(_Mensagem(suporte.entrada(_nome)))
        ..add(_Mensagem(widget.conteudo.respostaSuporte));
    });
  }

  void _resolveu(bool sim) {
    if (!sim) {
      setState(() => _mensagens.add(const _Mensagem('Não', minha: true)));
      _chamarPessoa();
      return;
    }
    setState(() {
      _perguntarResolveu = false;
      _mensagens
        ..add(const _Mensagem('Sim', minha: true))
        ..add(
          const _Mensagem(
            'Que bom! Conversa encerrada. Precisando, é só escrever.',
            nota: true,
          ),
        );
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.pedido;
    return TelaChat(
      controle: _rolagem,
      topo: _Topo(
        pessoa: _comPessoa ? suporte.pessoa : null,
        onPessoa: _chamarPessoa,
      ),
      mensagens: [
        if (p != null) ...[
          CartaoPedidoChat(
            rotulo: p.rotulo,
            servico: p.servico,
            descricao: p.descricao,
            lado: p.quando,
          ),
          const SizedBox(height: TatuMedidas.entreSecoes),
        ],
        const NotaChat('Você está falando com o assistente virtual do Tatu.'),
        const SizedBox(height: TatuMedidas.entreItens + 4),
        for (final (i, m) in _mensagens.indexed)
          Padding(
            padding: EdgeInsets.only(
              top: m.nota || (i > 0 && _mensagens[i - 1].nota)
                  ? TatuMedidas.entreItens + 4
                  : espacoAntesDoBalao(
                      anteriorMinha: i == 0 ? null : _mensagens[i - 1].minha,
                      minha: m.minha,
                    ),
            ),
            child: m.nota
                ? NotaChat(m.texto)
                // Com o suporte, contato pode (ex.: e-mail para o recibo).
                : BalaoChat(
                    texto: m.texto,
                    minha: m.minha,
                    ocultarContato: false,
                  ),
          ),
        if (_perguntarResolveu) ...[
          const SizedBox(height: TatuMedidas.entreItens + 4),
          _Resolveu(onResposta: _resolveu),
        ],
      ],
      rodape: BarraMensagem(
        bloquearContato: false,
        controller: _campo,
        onEnviar: _enviar,
        onCamera: () => ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('Enviar foto: em breve')),
          ),
      ),
    );
  }
}

/// RN-333: "Resolveu? Sim · Não" no fim de cada resposta do assistente.
class _Resolveu extends StatelessWidget {
  const _Resolveu({required this.onResposta});

  final ValueChanged<bool> onResposta;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('Resolveu?', style: TatuTexto.nota),
        const SizedBox(width: TatuMedidas.entreItens),
        TatuChip(label: 'Sim', pequeno: true, onTap: () => onResposta(true)),
        const SizedBox(width: 8),
        TatuChip(label: 'Não', pequeno: true, onTap: () => onResposta(false)),
      ],
    );
  }
}

class _Topo extends StatelessWidget {
  const _Topo({required this.pessoa, required this.onPessoa});

  /// Nome de quem do Tatu assumiu (nulo = assistente virtual).
  final String? pessoa;
  final VoidCallback onPessoa;

  @override
  Widget build(BuildContext context) {
    final p = pessoa;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const BackCircleButton(),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const IconeSuporte(tamanho: 32),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Suporte Tatu',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          p == null
                              ? 'Assistente virtual'
                              : '$p · pessoa do Tatu',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: p == null
                                ? TatuColors.textSecondary
                                : TatuColors.online,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 36), // equilibra o botão de voltar
          ],
        ),
        // RN-331: sempre à vista enquanto quem responde é o assistente.
        if (p == null) ...[
          const SizedBox(height: TatuMedidas.entreItens),
          TatuChip(
            label: 'Falar com uma pessoa',
            iconeFixo: TablerIcons.user,
            pequeno: true,
            onTap: onPessoa,
          ),
        ],
      ],
    );
  }
}
