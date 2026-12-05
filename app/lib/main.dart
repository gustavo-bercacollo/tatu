import 'package:flutter/material.dart';

import 'core/som/som.dart';
import 'core/som/som_mensagem.dart';
import 'core/theme/tatu_theme.dart';
import 'features/cliente/home_page.dart';
import 'data/catalogo_servicos.dart';
import 'data/conta.dart';
import 'data/conversas.dart';
import 'data/demo_plano_fixo.dart';
import 'data/documentos_legais.dart';
import 'data/duas_telas/lado_cliente.dart';
import 'data/duas_telas/ponte.dart';
import 'data/profissional.dart';
import 'features/profissional/chamado/chat_profissional_page.dart';
import 'features/profissional/home/home_profissional_page.dart';
import 'data/icones_profissoes.dart';
import 'data/pedidos.dart';
import 'data/profissoes_reguladas.dart';

Future<void> main() async {
  // Os assets só podem ser lidos depois que o Flutter inicia.
  WidgetsFlutterBinding.ensureInitialized();
  // RN-150/RN-151: Termos e Política vêm dos .md de docs/.
  documentosLegais.carregarTodos().ignore();
  // RN-156: lista de profissões reguladas de docs/.
  profissoesReguladas.carregar().ignore();
  catalogoServicos.carregar().ignore();
  // RN-227: o mapa de ícones das profissões (pequeno; antes da 1ª tela).
  await iconesProfissoes.carregar();
  // RN-200 a RN-205: planos fixos de demonstração (selo "Plano fixo").
  // O cliente abre sem nada em andamento: a visita da Júlia é amanhã.
  // Fora do teste de duas telas, que começa com a conversa limpa.
  if (!Uri.base.queryParameters.containsKey('tela')) {
    sementeDemoPlanoFixo(visitaHojeDoCliente: false);
  }
  // Sem pedido a caminho nem busca: a demonstração (aceite e
  // deslocamento) começa no primeiro chamado do cliente.
  pedidos.comecarSemAndamento();
  // Demo: a profissional sai e chega sozinha. Com "?ausente" no endereço,
  // ninguém digita o código e aparece "Você não estava no local".
  PedidosRepo.demoSaida = true;
  PedidosRepo.demoCodigo = !Uri.base.queryParameters.containsKey('ausente');
  // RN-251: a demo mostra "Antes de confirmar" na primeira confirmação.
  conta.viuAvisoDeslocamento = false;
  // RN-271: a demonstração começa sem conta.
  conta.semConta();
  // MODO DE TESTE (docs/modo-duas-telas.md): ?tela=cliente numa janela e
  // ?tela=profissional na outra.
  final tela = Uri.base.queryParameters['tela'];
  if (tela == 'cliente' || tela == 'profissional') ponte = criarPonte();
  Widget? inicio;
  if (ponte case final p?) {
    PedidosRepo.demoSaida = false;
    PedidosRepo.demoCodigo = false;
    if (tela == 'cliente') {
      // Sem cadastro neste teste.
      conta.entrar();
      // Sem conversas de exemplo: tudo o que aparecer veio das janelas.
      conversas.conversas = [];
      ladoCliente.ligar(p);
    } else {
      profissional.demo();
      // Mensagem do cliente fora da conversa: som (no app, fora do chat).
      p.recados.listen((r) {
        if (r['tipo'] != 'msg') return;
        if (conversaProfissionalNaTela?.call() ?? false) return;
        SomMensagem.tocar();
      });
      simularPagamentoGarantido = null;
      inicio = const HomeProfissionalPage();
    }
  }
  runApp(TatuApp(inicio: inicio));
}

class TatuApp extends StatelessWidget {
  const TatuApp({super.key, this.inicio});

  /// Nulo = Home do cliente.
  final Widget? inicio;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tatu',
      debugShowCheckedModeBanner: false,
      theme: tatuTheme(),
      // RN-271: abre direto na Home, sem conta e sem tela de login.
      home: inicio ?? const HomeClientePage(),
      // O 1º toque na tela libera os sons no navegador do celular.
      builder: (_, child) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerUp: (_) => destravarSons(),
        child: child,
      ),
    );
  }
}
