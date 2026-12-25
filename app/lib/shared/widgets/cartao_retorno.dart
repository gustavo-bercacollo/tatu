import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../core/theme/tatu_colors.dart';
import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import '../../data/arquivos_servidor.dart';
import '../../data/codigo_porta.dart' show RegrasCodigo;
import '../../data/meus_retornos.dart';
import '../../data/retorno_v98.dart';
import 'avatar_iniciais.dart';
import 'barrinhas_retorno.dart';

/// RN-207: o card do retorno na Atividade, um só, igual para cliente e
/// profissional, em todos os estados. Tocar nele abre a página ([onAbrir]).
class CartaoDoRetorno extends StatelessWidget {
  const CartaoDoRetorno({
    super.key,
    required this.retorno,
    required this.agora,
    required this.onAbrir,
    this.onAcao,
    this.onCodigo,
    this.codigoErrado = false,
    this.minutos,
    this.caminho,
  });

  final Retorno retorno;
  final DateTime agora;
  final VoidCallback onAbrir;

  /// Nulo enquanto uma ação está indo para o servidor.
  final ValueChanged<AcaoRetorno>? onAcao;

  /// O profissional digitou os 4 números.
  final ValueChanged<String>? onCodigo;
  final bool codigoErrado;

  /// Em "a caminho": minutos até chegar e parte do trajeto já feita.
  final int? minutos;
  final double? caminho;

  @override
  Widget build(BuildContext context) {
    final r = retorno;
    final f = frasesDoRetorno(r, agora, minutos: minutos);
    return Material(
      color: TatuColors.bg,
      borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onAbrir,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, baseDosBotoes(f.botoes)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  AvatarIniciais(
                    nome: r.outroNome,
                    foto: r.outroFoto,
                    tamanho: 40,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.outroNome,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TatuTexto.opcao.copyWith(fontSize: 15),
                        ),
                        Text(
                          r.estado == EstadoRetorno.dinheiroPedido
                              ? 'Dinheiro de volta'
                              : 'Retorno · sem custo',
                          style: TatuTexto.apoioMenor,
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    TablerIcons.chevron_right,
                    size: 18,
                    color: TatuColors.chevron,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              BarrinhasRetorno(etapas: etapasDoRetorno(r, caminho: caminho)),
              const SizedBox(height: 14),
              ConteudoRetorno(
                retorno: r,
                frases: f,
                onAcao: onAcao,
                onCodigo: onCodigo,
                codigoErrado: codigoErrado,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Espaço embaixo do cartão: o texto de um link já tem folga própria.
double baseDosBotoes(List<BotaoRetorno> b) =>
    b.isNotEmpty &&
        (b.last.estilo == EstiloBotaoRetorno.link ||
            b.last.estilo == EstiloBotaoRetorno.linkCinza)
    ? 2
    : 16;

/// O miolo do card e da página: a frase, o que a pessoa precisa saber, o
/// código e os botões. Os dois mostram sempre a mesma coisa.
class ConteudoRetorno extends StatelessWidget {
  const ConteudoRetorno({
    super.key,
    required this.retorno,
    required this.frases,
    required this.onAcao,
    this.onCodigo,
    this.codigoErrado = false,
    this.pagina = false,
    this.antesDosBotoes,
    this.fotosAgora,
  });

  final Retorno retorno;
  final FrasesRetorno frases;
  final ValueChanged<AcaoRetorno>? onAcao;
  final ValueChanged<String>? onCodigo;
  final bool codigoErrado;

  /// Letras e botões da página, e os botões que só ela tem.
  final bool pagina;

  /// Fotos e estrelas da página.
  final Widget? antesDosBotoes;

  /// RN-265: as fotos de agora, no lugar do botão "Mandar foto de agora".
  final Widget? fotosAgora;

  @override
  Widget build(BuildContext context) {
    final f = frases;
    // Na página do profissional, o que acontece sem resposta vem junto do
    // prazo (telas 30 e 18); nos outros casos, embaixo, com o escudo.
    final junto = pagina && f.responda != null && f.texto.isEmpty
        ? f.nota
        : null;
    final botoes = [
      ...f.botoes,
      if (pagina)
        for (final b in f.naPagina)
          if (fotosAgora == null || b.acao != AcaoRetorno.mandarFoto) b,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            f.titulo,
            style: pagina ? TatuTexto.frasePagina : TatuTexto.fraseCard,
          ),
        ),
        if (f.responda != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(
                    TablerIcons.clock,
                    size: 16,
                    color: TatuColors.warningTexto,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    f.responda!,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: TatuColors.warningTexto,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (f.texto.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              f.texto,
              style: pagina ? TatuTexto.apoioPagina : TatuTexto.apoioCard,
            ),
          ),
        if (junto != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(junto, style: TatuTexto.apoioCard),
          ),
        if (!pagina && f.mostrarProblema)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: ProblemaRetorno(retorno: retorno, lado: 52),
          ),
        if (retorno.codigo case final codigo?) ...[
          const SizedBox(height: 14),
          Semantics(
            label: 'Código ${codigo.split('').join(' ')}',
            excludeSemantics: true,
            child: _Caixinhas(numeros: codigo),
          ),
        ],
        if (f.digitarCodigo) ...[
          const SizedBox(height: 14),
          CampoCodigoRetorno(
            key: ValueKey('codigo-${retorno.id}'),
            comQuem:
                'com ${PessoaRetorno(retorno.outroNome, retorno.outroGenero).aoMeio}',
            errado: codigoErrado,
            bloqueado: retorno.codigoBloqueado,
            onPronto: onCodigo,
          ),
        ],
        ?antesDosBotoes,
        if (fotosAgora case final fotos?)
          Padding(padding: const EdgeInsets.only(top: 13), child: fotos),
        BotoesRetorno(botoes: botoes, onAcao: onAcao),
        if (pagina && junto == null && f.nota != null) ...[
          SizedBox(height: baseDosBotoes(botoes)),
          const Divider(height: 1, thickness: 1, color: TatuColors.trilho),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                TablerIcons.shield_check,
                size: 18,
                color: TatuColors.textoApoio,
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(f.nota!, style: TatuTexto.apoioMenor)),
            ],
          ),
        ],
      ],
    );
  }
}

