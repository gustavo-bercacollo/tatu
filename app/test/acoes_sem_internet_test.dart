import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/app_real.dart';
import 'package:tatu/core/localizacao.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/duas_telas/ponte.dart';
import 'package:tatu/data/enderecos.dart';
import 'package:tatu/data/enderecos_servidor.dart';
import 'package:tatu/data/espera_cliente.dart';
import 'package:tatu/data/guardado/cofre.dart';
import 'package:tatu/data/guardado/fila_acoes.dart';
import 'package:tatu/data/guardado/guardados.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/notificacoes.dart';
import 'package:tatu/data/notificacoes_servidor.dart';
import 'package:tatu/data/pedido_servidor.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/data/servico_profissional.dart';
import 'package:tatu/features/entrada/abrir_aviso.dart';
import 'package:tatu/features/profissional/home/home_profissional_page.dart';

/// Issue #169: o que a pessoa faz sem internet chega ao servidor quando ela
/// volta, ou aparece que não deu.
class _Servidor implements Login {
  bool rede = true;
  final chegou = <(String, Map<String, Object?>)>[];
  final respostas = <String, Object?>{};
  final recusas = <String, String>{};

  @override
  bool get ativo => true;

  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async {
    if (!rede) throw const ErroSemConexao();
    chegou.add((nome, dados));
    if (recusas[nome] case final m?) throw ErroLogin(m);
    return respostas[nome];
  }

  List<String> get nomes => [for (final (n, _) in chegou) n];
  int vezes(String nome) => nomes.where((n) => n == nome).length;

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
  Future<bool> retomar() async => true;
  @override
  Future<void> sair() async {}
}

const _casa = Endereco(
  id: 'casa',
  nome: 'Casa',
  tipo: TipoEndereco.casa,
  rua: 'Rua A, 10',
  bairro: 'Centro',
  complemento: '',
  lat: -23.5,
  lng: -46.6,
);

