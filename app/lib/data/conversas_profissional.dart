import 'pedido_servidor.dart' show pedidoEmConversa, retomarPosicaoACaminho;

import 'package:flutter/foundation.dart';

import 'atendimento_profissional.dart';
import 'conversa_servidor.dart';
import 'guardado/fila_mensagens.dart';
import 'foto_perfil.dart';
import 'plano_fixo.dart' show diaMes;
import 'servico_profissional.dart';

/// Selo da conversa na lista: verde (valor combinado) ou laranja
/// (proposta em andamento).
enum SeloConversa { nenhum, combinado, proposta }

/// Conversa do profissional com um cliente.
class ConversaProfissional {
  ConversaProfissional({
    required this.chamado,
    required String ultima,
    required this.quando,
    this.naoLidas = 0,
    this.selo = SeloConversa.nenhum,
    this.textoSelo = '',
    this.concluidaPor,
    this.concluidaEm,
    this.depois = const [],
    this.diaDepois,
    this.aoVivo,
    // Parâmetro nomeado não pode ser privado (this._ultima).
    // ignore: prefer_initializing_formals
  }) : _ultima = ultima;

  /// Modo duas telas: mensagens de verdade desta conversa (texto, minha).
  /// O chat usa esta mesma lista, então nada se perde ao sair dele.
  final List<(String, bool)>? aoVivo;

  /// Recados da negociação que chegaram com o chat fechado; o chat
  /// aplica ao abrir.
  final pendentes = <Map<String, dynamic>>[];

  /// Como estava a negociação quando o chat fechou (o chat guarda e
  /// recupera; os dados são dele).
  Map<String, Object>? estadoChat;

  /// Dia em que o serviço foi concluído ("04 nov").
  String? concluidaEm;

  /// RN-42: mensagens trocadas depois do serviço (texto, minha).
  final List<(String, bool)> depois;

  /// Dia dessas mensagens ("12 nov").
  final String? diaDepois;

  final ChamadoNovo chamado;

  /// RN-05: foto ou avatar da cliente (do servidor); nulo = a do
  /// chamado ou a inicial.
  FotoPerfil? fotoServidor;
  FotoPerfil? get foto => fotoServidor ?? chamado.fotoCliente;
  final String _ultima;
  String quando;

  /// Issue #95: a conversa no servidor, o pedido por onde as mensagens
  /// saem, as mensagens guardadas (texto, minha) e quantas do servidor já
  /// estão aqui.
  String? idServidor;
  String? idPedido;

  /// Situação do último pedido no servidor ('negociando', 'a_caminho'…).
  String? situacao;

  /// Horas das etapas do pedido (do servidor, #243).
  DateTime? chegouEm;
  DateTime? iniciadoEm;

  /// Quando chegou a última mensagem guardada (issue #118).
  DateTime? ultimaEm;
  List<(String, bool)>? historico;
  int vistosServidor = 0;

  /// Última mensagem de texto (as marcações internas do chat começam
  /// com ).
  String get ultima {
    for (final m
        in (aoVivo ?? historico ?? const <(String, bool)>[]).reversed) {
      if (!m.$1.startsWith('')) return m.$1;
    }
    return _ultima;
  }

  int naoLidas;
  final SeloConversa selo;
  final String textoSelo;

  /// Valor do último serviço concluído; null = em andamento. RN-42: a
  /// conversa continua aberta, só vai para "Anteriores".
  double? concluidaPor;

  bool get concluida => concluidaPor != null;

  /// O pedido acabou sem serviço: a conversa fica, em "Anteriores".
  bool get semServico => situacao == 'cancelado' || situacao == 'sem_acordo';
  String get nome => chamado.cliente;
}

/// Conversas do profissional. Versão simulada (sem backend).
class ConversasProfissionalRepo extends ChangeNotifier {
  ConversasProfissionalRepo() {
    restaurar();
  }

  final conversas = <ConversaProfissional>[];

  /// Foto do cliente (os cartões da Atividade mostravam só as iniciais).
  FotoPerfil? fotoDe(String cliente) => conversas
      .where((c) => c.chamado.cliente == cliente && c.fotoServidor != null)
      .firstOrNull
      ?.fotoServidor;

  /// A conversa do servidor com [cliente].
  ConversaProfissional? doCliente(String? cliente) => conversas
      .where((c) => c.idPedido != null && c.chamado.cliente == cliente)
      .firstOrNull;

  List<ConversaProfissional> get emAndamento => [
    for (final c in conversas)
      if (!c.concluida && !c.semServico) c,
  ];

  List<ConversaProfissional> get anteriores => [
    for (final c in conversas)
      if (c.concluida || c.semServico) c,
  ];

