// Fase real (05/12/2026): o app abre sem dados de exemplo e sem simulações.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tatu/app_real.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/features/entrada/boas_vindas_page.dart';
import 'package:tatu/data/avaliacoes.dart';
import 'package:tatu/data/avisos_chegada.dart';
import 'package:tatu/data/canal_tatu.dart';
import 'package:tatu/data/conexao.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/ditado.dart';
import 'package:tatu/data/ditado_aparelho.dart';
import 'package:tatu/data/enderecos.dart';
import 'package:tatu/data/espera_cliente.dart';
import 'package:tatu/data/exemplos.dart';
import 'package:tatu/data/ganhos.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/modo_app.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/features/profissional/home/home_profissional_page.dart';
import 'package:tatu/data/pagamentos.dart';
import 'package:tatu/data/pedidos.dart';
import 'package:tatu/data/prazos.dart';
import 'package:tatu/data/regiao.dart';
import 'package:tatu/core/localizacao.dart';
import 'package:tatu/data/meus_retornos.dart';
import 'package:tatu/data/onde_estou.dart';
import 'package:tatu/data/seguranca.dart';
import 'package:tatu/features/cliente/chamar/procurando_page.dart';
import 'package:tatu/features/cliente/home_page.dart';

void main() {
  late Duration? aceitaEm;
  late int aceleracao;

  setUp(() {
    aceitaEm = ProcurandoPage.aceitaEm;
    aceleracao = Prazos.aceleracao;
    // Sem a memória do aparelho, o erro chega depois do teste e derruba outro.
    SharedPreferences.setMockInitialValues({});
    comecarSemExemplos();
    // O teste não pode depender da internet de quem roda (#166).
    Conexao.provar = () async => true;
  });

  tearDown(() {
    ondeEstou.restaurar();
    Conexao.provar = null;
    conexao.definir(false);
    // Os outros testes usam os exemplos.
    Exemplos.ligados = true;
    login = LoginEmailSupabase();
    ditado = DitadoMock();
    AvisosChegadaRepo.salvarNoAparelho = false;
    avisosChegada.restaurar();
    ProcurandoPage.aceitaEm = aceitaEm;
    Prazos.aceleracao = aceleracao;
    for (final r in [
      conta.restaurar,
      pedidos.restaurar,
      conversas.restaurar,
      avaliacoes.restaurar,
      pagamentos.restaurar,
      enderecos.restaurar,
      seguranca.restaurar,
      canalTatu.restaurar,
    ]) {
      r();
    }
  });

  test('nada inventado: conta, pedidos, conversas, dinheiro, região', () {
    expect(conta.logada, isFalse);
    expect(login.ativo, isTrue); // Fase 1: código de verdade
    expect(conta.nome, isEmpty);
    expect(conta.celular, isNull);
    expect(pedidos.andamentos, isEmpty);
    expect(pedidos.buscas, isEmpty);
    expect(pedidos.concluidos, isEmpty);
    expect(conversas.conversas, isEmpty);
    expect(avaliacoes.recebidas, isEmpty);
    expect(pagamentos.cartoes, isEmpty);
    expect(enderecos.atual, isNull);
    expect(enderecos.salvos, isEmpty);
    expect(seguranca.contatos, isEmpty);
    expect(meusRetornos.todos, isEmpty);
    expect(canalTatu.cliente.mensagens, isEmpty);
    expect(ganhos.servicos, isEmpty);
    expect(ganhos.proximoPix, isNull);
    // RN-137/RN-138: ditado do aparelho, sem a frase de exemplo.
    expect(ditado, isA<DitadoAparelho>());
    expect(ganhos.semana.total, 0);
    expect(regiao.totalAtivos, 0);
    expect(regiao.ativos('Encanador'), 0);
    expect(regiao.perto('Encanador'), isEmpty);
  });

  test('nada acontece sozinho e os prazos são de verdade', () {
    expect(ProcurandoPage.aceitaEm, isNull);
    expect(EsperaCliente.escolheEm, isNull);
    expect(PedidosRepo.demoSaida, isFalse);
    expect(PedidosRepo.demoCodigo, isFalse);
    expect(PedidosRepo.demoConclusao, isFalse);
    expect(Prazos.aceleracao, 1);
  });

  // Pedido do Gustavo (08/12/2026): reabre no último modo usado; o
  // profissional sempre offline; sem modo salvo, a escolha (uma vez).
  test('primeira tela: último modo usado ou a escolha', () async {
    final guarda = GuardaModoMemoria();
    expect(await telaDeEntrada(guarda), isA<BoasVindasPage>());
    await guarda.gravar(ModoApp.cliente);
    expect(await telaDeEntrada(guarda), isNull); // Home do cliente
    profissional.online = true;
    await guarda.gravar(ModoApp.profissional);
    expect(await telaDeEntrada(guarda), isA<HomeProfissionalPage>());
    // RN-10: abre como ficou (o online volta do servidor).
    expect(profissional.online, isTrue);
    profissional.online = false;
  });

  testWidgets('abrir cada Home guarda o modo', (t) async {
    final guarda = GuardaModoMemoria();
    guardaModo = guarda;
    addTearDown(() => guardaModo = GuardaModoMemoria());
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const BoasVindasPage()),
    );
    expect(guarda.modo, isNull);
    await t.tap(find.text('Quero trabalhar'));
    await t.pumpAndSettle();
    expect(guarda.modo, ModoApp.profissional);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const HomeClientePage()),
    );
    await t.pump();
    expect(guarda.modo, ModoApp.cliente);
  });

  testWidgets('Home sem endereço e sem contagem inventada', (t) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    // #407: a pessoa não deixou usar a localização.
    final estado = estadoLocalizacao;
    estadoLocalizacao = () async => EstadoLocalizacao.negada;
    addTearDown(() => estadoLocalizacao = estado);
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const HomeClientePage()),
    );
    await t.pump();
    await t.pump();
    expect(find.text('Escolha o endereço'), findsOneWidget);
    expect(find.textContaining('profissionais ativos'), findsNothing);
    expect(find.text('O que está acontecendo?'), findsOneWidget);
    // RN-150: sem conta não há aceite a atualizar.
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Concordo e continuar'), findsNothing);
    await t.tap(find.text('Encanador'));
    await t.pump();
    expect(find.textContaining('encanadores ativos'), findsNothing);
    expect(find.text('Luiza Souza'), findsNothing);
    // #407: sem saber onde a pessoa está, nunca "ninguém na sua região".
    expect(find.text('Onde você está?'), findsOneWidget);
    expect(find.text('Ainda sem encanador na sua região'), findsNothing);
    expect(find.text('Avisar quando chegar'), findsNothing);
    expect(find.text('Chamar encanador'), findsOneWidget);
  });
}