Future<void> _passar([int ms = 40]) =>
    Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  late Login original;
  late _Servidor servidor;
  final esperaram = <String>[];
  final recusadas = <String>[];

  setUp(() {
    original = login;
    login = servidor = _Servidor();
    FilaAcoes.intervalo = const Duration(milliseconds: 10);
    PonteServidor.intervaloCliente = const Duration(milliseconds: 10);
    esperaram.clear();
    recusadas.clear();
    FilaAcoes.aoEsperar = esperaram.add;
    FilaAcoes.aoRecusar = (a, m) => recusadas.add('$a|$m');
    conta.limpar();
    conta.entrouPeloServidor(
      const PessoaServidor(id: 'p1', email: 'ana@teste.invalid'),
    );
    profissional.demo();
    pegarPosicao = () async => const Posicao(-23.55, -46.63);
  });

  tearDown(() {
    filaAcoes.esquecer();
    guardados.desligar();
    FilaAcoes.aoEsperar = null;
    FilaAcoes.aoRecusar = null;
    EnderecosRepo.aoSalvar = null;
    EnderecosRepo.aoExcluir = null;
    EnderecosRepo.aoUsar = null;
    NotificacoesRepo.aoMudar = null;
    login = original;
    conta.limpar();
    profissional.restaurar();
    esperaCliente.restaurar();
    ponte = null;
  });

  test(
    'Ficar offline sem internet: o servidor sabe quando ela volta',
    () async {
      profissional.online = true;
      servidor.rede = false;
      profissional.ficarOnline(false);
      await _passar();
      expect(profissional.online, isFalse);
      expect(filaAcoes.esperando(FilaAcoes.online), isTrue);
      expect(esperaram, [FilaAcoes.online], reason: 'avisa uma vez só');

      servidor.rede = true;
      await _passar();
      expect(servidor.vezes('ficar_online'), 1);
      expect(servidor.chegou.single.$2, {'p_online': false});
      expect(filaAcoes.vazia, isTrue);
    },
  );

  test('Fechar o app: a ação volta, aparece offline e sai', () async {
    final armazem = ArmazemMemoria();
    final chave = GuardaChaveMemoria();
    final cofre = Cofre(armazem: armazem, chave: chave);
    guardados.cofre = cofre;
    await cofre.abrir('p1');
    await cofre.guardar('profissional', {
      'verificacao': 'aprovada',
      'online': true,
      'profissoes': const [],
    });
    servidor.rede = false;
    profissional.ficarOnline(false);
    await _passar();

    // Fechou de vez: só o cofre fica.
    guardados.desligar();
    filaAcoes.esquecer();
    profissional.restaurar();
    await guardados.abrir(Cofre(armazem: armazem, chave: chave));
    expect(filaAcoes.esperando(FilaAcoes.online), isTrue);
    expect(profissional.online, isFalse);

    servidor.rede = true;
    await _passar();
    expect(servidor.vezes('ficar_online'), 1);
    await _passar();
    expect((await guardados.cofre!.ler('acoes'))!.valor, isEmpty);
  });

  test('Ficar online não é desfeito pelo offline que esperava', () async {
    servidor.rede = false;
    profissional.ficarOnline(false);
    await _passar();
    expect(await profissional.entrarOnline(), isNotNull);
    expect(profissional.online, isFalse);

    servidor.rede = true;
    expect(await profissional.entrarOnline(), isNull);
    await _passar();
    final ordem = [
      for (final (n, d) in servidor.chegou)
        if (n == 'ficar_online') d['p_online'],
    ];
    expect(ordem, [false, true]);
    profissional.online = false;
  });

  group('Cliente', () {
    late PonteServidor p;
    late List<Recado> recebidos;

    Future<void> buscar() async {
      servidor.respostas['criar_pedido'] = 'ped1';
      servidor.respostas['acompanhar_pedido'] = {'situacao': 'buscando'};
      p.enviar({'tipo': 'chamado', 'id': 'r1', 'servico': 'Encanador'});
      await _passar();
    }

    setUp(() {
      p = PonteServidor(ouvirProfissional: false);
      recebidos = [];
      p.recados.listen(recebidos.add);
    });
    tearDown(() => p.esquecerConta());

    test('Cancelar a busca sem internet chega depois', () async {
      await buscar();
      servidor.rede = false;
      p.enviar({'tipo': 'cancelou'});
      await _passar();
      expect(esperaram, ['cancelar:ped1']);
      expect(await p.retomar(), isNull, reason: 'não volta para a tela');

      servidor.rede = true;
      await _passar();
      expect(servidor.vezes('cancelar_pedido'), 1);
    });

    test('Pedido novo só sai depois do cancelamento', () async {
      await buscar();
      servidor.rede = false;
      FilaAcoes.intervalo = const Duration(minutes: 1);
      p.enviar({'tipo': 'cancelou'});
      await _passar();
      servidor
        ..rede = true
        ..chegou.clear();
      p.enviar({'tipo': 'chamado', 'id': 'r2', 'servico': 'Encanador'});
      await _passar();
      expect(servidor.nomes.take(2), ['cancelar_pedido', 'criar_pedido']);
    });

    test('Ver outro sem internet: a mesma pessoa não volta', () async {
      await buscar();
      servidor.respostas['acompanhar_pedido'] = {
        'situacao': 'aguardando_cliente',
        'aceito_em': '2026-12-11T10:00:00Z',
        'profissional': {'id': 'x1', 'nome': 'Carla Souza'},
      };
      await _passar();
      expect(recebidos.where((r) => r['tipo'] == 'aceito'), hasLength(1));

      servidor.rede = false;
      p.enviar({'tipo': 'escolheu_outro'});
      p.enviar({'tipo': 'chamado', 'id': 'r2', 'servico': 'Encanador'});
      await _passar();
      servidor.rede = true;
      await _passar();
      expect(servidor.vezes('ver_outro'), greaterThan(0));
      expect(recebidos.where((r) => r['tipo'] == 'aceito'), hasLength(1));
    });
  });

  group('Profissional aceita', () {
    late PonteServidor p;

    setUp(() {
      ponte = p = PonteServidor(ouvirProfissional: false);
      esperaCliente.comecar(chamadoExemplo, idRemoto: 'ped1');
    });
    tearDown(() => p.esquecerConta());

    test('Sem internet: diz que não deu e solta o pedido depois', () async {
      servidor.rede = false;
      p.enviar({'tipo': 'aceito', 'id': 'ped1'});
      await _passar();
      expect(esperaCliente.semInternetDe, isNotNull);
      expect(esperaCliente.escolheuOutroDe, isNull);
      servidor.rede = true;
      await _passar();
      expect(servidor.nomes, ['desistir_chamado']);
    });

    test('Outra pessoa aceitou antes: continua "escolheu outro"', () async {
      servidor.recusas['aceitar_chamado'] = 'Outro profissional aceitou.';
      p.enviar({'tipo': 'aceito', 'id': 'ped1'});
      await _passar();
      expect(esperaCliente.semInternetDe, isNull);
      expect(esperaCliente.escolheuOutroDe, isNotNull);
    });
  });

  test('Endereço: salvar e excluir sem internet, só a última vale', () async {
    ligarEnderecosNoServidor();
    servidor.rede = false;
    EnderecosRepo.aoSalvar!(_casa);
    EnderecosRepo.aoExcluir!('casa');
    await _passar();
    servidor.rede = true;
    await _passar();
    expect(servidor.nomes, ['excluir_endereco']);
  });

  test('Servidor recusou: sai da fila e avisa a tela', () async {
    ligarEnderecosNoServidor();
    servidor.recusas['salvar_endereco'] = 'Você já tem 20 endereços.';
    EnderecosRepo.aoSalvar!(_casa);
    await _passar();
    expect(recusadas, ['endereco:casa|Você já tem 20 endereços.']);
    expect(filaAcoes.vazia, isTrue);
  });

  test('Notificações: sem ter lido as da conta, não apaga as outras', () async {
    ligarNotificacoesNoServidor();
    notificacoes.restaurar();
    conta.limpar();
    conta.entrouPeloServidor(
      const PessoaServidor(id: 'p2', email: 'bia@teste.invalid'),
    );
    servidor.rede = false;
    notificacoes.definir('novidades', true);
    await _passar();
    expect(filaAcoes.vazia, isTrue);
    expect(notificacoes.ligado('novidades'), isFalse);
    expect(recusadas.single, startsWith('notificacoes:cliente'));

    servidor
      ..rede = true
      ..respostas['minhas_notificacoes'] = {'cliente': {}, 'profissional': {}};
    await carregarNotificacoes();
    servidor.rede = false;
    notificacoes.definir('novidades', true);
    await _passar();
    expect(filaAcoes.tem('notificacoes:cliente'), isTrue);
    notificacoes.restaurar();
  });

  test('Sair da conta esquece a fila', () async {
    servidor.rede = false;
    profissional.ficarOnline(false);
    await _passar();
    await guardados.esquecer();
    servidor.rede = true;
    await _passar();
    expect(servidor.chegou, isEmpty);
  });

  testWidgets('Home diz que o offline e o aceite não chegaram', (t) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    FilaAcoes.intervalo = const Duration(minutes: 1);
    servidor.rede = false;
    await t.pumpWidget(
      MaterialApp(theme: tatuTheme(), home: const HomeProfissionalPage()),
    );
    profissional.ficarOnline(false);
    esperaCliente
      ..comecar(chamadoExemplo, idRemoto: 'ped1')
      ..aceiteNaoChegou();
    await t.pump(const Duration(seconds: 1));
    expect(find.textContaining('Você sai da busca'), findsOneWidget);
    expect(find.textContaining('não foi aceito'), findsOneWidget);
    expect(t.takeException(), isNull);
    // O X chama isto (a folha dos Termos cobre a Home neste teste).
    esperaCliente.fecharAviso();
    await t.pump();
    expect(find.textContaining('não foi aceito'), findsNothing);
    filaAcoes.esquecer();
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Cancelar sem internet mostra o aviso', (t) async {
    await t.pumpWidget(
      MaterialApp(
        navigatorKey: chaveNavegacao,
        home: const Scaffold(body: SizedBox()),
      ),
    );
    avisarAcaoEsperando('cancelar:ped1');
    await t.pump();
    expect(find.textContaining('Seu pedido é cancelado'), findsOneWidget);
  });
}
