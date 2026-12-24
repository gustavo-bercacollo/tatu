import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import 'buscar_endereco_page.dart' show semResultado;
import '../../../data/conexao.dart';
import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/enderecos.dart';
import '../../../data/exemplos.dart';
import '../../../data/mapas.dart';
import '../../../data/onde_estou.dart';
import '../../../shared/widgets/campo_busca.dart';
import '../../../shared/widgets/folha.dart';
import '../../../shared/widgets/linha_icone.dart';
import 'confirmar_endereco_page.dart';
import 'icone_endereco.dart';
import 'localizacao_desativada_page.dart';

/// RN-327: folha "Onde vai ser o serviço?", aberta pelo endereço no topo
/// da Home e pelo "Alterar" do cadastro e do pedido. Busca por rua e
/// número, "Usar localização atual" com a rua do GPS, endereços salvos e
/// "Não achou? Ajuste o pino no mapa".
Future<void> abrirOndeServico(BuildContext context) {
  final nav = Navigator.of(context);
  return mostrarFolha<void>(
    context,
    alturaRelativa: 0.9,
    builder: (ctx) => OndeServico(
      // Fecha a folha e abre a próxima tela na pilha de quem abriu.
      ir: (tela) {
        Navigator.of(ctx).pop();
        nav.push(MaterialPageRoute(builder: (_) => tela));
      },
    ),
  );
}

/// Conteúdo da folha (público para as capturas).
class OndeServico extends StatefulWidget {
  const OndeServico({super.key, required this.ir});

  final void Function(Widget tela) ir;

  @override
  State<OndeServico> createState() => _OndeServicoState();
}

class _OndeServicoState extends State<OndeServico> {
  final _busca = TextEditingController();

  /// Resultados do serviço de mapas para [_buscado].
  List<ResultadoEndereco> _resultados = const [];
  String _buscado = '';
  bool _buscando = false;

  /// Issue #168: não deu para buscar; a internet voltou, busca de novo.
  bool _falhou = false;

  void _mudouConexao() {
    if (!mounted) return;
    final texto = _busca.text.trim();
    if (!conexao.semInternet && _falhou && texto.length >= 3) {
      _buscar(texto).ignore();
    } else {
      setState(() {});
    }
  }

  bool _escolhendo = false;

  /// Lendo o GPS para "Usar localização atual" ou "Não achou?".
  bool _localizando = false;
  Timer? _espera;

  @override
  void initState() {
    super.initState();
    conexao.addListener(_mudouConexao);
    // RN-327: a rua do GPS já aparece em "Usar localização atual".
    if (enderecos.gps == null) {
      WidgetsBinding.instance.addPostFrameCallback(
        // #407: sem trazer o aviso do celular de volta.
        (_) => ondeEstou.podeLer().then((pode) {
          if (pode) enderecos.lerGps(sozinho: true).ignore();
        }).ignore(),
      );
    }
  }

  @override
  void dispose() {
    conexao.removeListener(_mudouConexao);
    _espera?.cancel();
    _busca.dispose();
    super.dispose();
  }

  void _fechar() => Navigator.of(context).pop();

  /// Busca depois de uma pausa na digitação (o Google cobra por busca).
  void _digitou(String _) {
    _espera?.cancel();
    final texto = _busca.text.trim();
    setState(() => _buscando = texto.length >= 3);
    if (texto.length < 3) return;
    if (mapas is MapasExemplo) {
      _buscar(texto);
    } else {
      _espera = Timer(const Duration(milliseconds: 400), () => _buscar(texto));
    }
  }

  Future<void> _buscar(String texto) async {
    var r = const <ResultadoEndereco>[];
    var falhou = false;
    try {
      r = await enderecos.buscar(texto);
    } on ErroMapas {
      falhou = true;
    }
    if (!mounted || _busca.text.trim() != texto) return;
    setState(() {
      _resultados = r;
      _falhou = falhou;
      _buscado = texto;
      _buscando = false;
    });
  }

