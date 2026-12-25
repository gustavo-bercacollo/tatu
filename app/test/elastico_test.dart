import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/features/cliente/home_page.dart';
import 'package:tatu/features/entrada/boas_vindas_page.dart';
import 'package:tatu/shared/widgets/abas_deslizantes.dart';
import 'package:tatu/shared/widgets/borda_animada.dart';
import 'package:tatu/shared/widgets/cadastro_scaffold.dart';
import 'package:tatu/shared/widgets/elastico.dart';
import 'package:tatu/shared/widgets/estado_vazio.dart';
import 'package:tatu/shared/widgets/tela_interna.dart';
import 'package:tatu/shared/widgets/tela_permissao.dart';

/// #433: arrastar estica os elementos de leve, como na aba Mensagens, sem
/// mover a página, e eles voltam ao lugar.
void main() {
  BordaAnimada.girar = false;

  const passos = {
    'baixo': Offset(0, 20),
    'cima': Offset(0, -20),
    'direita': Offset(20, 0),
    'esquerda': Offset(-20, 0),
  };

  void tela(WidgetTester t) {
    t.view.physicalSize = const Size(1179, 3300);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
  }

  Future<TestGesture> arrastar(WidgetTester t, Offset de, Offset passo) async {
    final dedo = await t.startGesture(de);
    for (var i = 0; i < 10; i++) {
      await dedo.moveBy(passo);
      await t.pump(const Duration(milliseconds: 16));
    }
    await t.pump(const Duration(milliseconds: 100));
    return dedo;
  }

  for (final MapEntry(key: nome, value: passo) in passos.entries) {
    testWidgets('Home do cliente, para $nome: estica de leve e volta', (
      t,
    ) async {
      tela(t);
      await t.pumpWidget(
        MaterialApp(theme: tatuTheme(), home: const HomeClientePage()),
      );
      await t.pumpAndSettle();
      final alvo = find.text('Serviço');
      final antes = t.getRect(alvo);
      final dedo = await arrastar(t, Offset(196, antes.center.dy), passo);
      final durante = t.getRect(alvo);
      final (a, d) = passo.dx == 0
          ? (antes.height, durante.height)
          : (antes.width, durante.width);
      // Os elementos esticam; nunca mais que uma pontinha.
      expect(d / a, inExclusiveRange(1.002, 1.1));
      await dedo.up();
      await t.pumpAndSettle();
      expect((t.getRect(alvo).topLeft - antes.topLeft).distance, lessThan(.5));
      expect(t.getSize(alvo), antes.size);
    });
  }

  testWidgets('para baixo estica igual a uma lista do app no Android', (
    t,
  ) async {
    tela(t);
    Future<double> altura(Widget corpo) async {
      await t.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: tatuTheme(),
          home: Scaffold(body: corpo),
        ),
      );
      final dedo = await arrastar(
        t,
        const Offset(196, 400),
        const Offset(0, 20),
      );
      final h = t.getRect(find.text('Oi')).height;
      await dedo.up();
      await t.pumpAndSettle();
      return h;
    }

    final lista = await altura(ListView(children: const [Text('Oi')]));
    final nossa = await altura(const Elastico(child: Text('Oi')));
    expect(nossa, closeTo(lista, .05));
  });

  testWidgets('tocar funciona no primeiro toque', (t) async {
    var toques = 0;
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: Scaffold(
          body: Elastico(
            child: TextButton(
              onPressed: () => toques++,
              child: const Text('Oi'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Oi'));
    expect(toques, 1);
  });

  testWidgets('conteúdo maior que a tela rola', (t) async {
    tela(t);
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: const Scaffold(
          body: Elastico(
            child: Column(children: [SizedBox(height: 1500), Text('Fim')]),
          ),
        ),
      ),
    );
    expect(find.text('Fim').hitTestable(), findsNothing);
    await t.drag(find.byType(Elastico), const Offset(0, -1200));
    await t.pumpAndSettle();
    expect(find.text('Fim').hitTestable(), findsOneWidget);
  });

  // As peças das telas que cabem inteiras e ficavam paradas.
  final telas = <String, (Widget, String)>{
    'cadastro': (
      CadastroScaffold(
        titulo: 'Qual é o seu nome?',
        botao: 'Continuar',
        onBotao: () {},
        children: const [Text('Campo')],
      ),
      'Campo',
    ),
    'permissão': (
      TelaPermissao(
        icone: const Icon(Icons.camera),
        titulo: 'Câmera desativada',
        texto: 'Ative nos ajustes.',
        principal: 'Abrir ajustes',
        onPrincipal: () {},
      ),
      'Câmera desativada',
    ),
    'boas-vindas': (const BoasVindasPage(), 'tatu'),
    'tela vazia': (
      const TelaInterna(
        titulo: 'Endereços',
        corpo: EstadoVazio(
          icone: Icons.home,
          titulo: 'Nenhum endereço',
          texto: 'Ele aparece aqui.',
        ),
      ),
      'Nenhum endereço',
    ),
  };
  for (final MapEntry(key: nome, value: (pagina, texto)) in telas.entries) {
    testWidgets('$nome: estica de leve nos quatro lados e volta', (t) async {
      tela(t);
      await t.pumpWidget(MaterialApp(theme: tatuTheme(), home: pagina));
      await t.pumpAndSettle();
      final alvo = find.text(texto);
      final antes = t.getRect(alvo);
      for (final MapEntry(key: lado, value: passo) in passos.entries) {
        final dedo = await arrastar(t, antes.center, passo);
        final durante = t.getRect(alvo);
        final aumento = passo.dx == 0
            ? durante.height / antes.height
            : durante.width / antes.width;
        expect(aumento, inExclusiveRange(1.002, 1.1), reason: lado);
        await dedo.up();
        await t.pumpAndSettle();
        final fim = t.getRect(alvo);
        expect((fim.center - antes.center).distance, lessThan(.5));
        expect(fim.size, antes.size, reason: lado);
      }
    });
  }

  testWidgets('dentro das abas, deslizar de lado ainda troca de aba', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: Scaffold(
          body: AbasDeslizantes(
            opcoes: const ['Em andamento', 'Concluídos'],
            paginas: const [
              EstadoVazio(icone: Icons.home, titulo: 'Aba 1', texto: 'a'),
              EstadoVazio(icone: Icons.home, titulo: 'Aba 2', texto: 'b'),
            ],
          ),
        ),
      ),
    );
    await t.drag(find.text('Aba 1'), const Offset(-600, 0));
    await t.pumpAndSettle();
    expect(find.text('Aba 2').hitTestable(), findsOneWidget);
  });
}
