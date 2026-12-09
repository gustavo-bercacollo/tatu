import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../data/enderecos.dart';
import '../../../data/mapas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../shared/widgets/mapa_pino.dart';
import '../../../shared/widgets/folha.dart';
import '../../../shared/widgets/tatu_chip.dart';
import '../../../shared/widgets/tatu_field.dart';

/// Confirme o endereço: mapa com o pino, complemento e "Salvar como".
/// Issue #98: arrastar o mapa move o ponto; ao parar, a rua do ponto
/// aparece no campo (que pode ser corrigido, ex.: o número).
class ConfirmarEnderecoPage extends StatefulWidget {
  const ConfirmarEnderecoPage({
    super.key,
    required this.resultado,
    this.voltar = 2,
  });

  final ResultadoEndereco resultado;

  /// Quantas telas fecham ao confirmar: 2 vindo da busca (busca + esta),
  /// 1 vindo da folha "Onde vai ser o serviço?" (RN-327).
  final int voltar;

  @override
  State<ConfirmarEnderecoPage> createState() => _ConfirmarEnderecoPageState();
}

class _ConfirmarEnderecoPageState extends State<ConfirmarEnderecoPage> {
  late final _endereco = TextEditingController(text: widget.resultado.rua);
  final _complemento = TextEditingController();
  TipoEndereco _tipo = TipoEndereco.casa;

  /// O ponto escolhido até agora (rua, bairro, cidade e posição).
  late ResultadoEndereco _ponto = widget.resultado;

  /// Procurando a rua do ponto onde o mapa parou.
  bool _procurando = false;
  int _pedido = 0;

  @override
  void initState() {
    super.initState();
    // Sem posição ainda (resultado da busca): pede para o mapa abrir no
    // lugar certo.
    if (_ponto.lat == null && mapas.mapaDeVerdade) {
      mapas.detalhar(_ponto).then((d) {
        if (!mounted || d == null || _ponto.lat != null) return;
        setState(() => _ponto = d);
      });
    }
  }

  /// O mapa parou: a rua do novo ponto (RN-274: sem rua, o campo fica
  /// para a pessoa escrever).
  Future<void> _parou(double lat, double lng) async {
    final antes = _ponto;
    // Ainda esperando a posição do resultado da busca: o mapa parou no
    // ponto provisório, não numa escolha da pessoa.
    if (antes.lat == null && antes.idMapa != null) return;
    if (antes.lat != null &&
        (antes.lat! - lat).abs() < 0.00005 &&
        (antes.lng! - lng).abs() < 0.00005) {
      return;
    }
    final n = ++_pedido;
    setState(() {
      _procurando = true;
      _ponto = ResultadoEndereco(
        antes.rua,
        antes.bairro,
        antes.cidade,
        lat: lat,
        lng: lng,
      );
    });
    final r = await mapas.enderecoDe(lat, lng);
    if (!mounted || n != _pedido) return;
    setState(() {
      _procurando = false;
      if (r != null) {
        _ponto = r;
        _endereco.text = r.rua;
      }
    });
  }

  @override
  void dispose() {
    _endereco.dispose();
    _complemento.dispose();
    super.dispose();
  }

  bool _salvando = false;

  Future<void> _confirmar() async {
    if (_salvando || _procurando) return;
    final rua = _endereco.text.trim();
    if (rua.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Escreva a rua e o número.')),
        );
      return;
    }
    // Fase 3: a posição do lugar, para saber quem está perto.
    setState(() => _salvando = true);
    final d = await mapas.detalhar(_ponto);
    if (!mounted) return;
    setState(() => _salvando = false);
    // A rua escrita vale (ex.: o número corrigido à mão).
    final r = d == null
        ? null
        : ResultadoEndereco(
            rua,
            d.bairro,
            d.cidade,
            idMapa: d.idMapa,
            lat: d.lat,
            lng: d.lng,
          );
    if (r == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Não deu para achar esse endereço. Tente de novo.'),
          ),
        );
      return;
    }
    enderecos.salvarNovo(
      resultado: r,
      complemento: _complemento.text,
      tipo: _tipo,
    );
    // Volta para onde a busca começou (Home ou Endereços).
    final nav = Navigator.of(context);
    for (var i = 0; i < widget.voltar; i++) {
      nav.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final topo = MediaQuery.paddingOf(context).top;
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            // O mapa passa 30 px por baixo da folha, para os cantos
            // arredondados dela aparecerem sobre o mapa.
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  bottom: -30,
                  child: MapaPino(
                    lat: _ponto.lat ?? posicaoPadrao.lat,
                    lng: _ponto.lng ?? posicaoPadrao.lng,
                    aoParar: _parou,
                  ),
                ),
                // O pino não recebe toques: o dedo arrasta o mapa.
                const IgnorePointer(child: Center(child: _Pino())),
                Positioned(
                  left: TatuMedidas.margem,
                  top: topo + TatuMedidas.topo,
                  child: Semantics(
                    button: true,
                    label: 'Voltar',
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).maybePop(),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: const BoxDecoration(
                          color: TatuColors.bg,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(color: Color(0x1A000000), blurRadius: 8),
                          ],
                        ),
                        child: const Icon(TablerIcons.chevron_left, size: 20),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          DecoratedBox(
            decoration: const BoxDecoration(
              color: TatuColors.bg,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(TatuMedidas.raioFolha),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  TatuMedidas.margem,
                  10,
                  TatuMedidas.margem,
                  TatuMedidas.margem,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const AlcaFolha(),
                    const SizedBox(height: 20),
                    const Text(
                      'Confirme o endereço',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TatuField(
                      label: 'Endereço',
                      hintText: 'Rua e número',
                      controller: _endereco,
                      textCapitalization: TextCapitalization.words,
                    ),
                    if (_procurando || mapas.mapaDeVerdade) ...[
                      const SizedBox(height: 6),
                      Text(
                        _procurando
                            ? 'Procurando o endereço do pino…'
                            : 'Arraste o mapa para pôr o pino no lugar certo.',
                        style: TatuTexto.nota,
                      ),
                    ],
                    const SizedBox(height: 10),
                    TatuField(
                      hintText: 'Complemento (apto, bloco)',
                      controller: _complemento,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.done,
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      'Salvar como',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: TatuColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final t in TipoEndereco.values)
                          TatuChip(
                            label: t.rotulo,
                            selecionado: _tipo == t,
                            onTap: () => setState(() => _tipo = t),
                          ),
                      ],
                    ),
                    const SizedBox(height: 34),
                    FilledButton(
                      onPressed: _confirmar,
                      child: const Text('Confirmar endereço'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pino preto com ponto branco e haste, apontando o centro do mapa.
class _Pino extends StatelessWidget {
  const _Pino();

  @override
  Widget build(BuildContext context) {
    return Transform.translate(
      offset: const Offset(0, -30),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: TatuColors.action,
              shape: BoxShape.circle,
            ),
            child: Container(
              width: 11,
              height: 11,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          ),
          Container(width: 3, height: 28, color: TatuColors.action),
        ],
      ),
    );
  }
}
