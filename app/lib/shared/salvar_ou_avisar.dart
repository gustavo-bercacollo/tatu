import 'package:flutter/material.dart';

import '../data/login.dart';

/// Barra embaixo da tela com um erro (RN-344).
void avisarErro(BuildContext context, String texto) =>
    _mostrar(ScaffoldMessenger.of(context), texto);

void _mostrar(ScaffoldMessengerState barra, String texto) => barra
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(texto)));

/// Espera o servidor guardar (issue #170). Falhou: avisa na barra embaixo,
/// mesmo que a pessoa já tenha saído da tela, e devolve falso.
Future<bool> salvarOuAvisar(
  BuildContext context,
  Future<void> Function() salvar,
) async {
  final barra = ScaffoldMessenger.of(context);
  try {
    await salvar();
    return true;
  } on ErroSemConexao {
    _mostrar(barra, 'Sem internet. A mudança não foi salva.');
  } on ErroLogin catch (e) {
    _mostrar(barra, e.mensagem);
  }
  return false;
}
