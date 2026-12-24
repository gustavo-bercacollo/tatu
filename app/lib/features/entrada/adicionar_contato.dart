import 'package:flutter/material.dart';

import '../../shared/widgets/esqueleto.dart';

import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import '../../data/agenda.dart';
import '../../data/seguranca.dart';
import '../../shared/formatadores.dart';
import '../../shared/widgets/aviso_topo.dart';
import '../../shared/widgets/campo_busca.dart';
import '../../shared/widgets/estado_vazio.dart';
import '../../shared/widgets/folha.dart';
import '../../shared/widgets/grupo_cartao.dart';
import '../../shared/widgets/lista_agrupada.dart';
import '../../shared/widgets/tatu_chip.dart';
import '../../shared/widgets/tatu_field.dart';
import '../../shared/campo_texto.dart';

/// RN-329 (telas 61 a 64): "Adicionar contato" em Contatos de confiança.
/// Adicionou? Mostra o aviso "[Nome] foi adicionada" (RN-374).
Future<void> abrirAdicionarContato(BuildContext context) async {
  final novo = await mostrarFolha<ContatoConfianca>(
    context,
    builder: (_) => const FolhaAdicionarContato(),
  );
  if (novo == null || !context.mounted) return;
  final adicionado = novo.feminino ?? false ? 'adicionada' : 'adicionado';
  mostrarAvisoTopo(
    context,
    tipo: TipoAvisoTopo.certo,
    titulo: '${novo.primeiroNome} foi $adicionado',
    texto: 'Recebeu um SMS avisando.',
  );
}

/// Folha "Adicionar contato" (telas 61 e 63).
class FolhaAdicionarContato extends StatefulWidget {
  const FolhaAdicionarContato({super.key});

  @override
  State<FolhaAdicionarContato> createState() => _FolhaAdicionarContatoState();
}

class _FolhaAdicionarContatoState extends State<FolhaAdicionarContato> {
  final _nome = TextEditingController();
  final _celular = TextEditingController();
  String? _relacao;
  String? _erro;
  bool _enviando = false;

  @override
  void dispose() {
    _nome.dispose();
    _celular.dispose();
    super.dispose();
  }

  bool get _pronto =>
      _nome.text.trim().isNotEmpty &&
      _celular.text.trim().isNotEmpty &&
      _relacao != null;

  String get _botao {
    final primeiro = _nome.text.trim().split(' ').first;
    return primeiro.isEmpty ? 'Adicionar' : 'Adicionar $primeiro';
  }

  Future<void> _daAgenda() async {
    final c = await escolherDaAgenda(context);
    if (c == null || !mounted) return;
    setState(() {
      if (c.nome.isNotEmpty) _nome.text = c.nome;
      _celular.text = formatarCelular(celularSoDigitos(c.numero));
      _erro = null;
    });
  }

