import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/profissional.dart';
import '../../../data/regras_distancia.dart';
import '../../../shared/formatadores.dart';
import '../../../shared/widgets/folha.dart';
import '../../../shared/widgets/tatu_field.dart';
import '../../../shared/widgets/campo_valor.dart';
import '../../../data/deslocamento.dart';
import '../../../shared/campo_texto.dart';

/// Valor que o profissional envia: visita + serviço.
@immutable
class ValorProposto {
  const ValorProposto({
    required this.visita,
    required this.servico,
    this.sinal = 0,
    this.descricao,
  });

  /// RN-181: o que é o serviço novo, quando o valor vai num chat de
  /// serviço concluído ("troca de registro").
  final String? descricao;

  /// RN-102: sinal pedido à distância (0 = sem sinal).
  final double sinal;

  /// Fica com o profissional mesmo se o serviço não acontecer.
  final double visita;
  final double servico;

  double get total => visita + servico;

  /// "Visita R$ 40 · Serviço R$ 150".
  String get detalhe => [
    if (visita > 0) 'Visita ${reaisInteiros(visita)}',
    if (servico > 0) 'Serviço ${reaisInteiros(servico)}',
  ].join(' · ');
}

/// P24 · Folha "Quanto vai custar?". [rodada] é qual dos 3 valores
/// possíveis este é. Com [distancia] (P110, RN-95), só o Serviço. Com
/// [novo] (RN-181), é um serviço novo num chat de serviço concluído: pede
/// a descrição. Devolve null se fechar sem enviar.
Future<ValorProposto?> pedirValor(
  BuildContext context, {
  required String cliente,
  required int rodada,
  bool distancia = false,
  bool novo = false,
  bool feminino = true,
}) => mostrarFolha<ValorProposto>(
  context,
  builder: (_) => _FolhaValor(
    cliente: cliente,
    rodada: rodada,
    distancia: distancia,
    novo: novo,
    feminino: feminino,
  ),
);

class _FolhaValor extends StatefulWidget {
  const _FolhaValor({
    required this.cliente,
    required this.rodada,
    this.distancia = false,
    this.novo = false,
    this.feminino = true,
  });

  final bool feminino;
  String get ela => '${feminino ? 'a' : 'o'} $cliente';
  final String cliente;
  final int rodada;
  final bool distancia;
  final bool novo;

  @override
  State<_FolhaValor> createState() => _FolhaValorState();
}

class _FolhaValorState extends State<_FolhaValor> {
  /// RN-102: "Pedir sinal" (só à distância).
  bool _sinal = false;
  final _visita = TextEditingController();
  final _servico = TextEditingController();
  final _descricao = TextEditingController();
  final _focoVisita = FocusNode();
  final _focoServico = FocusNode();

  @override
  void initState() {
    super.initState();
    _focoVisita.addListener(() => setState(() {}));
    _focoServico.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _visita.dispose();
    _servico.dispose();
    _descricao.dispose();
    _focoVisita.dispose();
    _focoServico.dispose();
    super.dispose();
  }

  double _ler(TextEditingController c) =>
      (int.tryParse(soDigitos(c.text)) ?? 0).toDouble();

