import 'dart:async';

import 'package:flutter/material.dart';

import '../../../data/conexao.dart';
import '../../../data/conta.dart';
import '../../../data/login.dart';

/// Issue #167: antes de qualquer tela do "Chamar". Sem internet, avisa e
/// devolve falso: não abre o cadastro nem a busca, e a descrição continua
/// onde está. Se o app abriu com a conta guardada no aparelho (sem o CPF,
/// RN-355), espera o servidor dizer se o cadastro está completo.
Future<bool> conferirAntesDeChamar(BuildContext context) async {
  if (!login.ativo) return true;
  final barra = ScaffoldMessenger.of(context);
  void avisar(String texto) => barra
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto)));

  // Internet lenta: o toque nunca fica sem resposta.
  var conectando = false;
  final demora = Timer(const Duration(seconds: 1), () {
    conectando = true;
    avisar('Conectando…');
  });
  var sem = false;
  try {
    if (conta.logada && !conta.confirmada) {
      final p = await login.minhaPessoa();
      if (p != null && p.id == conta.pessoaId) conta.entrouPeloServidor(p);
    } else {
      await conexao.conferir();
      sem = conexao.semInternet;
    }
  } on ErroSemConexao {
    sem = true;
  } on ErroLogin catch (e) {
    demora.cancel();
    avisar(e.mensagem);
    return false;
  }
  demora.cancel();
  if (!context.mounted) return false;
  if (sem) {
    avisar('Sem internet. Chame de novo quando ela voltar.');
    return false;
  }
  // A sessão venceu: sem isto, pediria o CPF de quem já tem.
  if (conta.logada && !conta.confirmada) {
    avisar(mensagensDoServidor['sem_conta']!);
    return false;
  }
  if (conectando) barra.hideCurrentSnackBar();
  return true;
}