  Future<void> _adicionar() async {
    setState(() {
      _enviando = true;
      _erro = null;
    });
    try {
      final novo = await seguranca.adicionar(
        nome: _nome.text,
        celular: _celular.text,
        relacao: _relacao!,
      );
      if (mounted) Navigator.of(context).pop(novo);
    } on ErroContato catch (e) {
      if (mounted) setState(() => _erro = e.mensagem);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final teclado = MediaQuery.viewInsetsOf(context).bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        TatuMedidas.margem,
        0,
        TatuMedidas.margem,
        TatuMedidas.base + teclado,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const AlcaFolha(),
          const Text('Adicionar contato', style: TatuTexto.tituloFolha),
          const SizedBox(height: 16),
          if (agenda.disponivel) ...[
            CartaoAcao(
              icone: const IconeCirculo(
                TablerIcons.address_book,
                fundo: TatuColors.bg,
              ),
              titulo: 'Escolher da agenda',
              fundo: TatuColors.fill,
              onTap: _daAgenda,
            ),
            const SizedBox(height: TatuMedidas.entreItens),
            const _OuDigite(),
            const SizedBox(height: TatuMedidas.entreItens),
          ],
          const _Rotulo('Nome'),
          TatuField(
            controller: _nome,
            tipo: CampoTexto.nome,
            hintText: 'Como você chama',
            textCapitalization: TextCapitalization.words,
            inputFormatters: [NomeSemCaixaAltaFormatter()],
            textInputAction: TextInputAction.next,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: TatuMedidas.entreItens),
          const _Rotulo('Celular'),
          TatuField(
            controller: _celular,
            hintText: '(11) 00000-0000',
            keyboardType: TextInputType.phone,
            errorText: _erro,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              MascaraFormatter(moldeCelular),
            ],
            onChanged: (_) => setState(() => _erro = null),
          ),
          const SizedBox(height: TatuMedidas.entreItens),
          const _Rotulo('Quem é?'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in relacoesContato)
                TatuChip(
                  label: r,
                  pequeno: true,
                  selecionado: _relacao == r,
                  onTap: () => setState(() => _relacao = r),
                ),
            ],
          ),
          const SizedBox(height: TatuMedidas.entreSecoes),
          FilledButton(
            onPressed: _pronto && !_enviando ? _adicionar : null,
            child: _enviando
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: TatuColors.onAction,
                    ),
                  )
                : Text(_botao),
          ),
          const SizedBox(height: TatuMedidas.entreItens),
          const Text(
            'Ela recebe um SMS avisando. Só vê algo seu se você mandar um '
            'alerta ou compartilhar.',
            textAlign: TextAlign.center,
            style: TatuTexto.nota,
          ),
        ],
      ),
    );
  }
}

class _Rotulo extends StatelessWidget {
  const _Rotulo(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(texto, style: TatuTexto.nota),
  );
}

class _OuDigite extends StatelessWidget {
  const _OuDigite();

  @override
  Widget build(BuildContext context) => const Row(
    children: [
      Expanded(child: Divider(color: TatuColors.hairline)),
      Padding(
        padding: EdgeInsets.symmetric(horizontal: 12),
        child: Text('ou digite', style: TatuTexto.nota),
      ),
      Expanded(child: Divider(color: TatuColors.hairline)),
    ],
  );
}

/// Contato escolhido na agenda, já com o número que vai ser usado.
class EscolhaAgenda {
  const EscolhaAgenda(this.nome, this.numero);
  final String nome;
  final String numero;
}

/// RN-329 (tela 62): abre a agenda (permissão só na primeira vez) e, se o
/// contato tiver mais de um número, pergunta qual usar.
Future<EscolhaAgenda?> escolherDaAgenda(BuildContext context) async {
  final ContatoAgenda? c;
  if (agenda.seletorDoSistema) {
    c = await agenda.escolherNoSistema();
  } else {
    c = await Navigator.of(context).push<ContatoAgenda>(
      MaterialPageRoute(builder: (_) => const EscolherContatoPage()),
    );
  }
  if (c == null || c.numeros.isEmpty || !context.mounted) return null;
  if (c.numeros.length == 1) return EscolhaAgenda(c.nome, c.numeros.first);
  final numero = await mostrarFolha<String>(
    context,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(
        TatuMedidas.margem,
        0,
        TatuMedidas.margem,
        TatuMedidas.base,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AlcaFolha(),
          Text(
            'Qual número de ${c!.nome.split(' ').first}?',
            style: TatuTexto.tituloFolha,
          ),
          const SizedBox(height: 16),
          GrupoLista(
            itens: [
              for (final n in c.numeros)
                ItemLista(
                  icone: TablerIcons.device_mobile,
                  texto: n,
                  onTap: () => Navigator.of(ctx).pop(n),
                ),
            ],
          ),
        ],
      ),
    ),
  );
  return numero == null ? null : EscolhaAgenda(c.nome, numero);
}

/// Tela 62: "Escolher contato", com busca e o índice de letras.
class EscolherContatoPage extends StatefulWidget {
  const EscolherContatoPage({super.key});

  @override
  State<EscolherContatoPage> createState() => _EscolherContatoPageState();
}