  /// Resultado escolhido: pega a posição (para saber quem está perto) e
  /// usa sem salvar.
  Future<void> _escolher(ResultadoEndereco r) async {
    if (_escolhendo) return;
    setState(() => _escolhendo = true);
    final d = await mapas.detalhar(r);
    if (!mounted) return;
    setState(() => _escolhendo = false);
    if (d == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Não deu para achar esse endereço. Tente de novo.'),
          ),
        );
      return;
    }
    enderecos.usarResultado(d);
    _fechar();
  }

  /// Issue #98 (RN-274/RN-327): a rua do GPS com número é usada na hora;
  /// sem rua ou sem número, abre o pino no ponto do GPS para confirmar.
  /// Nunca deixa o endereço vazio.
  Future<void> _usarLocalizacao() async {
    if (_localizando) return;
    if (Exemplos.ligados) {
      if (await enderecos.usarLocalizacao()) {
        if (mounted) _fechar();
      } else {
        widget.ir(const LocalizacaoDesativadaPage());
      }
      return;
    }
    setState(() => _localizando = true);
    final g = await enderecos.lerGps();
    if (!mounted) return;
    setState(() => _localizando = false);
    if (g == null) {
      widget.ir(const LocalizacaoDesativadaPage());
      return;
    }
    final rua = g.rua;
    if (rua != null && temNumero(rua.rua)) {
      enderecos.usarResultado(rua);
      _fechar();
      return;
    }
    widget.ir(
      ConfirmarEnderecoPage(
        resultado: ResultadoEndereco(
          rua?.rua ?? '',
          rua?.bairro ?? '',
          rua?.cidade ?? '',
          lat: g.lat,
          lng: g.lng,
        ),
        voltar: 1,
      ),
    );
  }

  /// "Não achou?": o pino no mapa, a partir do melhor ponto que já
  /// temos (resultado, GPS, o endereço em uso ou o GPS lido agora). Sem
  /// nada, abre no centro da cidade padrão: nunca deixa de abrir.
  Future<void> _ajustarPino(List<ResultadoEndereco> resultados) async {
    if (_localizando) return;
    final a = enderecos.atual;
    var base =
        resultados.firstOrNull ??
        enderecos.gps ??
        (a == null || a.rua.isEmpty
            ? null
            : ResultadoEndereco(
                a.rua,
                a.bairro,
                a.cidade,
                lat: a.lat,
                lng: a.lng,
              ));
    if (base == null && !Exemplos.ligados) {
      setState(() => _localizando = true);
      final g = await enderecos.lerGps();
      if (!mounted) return;
      setState(() => _localizando = false);
      if (g != null) {
        base = g.rua ?? ResultadoEndereco('', '', '', lat: g.lat, lng: g.lng);
      }
    }
    widget.ir(
      ConfirmarEnderecoPage(
        resultado: base ?? const ResultadoEndereco('', '', ''),
        voltar: 1,
      ),
    );
  }

  static String _embaixo(String bairro, String cidade) =>
      [bairro, cidade].where((x) => x.isNotEmpty).join(' · ');

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: enderecos,
      builder: (context, _) {
        final texto = _busca.text.trim();
        final buscou = texto.length >= 3;
        final resultados = _buscado == texto
            ? _resultados
            : const <ResultadoEndereco>[];
        final salvos = enderecos.salvos;
        final atual = enderecos.atual;
        final gps = enderecos.gps;
        // Issue #161: a alça fica fora da lista e arrasta a folha.
        return FolhaComLista(
          padding: const EdgeInsets.fromLTRB(
            TatuMedidas.margemCadastro,
            10,
            TatuMedidas.margemCadastro,
            TatuMedidas.base,
          ),
          children: [
            const Text('Onde vai ser o serviço?', style: TatuTexto.tituloFolha),
            const SizedBox(height: 16),
            CampoBusca(
              hint: 'Rua e número',
              controller: _busca,
              onChanged: _digitou,
            ),
            const SizedBox(height: TatuMedidas.entreItens),
            LinhaIcone(
              recuo: 0,
              icone: TablerIcons.navigation,
              corIcone: TatuColors.online,
              fundoIcone: TatuColors.onlineSoft,
              titulo: 'Usar localização atual',
              detalhe: _localizando
                  ? 'Procurando você…'
                  : gps == null
                  ? ''
                  : [
                      gps.rua,
                      gps.bairro,
                    ].where((x) => x.isNotEmpty).join(' · '),
              onTap: _usarLocalizacao,
            ),
            const Divider(height: 1, color: TatuColors.hairline),
            if (buscou) ...[
              const _Titulo('RESULTADOS'),
              if (resultados.isEmpty && !_buscando)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    semResultado(falhou: _falhou),
                    style: TatuTexto.detalhe,
                  ),
                ),
              for (var i = 0; i < resultados.length; i++) ...[
                if (i > 0) const DivisorLinha(inicio: 46),
                LinhaIcone(
                  recuo: 0,
                  icone: TablerIcons.map_pin,
                  fundoIcone: TatuColors.bg,
                  corIcone: TatuColors.textSecondary,
                  titulo: resultados[i].rua,
                  detalhe: _embaixo(resultados[i].bairro, resultados[i].cidade),
                  onTap: () => _escolher(resultados[i]),
                ),
              ],
            ] else if (salvos.isNotEmpty) ...[
              const _Titulo('ENDEREÇOS SALVOS'),
              for (var i = 0; i < salvos.length; i++) ...[
                if (i > 0) const DivisorLinha(inicio: 46),
                LinhaIcone(
                  recuo: 0,
                  icone: iconeDoTipo(salvos[i].tipo),
                  titulo: salvos[i].nome,
                  detalhe: salvos[i].rua,
                  direita: salvos[i].id == atual?.id
                      ? const Icon(
                          TablerIcons.check,
                          size: 18,
                          semanticLabel: 'Em uso',
                        )
                      : null,
                  onTap: () {
                    enderecos.usar(salvos[i]);
                    _fechar();
                  },
                ),
              ],
            ],
            const SizedBox(height: TatuMedidas.entreSecoes),
            Center(
              child: TextButton(
                onPressed: () => _ajustarPino(resultados),
                style: TextButton.styleFrom(
                  foregroundColor: TatuColors.textPrimary,
                ),
                child: const Text(
                  'Não achou? Ajuste o pino no mapa',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// "RESULTADOS", "ENDEREÇOS SALVOS".
class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      0,
      TatuMedidas.entreSecoes,
      0,
      TatuMedidas.tituloSecao,
    ),
    child: Text(texto, style: TatuTexto.secao),
  );
}
