import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import '../shared/formatadores.dart';
import 'guardado/guardados.dart';
import 'login.dart';
import 'pausa_conta.dart';
import 'prazos.dart';

/// Dados da conta da pessoa logada. Versão simulada (sem backend).
///
/// Quem se cadastra pelo e-mail fica sem celular (pedimos ao chamar um
/// profissional); quem se cadastra pelo celular fica sem e-mail (pedimos
/// quando ele faz falta: recibos, cópia dos dados).
class ContaRepo extends ChangeNotifier {
  ContaRepo() {
    restaurar();
  }

  late String nome;
  late String sobrenome;

  /// Celular só com dígitos (DDD + número), ex.: 11988887777.
  String? celular;
  String? email;

  /// RN-271: falso = navegando sem conta (sessão anônima do aparelho;
  /// nada ligado à pessoa vai ao servidor, RN-278).
  bool logada = true;

  /// RN-271: sai para a Home sem conta.
  void semConta() {
    logada = false;
    pessoaId = null;
    notifyListeners();
  }

  void entrar() {
    logada = true;
    notifyListeners();
  }

  /// RN-274: conta criada no primeiro "Chamar" (o nome vem do CPF).
  void criarPeloChamar({
    required String celular,
    required String cpf,
    required String nome,
    required String sobrenome,
  }) {
    this.celular = soDigitos(celular);
    this.cpf = soDigitos(cpf);
    this.nome = nome;
    this.sobrenome = sobrenome;
    email = null;
    viuAvisoDeslocamento = false;
    logada = true;
    notifyListeners();
  }

  /// RN-111: CPF (só dígitos); a idade vem dele.
  String? cpf;

  void definirCpf(String texto) {
    cpf = soDigitos(texto);
    notifyListeners();
  }

  /// Pedido em andamento impede excluir a conta.
  bool pedidoEmAndamento = false;

  /// RN-251: a folha "Antes de confirmar" já apareceu (uma vez por conta;
  /// no backend, a marca fica no servidor).
  bool viuAvisoDeslocamento = false;

  void marcarAvisoDeslocamento() {
    viuAvisoDeslocamento = true;
    notifyListeners();
  }

  /// RN-82: quando o cliente não apareceu (profissional esperou e
  /// cobrou a visita).
  List<DateTime> ausencias = [];

  /// Ausências dentro de [Prazos.janelaAusencias] (só as depois da
  /// última pausa: quem volta começa do zero, RN-244).
  int get ausenciasRecentes {
    final desde = clock.now().subtract(Prazos.janelaAusencias);
    final depois = pausas.contarDepois;
    return ausencias
        .where((d) => d.isAfter(desde) && (depois == null || d.isAfter(depois)))
        .length;
  }

  /// RN-244: histórico das pausas da conta.
  final pausas = PausasConta();

  /// RN-82/RN-244: a pausa que vale agora (abre uma se passou do limite).
  PausaConta? get pausa {
    final agora = clock.now();
    final a = pausas.atual(agora);
    if (a != null) return a;
    if (ausenciasRecentes < Prazos.ausenciasParaPausar) return null;
    return pausas.abrir(
      agora,
      CausaPausa.ausencias,
      '$ausenciasRecentes ausências em ${Prazos.janelaAusencias.inDays} dias.',
    );
  }

  /// RN-82: conta pausada; não chama ninguém (RN-244: volta sozinha na
  /// 1ª e na 2ª pausa).
  bool get pausadaPorAusencias => pausa != null;

  /// RN-244: "Entendi" no aviso da pausa.
  void entenderPausa() {
    final p = pausa;
    if (p == null || p.entendida) return;
    p.entendida = true;
    notifyListeners();
  }

  void registrarAusencia() {
    ausencias = [...ausencias, clock.now()];
    notifyListeners();
  }