class _EscolherContatoPageState extends State<EscolherContatoPage> {
  late final Future<List<ContatoAgenda>?> _contatos = agenda.contatos();
  final _busca = TextEditingController();
  final _secoes = <String, GlobalKey>{};

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  static String _letra(String nome) {
    const sem = {
      'Á': 'A', 'À': 'A', 'Â': 'A', 'Ã': 'A', 'É': 'E', 'Ê': 'E', 'Í': 'I', //
      'Ó': 'O', 'Ô': 'O', 'Õ': 'O', 'Ú': 'U', 'Ç': 'C',
    };
    final l = nome.isEmpty ? '#' : nome.substring(0, 1).toUpperCase();
    final s = sem[l] ?? l;
    return RegExp('[A-Z]').hasMatch(s) ? s : '#';
  }

  void _irPara(String letra) {
    final c = _secoes[letra]?.currentContext;
    if (c != null) Scrollable.ensureVisible(c);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TatuColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 56,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(
                        foregroundColor: TatuColors.verified,
                      ),
                      child: const Text(
                        'Cancelar',
                        style: TextStyle(fontSize: 17),
                      ),
                    ),
                  ),
                  const Text('Escolher contato', style: TatuTexto.pergunta),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                TatuMedidas.margem,
                4,
                TatuMedidas.margem,
                TatuMedidas.entreItens,
              ),
              child: CampoBusca(
                hint: 'Buscar',
                controller: _busca,
                onChanged: (_) => setState(() {}),
              ),
            ),
            Expanded(
              child: FutureBuilder<List<ContatoAgenda>?>(
                future: _contatos,
                builder: (context, s) {
                  if (s.connectionState != ConnectionState.done) {
                    return const SingleChildScrollView(
                      physics: NeverScrollableScrollPhysics(),
                      child: EsqueletoLista(itens: 6),
                    );
                  }
                  final todos = s.data;
                  if (todos == null) return const _SemPermissao();
                  final q = _busca.text.trim().toLowerCase();
                  final lista = [
                    for (final c in todos)
                      if (q.isEmpty || c.nome.toLowerCase().contains(q)) c,
                  ];
                  if (lista.isEmpty) {
                    return const EstadoVazio(
                      icone: TablerIcons.address_book,
                      titulo: 'Nenhum contato',
                      texto: 'Nenhum contato com celular na sua agenda.',
                    );
                  }
                  return _lista(lista);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _lista(List<ContatoAgenda> lista) {
    final grupos = <String, List<ContatoAgenda>>{};
    for (final c in lista) {
      grupos.putIfAbsent(_letra(c.nome), () => []).add(c);
    }
    _secoes.clear();
    return Stack(
      children: [
        ListView(
          children: [
            for (final g in grupos.entries) ...[
              Container(
                key: _secoes.putIfAbsent(g.key, GlobalKey.new),
                color: TatuColors.surfaceGrouped,
                padding: const EdgeInsets.fromLTRB(
                  TatuMedidas.margem,
                  6,
                  TatuMedidas.margem,
                  6,
                ),
                child: Text(g.key, style: TatuTexto.secao),
              ),
              for (var i = 0; i < g.value.length; i++) ...[
                if (i > 0)
                  const Divider(
                    height: 1,
                    thickness: 0.5,
                    indent: TatuMedidas.margem,
                    color: TatuColors.hairline,
                  ),
                InkWell(
                  onTap: () => Navigator.of(context).pop(g.value[i]),
                  child: Container(
                    height: TatuMedidas.alturaLinha,
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(
                      horizontal: TatuMedidas.margem,
                    ),
                    child: Text(
                      g.value[i].nome,
                      style: const TextStyle(fontSize: 17),
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
        Positioned(
          right: 4,
          top: 0,
          bottom: 0,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final l in grupos.keys)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _irPara(l),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      child: Text(
                        l,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: TatuColors.verified,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Agenda negada: dá para digitar o contato.
class _SemPermissao extends StatelessWidget {
  const _SemPermissao();

  @override
  Widget build(BuildContext context) => EstadoVazio(
    icone: TablerIcons.address_book_off,
    titulo: 'Sem acesso à agenda',
    texto:
        'Para escolher da agenda, permita o acesso nos Ajustes do '
        'celular. Ou volte e digite o contato.',
    acao: TextButton(
      onPressed: () => Navigator.of(context).pop(),
      child: const Text('Digitar o contato'),
    ),
  );
}