  void restaurar() {
    _restaurou = false;
    conversas
      ..clear()
      ..addAll([
        ConversaProfissional(
          chamado: chamadoExemplo,
          ultima: 'Ok, pode vir!',
          quando: 'agora',
          naoLidas: 1,
          selo: SeloConversa.combinado,
          textoSelo: 'Valor combinado · R\$ 150',
        ),
        ConversaProfissional(
          chamado: const ChamadoNovo(
            cliente: 'Carlos Pereira',
            feminino: false,
            resumo: 'Tomada da sala sem energia',
            profissao: 'Eletricista',
            bairro: 'Moema',
            distanciaKm: 2.4,
          ),
          ultima: 'Consegue fazer por 200?',
          quando: '5 min',
          naoLidas: 2,
          selo: SeloConversa.proposta,
          textoSelo: 'Proposta 2 de 3',
        ),
        ConversaProfissional(
          chamado: const ChamadoNovo(
            cliente: 'Júlia Costa',
            resumo: 'Troca de torneira',
            bairro: 'Saúde',
            distanciaKm: 3.1,
          ),
          ultima: 'A torneira do banheiro começou a pingar.',
          quando: 'ontem',
          concluidaPor: 120,
          concluidaEm: '04 nov',
          diaDepois: '12 nov',
          depois: const [
            ('A torneira do banheiro começou a pingar.', false),
            ('Consigo passar aí hoje. Já te mando o valor.', true),
          ],
        ),
        ConversaProfissional(
          chamado: const ChamadoNovo(
            cliente: 'Roberto Alves',
            feminino: false,
            resumo: 'Desentupir a pia',
            bairro: 'Ipiranga',
            distanciaKm: 4.0,
          ),
          ultima: 'Combinado então.',
          quando: '02 nov',
          concluidaPor: 150,
        ),
      ]);
    notifyListeners();
  }

  /// RN-304 (modo duas telas): o cliente escolheu; a conversa entra na
  /// lista e guarda as mensagens.
  ConversaProfissional comecarAoVivo(
    ChamadoNovo chamado, {
    List<(String, bool)> mensagens = const [],
  }) {
    conversas.removeWhere(
      (c) =>
          (c.aoVivo != null && !c.concluida) ||
          // Issue #95: a conversa guardada com o mesmo cliente vira esta.
          (c.historico != null && c.nome == chamado.cliente),
    );
    final c = ConversaProfissional(
      chamado: chamado,
      ultima: '',
      quando: 'agora',
      aoVivo: [...mensagens],
    );
    conversas.insert(0, c);
    notifyListeners();
    return c;
  }

  /// Conversa de verdade em andamento (modo duas telas).
  ConversaProfissional? get aoVivo {
    for (final c in conversas) {
      if (c.aoVivo != null && !c.concluida) return c;
    }
    return null;
  }

  /// Recado do cliente com o chat fechado: a mensagem fica guardada e
  /// conta como não lida (RN-155); a negociação espera o chat abrir.
  void receberComChatFechado(Map<String, dynamic> r) {
    final c = aoVivo;
    if (c == null) return;
    switch (r['tipo']) {
      case 'msg':
        c.aoVivo!.add((r['texto'] as String, false));
        c.naoLidas++;
        c.quando = 'agora';
      case 'contraproposta' || 'confirmado' || 'recusado':
        c.pendentes.add(r);
        c.naoLidas++;
      default:
        return;
    }
    notifyListeners();
  }

  /// App de verdade (issue #95): abriu a conversa, avisa o servidor que
  /// leu. Nulo nos testes e no modo com exemplos.
  static void Function(String conversa)? aoLer;

  /// Um serviço mudou de situação no servidor: o histórico e os Ganhos
  /// são lidos de novo.
  static void Function()? aoMudarSituacao;

  /// Issue #95: as conversas guardadas no servidor. A do pedido
  /// acontecendo agora ([pedidoAoVivo]) segue pelo chat do pedido; as
  /// outras recebem aqui as mensagens novas.
  void doServidor(List<ConversaServidor> lista, {String? pedidoAoVivo}) {
    var mudou = false;
    var mudouSituacao = false;
    for (final s in lista) {
      final c =
          conversas.where((c) => c.idServidor == s.id).firstOrNull ??
          conversas
              .where((c) => c.idServidor == null && c.nome == s.nome)
              .firstOrNull;
      if (c == null) {
        conversas.add(_daConversa(s));
        mudou = true;
        continue;
      }
      final nova = c.idServidor == null;
      // Cancelou, concluiu…: muda de grupo na lista.
      if (c.situacao != s.situacao) mudou = mudouSituacao = true;
      c
        ..concluidaPor = s.concluido ? (s.valor ?? 0) : null
        ..concluidaEm = s.concluidoEm == null ? null : diaMes(s.concluidoEm!);
      if (c.fotoServidor != s.foto) {
        c.fotoServidor = s.foto;
        mudou = true;
      }
      c
        ..idServidor = s.id
        ..idPedido = s.pedido
        ..situacao = s.situacao
        ..chegouEm = s.chegouEm
        ..iniciadoEm = s.iniciadoEm
        ..ultimaEm = s.mensagens.isEmpty ? null : s.mensagens.last.$3;
      final h = c.historico;
      if (nova || h == null || s.pedido == pedidoAoVivo) {
        c.vistosServidor = s.totalMensagens;
        continue;
      }
      for (final m in s.mensagens.skip(
        (c.vistosServidor - s.pulou).clamp(0, s.mensagens.length),
      )) {
        if (m.$2) continue;
        h.add((m.$1, false));
        c
          ..naoLidas += 1
          ..quando = 'agora';
        mudou = true;
      }
      c.vistosServidor = s.totalMensagens;
    }
    if (mudouSituacao) aoMudarSituacao?.call();
    if (mudou) notifyListeners();
    _restaurarAtendimento();
    mostrarFila();
  }

