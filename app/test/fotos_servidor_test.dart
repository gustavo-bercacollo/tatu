import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/anexos.dart';
import 'package:tatu/data/arquivos_servidor.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/duas_telas/ponte.dart';
import 'package:tatu/data/enderecos.dart';
import 'package:tatu/data/fotos_servidor.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/pedido_servidor.dart';
import 'package:tatu/data/perfil.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/data/servico_profissional.dart';

/// Fase 5: fotos no Storage (RN-05, RN-06, RN-139, RN-310). Servidor e
/// Storage falsos.
class _Servidor implements Login {
  final chamadas = <(String, Map<String, Object?>)>[];
  final respostas = <String, Object?>{};

  @override
  bool get ativo => true;

  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async {
    chamadas.add((nome, dados));
    final r = respostas[nome];
    if (r is String && r.startsWith('!')) {
      throw ErroLogin(mensagensDoServidor[r.substring(1)] ?? r);
    }
    return r;
  }

  List<String> get nomes => [for (final (n, _) in chamadas) n];

  Map<String, Object?> dadosDe(String nome) =>
      chamadas.lastWhere((c) => c.$1 == nome).$2;

  @override
  Future<Object?> chamarPublica(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async => null;

  @override
  Future<void> confirmar(String destino, String codigo) async {}

  @override
  Future<void> enviarCodigo(String destino) async {}

  @override
  Future<PessoaServidor?> minhaPessoa() async => null;

  @override
  Future<bool> retomar() async => false;

  @override
  Future<void> sair() async {}
}

class _Storage implements Arquivos {
  final enviados = <String, Uint8List>{};
  final tipos = <String, String>{};
  bool falhar = false;

  @override
  Future<void> enviar(
    String bucket,
    String caminho,
    Uint8List bytes, {
    required String tipo,
  }) async {
    if (falhar) throw const ErroLogin('Sem conexão. Tente de novo.');
    enviados['$bucket/$caminho'] = bytes;
    tipos['$bucket/$caminho'] = tipo;
  }

  @override
  Future<Uint8List> baixar(String bucket, String caminho) async {
    final b = enviados['$bucket/$caminho'];
    if (b == null) throw const ErroLogin('Não deu para carregar a foto.');
    return b;
  }
}

final _jpg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 1, 2, 3]);
final _png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0, 0, 0, 0]);