/// Os botões do estado: preto; preto e cinza lado a lado ("Ficou / Ainda
/// não"); e os que são só texto, embaixo.
class BotoesRetorno extends StatelessWidget {
  const BotoesRetorno({super.key, required this.botoes, required this.onAcao});

  final List<BotaoRetorno> botoes;
  final ValueChanged<AcaoRetorno>? onAcao;

  @override
  Widget build(BuildContext context) {
    bool cheio(BotaoRetorno b) =>
        b.estilo == EstiloBotaoRetorno.principal ||
        b.estilo == EstiloBotaoRetorno.secundario;
    final cheios = botoes.where(cheio).toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (cheios.isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              for (final (i, b) in cheios.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: _cheio(b)),
              ],
            ],
          ),
          if (cheios.length < botoes.length) const SizedBox(height: 6),
        ],
        for (final b in botoes)
          if (!cheio(b)) LinkRetorno(botao: b, onAcao: onAcao),
      ],
    );
  }

  Widget _cheio(BotaoRetorno b) {
    final preto = b.estilo == EstiloBotaoRetorno.principal;
    final toque = onAcao == null ? null : () => onAcao!(b.acao);
    return FilledButton(
      onPressed: toque,
      style: FilledButton.styleFrom(
        backgroundColor: preto ? TatuColors.action : TatuColors.celula,
        foregroundColor: preto ? TatuColors.onAction : TatuColors.textPrimary,
        minimumSize: const Size.fromHeight(TatuMedidas.alturaBotaoRetorno),
        // Toque de 48, mesmo com o botão menor.
        tapTargetSize: MaterialTapTargetSize.padded,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (b.camera) ...[
            const Icon(TablerIcons.camera, size: 20),
            const SizedBox(width: 8),
          ],
          Flexible(child: Text(b.texto, textAlign: TextAlign.center)),
        ],
      ),
    );
  }
}

/// "Mudar horário", "Pedir revisão", "Prefiro meu dinheiro de volta".
class LinkRetorno extends StatelessWidget {
  const LinkRetorno({super.key, required this.botao, required this.onAcao});

  final BotaoRetorno botao;
  final ValueChanged<AcaoRetorno>? onAcao;

