import 'package:flutter/material.dart';

import 'core/som/som.dart';
import 'core/theme/tatu_theme.dart';
import 'features/cliente/home_page.dart';
import 'data/catalogo_servicos.dart';
import 'data/conta.dart';
import 'data/demo_plano_fixo.dart';
import 'data/documentos_legais.dart';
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
  sementeDemoPlanoFixo(visitaHojeDoCliente: false);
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
  runApp(const TatuApp());
}

class TatuApp extends StatelessWidget {
  const TatuApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tatu',
      debugShowCheckedModeBanner: false,
      theme: tatuTheme(),
      // RN-271: abre direto na Home, sem conta e sem tela de login.
      home: const HomeClientePage(),
      // O 1º toque na tela libera os sons no navegador do celular.
      builder: (_, child) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerUp: (_) => destravarSons(),
        child: child,
      ),
    );
  }
}
