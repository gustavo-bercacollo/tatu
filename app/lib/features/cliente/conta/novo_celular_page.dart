import 'package:flutter/material.dart';

import '../../../shared/widgets/cadastro_scaffold.dart';
import '../../../shared/widgets/campo_celular.dart';
import '../chamar/confirmar_celular_sheet.dart';

/// Novo celular: digita o número e salva. Devolve `true` se salvou.
///
/// #337 (RN-373): sem SMS (#88) não há código, então o número não aparece
/// como confirmado. Quando houver, a tela do código volta aqui.
class NovoCelularPage extends StatefulWidget {
  const NovoCelularPage({super.key});

  @override
  State<NovoCelularPage> createState() => _NovoCelularPageState();
}

class _NovoCelularPageState extends State<NovoCelularPage> {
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
    final salvou = await guardarCelular(context, _controller.text);
    if (!mounted) return;
    setState(() => _salvando = false);
    if (salvou) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return CadastroScaffold(
      titulo: 'Novo celular',
      subtitulo: 'Usamos para falar com você\nsobre os seus pedidos.',
      botao: 'Salvar',
      onBotao: _valido && !_salvando ? _salvar : null,
      children: [
        CampoCelular(
          controller: _controller,
          label: 'Novo celular',
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _salvar(),
        ),
      ],
    );
  }
}