  @override
  Widget build(BuildContext context) {
    final cinza = botao.estilo == EstiloBotaoRetorno.linkCinza;
    // A espera na porta ainda corre: só mostra o tempo (RN-81).
    final espera = cinza && botao.acao == AcaoRetorno.ninguemAtende;
    return TextButton(
      onPressed: onAcao == null || espera ? null : () => onAcao!(botao.acao),
      style: TextButton.styleFrom(
        foregroundColor: cinza ? TatuColors.textoApoio : TatuColors.textPrimary,
        disabledForegroundColor: cinza
            ? TatuColors.textoApoio
            : TatuColors.textDisabled,
        minimumSize: const Size.fromHeight(TatuMedidas.alturaCelula),
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
      child: Text(botao.texto, textAlign: TextAlign.center),
    );
  }
}

/// O problema: a foto, o motivo e o que a pessoa escreveu.
class ProblemaRetorno extends StatelessWidget {
  const ProblemaRetorno({
    super.key,
    required this.retorno,
    this.lado = TatuMedidas.fotoProblema,
  });

  final Retorno retorno;
  final double lado;

  @override
  Widget build(BuildContext context) {
    final foto = retorno.fotos.firstOrNull;
    return Row(
      children: [
        if (foto != null) ...[
          FotoDoRetorno(foto: foto, largura: lado, altura: lado),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                retorno.motivo.isEmpty ? 'Outro motivo' : retorno.motivo,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (retorno.descricao.isNotEmpty)
                Text(
                  '“${retorno.descricao}”',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TatuTexto.apoioCard,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

final _baixadas = <String, Future<Uint8List?>>{};

/// Ao sair da conta: as fotos dos retornos não ficam no aparelho.
void esquecerFotosDoRetorno() => _baixadas.clear();

/// A foto do retorno: a que saiu deste aparelho ou a do servidor.
Future<Uint8List?> baixarFotoDoRetorno(String caminho) {
  if (meusRetornos.imagemMinha(caminho) case final b?) {
    return SynchronousFuture(b);
  }
  final a = arquivos;
  if (a == null) return SynchronousFuture(null);
  return _baixadas.putIfAbsent(caminho, () async {
    try {
      return await a.baixar('retornos', caminho);
    } catch (_) {
      _baixadas.remove(caminho);
      return null;
    }
  });
}

/// Foto de prova do retorno. Sem a imagem (fluxo antigo ou sem internet),
/// o quadro cinza com o ícone.
class FotoDoRetorno extends StatelessWidget {
  const FotoDoRetorno({
    super.key,
    required this.foto,
    required this.altura,
    this.largura,
    this.etiqueta,
  });

  final FotoRetorno foto;
  final double altura;
  final double? largura;

  /// "Antes", "Agora" ou "Hoje, 9:40".
  final String? etiqueta;

  @override
  Widget build(BuildContext context) {
    final caminho = foto.caminho;
    return Semantics(
      image: true,
      label: etiqueta == null ? 'Foto do problema' : 'Foto: $etiqueta',
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(
          etiqueta == null ? TatuMedidas.raioCaixaHora : TatuMedidas.raioCaixa,
        ),
        child: SizedBox(
          width: largura,
          height: altura,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(
                color: TatuColors.circle,
                child: Icon(
                  TablerIcons.photo,
                  size: 22,
                  color: TatuColors.textSecondary,
                ),
              ),
              if (caminho != null)
                FutureBuilder<Uint8List?>(
                  future: baixarFotoDoRetorno(caminho),
                  builder: (_, s) => s.data == null
                      ? const SizedBox.shrink()
                      : Image.memory(
                          s.data!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                ),
              if (etiqueta != null)
                Positioned(
                  left: 8,
                  bottom: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: TatuColors.etiquetaFoto,
                      borderRadius: BorderRadius.circular(
                        TatuMedidas.raioCampo,
                      ),
                    ),
                    child: Text(
                      etiqueta!,
                      style: TatuTexto.selo.copyWith(
                        color: TatuColors.onAction,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// As 4 caixinhas do código.
class _Caixinhas extends StatelessWidget {
  const _Caixinhas({required this.numeros, this.cursor = -1, this.borda});

  final String numeros;

  /// Qual caixinha está esperando o número (-1 = nenhuma).
  final int cursor;

  /// Vermelho quando o código está errado.
  final Color? borda;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      children: [
        for (var i = 0; i < RegrasCodigo.digitos; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Container(
            width: TatuMedidas.larguraCodigo,
            height: TatuMedidas.alturaCodigo,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: TatuColors.surfaceGrouped,
              borderRadius: BorderRadius.circular(TatuMedidas.raioCodigo),
              border: borda != null || i == cursor
                  ? Border.all(color: borda ?? TatuColors.action, width: 2)
                  : null,
            ),
            child: i == cursor
                ? Container(width: 2, height: 24, color: TatuColors.verified)
                : Text(
                    i < numeros.length ? numeros[i] : '',
                    textScaler: TextScaler.noScaling,
                    style: TatuTexto.digito.copyWith(fontSize: 30),
                  ),
          ),
        ],
      ],
    ),
  );
}

/// RN-39: o profissional digita o código no próprio card. No quarto número
/// já confere; errado, limpa para tentar de novo.
class CampoCodigoRetorno extends StatefulWidget {
  const CampoCodigoRetorno({
    super.key,
    required this.onPronto,
    required this.comQuem,
    this.errado = false,
    this.bloqueado = false,
  });

  final ValueChanged<String>? onPronto;

  /// "com a Ana".
  final String comQuem;
  final bool errado;
  final bool bloqueado;

  @override
  State<CampoCodigoRetorno> createState() => _CampoCodigoRetornoState();
}

class _CampoCodigoRetornoState extends State<CampoCodigoRetorno> {
  final _texto = TextEditingController();
  final _foco = FocusNode();

  @override
  void didUpdateWidget(CampoCodigoRetorno antes) {
    super.didUpdateWidget(antes);
    // Voltou do servidor sem ter andado: errado, começa de novo.
    if (antes.onPronto == null &&
        widget.onPronto != null &&
        _texto.text.length == RegrasCodigo.digitos) {
      _texto.clear();
    }
  }

  @override
  void dispose() {
    _texto.dispose();
    _foco.dispose();
    super.dispose();
  }

  void _mudou(String s) {
    setState(() {});
    if (s.length == RegrasCodigo.digitos) widget.onPronto?.call(s);
  }

  @override
  Widget build(BuildContext context) {
    final aberto = widget.onPronto != null && !widget.bloqueado;
    final vermelho = widget.bloqueado || (widget.errado && _texto.text.isEmpty);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          children: [
            ExcludeSemantics(
              child: _Caixinhas(
                numeros: _texto.text,
                cursor: aberto && _texto.text.length < RegrasCodigo.digitos
                    ? _texto.text.length
                    : -1,
                borda: vermelho ? TatuColors.danger : null,
              ),
            ),
            // O campo de verdade fica por cima, invisível: teclado, colar e
            // leitor de tela funcionam como em qualquer campo.
            Positioned.fill(
              child: Opacity(
                opacity: 0,
                alwaysIncludeSemantics: true,
                child: Semantics(
                  label: 'Código de 4 números',
                  child: TextField(
                    controller: _texto,
                    focusNode: _foco,
                    // Enquanto confere, o campo continua ligado (sem aceitar
                    // números): apagado, fecharia o teclado, e o código
                    // errado pediria outro toque.
                    enabled: aberto || (!widget.bloqueado && _foco.hasFocus),
                    keyboardType: TextInputType.number,
                    autocorrect: false,
                    enableSuggestions: false,
                    showCursor: false,
                    enableInteractiveSelection: false,
                    expands: true,
                    maxLines: null,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(RegrasCodigo.digitos),
                      if (!aberto)
                        TextInputFormatter.withFunction((antes, _) => antes),
                    ],
                    onChanged: _mudou,
                  ),
                ),
              ),
            ),
          ],
        ),
        if (vermelho)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                widget.bloqueado
                    ? 'Código incorreto ${RegrasCodigo.tentativas} vezes. Por '
                          'segurança, novas tentativas estão bloqueadas.'
                    : 'Código incorreto. Confira ${widget.comQuem}.',
                textAlign: TextAlign.center,
                style: TatuTexto.apoioMenor.copyWith(
                  color: TatuColors.dangerTexto,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
