import '../../../data/retorno.dart';
import '../../cliente/chamar/cadastro_chamar_sheet.dart' show lerData;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_medidas.dart';
import '../../../data/consulta_cpf.dart';
import '../../../data/conta.dart';
import '../../../data/login.dart';
import '../../../data/profissional.dart';
import '../../entrada/menor_de_idade_page.dart';
import '../../../shared/formatadores.dart';
import '../../../shared/widgets/cadastro_scaffold.dart';
import '../../../shared/widgets/tatu_field.dart';
import '../../cliente/perfil_page.dart' show sairDaConta;
import '../../entrada/codigo_page.dart';
import '../../../shared/widgets/nota_icone.dart';
import '../../../shared/widgets/barrinhas_cadastro.dart';
import 'resultado_page.dart' show abrirHomeProfissional;
import 'verificacao_page.dart';
import '../../../shared/campo_texto.dart';

/// T12 · RN-277: nome, CPF, nascimento e o contato do código. RN-328: quem já
/// tem conta (é cliente) vê tudo preenchido, com o CPF travado, e não
/// recebe outro código.
class DadosProfissionalPage extends StatefulWidget {
  const DadosProfissionalPage({super.key});

  @override
  State<DadosProfissionalPage> createState() => _DadosProfissionalPageState();
}

class _DadosProfissionalPageState extends State<DadosProfissionalPage> {
  final _nome = TextEditingController();
  final _cpf = TextEditingController();
  final _celular = TextEditingController();
  final _email = TextEditingController();
  final _nascimento = TextEditingController();
  bool _cpfTocado = false;

  /// RN-328: a conta já tem CPF (é cliente): os dados vêm dela.
  bool get _daConta => conta.logada && (conta.cpf?.length ?? 0) == 11;

  @override
  void initState() {
    super.initState();
    // RN-328: o que a conta já tem não é digitado de novo.
    if (!conta.logada) return;
    if (conta.nomeCompleto.contains(' ')) _nome.text = conta.nomeCompleto;
    if (_daConta) _cpf.text = formatarCpf(conta.cpf!);
    if (conta.celular case final c? when c.length == 11) {
      _celular.text = formatarCelular(c);
    }
  }

