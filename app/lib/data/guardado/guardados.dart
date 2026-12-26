import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../canal_tatu.dart';
import '../canal_tatu_servidor.dart' show aplicarCanalTatu;
import '../avaliacoes_servidor.dart' show aplicarHistorico, aplicarServicos;
import '../conta.dart';
import '../conversas_servidor.dart' show aplicarConversas;
import '../enderecos.dart';
import '../enderecos_servidor.dart' show aplicarEnderecos;
import '../login.dart';
import '../meus_retornos.dart';
import '../perfil.dart';
import '../profissional.dart';
import 'cache_fotos.dart';
import 'cofre.dart';
import 'fila_acoes.dart';
import 'fila_mensagens.dart';

/// RN-355: o app abre na hora com o que já tem guardado e confere com o
/// servidor por trás. Cada parte da tela tem uma chave:
/// - `perfil`: nome, contato e foto ou avatar (nunca o CPF);
/// - `enderecos`: os salvos e o escolhido;
/// - `profissional`: situação do cadastro, profissões e se estava online;
/// - `conversas`: a lista e as últimas [mensagensPorConversa] de cada uma;
/// - `concluidos`: os cards de Atividade → Concluídos;
/// - `retornos` e `retornos_vistos`: os cards do retorno (RN-207);
/// - `canal`: as mensagens do Tatu (RN-115), de cada modo;
/// - `rascunhos`: mensagem não enviada (por conversa) e descrição do
///   pedido não enviado;
/// - `fila`: mensagens escritas sem internet, que saem sozinhas;
/// - `acoes`: o que a pessoa fez sem internet (ficar offline, cancelar…).
/// Só avisam que o servidor já respondeu, sem guardar nada: `andamento`,
/// `avaliacoes` e `contatos`.
/// Nenhuma ação decide pelo guardado: toda ação confere no servidor.
class Guardados extends ChangeNotifier {
  /// Nulo = desligado (testes e modo de duas telas): nada é lido nem
  /// gravado, e nenhuma tela espera por ele.
  Cofre? cofre;

  static const mensagensPorConversa = 50;

  final _prontos = <String>{};
  final _vencidos = <String>{};
  Map<String, String> _rascunhos = {};
  Timer? _gravarRascunhos;

  /// A parte já tem o que mostrar (guardado ou do servidor). Falso só na
  /// primeira vez, com a conta aberta: a tela mostra o esqueleto.
  bool pronto(String chave) =>
      cofre == null ||
      _prontos.contains(chave) ||
      (conta.pessoaId == null && !esperandoConta);

  /// Há sessão guardada e o servidor ainda não disse quem é a pessoa (1ª
  /// abertura sem nada guardado): as telas mostram o esqueleto.
  bool esperandoConta = false;

  void esperarConta(bool v) {
    if (esperandoConta == v) return;
    esperandoConta = v;
    notifyListeners();
  }

  /// Alguma parte mostra um guardado vencido e espera o servidor: o
  /// carregando discreto aparece.
  bool get conferindo => _vencidos.isNotEmpty;

  bool vencido(String chave) => _vencidos.contains(chave);

  static Duration? validadeDe(String chave) => switch (chave) {
    'perfil' || 'profissional' => ValidadeGuardado.perfil,
    'enderecos' => ValidadeGuardado.enderecos,
    'conversas' => ValidadeGuardado.conversas,
    'concluidos' || 'servicos' => ValidadeGuardado.atividade,
    _ => null,
  };

  /// O servidor respondeu: a parte fica pronta e em dia, e o dado vai
  /// para o cofre (se vier [valor]).
  void chegou(String chave, [Object? valor]) {
    final mudou = _prontos.add(chave) | _vencidos.remove(chave);
    if (mudou) notifyListeners();
    if (valor != null) cofre?.guardar(chave, valor).ignore();
  }

  /// Usou o guardado (ao abrir): pronto; vencido se passou da validade.
  void _usou(String chave, DateTime em) {
    _prontos.add(chave);
    final v = validadeDe(chave);
    if (v != null && DateTime.now().difference(em) > v) _vencidos.add(chave);
  }

  // ---- Rascunhos ----

  /// O rascunho de [onde] (id da conversa ou `pedido`); vazio = nenhum.
  String rascunho(String onde) => _rascunhos[onde] ?? '';

  void definirRascunho(String onde, String texto) {
    if (cofre == null) return;
    if (texto.trim().isEmpty) {
      if (_rascunhos.remove(onde) == null) return;
    } else {
      if (_rascunhos[onde] == texto) return;
      _rascunhos[onde] = texto;
    }
    _gravarRascunhos?.cancel();
    _gravarRascunhos = Timer(
      const Duration(milliseconds: 400),
      () => cofre?.guardar('rascunhos', _rascunhos).ignore(),
    );
  }

  // ---- Perfil (nome, contato, foto) ----

  /// Caminho da foto do perfil que está guardada (igual ao do servidor =
  /// não baixa de novo).
  String? fotoUrl;

  Timer? _gravarPerfil;

