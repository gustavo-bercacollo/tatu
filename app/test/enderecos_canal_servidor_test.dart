import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/canal_tatu.dart';
import 'package:tatu/data/enderecos.dart';

/// 08/12/2026: endereços e canal do Tatu na conta, no servidor
/// (`20261208000001_enderecos_e_canal_tatu.sql`).
void main() {
  group('endereços', () {
    final salvos = <String>[], excluidos = <String>[], usados = <String?>[];
    setUp(() {
      salvos.clear();
      excluidos.clear();
      usados.clear();
      EnderecosRepo.aoSalvar = (e) => salvos.add(e.id);
      EnderecosRepo.aoExcluir = excluidos.add;
      EnderecosRepo.aoUsar = (e) => usados.add(e?.id);
    });
    tearDown(() {
      EnderecosRepo.aoSalvar = null;
      EnderecosRepo.aoExcluir = null;
      EnderecosRepo.aoUsar = null;
    });

    test('ida e volta pelo JSON', () {
      const e = Endereco(
        id: 'casa',
        nome: 'Casa',
        tipo: TipoEndereco.casa,
        rua: 'Rua Bruno Lobo, 29',
        bairro: 'Centro',
        complemento: 'Apto 4',
        cidade: 'São Paulo',
        lat: -23.5,
        lng: -46.6,
      );
      final v = Endereco.fromJson(e.toJson())!;
      expect(v.toJson(), e.toJson());
      expect(Endereco.fromJson({'id': 1}), isNull);
      expect(Endereco.fromJson(null), isNull);
    });

    test('salvar, editar, usar e excluir avisam o servidor', () {
      final r = EnderecosRepo()..limpar();
      final novo = r.salvarNovo(
        resultado: const ResultadoEndereco('Rua A, 1', 'Centro', 'SP'),
        complemento: '',
        tipo: TipoEndereco.casa,
      );
      expect(salvos, [novo.id]);
      expect(usados.last, novo.id);
      r.atualizar(novo.copyWith(complemento: 'Casa 2'));
      expect(salvos, [novo.id, novo.id]);
      r.excluir(novo.id);
      expect(excluidos, [novo.id]);
      expect(usados.last, isNull);
    });

    test('ao entrar, os do servidor entram no lugar', () {
      const casa = Endereco(
        id: 'c',
        nome: 'Casa',
        tipo: TipoEndereco.casa,
        rua: 'Rua A, 1',
        bairro: 'Centro',
      );
      final r = EnderecosRepo()
        ..limpar()
        ..doServidor([casa], null);
      expect(r.salvos.single.id, 'c');
      expect(r.atual?.id, 'c'); // sem em uso: o primeiro salvo
      expect(usados, isEmpty); // carregar não manda nada de volta
    });
  });

  group('canal do Tatu', () {
    final comecou = <String>[], leu = <String>[];
    setUp(() {
      comecou.clear();
      leu.clear();
      CanalTatu.aoComecar = (c, m) => comecou.add('${c.perfil}:${m.id}');
      CanalTatu.aoLer = (c) => leu.add(c.perfil);
    });
    tearDown(() {
      CanalTatu.aoComecar = null;
      CanalTatu.aoLer = null;
    });

    test('mensagem vai e volta pelo JSON', () {
      final m = boasVindasCliente('Ana', em: DateTime.utc(2026, 12, 8, 10));
      final v = MensagemTatu.fromJson(m.toJson());
      expect(v.resumo, m.resumo);
      expect(v.cartao?.botao, 'Ver dicas');
      expect(v.textoDepois, m.textoDepois);
      expect(v.em.isAtSameMomentAs(m.em), isTrue);
    });

    test('as boas-vindas nascem uma vez e vão ao servidor', () {
      final canais = CanaisTatu()
        ..garantirBoasVindas(cliente: 'Ana', profissional: 'Luiza');
      expect(comecou, ['cliente:boas-vindas', 'profissional:boas-vindas']);
      canais.garantirBoasVindas(cliente: 'Ana', profissional: 'Luiza');
      expect(comecou, hasLength(2));
    });

    test('do servidor: boas-vindas e novidade; não lidas pela leitura', () {
      final bv = boasVindasProfissional('Luiza', em: DateTime(2026, 12, 1));
      final nov = novidadeDistanciaProfissional(DateTime(2026, 12, 5));
      final c = CanalTatu('profissional')
        ..doServidor([bv, nov], DateTime(2026, 12, 2));
      expect(c.mensagens.map((m) => m.id), [
        'boas-vindas',
        'novidade-distancia',
      ]);
      expect(c.naoLidas, 1);
      // Já tem as boas-vindas: não cria de novo.
      c.garantirBoasVindas(boasVindasProfissional('Luiza'));
      expect(comecou, isEmpty);
      c.marcarLido();
      expect(leu, ['profissional']);
      expect(c.naoLidas, 0);
    });

    test('conta antiga sem boas-vindas: entra na frente da novidade', () {
      final nov = novidadeDistanciaCliente(DateTime(2026, 12, 5));
      final canais = CanaisTatu();
      canais.cliente.doServidor([nov], null);
      canais.garantirBoasVindas(cliente: 'Ana');
      expect(canais.cliente.mensagens.first.id, 'boas-vindas');
      expect(canais.cliente.mensagens, hasLength(2));
      expect(canais.cliente.naoLidas, 2);
    });
  });
}
