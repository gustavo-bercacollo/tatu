import 'package:flutter/material.dart';

import '../entrada/celular_page.dart';
import '../../shared/widgets/esqueleto.dart';
import '../../data/conta.dart';
import '../../data/meus_retornos.dart';
import '../../data/nao_lidas.dart';
import '../../shared/widgets/abas_cliente.dart';
import '../../data/regiao.dart';
import 'atividade/atividade_page.dart';
import 'mensagens/mensagens_page.dart';

/// Troca de aba do cliente. Início é a primeira tela da pilha (a Home);
/// as outras abas abrem por cima dela, sem animação.
void irParaAba(BuildContext context, AbaCliente aba) {
  final nav = Navigator.of(context);
  nav.popUntil((r) => r.isFirst);
  // RN-271: sem conta não há pedidos nem conversas: pede para entrar.
  if (!conta.logada &&
      (aba == AbaCliente.atividade || aba == AbaCliente.mensagens)) {
    nav.push(MaterialPageRoute(builder: (_) => const CelularPage.entrar()));
    return;
  }
  switch (aba) {
    case AbaCliente.inicio:
      // #249: voltou ao Início: quem está perto pode ter mudado.
      regiao.reler?.call();
      return;
    case AbaCliente.perfil:
    // Ganhos só existe no modo profissional.
    case AbaCliente.ganhos:
      return;
    case AbaCliente.atividade:
      nav.push(
        PageRouteBuilder(
          pageBuilder: (_, _, _) => const AtividadePage(),
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
      );
    case AbaCliente.mensagens:
      nav.push(
        PageRouteBuilder(
          pageBuilder: (_, _, _) => const MensagensPage(),
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
      );
  }
}

/// Barra de abas do cliente já com a navegação.
class AbasDoCliente extends StatelessWidget {
  const AbasDoCliente({super.key, required this.ativa});

  final AbaCliente ativa;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // RN-355 (4): guardado vencido esperando o servidor.
      const CarregandoDiscreto(),
      // A Home abre antes de a conta voltar do servidor: refaz a barra
      // quando a conta entra, senão o contador não aparece na Home (#214).
      ListenableBuilder(
        listenable: Listenable.merge([conta, meusRetornos]),
        builder: (context, _) => AbasCliente(
          ativa: ativa,
          atividadeEspera: conta.logada && meusRetornos.minhaVez(cliente: true),
          // RN-155: contador de não lidas na aba Mensagens.
          // RN-271: sem conta não há mensagens.
          lado: conta.logada ? LadoMensagens.cliente : null,
          // Início sempre volta para a Home (também do Perfil); as outras
          // abas não reabrem a si mesmas.
          onTrocar: (a) {
            if (a == ativa && a != AbaCliente.inicio) return;
            irParaAba(context, a);
          },
        ),
      ),
    ],
  );
}
