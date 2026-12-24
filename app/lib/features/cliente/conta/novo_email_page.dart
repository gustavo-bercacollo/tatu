import 'package:flutter/material.dart';

import '../../../data/conta.dart';
import '../../../data/login.dart';
import '../../../shared/formatadores.dart';
import '../../../shared/widgets/aviso_topo.dart';
import '../../../shared/widgets/cadastro_scaffold.dart';
import '../../../shared/widgets/tatu_field.dart';
import '../../entrada/codigo_page.dart';
import '../../../shared/campo_texto.dart';

/// Abre "Seu e-mail" e avisa quando a troca foi feita (Dados da conta do
/// cliente e do profissional).
Future<void> trocarEmail(BuildContext context) async {
  final novo = await Navigator.of(context)
      .push<String>(MaterialPageRoute(builder: (_) => const NovoEmailPage()));
  if (novo == null || !context.mounted) return;
  mostrarAvisoTopo(
    context,
    titulo: 'E-mail atualizado',
    texto: 'Use o novo e-mail para entrar.',
  );
}

/// Seu e-mail: troca o e-mail, confirma o código e devolve o e-mail novo
/// (ou null se desistir). A conta já volta com ele.
///
/// #337 (RN-373): o servidor manda um código para o e-mail atual e outro
/// para o novo. Só com os dois o e-mail muda: quem pegar o celular
/// desbloqueado não leva a conta.
class NovoEmailPage extends StatefulWidget {
  const NovoEmailPage({super.key});

  @override
  State<NovoEmailPage> createState() => _NovoEmailPageState();
}

class _NovoEmailPageState extends State<NovoEmailPage> {
  late final _controller = TextEditingController(text: conta.email ?? '');

  /// O e-mail da conta ao abrir a tela.
  final _atual = conta.email;

  /// Os códigos já pedidos, e de quem falta conferir. Voltar e tocar de novo
  /// em "Enviar código" continua de onde parou, sem gastar outro envio.
  String? _pedido;
  String? _falta;

  /// Nulo nos testes sem servidor: qualquer código de 6 números passa.
  LoginEmailSupabase? get _servidor {
    final l = login;
    return l is LoginEmailSupabase && l.ativo ? l : null;
  }

  String get _novo => _controller.text.trim();

  bool get _valido =>
      emailValido(_novo) && _novo.toLowerCase() != _atual?.toLowerCase();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _enviar() {
    if (!_valido) return;
    final novo = _novo;
    Future<void>? envio;
    final servidor = _servidor;
    if (servidor != null && _pedido != novo) {
      _pedido = novo;
      _falta = _atual ?? novo;
      envio = servidor.pedirTrocaDeEmail(novo);
      envio.then((_) {}, onError: (_) => _pedido = null);
    }
    _abrirCodigo(novo, servidor == null ? novo : _falta!, envio: envio);
  }

  void _abrirCodigo(
    String novo,
    String destino, {
    Future<void>? envio,
    BuildContext? noLugarDe,
  }) {
    final servidor = _servidor;
    var mudou = servidor == null;
    final rota = MaterialPageRoute<void>(
      builder: (_) => CodigoPage.email(
        destino: destino,
        envio: envio,
        conferir: servidor == null
            ? null
            : (codigo) async =>
                  mudou = await servidor.confirmarTrocaDeEmail(destino, codigo),
        // O do novo só existe depois que o atual foi conferido.
        mandarDeNovo: servidor == null
            ? null
            : () => _reenviar(servidor, novo, destino),
        onConfirmado: (ctx) {
          if (mudou) {
            conta.definirEmail(novo);
            Navigator.of(ctx)
              ..pop()
              ..pop(novo);
            return;
          }
          _falta = novo;
          _abrirCodigo(novo, novo, noLugarDe: ctx);
        },
      ),
    );
    if (noLugarDe != null) {
      Navigator.of(noLugarDe).pushReplacement(rota);
    } else {
      Navigator.of(context).push(rota);
    }
  }

  Future<void> _reenviar(
    LoginEmailSupabase servidor,
    String novo,
    String destino,
  ) async {
    if (_atual == null || destino != novo) {
      return servidor.pedirTrocaDeEmail(novo);
    }
    try {
      await servidor.reenviarCodigoDaTroca();
    } on ErroLogin catch (e) {
      // Venceu: "Enviar código" recomeça do e-mail atual.
      if (e.mensagem == mensagensDoServidor['troca_vencida']) _pedido = null;
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    return CadastroScaffold(
      titulo: 'Seu e-mail',
      subtitulo: 'Usamos para você entrar\ne receber seus recibos.',
      botao: 'Enviar código',
      onBotao: _valido ? _enviar : null,
      children: [
        TatuField(
          tipo: CampoTexto.email,
          label: 'E-mail',
          controller: _controller,
          autofocus: true,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _enviar(),
        ),
        const SizedBox(height: 6),
        CadastroNota(
          _atual == null
              ? 'Vamos enviar um código para confirmar.'
              : 'Por segurança, vamos enviar um código para o e-mail atual e, '
                    'depois, outro para o novo.',
        ),
      ],
    );
  }
}
