import 'package:flutter/material.dart';
import 'package:tatu_comum/servidor/login.dart';
import 'package:tatu_comum/tema/tatu_colors.dart';
import 'package:tatu_comum/tema/tatu_medidas.dart';
import 'package:tatu_comum/tema/tatu_texto.dart';

import '../dados/revisao.dart';
import '../medidas_painel.dart';
import 'comuns.dart';

/// P1: entrar com o código no e-mail. Só contas do time passam.
class EntrarPage extends StatefulWidget {
  const EntrarPage({super.key, required this.servidor, required this.entrou});
  final ServidorPainel servidor;
  final ValueChanged<QuemSou> entrou;

  @override
  State<EntrarPage> createState() => _EntrarPageState();
}

class _EntrarPageState extends State<EntrarPage> {
  final _email = TextEditingController();
  final _codigo = TextEditingController();
  bool _pediuCodigo = false;
  bool _ocupado = false;
  String? _erro;

  Future<void> _seguir() async {
    final email = _email.text.trim().toLowerCase();
    if (!email.contains('@')) {
      setState(() => _erro = 'Digite um e-mail válido.');
      return;
    }
    setState(() {
      _ocupado = true;
      _erro = null;
    });
    try {
      if (!_pediuCodigo) {
        await widget.servidor.enviarCodigo(email);
        setState(() => _pediuCodigo = true);
      } else {
        await widget.servidor.confirmar(email, _codigo.text.trim());
        final quem = await widget.servidor.quemSou();
        if (quem == null) {
          await widget.servidor.sair();
          setState(() {
            _erro = 'Esta conta não tem acesso ao painel.';
            _pediuCodigo = false;
            _codigo.clear();
          });
        } else {
          widget.entrou(quem);
        }
      }
    } on ErroLogin catch (e) {
      setState(() => _erro = e.mensagem);
    } catch (_) {
      setState(() => _erro = 'Não deu para entrar. Tente de novo.');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: TatuColors.surfaceGrouped,
    body: Center(
      child: Container(
        width: MedidasPainel.larguraEntrar,
        padding: const EdgeInsets.all(TatuMedidas.margemCadastro + 8),
        decoration: BoxDecoration(
          color: TatuColors.bg,
          borderRadius: BorderRadius.circular(TatuMedidas.raioOpcao),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const MarcaPainel(centro: true),
            const SizedBox(height: TatuMedidas.entreSecoes + 8),
            Text('E-mail', style: TatuTexto.legenda),
            const SizedBox(height: TatuMedidas.tituloSecao),
            TextField(
              controller: _email,
              enabled: !_pediuCodigo,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              onSubmitted: (_) => _seguir(),
            ),
            if (_pediuCodigo) ...[
              const SizedBox(height: TatuMedidas.entreItens),
              Text('Código', style: TatuTexto.legenda),
              const SizedBox(height: TatuMedidas.tituloSecao),
              TextField(
                key: const Key('codigo'),
                controller: _codigo,
                keyboardType: TextInputType.number,
                autocorrect: false,
                onSubmitted: (_) => _seguir(),
              ),
            ],
            const SizedBox(height: TatuMedidas.entreSecoes),
            FilledButton(
              onPressed: _ocupado ? null : _seguir,
              child: Text(_pediuCodigo ? 'Entrar' : 'Receber código'),
            ),
            const SizedBox(height: TatuMedidas.entreItens + 4),
            Text(
              'Só contas do time do Tatu entram aqui.\nCódigo no e-mail, como no app.',
              textAlign: TextAlign.center,
              style: TatuTexto.nota,
            ),
            if (_erro != null) ...[
              const SizedBox(height: TatuMedidas.entreItens),
              CaixaErro(_erro!),
            ],
          ],
        ),
      ),
    ),
  );
}
