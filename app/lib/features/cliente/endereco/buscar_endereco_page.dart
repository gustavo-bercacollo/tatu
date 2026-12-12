import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../data/conexao.dart';
import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/enderecos.dart';
import '../../../data/mapas.dart';
import '../../../shared/widgets/campo_busca.dart';
import '../../../shared/widgets/linha_icone.dart';
import '../../../shared/widgets/tela_interna.dart';
import 'confirmar_endereco_page.dart';

/// O que dizer quando a busca não trouxe nada (issue #168).
String semResultado({required bool falhou}) => !falhou
    ? 'Nenhum endereço encontrado. Confira a rua e o número.'
    : conexao.semInternet
    ? 'Sem internet. A busca continua quando ela voltar.'
    : 'Não deu para buscar agora. Tente de novo.';

/// Buscar endereço: resultados pela rua digitada e endereços recentes.
class BuscarEnderecoPage extends StatefulWidget {
  const BuscarEnderecoPage({super.key});

  @override
  State<BuscarEnderecoPage> createState() => _BuscarEnderecoPageState();
}

class _BuscarEnderecoPageState extends State<BuscarEnderecoPage> {
  final _busca = TextEditingController();

  /// Fase 3: resultados do serviço de mapas para [_buscado].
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

  Timer? _espera;

  @override
  void initState() {
    super.initState();
    conexao.addListener(_mudouConexao);
  }

  @override
  void dispose() {
    conexao.removeListener(_mudouConexao);
    _espera?.cancel();
    _busca.dispose();
    super.dispose();
  }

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

  Widget _titulo(String t) => Padding(
    padding: const EdgeInsets.fromLTRB(0, TatuMedidas.entreSecoes, 0, 4),
    child: Text(
      t,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: TatuColors.textSecondary,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final texto = _busca.text.trim();
    final resultados = _buscado == texto
        ? _resultados
        : const <ResultadoEndereco>[];
    final recentes = enderecos.salvos;

    return TelaInterna(
      titulo: 'Buscar endereço',
      corpo: ListView(
        padding: const EdgeInsets.only(top: 28),
        children: [
          CampoBusca(
            hint: 'Rua e número',
            controller: _busca,
            autofocus: true,
            onChanged: _digitou,
          ),
          if (texto.length >= 3) ...[
            _titulo('Resultados'),
            if (resultados.isEmpty && !_buscando)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  semResultado(falhou: _falhou),
                  style: TatuTexto.detalhe,
                ),
              ),
            for (final r in resultados) ...[
              LinhaIcone(
                recuo: 2,
                icone: TablerIcons.map_pin,
                titulo: r.rua,
                detalhe: '${r.bairro} · ${r.cidade}',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ConfirmarEnderecoPage(resultado: r),
                  ),
                ),
              ),
              const DivisorLinha(inicio: 48),
            ],
          ],
          if (recentes.isNotEmpty) ...[
            _titulo('Recentes'),
            for (final e in recentes)
              LinhaIcone(
                recuo: 2,
                icone: TablerIcons.clock,
                titulo: e.nome,
                detalhe: e.rua,
                onTap: () {
                  enderecos.usar(e);
                  Navigator.of(context).pop();
                },
              ),
          ],
        ],
      ),
    );
  }
}