  /// Situações de um pedido aceito que ainda não acabou.
  static const situacoesEmAndamento = {
    'aguardando_cliente',
    'negociando',
    'valor_confirmado',
    'a_caminho',
    'chegou',
    // Concluiu: só falta o cliente confirmar, ele já pode receber outro.
    'em_servico',
  };
  bool _restaurou = false;
  String? _posicaoRetomada;

  /// #118: o app foi fechado no meio de um atendimento. Ao abrir de novo,
  /// o Início e a Atividade voltam a mostrar esse atendimento (antes
  /// diziam "Buscando chamados" e "Nenhum serviço agora"). Uma vez por
  /// abertura do app, para não ressuscitar um atendimento já encerrado.
  void _restaurarAtendimento() {
    // #238: a caminho, a posição volta a ser mandada (uma vez por pedido).
    final vai = conversas.where((c) => c.situacao == 'a_caminho').firstOrNull;
    if (vai?.idPedido case final p?
        when p != _posicaoRetomada &&
            retomarPosicaoACaminho != null &&
            pedidoEmConversa == null) {
      _posicaoRetomada = p;
      retomarPosicaoACaminho!(p);
    }
    if (_restaurou || atendimentoProfissional.ativo) return;
    final c = conversas
        .where(
          (c) =>
              c.idPedido != null && situacoesEmAndamento.contains(c.situacao),
        )
        .firstOrNull;
    if (c == null) return;
    _restaurou = true;
    atendimentoProfissional
      ..aceitar(c.chamado)
      ..etapaDoServidor(
        c.situacao ?? '',
        chegouEm: c.chegouEm,
        iniciadoEm: c.iniciadoEm,
      );
  }

  /// Issue #119 (RN-355): mensagem que ainda está na fila aparece no fim da
  /// conversa, também depois de reabrir o app.
  void mostrarFila() {
    var mudou = false;
    for (final c in conversas) {
      final lista = c.aoVivo ?? c.historico;
      final pedido = c.idPedido;
      if (pedido == null || lista == null) continue;
      for (final t in filaMensagens.tirarVoltaram(pedido)) {
        lista.add((t, true));
        mudou = true;
      }
    }
    if (mudou) notifyListeners();
  }

  ConversaProfissional _daConversa(ConversaServidor s) {
    final concluido = s.concluidoEm;
    final ultima = s.mensagens.isEmpty ? null : s.mensagens.last.$3;
    return ConversaProfissional(
        chamado: ChamadoNovo(
          cliente: s.nome,
          feminino: s.feminino,
          profissao: s.profissao,
          titulo: s.descricao,
          descricao: s.descricao,
          resumo: s.descricao,
          bairro: s.bairro,
          distancia: s.distancia,
          distanciaKm: 0,
          urgente: false,
          rua: '',
          complemento: '',
          cidade: '',
          anexos: const [],
        ),
        ultima: s.ultima,
        quando: diaMes(ultima ?? concluido ?? DateTime.now()),
        naoLidas: s.naoLidas,
        concluidaPor: s.concluido ? (s.valor ?? 0) : null,
        concluidaEm: concluido == null ? null : diaMes(concluido),
      )
      ..idServidor = s.id
      ..idPedido = s.pedido
      ..situacao = s.situacao
      ..chegouEm = s.chegouEm
      ..iniciadoEm = s.iniciadoEm
      ..ultimaEm = ultima
      ..historico = [for (final m in s.mensagens) (m.$1, m.$2)]
      ..fotoServidor = s.foto
      ..vistosServidor = s.totalMensagens;
  }

  /// O chat mudou a conversa (ex.: mensagem enviada): a lista atualiza.
  void avisar() => notifyListeners();

  void limpar() {
    conversas.clear();
    notifyListeners();
  }

  void marcarLida(ConversaProfissional c) {
    if (c.idServidor case final id?) aoLer?.call(id);
    c.naoLidas = 0;
    notifyListeners();
  }

  /// Cancelou o atendimento: a conversa vai para "Anteriores" (nada sai
  /// do chat, #244). Sem servidor (exemplos), sai da lista.
  void cancelar(ChamadoNovo chamado) {
    conversas.removeWhere(
      (c) => c.chamado.cliente == chamado.cliente && c.idServidor == null,
    );
    for (final c in conversas) {
      if (c.chamado.cliente == chamado.cliente) c.situacao = 'cancelado';
    }
    notifyListeners();
  }
}

/// Instância única usada pelo app enquanto não há backend.
final conversasProfissional = ConversasProfissionalRepo();
