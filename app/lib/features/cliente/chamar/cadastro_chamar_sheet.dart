import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/aceites.dart';
import '../../../data/canal_tatu.dart';
import '../../../data/conta.dart';
import '../../../data/consulta_cpf.dart';
import '../../../data/documentos_legais.dart';
import '../../../data/enderecos.dart';
import '../../../data/onde_estou.dart';
import '../../../data/limites_uso.dart';
import '../../../data/login.dart';
import '../../../data/profissional.dart' show cpfValido;
import '../../../shared/formatadores.dart';
import '../../../shared/widgets/campo_celular.dart';
import '../../../shared/widgets/folha.dart';
import '../../../shared/widgets/tatu_field.dart';
import '../endereco/campo_endereco.dart';
import '../endereco/onde_sheet.dart';
import '../../entrada/codigo_page.dart';
import '../../entrada/documentos_legais_page.dart';
import '../../entrada/menor_de_idade_page.dart';
import '../../../shared/campo_texto.dart';

/// RN-274: cadastro no primeiro "Chamar", em folhas por cima da Home.
/// Passo 1 "Falta pouco" (celular e código); passo 2 "Quase lá" (CPF,
/// nascimento e endereço). Não pede nome, e-mail nem senha. Devolve
/// `true` quando a conta foi criada: a Home segue com o pedido.
///
/// Fase 1 (login de verdade): o passo 1 pede o e-mail, até o SMS existir
/// (decidido com o Gustavo em 05/12/2026); o CPF vai para o servidor.
Future<bool> cadastrarParaChamar(BuildContext context, String servico) async {
  final real = login.ativo;
  final contato = await mostrarFolha<String>(
    context,
    builder: (_) => real
        ? _FaltaPoucoEmail(servico: servico)
        : _FaltaPouco(servico: servico),
  );
  if (contato == null || !context.mounted) return false;
  // Quem já tinha conta (com CPF) e só entrou segue direto com o pedido.
  if (real && conta.cpf != null) return true;
  final ok = await mostrarFolha<bool>(
    context,
    builder: (_) => QuaseLa(servico: servico, celular: real ? null : contato),
  );
  return ok == true;
}

/// RN-274: quem entrou pelo "Entrar" com uma conta nova ainda não tem CPF
/// (o servidor recusa o pedido sem ele). No primeiro "Chamar", só o passo
/// 2 ("Quase lá"). Devolve `true` quando o CPF foi salvo.
Future<bool> completarCadastroParaChamar(
  BuildContext context,
  String servico,
) async {
  if (!login.ativo) return true;
  if (conta.cpf != null) {
    // #199: CPF guardado antes da consulta na Receita existir. Confere uma
    // vez com os dados guardados; não bate, a pessoa preenche o "Quase lá",
    // que abre limpo: o erro é só para o que ela digitar ali.
    if (cpfConferidoNaSessao) return true;
    final barra = ScaffoldMessenger.of(context);
    void avisar(String texto) => barra
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(texto)));
    final ResultadoCpf? r;
    try {
      r = await conferirCpfGuardado();
    } on ErroLogin catch (e) {
      avisar(e.mensagem);
      return false;
    }
    if (!context.mounted) return false;
    if (r == null) return true;
    switch (r.situacao) {
      case SituacaoCpf.aprovado:
        if (r.menor) {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const MenorDeIdadePage()));
          return false;
        }
        cpfConferidoNaSessao = true;
        return true;
      case SituacaoCpf.naoBate:
        break;
      case SituacaoCpf.limite:
        avisar('Muitas consultas de CPF hoje. Tente amanhã.');
        return false;
      case SituacaoCpf.duvida:
        avisar('Não conseguimos confirmar seu CPF. Fale com a gente na Ajuda.');
        return false;
      case SituacaoCpf.erro:
        avisar('Não deu para conferir agora. Tente em instantes.');
        return false;
    }
  }
  final ok = await mostrarFolha<bool>(
    context,
    builder: (_) => QuaseLa(servico: servico, celular: null),
  );
  if (ok == true) cpfConferidoNaSessao = true;
  return ok == true;
}

/// Fase 1: passo 1 com e-mail e código de verdade (RN-02).
class _FaltaPoucoEmail extends StatefulWidget {
  const _FaltaPoucoEmail({required this.servico});

  final String servico;

  @override
  State<_FaltaPoucoEmail> createState() => _FaltaPoucoEmailState();
}

class _FaltaPoucoEmailState extends State<_FaltaPoucoEmail> {
  final _email = TextEditingController();
  String? _erro;

