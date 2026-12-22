import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conversas_profissional.dart';
import 'package:tatu/data/foto_perfil.dart';
import 'package:tatu/data/perfil.dart' show avataresProntos;
import 'package:tatu/data/retorno.dart';
import 'package:tatu/data/servico_profissional.dart';
import 'package:tatu/shared/widgets/avatar_iniciais.dart';
import 'package:tatu/shared/widgets/retorno.dart';

/// RN-187/RN-207/RN-215: card do retorno na Atividade do profissional.
PedidoRetorno _ana({
  String? motivo = 'Ficou mal feito',
  bool urgente = false,
}) => PedidoRetorno(
  servico: '#TT-1',
  servicoNome: 'Eletricista',
  descricaoServico: 'Trocar interruptor',
  diaServico: '18 dez',
  profissional: 'Koko',
  profissionalFeminino: false,
  cliente: 'Ana Souza',
  clienteFeminina: true,
  valorServico: 60,
  descricao: 'A tomada ficou solta',
  fotos: const [],
  pedidoEm: DateTime(2026, 12, 19, 10),
  retido: false,
  motivo: motivo,
  urgente: urgente,
);

Future<void> _mostrar(WidgetTester t, PedidoRetorno r) => t.pumpWidget(
  MaterialApp(
    theme: tatuTheme(),
    home: Scaffold(
      body: CartaoRetornoAtividade(retorno: r, onTap: () {}),
    ),
  ),
);

void main() {
  testWidgets('agendado: quando, o que deu errado e o código sem o número', (
    t,
  ) async {
    final r = _ana()..marcadoPara = DateTime(2026, 12, 20, 11);
    await _mostrar(t, r);
    expect(find.text('Ana Souza'), findsOneWidget);
    expect(find.text('Trocar interruptor'), findsOneWidget);
    expect(find.text('Agendado'), findsOneWidget);
    expect(find.text(quandoRetorno(r.marcadoPara!)), findsOneWidget);
    expect(
      find.text('Ficou mal feito · "A tomada ficou solta"'),
      findsOneWidget,
    );
    expect(find.text('Peça o código à Ana na porta'), findsOneWidget);
    // RN-39: quem passa o código é o cliente.
    expect(find.textContaining(r.codigo), findsNothing);
    expect(find.text('Retorno · sem custo'), findsOneWidget);
    expect(find.text('do serviço de 18 dez'), findsOneWidget);
  });

  testWidgets('sem horário: prazo para marcar; urgente em destaque', (t) async {
    await _mostrar(t, _ana(motivo: null));
    expect(find.text('A marcar'), findsOneWidget);
    expect(find.textContaining('Marcar até '), findsOneWidget);
    expect(find.text('"A tomada ficou solta"'), findsOneWidget);
    await _mostrar(t, _ana(urgente: true));
    expect(find.text('Urgente'), findsOneWidget);
  });

  testWidgets('mostra a foto do cliente da conversa com ele', (t) async {
    addTearDown(conversasProfissional.restaurar);
    final foto = FotoPerfil(avatar: avataresProntos.first);
    conversasProfissional.comecarAoVivo(
      ChamadoNovo(cliente: 'Ana Souza', fotoCliente: foto),
    );
    await _mostrar(t, _ana()..marcadoPara = DateTime(2026, 12, 20, 11));
    final avatar = t.widget<AvatarIniciais>(find.byType(AvatarIniciais));
    expect(avatar.foto, foto);
  });
}
