import '../../../data/retorno.dart';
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
import '../../entrada/codigo_page.dart';
import '../../../shared/widgets/nota_icone.dart';
import 'servicos_page.dart';

/// P02 · Passo 1: nome, CPF e celular (código por SMS).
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
  bool _cpfTocado = false;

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
    super.dispose();
  }

  void _avisar(BuildContext c, String texto) => ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto)));

  /// Fase 2: grava nome e CPF na conta (RN-01) e segue para os serviços.
  Future<void> _salvarNoServidor(BuildContext c) async {
    try {
      await login.chamarFuncao('salvar_meus_dados', {
        'p_cpf': soDigitos(_cpf.text),
        'p_nome': nomeProprio(_nome.text),
      });
      final p = await login.minhaPessoa();
      if (p != null) conta.entrouPeloServidor(p);
    } on ErroLogin catch (e) {
      if (c.mounted) _avisar(c, e.mensagem);
      return;
    }
    if (!c.mounted) return;
    Navigator.of(c).pushReplacement(
      MaterialPageRoute(builder: (_) => const ServicosProfissionalPage()),
    );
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
    setState(() => _consultando = true);
    try {
      await login.enviarCodigo(email);
    } on ErroLogin catch (e) {
      if (mounted) _avisar(context, e.mensagem);
      return;
    } finally {
      if (mounted) setState(() => _consultando = false);
    }
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CodigoPage.email(
          destino: email,
          entrarNoServidor: true,
          onConfirmado: _salvarNoServidor,
        ),
      ),
    );
  }

  bool get _nomeOk => _nome.text.trim().contains(' ');
  /// RN-192: CPF com dívida de retorno não abre outra conta.
  bool get _cpfComDivida => retornos.cpfComDivida(_cpf.text);
  bool get _cpfOk => cpfValido(_cpf.text) && !_cpfComDivida;
  bool get _celularOk => soDigitos(_celular.text).length == 11;

  bool _consultando = false;

  Future<void> _continuar() async {
    if (_consultando) return;
    // RN-112: mesma consulta do CPF do cliente; menor de 18 não segue.
    setState(() => _consultando = true);
    final maior = await cpfDeMaior(_cpf.text);
    if (!mounted) return;
    setState(() => _consultando = false);
    if (!maior) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const MenorDeIdadePage()),
      );
      return;
    }
    profissional.salvarDados(
      nome: _nome.text,
      cpf: _cpf.text,
      celular: _celular.text,
    );
    if (login.ativo) return _continuarNoServidor();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CodigoPage(
          destino: formatarCelular(_celular.text),
          onConfirmado: (ctx) => Navigator.of(ctx).pushReplacement(
            MaterialPageRoute(builder: (_) => const ServicosProfissionalPage()),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cpfCompleto = soDigitos(_cpf.text).length == 11;
    return CadastroScaffold(
      passo: 1,
      titulo: 'Seus dados',
      subtitulo: 'Como aparecem no seu documento.',
      botao: 'Continuar',
      onBotao: _nomeOk && _cpfOk && _celularOk && _emailOk && !_consultando
          ? _continuar
          : null,
      children: [
        TatuField(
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
        if (_pedeEmail) ...[
          const SizedBox(height: TatuMedidas.entreItens),
          TatuField(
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