  bool get _valido =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim());

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (!_valido) return;
    final destino = _email.text.trim();
    final nav = Navigator.of(context);
    // A tela do código abre na hora; o envio segue por trás.
    final envio = login.enviarCodigo(destino);
    final ok = await nav.push<bool>(
      MaterialPageRoute(
        builder: (_) => CodigoPage.email(
          destino: destino,
          envio: envio,
          entrarNoServidor: true,
          onConfirmado: (ctx) => Navigator.of(ctx).pop(true),
        ),
      ),
    );
    if (ok == true) nav.pop(destino);
  }

  @override
  Widget build(BuildContext context) => _folha(context, [
    const Text('Falta pouco', style: TatuTexto.tituloFolha),
    const SizedBox(height: 4),
    Text(
      'Só o necessário para o ${widget.servico.toLowerCase()} falar com '
      'você.',
      style: TatuTexto.corpo,
    ),
    const SizedBox(height: TatuMedidas.entreSecoes),
    TatuField(
      tipo: CampoTexto.email,
      label: 'Seu e-mail',
      hintText: 'ana@email.com',
      controller: _email,
      keyboardType: TextInputType.emailAddress,
      autofillHints: const [AutofillHints.email],
      errorText: _erro,
      onChanged: (_) => setState(() => _erro = null),
      onSubmitted: (_) => _enviar(),
    ),
    const SizedBox(height: TatuMedidas.entreItens + 4),
    FilledButton(
      onPressed: _valido ? _enviar : null,
      child: const Text('Enviar código por e-mail'),
    ),
    const SizedBox(height: TatuMedidas.entreItens),
    const _SemSenha(),
  ]);
}

/// "Sem senha. Você entra sempre pelo código."
class _SemSenha extends StatelessWidget {
  const _SemSenha();

  @override
  Widget build(BuildContext context) => const Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Icon(TablerIcons.lock, size: 14, color: TatuColors.textSecondary),
      SizedBox(width: 6),
      Flexible(
        child: Text(
          'Sem senha. Você entra sempre pelo código.',
          style: TatuTexto.nota,
        ),
      ),
    ],
  );
}

Widget _folha(BuildContext context, List<Widget> filhos) => Padding(
  padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
  child: SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        TatuMedidas.margemCadastro,
        10,
        TatuMedidas.margemCadastro,
        TatuMedidas.base,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AlcaFolha(),
          const SizedBox(height: TatuMedidas.entreSecoes),
          ...filhos,
        ],
      ),
    ),
  ),
);

class _FaltaPouco extends StatefulWidget {
  const _FaltaPouco({required this.servico});

  final String servico;

  @override
  State<_FaltaPouco> createState() => _FaltaPoucoState();
}

class _FaltaPoucoState extends State<_FaltaPouco> {
  final _celular = TextEditingController();

  @override
  void dispose() {
    _celular.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (!CampoCelular.completo(_celular.text)) return;
    final nav = Navigator.of(context);
    final ok = await nav.push<bool>(
      MaterialPageRoute(
        builder: (_) => CodigoPage(
          destino: _celular.text,
          onConfirmado: (ctx) => Navigator.of(ctx).pop(true),
        ),
      ),
    );
    if (ok == true) nav.pop(_celular.text);
  }

  @override
  Widget build(BuildContext context) => _folha(context, [
    const Text('Falta pouco', style: TatuTexto.tituloFolha),
    const SizedBox(height: 4),
    Text(
      'Só o necessário para o ${widget.servico.toLowerCase()} falar com '
      'você.',
      style: TatuTexto.corpo,
    ),
    const SizedBox(height: TatuMedidas.entreSecoes),
    CampoCelular(
      label: 'Seu celular',
      controller: _celular,
      onChanged: (_) => setState(() {}),
      onSubmitted: (_) => _enviar(),
    ),
    const SizedBox(height: TatuMedidas.entreItens + 4),
    FilledButton(
      onPressed: CampoCelular.completo(_celular.text) ? _enviar : null,
      child: const Text('Enviar código por SMS'),
    ),
    const SizedBox(height: TatuMedidas.entreItens),
    const _SemSenha(),
  ]);
}

/// "14/03/1992" → data (nula se não existir).
DateTime? lerData(String texto) {
  final d = soDigitos(texto);
  if (d.length != 8) return null;
  final dia = int.parse(d.substring(0, 2));
  final mes = int.parse(d.substring(2, 4));
  final ano = int.parse(d.substring(4));
  final data = DateTime(ano, mes, dia);
  return data.day == dia && data.month == mes && ano > 1900 ? data : null;
}

/// Passo 2 "Quase lá" (público para as capturas).
class QuaseLa extends StatefulWidget {
  const QuaseLa({super.key, required this.servico, required this.celular});

