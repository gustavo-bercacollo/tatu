import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tatu/data/a_distancia.dart';
import 'package:tatu/data/arquivos_servidor.dart';
import 'package:tatu/data/conversas.dart';
import 'package:tatu/data/conversas_profissional.dart';
import 'package:tatu/data/conversas_servidor.dart';
import 'package:tatu/data/foto_perfil.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/pedido_servidor.dart';
import 'package:tatu/data/servico_profissional.dart';
import 'package:tatu/shared/widgets/avatar_iniciais.dart';

/// RN-05: cliente e profissional veem a foto (ou o avatar) um do outro
/// (`20261210000001_foto_do_outro.sql`). Storage falso.
class _Arquivos implements Arquivos {
  _Arquivos({this.falhar = false});

  final bool falhar;
  final pedidos = <String>[];

  @override
  Future<Uint8List> baixar(String bucket, String caminho) async {
    pedidos.add('$bucket/$caminho');
    if (falhar) throw Exception('sem permissão');
    return base64Decode(_png);
  }

  @override
  Future<void> enviar(
    String bucket,
    String caminho,
    Uint8List bytes, {
    required String tipo,
  }) async {}
}

const _avatar = 'assets/avatares/avatar-2.png';

/// PNG 1×1.
const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

Map<String, Object?> _conversa({Object? foto, bool souCliente = true}) => {
  'id': 'c1',
  'sou_cliente': souCliente,
  'cliente': 'Ana',
  'cliente_genero': 'mulher',
  'profissional': 'Luiza Souza',
  'profissional_genero': 'mulher',
  'foto': foto,
  'pedido': {
    'id': 'p1',
    'profissao': 'Encanador',
    'descricao': 'Vazamento',
    'modo': 'local',
    'bairro': 'Vila Mariana',
    'situacao': 'negociando',
  },
  'mensagens': const [],
  'nao_lidas': 0,
};

Widget _tela(Widget w) => MaterialApp(
  home: Scaffold(body: Center(child: w)),
);

bool _imagem(Widget w, Type tipo) => w is Image && w.image.runtimeType == tipo;

