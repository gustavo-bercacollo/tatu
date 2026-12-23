import 'package:flutter/material.dart';

import '../../../shared/salvar_ou_avisar.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/conta.dart';
import '../../../data/login.dart';
import '../../../shared/widgets/campo_celular.dart';
import '../../../shared/widgets/folha.dart';

/// Folha "Qual é o seu celular?" (quem se cadastrou pelo e-mail): guarda o
/// número, sem código enquanto não houver SMS (#88, RN-373). Devolve `true`
/// se guardou.
Future<bool?> confirmarCelular(BuildContext context) =>
    mostrarFolha<bool>(context, builder: (_) => const _FolhaCelular());

/// Guarda na conta o celular (#266). Falso = não foi salvo, e a
/// pessoa já viu o aviso.
Future<bool> guardarCelular(BuildContext context, String numero) async {
  if (login.ativo) {
    final salvou = await salvarOuAvisar(
      context,
      () => login.chamarFuncao('salvar_meu_celular', {'p_celular': numero}),
    );
    if (!salvou) return false;
  }
  conta.definirCelular(numero);
  return true;
}

class _FolhaCelular extends StatefulWidget {
  const _FolhaCelular();

  @override
  State<_FolhaCelular> createState() => _FolhaCelularState();
}

class _FolhaCelularState extends State<_FolhaCelular> {
  final _controller = TextEditingController();
  bool _salvando = false;

  bool get _valido => CampoCelular.completo(_controller.text);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (!_valido || _salvando) return;
    setState(() => _salvando = true);
    // Fica na conta: senão a folha volta toda vez que o app reabre.
    final salvou = await guardarCelular(context, _controller.text);
    if (!mounted) return;
    setState(() => _salvando = false);
    if (salvou) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Padding(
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
                'Qual é o seu celular?',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'O profissional pode precisar falar com você.\nSó pedimos uma vez.',
                style: TatuTexto.corpo,
              ),
              const SizedBox(height: TatuMedidas.entreSecoes),
              CampoCelular(
                controller: _controller,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _salvar(),
              ),
              const SizedBox(height: TatuMedidas.entreSecoes),
              FilledButton(
                onPressed: _valido && !_salvando ? _salvar : null,
                child: const Text('Salvar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