  final String servico;

  /// Nulo = Fase 1 (conta de verdade, entrou pelo e-mail).
  final String? celular;

  @override
  State<QuaseLa> createState() => _QuaseLaState();
}

class _QuaseLaState extends State<QuaseLa> {
  final _cpf = TextEditingController();
  final _nascimento = TextEditingController();
  late final _complemento = TextEditingController(
    text: enderecos.atual?.complemento ?? '',
  );
  String? _erro;
  bool _consultando = false;
  bool _naoBate = false;

  @override
  void initState() {
    super.initState();
    // RN-274: o endereço vem do GPS (sem endereço ainda, tenta ler).
    if (enderecos.atual == null) {
      WidgetsBinding.instance.addPostFrameCallback(
        // #407: sem trazer o aviso do celular de volta.
        (_) => ondeEstou.podeLer().then((pode) {
          if (pode && enderecos.atual == null) {
            enderecos.usarLocalizacao(sozinho: true).ignore();
          }
        }).ignore(),
      );
    }
  }

  late final _termos = TapGestureRecognizer()
    ..onTap = () => _abrir(TipoDocumento.termos);
  late final _privacidade = TapGestureRecognizer()
    ..onTap = () => _abrir(TipoDocumento.politica);

  void _abrir(TipoDocumento t) =>
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => DocumentoLegalPage(tipo: t)));

  @override
  void dispose() {
    _cpf.dispose();
    _nascimento.dispose();
    _complemento.dispose();
    _termos.dispose();
    _privacidade.dispose();
    super.dispose();
  }

  /// RN-327: "Chamar" só libera com rua e número confirmados.
  bool get _completo =>
      cpfValido(_cpf.text) &&
      lerData(_nascimento.text) != null &&
      CampoEndereco.pronto(enderecos.atual);

  /// RN-274: o complemento vai junto com o endereço do pedido (e o
  /// endereço fica na conta, no servidor).
  void _guardarComplemento() {
    final a = enderecos.atual;
    if (a != null) {
      enderecos.usar(a.copyWith(complemento: _complemento.text.trim()));
    }
  }

  Future<void> _chamar() async {
    if (!_completo || _consultando) return;
    // RN-274: 3 erros de CPF e data bloqueiam por 15 minutos.
    if (limitesUso.cpfBloqueado) {
      setState(() => _erro = 'Muitas tentativas. Tente em 15 minutos.');
      return;
    }
    final String primeiroNome;
    if (widget.celular == null) {
      final nascimento = lerData(_nascimento.text)!;
      // RN-110: a data já diz a idade (o servidor confere de novo).
      if (!RegrasIdade.maiorDeIdade(nascimento)) {
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const MenorDeIdadePage()));
        return;
      }
      setState(() => _consultando = true);
      // RN-111/RN-357 (#199): o servidor confere CPF e nascimento na
      // Receita antes de guardar. Falha nunca deixa passar.
      final String? nomeReceita;
      try {
        final r = await conferirCpfNaReceita(_cpf.text, nascimento);
        if (!mounted) return;
        if (r != null && r.situacao != SituacaoCpf.aprovado) {
          if (r.situacao == SituacaoCpf.naoBate) limitesUso.erroCpf();
          setState(() {
            _consultando = false;
            // C1: texto vermelho no lugar da nota e os dois campos marcados.
            _naoBate = r.situacao == SituacaoCpf.naoBate;
            _erro = switch (r.situacao) {
              SituacaoCpf.naoBate => null,
              SituacaoCpf.limite =>
                'Muitas consultas de CPF hoje. Tente amanhã.',
              SituacaoCpf.duvida =>
                'Não conseguimos confirmar seu CPF. Confira os dados.',
              _ => 'Não deu para conferir agora. Tente em instantes.',
            };
          });
          return;
        }
        if (r != null && r.menor) {
          // RN-110: a Receita diz que é menor.
          setState(() => _consultando = false);
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const MenorDeIdadePage()));
          return;
        }
        nomeReceita = r?.nome;
      } on ErroLogin catch (e) {
        if (mounted) {
          setState(() {
            _consultando = false;
            _erro = e.mensagem;
          });
        }
        return;
      }
      try {
        await login.chamarFuncao('salvar_meus_dados', {
          'p_nome': ?nomeReceita,
          'p_cpf': soDigitos(_cpf.text),
          'p_nascimento':
              '${nascimento.year.toString().padLeft(4, '0')}-'
              '${nascimento.month.toString().padLeft(2, '0')}-'
              '${nascimento.day.toString().padLeft(2, '0')}',
        });
      } on ErroLogin catch (e) {
        if (mounted) {
          setState(() {
            _consultando = false;
            _erro = e.mensagem;
          });
        }
        return;
      }
      if (!mounted) return;
      setState(() => _consultando = false);
      conta.definirCpf(_cpf.text);
      primeiroNome = conta.nome;
    } else {
      final nome = await _consultarCpf();
      if (nome == null) return;
      primeiroNome = nome;
    }
    // RN-150: o toque no botão é o aceite.
    await documentosLegais.carregarTodos();
    final termos = documentosLegais.termos;
    final politica = documentosLegais.politica;
    if (termos != null && politica != null) {
      aceites.registrar(
        conta: contaDoAceite(),
        tipo: TipoAceite.cliente,
        termos: termos,
        politica: politica,
      );
    }
    _guardarComplemento();
    canalTatu.cliente.comecar(boasVindasCliente(primeiroNome));
    if (mounted) Navigator.of(context).pop(true);
  }

  /// Testes e capturas: consulta simulada; cria a conta só no aparelho.
  /// Devolve o primeiro nome (nulo = parou aqui).
  Future<String?> _consultarCpf() async {
    setState(() => _consultando = true);
    // RN-111: no app de verdade, quem consulta o Serpro é o servidor.
    final r = await consultaCpf.consultar(
      _cpf.text,
      lerData(_nascimento.text)!,
    );
    if (!mounted) return null;
    setState(() => _consultando = false);
    if (r == null) {
      limitesUso.erroCpf();
      setState(() => _naoBate = true);
      return null;
    }
    if (!r.maior) {
      // RN-110.
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const MenorDeIdadePage()));
      return null;
    }
    final partes = r.nome.split(' ');
    conta.criarPeloChamar(
      celular: widget.celular!,
      cpf: _cpf.text,
      nome: partes.first,
      sobrenome: partes.skip(1).join(' '),
    );
    return partes.first;
  }

  @override
  Widget build(BuildContext context) {
    const link = TextStyle(
      fontWeight: FontWeight.w600,
      color: TatuColors.textPrimary,
    );
    return _folha(context, [
      const Text('Quase lá', style: TatuTexto.tituloFolha),
      const SizedBox(height: 4),
      if (_naoBate)
        Text(
          'CPF e data de nascimento não batem com a Receita.',
          style: TatuTexto.nota.copyWith(color: TatuColors.danger),
        )
      else
        const Text(
          'Seu nome e sua idade vêm do CPF, direto da Receita.',
          style: TatuTexto.nota,
        ),
      const SizedBox(height: TatuMedidas.entreItens),
      TatuField(
        label: 'CPF',
        hintText: '000.000.000-00',
        controller: _cpf,
        keyboardType: TextInputType.number,
        errorText: _naoBate ? '' : null,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          MascaraFormatter('###.###.###-##'),
        ],
        onChanged: (_) => setState(() {
          _erro = null;
          _naoBate = false;
        }),
      ),
      const SizedBox(height: TatuMedidas.entreItens),
      TatuField(
        label: 'Data de nascimento',
        hintText: 'dd/mm/aaaa',
        controller: _nascimento,
        keyboardType: TextInputType.number,
        errorText: _erro ?? (_naoBate ? '' : null),
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          MascaraFormatter('##/##/####'),
        ],
        onChanged: (_) => setState(() {
          _erro = null;
          _naoBate = false;
        }),
      ),
      const SizedBox(height: TatuMedidas.entreItens),
      // RN-274: endereço do GPS, "Alterar" (RN-327) e complemento.
      ListenableBuilder(
        listenable: enderecos,
        builder: (context, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CampoEndereco(
              endereco: enderecos.atual,
              complemento: _complemento,
              onAlterar: () => abrirOndeServico(context),
            ),
            const SizedBox(height: TatuMedidas.entreItens + 4),
            FilledButton(
              onPressed: _completo && !_consultando ? _chamar : null,
              child: Text('Chamar ${widget.servico.toLowerCase()}'),
            ),
          ],
        ),
      ),
      const SizedBox(height: TatuMedidas.entreItens),
      Text.rich(
        TextSpan(
          text: 'Ao continuar, você aceita os ',
          children: [
            TextSpan(text: 'Termos', style: link, recognizer: _termos),
            const TextSpan(text: ' e a '),
            TextSpan(
              text: 'Privacidade',
              style: link,
              recognizer: _privacidade,
            ),
            const TextSpan(text: '.'),
          ],
        ),
        textAlign: TextAlign.center,
        style: TatuTexto.nota,
      ),
    ]);
  }
}
