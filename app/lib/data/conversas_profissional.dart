import 'package:flutter/foundation.dart';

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
  final String? concluidaEm;

  /// RN-42: mensagens trocadas depois do serviço (texto, minha).
  final List<(String, bool)> depois;

  /// Dia dessas mensagens ("12 nov").
  final String? diaDepois;

  final ChamadoNovo chamado;
  final String _ultima;
  String quando;

  /// Última mensagem de texto (as marcações internas do chat começam
  /// com ).
  String get ultima {
    for (final m in (aoVivo ?? const <(String, bool)>[]).reversed) {
      if (!m.$1.startsWith('')) return m.$1;
    }
    return _ultima;
  }

  int naoLidas;
  final SeloConversa selo;
  final String textoSelo;

  /// Valor do último serviço concluído; null = em andamento. RN-42: a
  /// conversa continua aberta, só vai para "Anteriores".
  final double? concluidaPor;

  bool get concluida => concluidaPor != null;
  String get nome => chamado.cliente;
}

/// Conversas do profissional. Versão simulada (sem backend).
class ConversasProfissionalRepo extends ChangeNotifier {
  ConversasProfissionalRepo() {
    restaurar();
  }

  final conversas = <ConversaProfissional>[];

  List<ConversaProfissional> get emAndamento => [
    for (final c in conversas)
      if (!c.concluida) c,
  ];

  List<ConversaProfissional> get anteriores => [
    for (final c in conversas)
      if (c.concluida) c,
  ];

  void restaurar() {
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
    conversas.removeWhere((c) => c.aoVivo != null && !c.concluida);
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

  /// O chat mudou a conversa (ex.: mensagem enviada): a lista atualiza.
  void avisar() => notifyListeners();

  void limpar() {
    conversas.clear();
    notifyListeners();
  }

  void marcarLida(ConversaProfissional c) {
    c.naoLidas = 0;
    notifyListeners();
  }

  /// Cancelou o atendimento: a conversa sai da lista.
  void cancelar(ChamadoNovo chamado) {
    conversas.removeWhere((c) => c.chamado.cliente == chamado.cliente);
    notifyListeners();
  }
}

/// Instância única usada pelo app enquanto não há backend.
final conversasProfissional = ConversasProfissionalRepo();