  @override
  Widget build(BuildContext context) {
    final d = widget.distancia;
    final valor = ValorProposto(
      // RN-95: à distância não tem visita.
      visita: d ? 0 : _ler(_visita),
      servico: _ler(_servico),
      sinal: d && _sinal ? RegrasDistancia.sinalDe(_ler(_servico)) : 0,
      descricao: widget.novo ? _descricao.text.trim() : null,
    );
    // RN-181: o serviço novo precisa dizer o que é.
    final semDescricao = widget.novo && _descricao.text.trim().isEmpty;
    final total = valor.total;
    // RN-254: o primeiro valor do atendimento tem mínimo (R$ 30).
    final abaixo = RegrasDeslocamento.abaixoDoMinimo(total);
    // O aviso só aparece depois do Serviço digitado: enquanto é só a Visita,
    // pareceria que o mínimo é dela. O envio continua bloqueado.
    final avisar = abaixo && _servico.text.isNotEmpty;
    final taxa = total * taxaTatu;
    final pct = (taxaTatu * 100).round();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            TatuMedidas.margemCadastro,
            10,
            TatuMedidas.margemCadastro,
            TatuMedidas.base,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AlcaFolha(),
                const SizedBox(height: 22),
                const Text('Quanto vai custar?', style: TatuTexto.tituloFolha),
                const SizedBox(height: 6),
                Text(
                  widget.novo
                      ? 'Só vira serviço quando ${widget.ela} confirmar.'
                      : d
                      ? 'À distância não tem visita.'
                      : '${widget.feminino ? 'A' : 'O'} ${widget.cliente} pode aceitar ou propor outro valor.',
                  style: TatuTexto.corpo,
                ),
                const SizedBox(height: TatuMedidas.entreItens + 4),
                if (widget.novo) ...[
                  TatuField(
                    tipo: CampoTexto.livre,
                    label: 'O que vai ser feito',
                    hintText: 'Ex.: troca de registro',
                    controller: _descricao,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: TatuMedidas.entreItens),
                ],
                if (d) ...[
                  _CampoValor(
                    rotulo: 'Serviço',
                    controller: _servico,
                    foco: _focoServico,
                    autofocus: true,
                    onMudar: () => setState(() {}),
                    erro: avisar,
                  ),
                  const SizedBox(height: TatuMedidas.entreItens),
                  if (avisar) ...[
                    const AvisoValorMinimo(),
                    const SizedBox(height: TatuMedidas.entreItens),
                  ],
                  // RN-102/RN-103: sinal de até 30%, liberado na 1ª entrega.
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 10, 12, 12),
                    decoration: BoxDecoration(
                      color: TatuColors.fill,
                      borderRadius: BorderRadius.circular(
                        TatuMedidas.raioCampo,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Pedir sinal', style: TatuTexto.nota),
                              Text(
                                reaisInteiros(
                                  RegrasDistancia.sinalDe(_ler(_servico)),
                                ),
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: _sinal
                                      ? TatuColors.textPrimary
                                      : TatuColors.textDisabled,
                                ),
                              ),
                            ],
                          ),
                        ),
                        CupertinoSwitch(
                          value: _sinal,
                          activeTrackColor: TatuColors.online,
                          inactiveTrackColor: TatuColors.trilho,
                          onChanged: (v) => setState(() => _sinal = v),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Até ${(RegrasDistancia.sinalMaximo * 100).round()}% do '
                    'valor. Você recebe o sinal ao mandar a 1ª entrega, '
                    'mesmo se ${widget.ela} não aprovar.',
                    style: TatuTexto.nota,
                  ),
                ] else ...[
                  Row(
                    children: [
                      Expanded(
                        child: _CampoValor(
                          rotulo: 'Visita',
                          controller: _visita,
                          foco: _focoVisita,
                          autofocus: true,
                          onMudar: () => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: TatuMedidas.entreItens),
                      Expanded(
                        child: _CampoValor(
                          rotulo: 'Serviço',
                          controller: _servico,
                          foco: _focoServico,
                          onMudar: () => setState(() {}),
                          erro: avisar,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: TatuMedidas.entreItens),
                  // RN-254: abaixo do mínimo, aviso vermelho e envio bloqueado.
                  if (avisar) ...[
                    const AvisoValorMinimo(),
                    const SizedBox(height: TatuMedidas.entreItens),
                  ],
                  // RN-250: ausente, ele recebe o deslocamento.
                  Text(
                    'Se ${widget.ela} não estiver, você recebe o '
                    'deslocamento.',
                    style: TatuTexto.nota,
                  ),
                ],
                const SizedBox(height: TatuMedidas.entreItens),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: TatuColors.surfaceGrouped,
                    borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Você recebe',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (!d) ...[
                        _Recebe('Total · visita + serviço', reais(total)),
                        const SizedBox(height: 6),
                      ],
                      _Recebe('Taxa do Tatu ($pct%)', '– ${reais(taxa)}'),
                      const SizedBox(height: 6),
                      _Recebe('No seu Pix', reais(total - taxa), forte: true),
                    ],
                  ),
                ),
                const SizedBox(height: TatuMedidas.entreItens + 4),
                if (!d && !widget.novo) ...[
                  Text('Valor ${widget.rodada} de 3', style: TatuTexto.detalhe),
                  const SizedBox(height: TatuMedidas.entreItens),
                ],
                FilledButton(
                  onPressed: total > 0 && !semDescricao && !abaixo
                      ? () => Navigator.of(context).pop(valor)
                      : null,
                  child: Text('Enviar para ${widget.cliente}'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// RN-32 · Folha "Novo valor", no meio do serviço: a visita combinada não
/// muda; ele digita só o novo valor do Serviço, maior que o de agora.
/// Devolve o Serviço novo (nulo = fechou sem enviar).
Future<double?> pedirNovoValor(
  BuildContext context, {
  required String cliente,
  required bool feminino,
  required double visita,
  required double servico,
}) => mostrarFolha<double>(
  context,
  builder: (_) => _FolhaNovoValor(
    cliente: cliente,
    feminino: feminino,
    visita: visita,
    servico: servico,
  ),
);

class _FolhaNovoValor extends StatefulWidget {
  const _FolhaNovoValor({
    required this.cliente,
    required this.feminino,
    required this.visita,
    required this.servico,
  });

  final String cliente;
  final bool feminino;
  final double visita;

  /// O Serviço combinado agora.
  final double servico;

  @override
  State<_FolhaNovoValor> createState() => _FolhaNovoValorState();
}

class _FolhaNovoValorState extends State<_FolhaNovoValor> {
  final _campo = TextEditingController();
  final _foco = FocusNode();

  @override
  void dispose() {
    _campo.dispose();
    _foco.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final novo = (int.tryParse(soDigitos(_campo.text)) ?? 0).toDouble();
    final maior = novo > widget.servico;
    final total = widget.visita + novo;
    final taxa = total * taxaTatu;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            TatuMedidas.margemCadastro,
            10,
            TatuMedidas.margemCadastro,
            TatuMedidas.base,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AlcaFolha(),
                const SizedBox(height: 22),
                const Text('Novo valor', style: TatuTexto.tituloFolha),
                const SizedBox(height: 6),
                Text(
                  'Só vale se ${widget.feminino ? 'a' : 'o'} '
                  '${widget.cliente} confirmar. Até lá, continua o combinado.',
                  style: TatuTexto.corpo,
                ),
                const SizedBox(height: TatuMedidas.entreItens + 4),
                _Recebe(
                  'Combinado agora',
                  reais(widget.visita + widget.servico),
                ),
                const SizedBox(height: TatuMedidas.entreItens),
                _CampoValor(
                  rotulo: 'Novo valor do serviço',
                  controller: _campo,
                  foco: _foco,
                  autofocus: true,
                  onMudar: () => setState(() {}),
                ),
                const SizedBox(height: 8),
                Text(
                  'Precisa ser maior que ${reais(widget.servico)}.',
                  style: TatuTexto.nota,
                ),
                const SizedBox(height: TatuMedidas.entreItens + 4),
                if (widget.visita > 0) ...[
                  _Recebe('Visita (não muda)', reais(widget.visita)),
                  const SizedBox(height: 8),
                ],
                _Recebe('Novo total', maior ? reais(total) : '–'),
                const SizedBox(height: 8),
                _Recebe(
                  'Você recebe',
                  maior ? reais(total - taxa) : '–',
                  forte: true,
                ),
                const SizedBox(height: TatuMedidas.entreSecoes),
                FilledButton(
                  onPressed: maior
                      ? () => Navigator.of(context).pop(novo)
                      : null,
                  child: Text('Enviar para ${widget.cliente}'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Caixa cinza com rótulo e valor grande; borda preta quando em foco.
class _CampoValor extends StatelessWidget {
  const _CampoValor({
    required this.rotulo,
    required this.controller,
    required this.foco,
    required this.onMudar,
    this.autofocus = false,
    this.erro = false,
  });

  /// RN-254: contorno vermelho (abaixo do mínimo).
  final bool erro;

  final String rotulo;
  final TextEditingController controller;
  final FocusNode foco;
  final VoidCallback onMudar;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    const estilo = TextStyle(
      fontSize: 30,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.6,
    );
    return GestureDetector(
      onTap: foco.requestFocus,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        decoration: BoxDecoration(
          color: TatuColors.fill,
          borderRadius: BorderRadius.circular(TatuMedidas.raioCampo),
          border: Border.all(
            color: erro
                ? TatuColors.danger
                : foco.hasFocus
                ? TatuColors.textPrimary
                : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(rotulo, style: TatuTexto.nota),
            TextField(
              controller: controller,
              // RN-354: dado, sem correção.
              spellCheckConfiguration: CampoTexto.dado.correcao,
              autocorrect: CampoTexto.dado.autocorrige,
              enableSuggestions: CampoTexto.dado.sugestoes,
              focusNode: foco,
              autofocus: autofocus,
              keyboardType: TextInputType.number,
              inputFormatters: [ReaisFormatter()],
              onChanged: (_) => onMudar(),
              cursorColor: TatuColors.textPrimary,
              style: estilo,
              decoration: InputDecoration.collapsed(
                hintText: 'R\$ 0',
                hintStyle: estilo.copyWith(color: TatuColors.textDisabled),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Recebe extends StatelessWidget {
  const _Recebe(this.rotulo, this.valor, {this.forte = false});

  final String rotulo;
  final String valor;
  final bool forte;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          rotulo,
          style: forte
              ? const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)
              : TatuTexto.detalhe,
        ),
      ),
      Text(
        valor,
        style: TextStyle(
          fontSize: 15,
          fontWeight: forte ? FontWeight.w700 : FontWeight.w400,
          color: forte ? TatuColors.textPrimary : TatuColors.textSecondary,
        ),
      ),
    ],
  );
}
