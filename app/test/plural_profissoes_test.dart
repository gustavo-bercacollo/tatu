import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/catalogo_servicos.dart';
import 'package:tatu/data/regiao.dart';
import 'package:tatu/shared/widgets/perto_de_voce.dart';

/// #404: o plural de cada profissão, na ordem do catálogo. Profissão nova
/// no catálogo entra aqui também.
const _certos = [
  'encanadores',
  'eletricistas',
  'pedreiros',
  'pintores',
  'montadores de móveis',
  'marceneiros',
  'gesseiros',
  'vidraceiros',
  'serralheiros',
  'chaveiros',
  'telhadistas',
  'impermeabilizadores',
  'instaladores de ar-condicionado',
  'instaladores de gás',
  'técnicos de eletrodomésticos',
  'instaladores de antenas e câmeras',
  'instaladores de painel solar',
  'faz-tudo',
  'engenheiros',
  'arquitetos',
  'designers de interiores',
  'diaristas',
  'passadeiras',
  'cozinheiras',
  'organizadores',
  'profissionais de limpeza de estofados',
  'jardineiros',
  'piscineiros',
  'lavadores de carros a domicílio',
  'profissionais de frete e mudança',
  'motoristas particulares',
  'instrutores de direção',
  'cabeleireiros',
  'barbeiros',
  'manicures e pedicures',
  'maquiadores',
  'designers de sobrancelhas',
  'esteticistas',
  'massoterapeutas',
  'personal trainers',
  'professores de yoga e pilates',
  'nutricionistas',
  'psicólogos',
  'fisioterapeutas',
  'babás',
  'cuidadores de idosos',
  'técnicos de enfermagem',
  'passeadores de cães',
  'profissionais de banho e tosa',
  'adestradores',
  'médicos veterinários',
  'professores particulares',
  'professores de idiomas',
  'professores de música',
  'professores de informática',
  'técnicos de informática',
  'técnicos de celular',
  'programadores',
  'designers gráficos',
  'social medias',
  'editores de vídeo',
  'fotógrafos',
  'tradutores',
  'redatores e revisores',
  'garçons e garçonetes',
  'churrasqueiros',
  'confeiteiros',
  'decoradores de festas',
  'DJs',
  'recreadores',
  'advogados',
  'contadores',
  'corretores de imóveis',
  'corretores de seguros',
  'consultores financeiros',
];

void main() {
  final todas = lerCatalogo(
    File('../docs/catalogo-de-servicos.md').readAsStringSync(),
  ).expand((s) => s.$2).map((p) => p.nome).toList();

  test('as 75 profissões têm o plural certo', () {
    expect([for (final p in todas) plural(p, 2)], _certos);
  });

  test('nome de serviço também muda no singular', () {
    expect(plural('Banho e tosa', 1), 'profissional de banho e tosa');
    expect(plural('Frete e mudança', 1), 'profissional de frete e mudança');
    expect(
      plural('Limpeza de estofados', 1),
      'profissional de limpeza de estofados',
    );
    expect(plural('Encanador', 1), 'encanador');
  });

  testWidgets('as frases da região usam o nome certo, em tela estreita', (
    t,
  ) async {
    addTearDown(regiao.restaurar);
    t.view.physicalSize = const Size(320, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Future<void> abrir(int ativos, int atendem) async {
      regiao
        ..ativosForcados = ativos
        ..atendemForcados = atendem;
      await t.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: tatuTheme(),
          home: const Scaffold(
            body: SingleChildScrollView(
              child: QuemAtende(servico: 'Banho e tosa'),
            ),
          ),
        ),
      );
      await t.pump();
      expect(t.takeException(), isNull);
    }

    await abrir(0, 12);
    expect(
      find.text('Nenhum profissional de banho e tosa ativo agora'),
      findsOneWidget,
    );
    expect(
      find.text('12 profissionais de banho e tosa atendem sua região.'),
      findsOneWidget,
    );
    await abrir(0, 0);
    expect(
      find.text('Ainda sem profissional de banho e tosa na sua região'),
      findsOneWidget,
    );
    await abrir(1, 5);
    expect(
      find.textContaining('1 profissional de banho e tosa ativo ·'),
      findsOneWidget,
    );
  });
}