  Map<String, Object?>? _perfilParaGuardar() {
    final id = conta.pessoaId;
    if (!conta.logada || id == null) return null;
    final foto = perfil.foto;
    return {
      // RN-355 (3): nunca o CPF.
      'pessoa': {
        'id': id,
        'email': conta.email,
        'celular': conta.celular,
        'nome': conta.nomeCompleto,
      },
      if (foto != null) 'foto': base64Encode(foto),
      if (foto != null) 'foto_url': fotoUrl,
      if (foto == null && perfil.avatar != null) 'avatar': perfil.avatar,
    };
  }

  void _agendarPerfil() {
    if (cofre?.conta == null) return;
    _gravarPerfil?.cancel();
    _gravarPerfil = Timer(const Duration(milliseconds: 500), () {
      final p = _perfilParaGuardar();
      if (p?['pessoa'] case {'id': final String id} when id == cofre?.conta) {
        cofre?.guardar('perfil', p).ignore();
      }
    });
  }

  void _agendarEnderecos() {
    if (cofre?.conta == null || conta.pessoaId != cofre?.conta) return;
    cofre?.guardar('enderecos', {
      'salvos': [for (final e in enderecos.salvos) e.toJson()],
      'atual': enderecos.escolhido?.toJson(),
    }).ignore();
  }

  bool _ligado = false;

  /// App de verdade: liga o cofre e mostra o que a última conta tinha,
  /// antes da 1ª tela.
  Future<void> abrir(Cofre c) async {
    cofre = c;
    if (!_ligado) {
      _ligado = true;
      conta.addListener(_agendarPerfil);
      perfil.addListener(_agendarPerfil);
      enderecos.addListener(_agendarEnderecos);
    }
    final id = await c.ultimaConta();
    if (id == null) return;
    await c.abrir(id);
    await _mostrar(c);
  }

  Future<void> _mostrar(Cofre c) async {
    Future<void> usar(String chave, void Function(Object? v) aplicar) async {
      final g = await c.ler(chave);
      if (g == null) return;
      try {
        aplicar(g.valor);
        _usou(chave, g.em);
      } catch (e) {
        debugPrint('guardado: $chave não aplicado ($e)');
      }
    }

    await usar('perfil', (v) {
      final m = v as Map;
      conta.entrouPeloServidor(
        PessoaServidor.deJson(Map<String, dynamic>.from(m['pessoa'] as Map)),
        guardado: true,
      );
      if (m['foto'] case final String b64) {
        fotoUrl = m['foto_url'] as String?;
        perfil.doServidor(foto: base64Decode(b64));
      } else if (m['avatar'] case final String a) {
        perfil.doServidor(avatar: a);
      }
    });
    await usar('enderecos', (v) => aplicarEnderecos(v as Map));
    // Issue #169: antes do resto: quem ficou offline sem internet aparece
    // offline.
    await filaAcoes.retomar();
    await usar('profissional', (v) {
      profissional.lerDoServidor(Map<String, dynamic>.from(v as Map));
      // RN-355 (2): aparece como estava; o botão espera o servidor.
      profissional.mostrarOnlineGuardado(
        v['online'] == true && !filaAcoes.tem(FilaAcoes.online),
      );
    });
    await usar(
      'conversas',
      (v) => aplicarConversas(v as List, doAparelho: true),
    );
    await usar('concluidos', (v) => aplicarHistorico(v as List));
    await usar('servicos', (v) => aplicarServicos(v as List));
    await usar('retornos_vistos', meusRetornos.lerVistos);
    await usar(
      'retornos',
      (v) => meusRetornos.aplicar(v as List, guardado: true),
    );
    await usar('canal', (v) {
      for (final c in [canalTatu.cliente, canalTatu.profissional]) {
        if ((v as Map)[c.perfil] case final Map j) aplicarCanalTatu(c, j);
      }
    });
    // RN-355 (5): o que não saiu volta para as conversas, mesmo sem
    // internet (não espera o servidor).
    await filaMensagens.retomar();
    final r = await c.ler('rascunhos');
    if (r?.valor case final Map m) {
      _rascunhos = {
        for (final e in m.entries)
          if (e.value is String) '${e.key}': e.value as String,
      };
    }
    notifyListeners();
  }

  /// O servidor disse quem é a pessoa: o cofre passa a ser dela. Era
  /// outra conta? O que estava na tela sai (nunca mistura contas).
  Future<bool> conferirConta(String id) async {
    final c = cofre;
    if (c == null) return false;
    final outra = c.conta != null && c.conta != id;
    if (outra) {
      _esquecerNaMemoria();
      filaMensagens.esquecer();
      filaAcoes.esquecer();
    }
    await c.abrir(id);
    _agendarPerfil();
    _agendarEnderecos();
    return outra;
  }

  void _esquecerNaMemoria() {
    _prontos.clear();
    _vencidos.clear();
    _rascunhos = {};
    fotoUrl = null;
    _gravarRascunhos?.cancel();
    _gravarPerfil?.cancel();
    notifyListeners();
  }

  /// Sair ou excluir a conta (ou a sessão não voltou): apaga tudo do
  /// aparelho, inclusive rascunhos e as fotos já vistas.
  Future<void> esquecer() async {
    _esquecerNaMemoria();
    filaMensagens.esquecer();
    filaAcoes.esquecer();
    await cofre?.apagarTudo();
    await cacheFotos?.apagarTudo();
  }

  /// Testes.
  @visibleForTesting
  void desligar() {
    cofre = null;
    _esquecerNaMemoria();
  }
}

final guardados = Guardados();