Future<void> _passar([int ms = 60]) =>
    Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  late Login original;
  late _Servidor servidor;
  late _Storage storage;

  setUp(() {
    original = login;
    servidor = _Servidor();
    storage = _Storage();
    login = servidor;
    arquivos = storage;
    conta.limpar();
    conta.entrouPeloServidor(const PessoaServidor(id: 'eu'));
    PonteServidor.intervaloCliente = const Duration(milliseconds: 10);
    PonteServidor.intervaloProfissional = const Duration(milliseconds: 10);
  });

  tearDown(() {
    login = original;
    arquivos = null;
    conta.restaurar();
    perfil.restaurar();
    profissional.restaurar();
  });

  test('tipo da imagem pelos primeiros bytes', () {
    expect(tipoDaImagem(_jpg), 'image/jpeg');
    expect(tipoDaImagem(_png), 'image/png');
    expect(nomeNovo(_png), endsWith('.png'));
    expect(nomeNovo(_jpg), isNot(nomeNovo(_jpg)));
  });

  group('fotos do pedido (RN-139, RN-310)', () {
    late PonteServidor p;
    late List<Recado> recebidos;

    setUp(() {
      enderecos.usar(
        const Endereco(
          id: 'casa',
          nome: 'Casa',
          tipo: TipoEndereco.casa,
          rua: 'Rua A, 10',
          bairro: 'Centro',
          lat: -23.5,
          lng: -46.6,
        ),
      );
      p = PonteServidor();
      recebidos = [];
      p.recados.listen(recebidos.add);
    });

    tearDown(() {
      p.fechar();
      profissional.online = false;
      enderecos.restaurar();
    });

    test('cliente: as fotos vão para a pasta do pedido', () async {
      servidor.respostas['criar_pedido'] = 'ped1';
      servidor.respostas['acompanhar_pedido'] = {'situacao': 'buscando'};
      p.enviar({
        'tipo': 'chamado',
        'id': 'r1',
        'servico': 'Encanador',
        'descricao': 'Pia vazando',
        'anexos': [
          AnexoPedido('pia.jpg', imagem: _jpg).paraRecado(),
          const AnexoPedido('orcamento.pdf').paraRecado(),
        ],
      });
      await _passar();
      expect(storage.enviados.keys.single, startsWith('pedidos/ped1/0-'));
      final d = servidor.dadosDe('anexar_ao_pedido');
      expect(d['p_pedido'], 'ped1');
      final lista = d['p_anexos']! as List;
      expect(lista, hasLength(1));
      expect((lista.single as Map)['nome'], 'pia.jpg');
      expect(
        'pedidos/${(lista.single as Map)['caminho']}',
        storage.enviados.keys.single,
      );
    });

    test('cliente sem fotos: avisa que não há nenhuma', () async {
      servidor.respostas['criar_pedido'] = 'ped1';
      p.enviar({
        'tipo': 'chamado',
        'id': 'r1',
        'servico': 'Encanador',
        'descricao': 'Pia vazando',
      });
      await _passar();
      expect(servidor.dadosDe('anexar_ao_pedido')['p_anexos'], isEmpty);
    });

    const item = {
      'pedido': 'ped1',
      'profissao': 'Encanador',
      'descricao': 'Pia vazando',
      'modo': 'local',
      'bairro': 'Centro',
      'distancia_km': 1.0,
      'cliente': 'Ana',
    };

    test('profissional: o chamado chega com as fotos', () async {
      storage.enviados['pedidos/ped1/0-a.jpg'] = _jpg;
      servidor.respostas['meus_chamados'] = [item];
      servidor.respostas['anexos_do_pedido'] = {
        'pronto': true,
        'anexos': [
          {'nome': 'pia.jpg', 'caminho': 'ped1/0-a.jpg'},
          {'nome': 'sumiu.jpg', 'caminho': 'ped1/1-b.jpg'},
        ],
      };
      profissional.online = true;
      profissional.notifyListeners();
      await _passar();
      final r = recebidos.firstWhere((r) => r['tipo'] == 'chamado');
      final c = ChamadoNovo.deRecado(r);
      expect(c.anexos, hasLength(1));
      expect(c.anexos.single.nome, 'pia.jpg');
      expect(c.anexos.single.imagem, _jpg);
      // Baixou uma vez só.
      expect(
        servidor.nomes.where((n) => n == 'anexos_do_pedido'),
        hasLength(1),
      );
    });

    test('profissional: espera o cliente terminar de enviar', () async {
      servidor.respostas['meus_chamados'] = [item];
      servidor.respostas['anexos_do_pedido'] = {'pronto': false, 'anexos': []};
      profissional.online = true;
      profissional.notifyListeners();
      await _passar();
      expect(recebidos.where((r) => r['tipo'] == 'chamado'), isEmpty);
      servidor.respostas['anexos_do_pedido'] = {'pronto': true, 'anexos': []};
      await _passar();
      expect(recebidos.where((r) => r['tipo'] == 'chamado'), isNotEmpty);
    });

    test('profissional: erro nas fotos não segura o chamado', () async {
      servidor.respostas['meus_chamados'] = [item];
      servidor.respostas['anexos_do_pedido'] = '!pedido_nao_encontrado';
      profissional.online = true;
      profissional.notifyListeners();
      await _passar();
      final r = recebidos.firstWhere((r) => r['tipo'] == 'chamado');
      expect(ChamadoNovo.deRecado(r).anexos, isEmpty);
    });
  });

  group('foto do perfil (RN-05)', () {
    test('a foto escolhida vai para a pasta da pessoa', () async {
      perfil.aoMudarImagem = () => salvarPerfilNoServidor().ignore();
      addTearDown(() => perfil.aoMudarImagem = null);
      perfil.usarFoto(_png);
      await _passar(10);
      final caminho = storage.enviados.keys.single;
      expect(caminho, startsWith('perfil/eu/'));
      expect(storage.tipos[caminho], 'image/png');
      expect(servidor.dadosDe('salvar_foto'), {
        'p_caminho': caminho.substring('perfil/'.length),
        'p_avatar': null,
      });
    });

    test('avatar pronto: só o nome, sem foto', () async {
      perfil.aoMudarImagem = () => salvarPerfilNoServidor().ignore();
      addTearDown(() => perfil.aoMudarImagem = null);
      perfil.usarAvatar('assets/avatares/2.png');
      await _passar(10);
      expect(storage.enviados, isEmpty);
      expect(servidor.dadosDe('salvar_foto'), {
        'p_caminho': null,
        'p_avatar': 'assets/avatares/2.png',
      });
    });

    test('ao entrar, a foto volta do servidor', () async {
      storage.enviados['perfil/eu/f.jpg'] = _jpg;
      await carregarFotoDoPerfil(
        const PessoaServidor(id: 'eu', fotoUrl: 'eu/f.jpg'),
      );
      expect(perfil.foto, _jpg);
      expect(perfil.avatar, isNull);
    });

    test('ao entrar sem nada no servidor, fica o do aparelho', () async {
      final antes = perfil.avatar;
      await carregarFotoDoPerfil(const PessoaServidor(id: 'eu'));
      expect(perfil.avatar, antes);
    });
  });

  group('verificação (RN-06)', () {
    test('documento e selfie vão antes do cadastro', () async {
      profissional
        ..fotoFrente = _jpg
        ..fotoVerso = _jpg
        ..selfie = _png;
      servidor.respostas['meu_cadastro_profissional'] = {
        'verificacao': 'em_analise',
      };
      await profissional.enviarAoServidor();
      expect(storage.enviados.keys, hasLength(3));
      expect(
        storage.enviados.keys.every((k) => k.startsWith('verificacao/eu/')),
        isTrue,
      );
      expect(
        servidor.nomes,
        containsAllInOrder([
          'salvar_cadastro_profissional',
          'registrar_verificacao',
        ]),
      );
      final d = servidor.dadosDe('registrar_verificacao');
      expect(d['p_frente'], startsWith('eu/frente-'));
      expect(d['p_selfie'], startsWith('eu/selfie-'));
    });

    test('foto não foi: o cadastro também não vai', () async {
      profissional.fotoFrente = _jpg;
      storage.falhar = true;
      await expectLater(
        profissional.enviarAoServidor(),
        throwsA(isA<ErroLogin>()),
      );
      expect(servidor.nomes, isNot(contains('salvar_cadastro_profissional')));
    });
  });
}
