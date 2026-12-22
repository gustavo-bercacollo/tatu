import 'package:flutter/material.dart';
import 'package:tatu_comum/tema/tatu_colors.dart';
import 'package:tatu_comum/tema/tatu_theme.dart';

import 'dados/revisao.dart';
import 'telas/comuns.dart';
import 'telas/dashboard_page.dart';
import 'telas/entrar_page.dart';
import 'telas/registros_page.dart';
import 'telas/profissoes_page.dart';
import 'telas/retornos_page.dart';
import 'telas/revisao_page.dart';
import 'telas/sugestoes_page.dart';
import 'telas/suporte_page.dart';

/// Painel do time (#202): só no navegador, em painel.apptatu.com.br.
/// O app do cliente e do profissional não tem nenhum link para cá.
void main() => runApp(PainelApp(servidor: ServidorSupabase()));

class PainelApp extends StatefulWidget {
  const PainelApp({super.key, required this.servidor});
  final ServidorPainel servidor;

  @override
  State<PainelApp> createState() => _PainelAppState();
}

class _PainelAppState extends State<PainelApp> {
  bool _abrindo = true;
  QuemSou? _quem;

  /// #225: seção aberta no menu (revisao ou suporte).
  String _secao = 'revisao';

  @override
  void initState() {
    super.initState();
    _retomar();
  }

  Future<void> _retomar() async {
    QuemSou? quem;
    try {
      if (await widget.servidor.retomar()) {
        quem = await widget.servidor.quemSou();
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _abrindo = false;
      _quem = quem;
    });
  }

  Future<void> _sair() async {
    await widget.servidor.sair();
    if (!mounted) return;
    setState(() {
      _quem = null;
      _secao = 'revisao';
    });
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Tatu · Painel do time',
    debugShowCheckedModeBanner: false,
    theme: tatuTheme().copyWith(
      // Sem isto, a opção escolhida sai no verde-água padrão do Material.
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: TatuColors.trilho,
          selectedBackgroundColor: TatuColors.bg,
          foregroundColor: TatuColors.textSecondary,
          selectedForegroundColor: TatuColors.textPrimary,
          side: const BorderSide(color: TatuColors.trilho),
        ),
      ),
    ),
    builder: (_, filho) =>
        AcessoPainel(gestor: _quem?.gestor ?? false, child: filho!),
    home: _abrindo
        ? const Scaffold(body: Center(child: CircularProgressIndicator()))
        : _quem == null
        ? EntrarPage(
            servidor: widget.servidor,
            entrou: (quem) => setState(() => _quem = quem),
          )
        : _secao == 'dashboard' && _quem!.gestor
        ? DashboardPage(
            servidor: widget.servidor,
            nome: _quem!.nome,
            sair: _sair,
            irPara: (s) => setState(() => _secao = s),
          )
        : _secao == 'profissoes'
        ? ProfissoesPage(
            servidor: widget.servidor,
            nome: _quem!.nome,
            sair: _sair,
            irPara: (s) => setState(() => _secao = s),
          )
        : _secao == 'sugestoes'
        ? SugestoesPage(
            servidor: widget.servidor,
            nome: _quem!.nome,
            sair: _sair,
            irPara: (s) => setState(() => _secao = s),
          )
        : _secao == 'registros'
        ? RegistrosPage(
            servidor: widget.servidor,
            nome: _quem!.nome,
            sair: _sair,
            irPara: (s) => setState(() => _secao = s),
          )
        : _secao == 'retornos'
        ? RetornosPage(
            servidor: widget.servidor,
            nome: _quem!.nome,
            sair: _sair,
            irPara: (s) => setState(() => _secao = s),
          )
        : _secao == 'suporte'
        ? SuportePage(
            servidor: widget.servidor,
            nome: _quem!.nome,
            sair: _sair,
            irPara: (s) => setState(() => _secao = s),
          )
        : RevisaoPage(
            servidor: widget.servidor,
            nome: _quem!.nome,
            sair: _sair,
            irPara: (s) => setState(() => _secao = s),
          ),
  );
}
