import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/core/theme/tatu_theme.dart';
import 'package:tatu/data/conta.dart';
import 'package:tatu/data/exemplos.dart';
import 'package:tatu/data/guardado/cofre.dart';
import 'package:tatu/data/guardado/guardados.dart';
import 'package:tatu/data/login.dart';
import 'package:tatu/data/profissional.dart';
import 'package:tatu/features/entrada/codigo_page.dart';

/// Quem entra pelo código já tem a conta guardada no celular: sem internet
/// depois, o app não pede para entrar de novo nem pede o Pix de novo.
class _Servidor implements Login {
  @override
  bool get ativo => true;
  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async => null;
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
  Future<PessoaServidor?> minhaPessoa() async =>
      const PessoaServidor(id: 'p9', email: 'ana@teste.invalid', nome: 'Ana');
  @override
  Future<bool> retomar() async => true;
  @override
  Future<void> sair() async {}
}

void main() {
  late Login antes;

  setUp(() {
    antes = login;
    login = _Servidor();
    Exemplos.ligados = false;
    conta.limpar();
  });

  tearDown(() {
    guardados.desligar();
    login = antes;
    Exemplos.ligados = true;
    conta.restaurar();
    profissional.restaurar();
  });

  testWidgets('entrar pelo código abre o cofre desta conta', (t) async {
    final armazem = ArmazemMemoria();
    final chave = GuardaChaveMemoria();
    guardados.cofre = Cofre(armazem: armazem, chave: chave);
    var confirmou = false;
    await t.pumpWidget(
      MaterialApp(
        theme: tatuTheme(),
        home: CodigoPage.email(
          destino: 'ana@teste.invalid',
          entrarNoServidor: true,
          onConfirmado: (_) => confirmou = true,
        ),
      ),
    );
    await t.pump();
    await t.enterText(find.byType(TextField), '123456');
    await t.pump();
    await t.tap(find.text('Continuar'));
    await t.pump(const Duration(seconds: 1));

    expect(confirmou, isTrue);
    expect(guardados.cofre!.conta, 'p9');
    // Reaberto sem internet: o mesmo aparelho sabe de quem é a conta.
    expect(await Cofre(armazem: armazem, chave: chave).ultimaConta(), 'p9');
  });

  test('sem nada guardado e sem resposta, o Pix nunca é pedido', () {
    guardados.cofre = Cofre(
      armazem: ArmazemMemoria(),
      chave: GuardaChaveMemoria(),
    );
    conta.entrouPeloServidor(
      const PessoaServidor(id: 'p9', email: 'ana@teste.invalid', nome: 'Ana'),
      guardado: true,
    );
    profissional.onlineConfirmado = true;
    expect(profissional.soGuardado, isTrue);
    guardados.chegou('profissional');
    expect(profissional.soGuardado, isFalse);
  });
}
