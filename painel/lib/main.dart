import 'package:flutter/material.dart';
import 'package:tatu_comum/tema/tatu_theme.dart';

import 'dados/revisao.dart';
import 'telas/entrar_page.dart';
import 'telas/registros_page.dart';
import 'telas/profissoes_page.dart';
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
  String? _nome;

  /// #225: seção aberta no menu (revisao ou suporte).
  String _secao = 'revisao';

  @override
  void initState() {
    super.initState();
    _retomar();
  }

  Future<void> _retomar() async {
    String? nome;
    try {
      if (await widget.servidor.retomar()) {
        nome = await widget.servidor.quemSou();
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _abrindo = false;
      _nome = nome;
    });
  }

  Future<void> _sair() async {
    await widget.servidor.sair();
    if (mounted) setState(() => _nome = null);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Tatu · Painel do time',
    debugShowCheckedModeBanner: false,
    theme: tatuTheme(),
    home: _abrindo
        ? const Scaffold(body: Center(child: CircularProgressIndicator()))
        : _nome == null
        ? EntrarPage(
            servidor: widget.servidor,
            entrou: (nome) => setState(() => _nome = nome),
          )
        : _secao == 'profissoes'
        ? ProfissoesPage(
            servidor: widget.servidor,
            nome: _nome!,
            sair: _sair,
            irPara: (s) => setState(() => _secao = s),
          )
        : _secao == 'sugestoes'
        ? SugestoesPage(
            servidor: widget.servidor,
            nome: _nome!,
            sair: _sair,
            irPara: (s) => setState(() => _secao = s),
          )
        : _secao == 'registros'
        ? RegistrosPage(
            servidor: widget.servidor,
            nome: _nome!,
            sair: _sair,
            irPara: (s) => setState(() => _secao = s),
          )
        : _secao == 'suporte'
        ? SuportePage(
            servidor: widget.servidor,
            nome: _nome!,
            sair: _sair,
            irPara: (s) => setState(() => _secao = s),
          )
        : RevisaoPage(
            servidor: widget.servidor,
            nome: _nome!,
            sair: _sair,
            irPara: (s) => setState(() => _secao = s),
          ),
  );
}