  /// Simula a conta pausada por ausências (RN-82), para a demo.
  void pausarPorAusenciasParaDemo() {
    final agora = clock.now();
    ausencias = [
      for (var i = 0; i < Prazos.ausenciasParaPausar; i++)
        agora.subtract(Duration(days: 3 + i * 6)),
    ];
    notifyListeners();
  }

  String get nomeCompleto => '$nome $sobrenome'.trim();

  /// RN-150: de quem é o aceite dos Termos: a conta do servidor; sem
  /// servidor, o CPF (ou o nome, enquanto não há CPF).
  String get chaveDoAceite => pessoaId ?? cpf ?? nomeCompleto;

  /// "+55 (11) 98888-7777" (null sem celular).
  String? get celularFormatado =>
      celular == null ? null : '+55 ${formatarCelular(celular!)}';

  void restaurar() {
    logada = true;
    nome = 'Ana';
    sobrenome = 'Martins';
    celular = '11988887777';
    email = 'ana@email.com';
    pedidoEmAndamento = false;
    ausencias = [];
    // RN-251: a Ana da demonstração já confirmou valores antes.
    viuAvisoDeslocamento = true;
    pausas.limpar();
    cpf = null;
    pessoaId = null;
    confirmada = true;
    notifyListeners();
  }

  /// Fase real: ninguém logado e nenhum dado de exemplo.
  void limpar() {
    restaurar();
    logada = false;
    nome = '';
    sobrenome = '';
    celular = null;
    email = null;
    viuAvisoDeslocamento = false;
    notifyListeners();
  }

  /// Fase 1: id da pessoa no servidor (`pessoas.id`). Nulo = conta só
  /// neste aparelho (testes ou cadastro ainda simulado pelo celular).
  String? pessoaId;

  /// Falso = os dados são os guardados no aparelho e o servidor ainda não
  /// respondeu: sem [cpf] não quer dizer que falta cadastro (issue #167).
  bool confirmada = true;

  /// Fase 1: entrou pelo login de verdade; os dados vêm do servidor.
  /// Nome só existe depois do CPF (RN-111); até lá fica o digitado aqui.
  /// [guardado] = veio do aparelho, sem o CPF (RN-355).
  void entrouPeloServidor(PessoaServidor p, {bool guardado = false}) {
    pessoaId = p.id;
    confirmada = !guardado;
    logada = true;
    email = p.email;
    celular = p.celular == null ? null : soDigitos(p.celular!);
    cpf = p.cpf;
    // Nome antigo em CAIXA ALTA chega já convertido.
    final partes = nomeProprio(p.nome ?? '').split(' ');
    if (partes.first.isNotEmpty) {
      nome = partes.first;
      sobrenome = partes.skip(1).join(' ');
    }
    // Issue #164: o servidor disse quem é a pessoa, então a foto e o nome
    // deixam de ser esqueleto (antes só valia ao reabrir o app: quem entrava
    // pelo código ficava com o esqueleto no Perfil).
    if (!guardado) guardados.chegou('perfil');
    notifyListeners();
  }

  /// Cadastro novo: guarda só o contato usado para entrar.
  void cadastrou({String? celular, String? email}) {
    logada = true;
    // RN-251: conta nova vê "Antes de confirmar" na 1ª confirmação.
    viuAvisoDeslocamento = false;
    this.celular = celular == null ? null : soDigitos(celular);
    this.email = email?.trim();
    notifyListeners();
  }

  /// Sem CAIXA ALTA ("MARIA" → "Maria"), pedido do Gustavo (06/12/2026).
  void definirNome(String n, String s) {
    nome = nomeProprio(n);
    sobrenome = nomeProprio(s, sobrenome: true);
    notifyListeners();
  }

  void definirCelular(String digitos) {
    celular = soDigitos(digitos);
    notifyListeners();
  }

  void definirEmail(String e) {
    email = e.trim();
    notifyListeners();
  }
}

/// Instância única usada pelo app enquanto não há backend.
final conta = ContaRepo();