void main() {
  tearDown(() {
    arquivos = null;
    esquecerFotosDePerfil();
  });

  group('leitura do servidor', () {
    test('sem foto nem avatar = nulo (fica a inicial)', () {
      expect(FotoPerfil.de(null), isNull);
      expect(FotoPerfil.de({'caminho': null, 'avatar': null}), isNull);
    });

    test('avatar só se for um dos do app', () {
      expect(FotoPerfil.de({'avatar': 'assets/outra/coisa.png'}), isNull);
      expect(FotoPerfil.de({'avatar': _avatar})!.avatarPronto, _avatar);
      final f = FotoPerfil.de({'caminho': 'p1/a.jpg', 'avatar': 'x'})!;
      expect(f.caminho, 'p1/a.jpg');
      expect(f.avatarPronto, isNull);
    });

    test('"Encontramos…": a foto de quem aceitou', () {
      final p = profissionalDoServidor({
        'nome': 'Luiza Souza',
        'foto': {'caminho': 'l/1.jpg', 'avatar': null},
      });
      expect(p.foto, const FotoPerfil(caminho: 'l/1.jpg'));
      expect(profissionalDoServidor({'nome': 'Carlos'}).foto, isNull);
    });

    test('Novo chamado: a foto da cliente chega ao chamado', () {
      final r = chamadoDoServidor({
        'pedido': 'p1',
        'cliente': 'Ana',
        'profissao': 'Encanador',
        'cliente_foto': {'caminho': null, 'avatar': _avatar},
      });
      final c = ChamadoNovo.deRecado(r);
      expect(c.fotoCliente, const FotoPerfil(avatar: _avatar));
      expect(
        c.comEndereco(rua: 'R', complemento: '', cidade: '').fotoCliente,
        c.fotoCliente,
      );
      final sem = chamadoDoServidor({'pedido': 'p2', 'cliente': 'Bia'});
      expect(ChamadoNovo.deRecado(sem).fotoCliente, isNull);
    });

    test('Mensagens (cliente): a foto entra e acompanha a troca', () {
      final repo = ConversasRepo()..limpar();
      repo.doServidor([
        conversaDoServidor(_conversa(foto: {'caminho': 'l/1.jpg'}))!,
      ]);
      final c = repo.conversas.single;
      expect(c.foto, const FotoPerfil(caminho: 'l/1.jpg'));
      repo.doServidor([
        conversaDoServidor(_conversa(foto: {'avatar': _avatar}))!,
      ]);
      expect(c.foto, const FotoPerfil(avatar: _avatar));
      repo.doServidor([conversaDoServidor(_conversa())!]);
      expect(c.foto, isNull);
    });

    test('Mensagens (profissional): a foto da cliente', () {
      final repo = ConversasProfissionalRepo()..limpar();
      repo.doServidor([
        conversaDoServidor(
          _conversa(souCliente: false, foto: {'caminho': 'a/1.jpg'}),
        )!,
      ]);
      expect(repo.conversas.single.foto, const FotoPerfil(caminho: 'a/1.jpg'));
    });

    test('conversa nova com quem aceitou leva a foto', () {
      final repo = ConversasRepo()..limpar();
      final c = repo.comecar(
        nome: 'Luiza Souza',
        profissao: 'Encanadora',
        feminino: true,
        servico: 'Encanador',
        rua: 'Rua A',
        foto: const FotoPerfil(avatar: _avatar),
      );
      expect(c.foto, const FotoPerfil(avatar: _avatar));
    });
  });

  group('AvatarIniciais', () {
    testWidgets('sem foto: as iniciais', (t) async {
      await t.pumpWidget(_tela(const AvatarIniciais(nome: 'Ana Martins')));
      expect(find.text('AM'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('avatar pronto: a imagem do app', (t) async {
      await t.pumpWidget(
        _tela(
          const AvatarIniciais(
            nome: 'Ana Martins',
            foto: FotoPerfil(avatar: _avatar),
          ),
        ),
      );
      expect(find.text('AM'), findsNothing);
      expect(
        find.byWidgetPredicate((w) => _imagem(w, AssetImage)),
        findsOneWidget,
      );
    });

    testWidgets('foto: baixa do bucket perfil uma vez só', (t) async {
      final a = _Arquivos();
      arquivos = a;
      const foto = FotoPerfil(caminho: 'l/1.jpg');
      await t.pumpWidget(
        _tela(
          const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AvatarIniciais(nome: 'Luiza Souza', foto: foto),
              AvatarIniciais(nome: 'Luiza Souza', foto: foto, tamanho: 52),
            ],
          ),
        ),
      );
      await t.pump();
      expect(
        find.byWidgetPredicate((w) => _imagem(w, MemoryImage)),
        findsNWidgets(2),
      );
      expect(a.pedidos, ['perfil/l/1.jpg']);
    });

    testWidgets('sem permissão ou sem internet: avatar ou iniciais', (t) async {
      arquivos = _Arquivos(falhar: true);
      await t.pumpWidget(
        _tela(
          const AvatarIniciais(
            nome: 'Luiza Souza',
            foto: FotoPerfil(caminho: 'l/1.jpg'),
          ),
        ),
      );
      await t.pump();
      expect(find.text('LS'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    });
  });

  group('Home (RN-272, RN-273, RN-316, RN-317)', () {
    test('à distância: a foto de quem está online', () {
      final p = ProfissionalOnline.doServidor({
        'nome': 'Camila',
        'iniciais': 'CM',
        'foto': {'avatar': _avatar},
      });
      expect(p.foto, const FotoPerfil(avatar: _avatar));
      expect(ProfissionalOnline.doServidor({'nome': 'Diego'}).foto, isNull);
    });

    test('sem conta: a foto do perfil baixa como anônimo', () async {
      final pedidos = <http.Request>[];
      final real = LoginEmailSupabase(
        cliente: MockClient((r) async {
          pedidos.add(r);
          return http.Response.bytes(base64Decode(_png), 200);
        }),
        guarda: GuardaMemoria(),
        ativo: true,
      );
      expect(await real.baixarArquivo('perfil', 'l/1.jpg'), isNotEmpty);
      expect(pedidos.single.headers.containsKey('Authorization'), isFalse);
      expect(pedidos.single.headers['apikey'], isNotNull);
      // Os outros arquivos continuam só com conta.
      await expectLater(
        real.baixarArquivo('chat', 'p1/a.jpg'),
        throwsA(isA<ErroLogin>()),
      );
      expect(pedidos, hasLength(1));
    });
  });
}
