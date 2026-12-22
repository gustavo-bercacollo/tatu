import 'package:flutter/material.dart';

import '../../shared/widgets/esqueleto.dart';
import '../../data/meus_retornos.dart';
import '../../data/nao_lidas.dart';
import '../../shared/widgets/abas_cliente.dart';
import 'home/espera_cliente_painel.dart';
import 'atividade/atividade_profissional_page.dart';
import 'atividade/ganhos_page.dart';
import 'mensagens/mensagens_profissional_page.dart';

/// Troca de aba do profissional. Início é a primeira tela da pilha (a
/// Home); as outras abrem por cima dela, sem animação.
void irParaAbaProfissional(BuildContext context, AbaCliente aba) {
  final nav = Navigator.of(context);
  nav.popUntil((r) => r.isFirst);
  final Widget? tela = switch (aba) {
    AbaCliente.inicio => null,
    AbaCliente.atividade => const AtividadeProfissionalPage(),
    AbaCliente.ganhos => const GanhosPage(comoAba: true),
    AbaCliente.mensagens => const MensagensProfissionalPage(),
    AbaCliente.perfil => null,
  };
  if (tela == null) return;
  nav.push(
    PageRouteBuilder(
      // RN-303: na espera do cliente, faixa preta que volta ao Início.
      pageBuilder: (_, _, _) => ComFaixaEspera(
        onTap: () => nav.popUntil((r) => r.isFirst),
        child: tela,
      ),
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
    ),
  );
}

/// Barra de abas do profissional: Início · Atividade · Ganhos · Mensagens.
/// O Perfil abre pela foto no canto da Home.
class AbasDoProfissional extends StatelessWidget {
  const AbasDoProfissional({super.key, required this.ativa});

  final AbaCliente ativa;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // RN-355 (4): guardado vencido esperando o servidor.
      const CarregandoDiscreto(),
      ListenableBuilder(
        listenable: meusRetornos,
        builder: (context, _) => AbasCliente(
          ativa: ativa,
          atividadeEspera: meusRetornos.minhaVez(cliente: false),
          // RN-155: contador de não lidas na aba Mensagens.
          lado: LadoMensagens.profissional,
          comGanhos: true,
          onTrocar: (a) {
            if (a == ativa) return;
            irParaAbaProfissional(context, a);
          },
        ),
      ),
    ],
  );
}