  /// Fase 2 (PROVISÓRIO até o SMS): sem conta logada, o login de verdade
  /// é pelo e-mail; o celular fica guardado, sem código.
  bool get _pedeEmail => login.ativo && conta.pessoaId == null;
  bool get _emailOk =>
      !_pedeEmail ||
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim());

  @override
  void dispose() {
    _nome.dispose();
    _cpf.dispose();
    _celular.dispose();
    _email.dispose();
    _nascimento.dispose();
    super.dispose();
  }

  void _avisar(BuildContext c, String texto) => ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto)));

  /// Fase 2: grava nome e CPF na conta (RN-01) e segue para a selfie.
  Future<void> _salvarNoServidor(BuildContext c) async {
    try {
      // RN-276: a conta já é de profissional: vale o que o servidor tem, e
      // o que foi escolhido agora é descartado. Sem resposta, não segue.
      await profissional.carregarDoServidor();
      if (profissional.verificacao != Verificacao.naoEnviada) {
        if (c.mounted) abrirHomeProfissional(c);
        return;
      }
      final n = lerData(_nascimento.text);
      await login.chamarFuncao('salvar_meus_dados', {
        'p_cpf': soDigitos(_cpf.text),
        'p_nome': nomeProprio(_nome.text),
        // #200: a selfie é comparada com a foto ligada a CPF e nascimento.
        if (n != null)
          'p_nascimento':
              '${n.year.toString().padLeft(4, '0')}-'
              '${n.month.toString().padLeft(2, '0')}-'
              '${n.day.toString().padLeft(2, '0')}',
      });
      final p = await login.minhaPessoa();
      if (p != null) conta.entrouPeloServidor(p);
    } on ErroLogin catch (e) {
      if (c.mounted) _avisar(c, e.mensagem);
      return;
    }
    if (!c.mounted) return;
    final selfie = rotaDepoisDoCodigo<void>(
      (_) => const VerificacaoIntroPage(),
    );
    // Do código não se volta para ele; dos dados, sim.
    if (c == context) {
      Navigator.of(c).push(selfie);
    } else {
      Navigator.of(c).pushReplacement(selfie);
    }
  }

  /// Fase 2: com login de verdade. Já logado, só grava; sem conta, entra
  /// pelo código do e-mail e depois grava.
  Future<void> _continuarNoServidor() async {
    if (!_pedeEmail) {
      setState(() => _consultando = true);
      await _salvarNoServidor(context);
      if (mounted) setState(() => _consultando = false);
      return;
    }
    final email = _email.text.trim();
    // A tela do código abre na hora; o envio segue por trás.
    final envio = login.enviarCodigo(email);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CodigoPage.email(
          destino: email,
          envio: envio,
          passo: ParteCadastro.codigo,
          entrarNoServidor: true,
          onConfirmado: _salvarNoServidor,
        ),
      ),
    );
  }

  bool get _nomeOk => _nome.text.trim().contains(' ');

  /// RN-192: CPF com dívida de retorno não abre outra conta.
  bool get _cpfComDivida => provasServico.cpfComDivida(_cpf.text);
  bool get _cpfOk => cpfValido(_cpf.text) && !_cpfComDivida;

  /// T12: sem SMS (#88), o login é pelo e-mail e o celular não é pedido
  /// aqui; quem já tem um na conta vê o dele (RN-328).
  late final _pedeCelular = !login.ativo || _celular.text.isNotEmpty;
  bool get _celularOk => !_pedeCelular || soDigitos(_celular.text).length == 11;

  /// #200: quem já tem CPF na conta já deu a data (RN-328).
  bool get _pedeNascimento => !_daConta;
  DateTime? get _dataNascimento => lerData(_nascimento.text);
  bool get _nascimentoOk {
    if (!_pedeNascimento) return true;
    final d = _dataNascimento;
    return d != null && d.isBefore(DateTime.now());
  }

  bool _consultando = false;

  Future<void> _continuar() async {
    if (_consultando) return;
    // RN-112: mesma consulta do CPF do cliente; menor de 18 não segue.
    setState(() => _consultando = true);
    final maior = await cpfDeMaior(_cpf.text);
    if (!mounted) return;
    setState(() => _consultando = false);
    if (!maior) {
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const MenorDeIdadePage()));
      return;
    }
    profissional.salvarDados(
      nome: _nome.text,
      cpf: _cpf.text,
      celular: _celular.text,
    );
    if (login.ativo) return _continuarNoServidor();
    // RN-328: o celular da conta já foi confirmado: sem outro código.
    if (conta.logada && soDigitos(_celular.text) == conta.celular) {
      Navigator.of(context)
          .push(rotaDepoisDoCodigo((_) => const VerificacaoIntroPage()));
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CodigoPage(
          destino: formatarCelular(_celular.text),
          passo: ParteCadastro.codigo,
          onConfirmado: (ctx) => Navigator.of(ctx).pushReplacement(
            rotaDepoisDoCodigo((_) => const VerificacaoIntroPage()),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cpfCompleto = soDigitos(_cpf.text).length == 11;
    return CadastroScaffold(
      passo: ParteCadastro.dados,
      titulo: 'Seus dados',
      subtitulo: _daConta
          ? 'Vieram da sua conta. Confira se está tudo certo.'
          : 'Como aparecem no seu documento.',
      // RN-328: celular de outra pessoa da família: cada um com a sua conta.
      link: _daConta ? 'Não é você? Sair e criar a sua conta' : null,
      onLink: _daConta ? () => sairDaConta(context) : null,
      botao: 'Continuar',
      onBotao:
          _nomeOk &&
              _cpfOk &&
              _nascimentoOk &&
              _celularOk &&
              _emailOk &&
              !_consultando
          ? _continuar
          : null,
      children: [
        TatuField(
          tipo: CampoTexto.nome,
          label: 'Nome completo',
          hintText: 'Nome e sobrenome',
          controller: _nome,
          textCapitalization: TextCapitalization.words,
          // Sem CAIXA ALTA: "MARIA " vira "Maria ".
          inputFormatters: [NomeSemCaixaAltaFormatter()],
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.name],
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: TatuMedidas.entreItens),
        TatuField(
          label: 'CPF',
          hintText: '000.000.000-00',
          controller: _cpf,
          // RN-01/RN-328: o CPF da conta não muda.
          readOnly: _daConta,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            MascaraFormatter('###.###.###-##'),
          ],
          errorText: cpfCompleto && _cpfComDivida
              ? 'Há uma dívida ligada à sua conta no Tatu. Quite antes de '
                    'abrir outra conta.'
              : (cpfCompleto || _cpfTocado) && !_cpfOk && cpfCompleto
              ? 'CPF inválido. Confira os números.'
              : null,
          onChanged: (_) => setState(() => _cpfTocado = true),
        ),
        if (_pedeNascimento) ...[
          const SizedBox(height: TatuMedidas.entreItens),
          TatuField(
            label: 'Data de nascimento',
            hintText: 'dd/mm/aaaa',
            controller: _nascimento,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              MascaraFormatter('##/##/####'),
            ],
            errorText: soDigitos(_nascimento.text).length == 8 && !_nascimentoOk
                ? 'Data inválida. Confira dia, mês e ano.'
                : null,
            onChanged: (_) => setState(() {}),
          ),
        ],
        if (_pedeCelular) ...[
          const SizedBox(height: TatuMedidas.entreItens),
          TatuField(
            label: 'Celular com DDD',
            hintText: '(00) 00000-0000',
            controller: _celular,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumber],
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              MascaraFormatter(moldeCelular),
            ],
            onChanged: (_) => setState(() {}),
          ),
        ],
        if (_pedeEmail) ...[
          const SizedBox(height: TatuMedidas.entreItens),
          TatuField(
            tipo: CampoTexto.email,
            label: 'E-mail',
            hintText: 'ana@email.com',
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            onChanged: (_) => setState(() {}),
          ),
        ],
        const SizedBox(height: TatuMedidas.entreSecoes),
        NotaIcone(
          icone: TablerIcons.lock,
          texto: _pedeEmail
              ? 'Usamos o CPF só para confirmar sua identidade.\n'
                    'Vamos enviar um código para o e-mail.'
              : login.ativo
              ? 'Usamos o CPF só para confirmar sua identidade.'
              : 'Usamos o CPF só para confirmar sua identidade.\n'
                    'Vamos enviar um código por SMS para o celular.',
        ),
      ],
    );
  }
}
