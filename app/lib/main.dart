import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_real.dart';
import 'data/conexao.dart';
import 'shared/widgets/aviso_mensagem.dart';
import 'shared/widgets/faixa_conexao.dart';
import 'data/configuracoes_servidor.dart';
import 'features/entrada/abrir_aviso.dart';
import 'data/aceites_servidor.dart';
import 'data/guardado/cofre.dart';
import 'data/guardado/guardados.dart';
import 'data/modo_app.dart';
import 'core/som/som.dart';
import 'core/theme/tatu_theme.dart';
import 'features/cliente/home_page.dart';
import 'data/catalogo_servicos.dart';
import 'data/conta.dart';
import 'data/documentos_legais.dart';
import 'data/duas_telas/lado_cliente.dart';
import 'data/duas_telas/ponte.dart';
import 'data/pedido_servidor.dart';
import 'data/profissional.dart';
import 'features/profissional/chamado/chat_profissional_page.dart';
import 'features/profissional/home/home_profissional_page.dart';
import 'data/icones_profissoes.dart';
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
  // Fase real: sem dados de exemplo nem simulações (app_real.dart).
  comecarSemExemplos();
  // MODO DE TESTE (docs/arquitetura.md, seção 9): ?tela=cliente numa janela e
  // ?tela=profissional na outra.
  final tela = Uri.base.queryParameters['tela'];
  final duasTelas = tela == 'cliente' || tela == 'profissional';
  if (duasTelas) ponte = criarPonte();
  Widget? inicio;
  if (!duasTelas) {
    // No último modo usado; sem modo salvo, "Como você quer usar o Tatu?".
    inicio = await telaDeEntrada(guardaModo);
    await profissional.carregarDica();
    await prepararOi();
    // A última conta aparece na hora; o servidor confere depois.
    // RN-355: o que a última conta tinha aparece na hora.
    await guardados.abrir(Cofre());
    // Fase 3b: pedido e aceite pelo servidor.
    final p = PonteServidor();
    ponte = p;
    ladoCliente.ligar(p);
    // Fase 4: o chat do profissional guarda o que chega com ele fechado.
    ligarLadoProfissional(p);
  } else if (ponte case final p?) {
    if (tela == 'cliente') {
      // Modo de teste: conta de exemplo, sem cadastro (some na fase 3).
      conta.restaurar();
      ladoCliente.ligar(p);
    } else {
      // Modo de teste: perfil de profissional aprovado para receber o
      // chamado da outra janela (some na fase 3, com o servidor).
      profissional.demo();
      ligarLadoProfissional(p);
      inicio = const HomeProfissionalPage();
    }
  }
  runApp(TatuApp(inicio: inicio));
  // Fase 1: só no app de verdade (o modo de duas telas segue de teste).
  // RN-151: a Home confere os Termos só depois disso (aceitesProntos).
  if (!duasTelas) {
    // #166: abriu sem internet: a faixa aparece logo, também sem conta.
    conexao.conferir().ignore();
    aceitesProntos = retomarSessao().catchError((Object _) {});
    // RN-247/RN-347: limites do chat vêm do servidor.
    carregarConfiguracoes().ignore();
  }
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
      // #87: o toque num aviso abre a tela dele (abrir_aviso.dart).
      navigatorKey: chaveNavegacao,
      theme: tatuTheme(),
      // RN-354: o app é em português do Brasil. Sem isso o Flutter pede a
      // correção ao corretor do celular em inglês e não marca nada.
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // Com conta neste aparelho, abre na Home (sem conta, inicio é a
      // tela de boas-vindas).
      home: inicio ?? const HomeClientePage(),
      // O 1º toque na tela libera os sons no navegador do celular.
      builder: (_, child) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerUp: (_) => destravarSons(),
        child: ComFaixaConexao(
          // #278: mensagem que chega com o app aberto em outra tela.
          child: ComAvisoMensagem(
            aoAbrir: (m) => abrirMensagem(m).ignore(),
            child: child ?? const SizedBox(),
          ),
        ),
      ),
    );
  }
}
