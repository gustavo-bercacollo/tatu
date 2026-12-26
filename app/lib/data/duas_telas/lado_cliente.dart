// MODO DE TESTE "duas telas": o que o cliente faz com os recados do
// profissional. Guarda o que chegar antes de a conversa existir.
import '../../shared/formatadores.dart';
import '../aviso_mensagem.dart';
import '../conversas.dart';
import '../pedidos.dart';
import '../fim_atendimento.dart';
import '../novo_valor.dart';
import 'ponte.dart';
import '../pedido_servidor.dart';

class LadoCliente {
  Conversa? _conversa;
  final _fila = <Recado>[];

  /// Chamado que a outra janela aceitou e espera a escolha (RN-302).
  String? idChamado;

  void ligar(Ponte p) => p.recados.listen(_receber);

  /// RN-304: escolheu o profissional da outra janela.
  void escolheu() => _avisar('escolheu');

  /// RN-305: "Ver outro profissional".
  void escolheuOutro() => _avisar('escolheu_outro');

  /// RN-308: o tempo para escolher acabou (o profissional é liberado; no
  /// servidor, o pedido fica pausado e não conta como troca).
  void tempoAcabou() => _avisar('tempo_acabou');

  /// O cliente cancelou a busca (no servidor, o pedido é cancelado).
  void cancelou() {
    idChamado = null;
    ponte?.enviar({'tipo': 'cancelou'});
  }

  void _avisar(String tipo) {
    final id = idChamado;
    if (id == null) return;
    idChamado = null;
    ponte?.enviar({'tipo': tipo, 'id': id});
  }

  /// O cliente aceitou o profissional: a conversa começou.
  /// [manterValor]: a conversa voltou do servidor com o valor já pago.
  void comecou(Conversa c, {bool manterValor = false}) {
    // Quem manda o valor é a outra janela, não o exemplo pronto.
    if (!manterValor) c.valor = null;
    _conversa = c;
    _fila
      ..forEach(_receber)
      ..clear();
  }

  void restaurar() {
    _conversa = null;
    idChamado = null;
    _fila.clear();
  }

  /// #285: o que o profissional fez aparece no topo do app para quem está
  /// em outra tela (o valor, em [ConversasRepo.receberValor]).
  void _avisarNoTopo(Recado r) {
    final c = _conversa;
    if (c == null || r['antigo'] == true) return;
    if (r['tipo'] == 'encerrado') return _avisarEncerrado(c, r);
    if (atendimentoNaTela) return;
    final (texto, etapa) = switch (r['tipo']) {
      'a_caminho' => ('Está a caminho', true),
      'cheguei' => ('Chegou. Passe o código para começar', true),
      'concluiu' => ('Concluiu o serviço. Toque para confirmar', true),
      'profissional_cancelou' => (
        'Cancelou o atendimento. Nada foi cobrado',
        false,
      ),
      'aceitou_proposta' => (
        'Aceitou o valor de ${reais((r['total'] as num).toDouble())}',
        false,
      ),
      _ => (null, false),
    };
    if (texto == null || (!etapa && conversas.vendo == c)) return;
    conversas.avisarNoTopo(
      c,
      texto,
      abreAtendimento: etapa,
      doAtendimento: true,
    );
  }

  /// #335: o profissional encerrou sem concluir. Só a visita cobrada
  /// aparece sempre: as outras duas já têm tela cheia.
  void _avisarEncerrado(Conversa c, Recado r) {
    final fim = FimAtendimento.de(r['fim']);
    if (fim == null) return;
    final sempre = fim == FimAtendimento.soVisita;
    if (!sempre && (atendimentoNaTela || conversas.vendo == c)) return;
    final cobrado = reaisInteiros(r['cobrado'] as num? ?? 0);
    conversas.avisarNoTopo(
      c,
      switch (fim) {
        FimAtendimento.soVisita =>
          '${c.artigo.toUpperCase()} ${c.primeiroNome} encerrou o '
              'atendimento. Você paga só a visita: $cobrado.',
        FimAtendimento.naoApareceu =>
          'Você não estava no local. Você paga só o deslocamento: $cobrado.',
        FimAtendimento.longe => 'Teve um imprevisto. Nada foi cobrado',
      },
      doAtendimento: true,
      encerrado: true,
      sempre: sempre,
    );
  }

  void _receber(Recado r) {
    final tipo = r['tipo'];
    // Chamado novo aceito: o que veio antes era da conversa anterior.
    if (tipo == 'aceito') {
      _conversa = null;
      _fila.clear();
      return;
    }
    _avisarNoTopo(r);
    // Andamento no local, no pedido aberto.
    switch (tipo) {
      case 'codigo_porta':
        return pedidos.definirCodigo(r['codigo'] as String); // RN-39
      case 'a_caminho':
        return pedidos.saiu(); // RN-76
      case 'cheguei':
        return pedidos.chegou(
          em: conversas.chegadas[pedidoEmConversa],
        ); // RN-80
      case 'codigo_certo':
        return pedidos.codigoDigitado(); // RN-39
      case 'concluiu':
        return pedidos.profissionalConcluiu(
          em: DateTime.tryParse(r['em'] as String? ?? '')?.toLocal(),
        ); // RN-31
      case 'confirmou_sozinho':
        // Já confirmado aqui ("Sim, confirmar"): nada a fazer.
        final p = pedidos.andamentos
            .where((p) => conversas.numeroDoPedido(p) == r['pedido'])
            .firstOrNull;
        if (p == null || !p.aguardandoConfirmacao) return;
        final antigo = r['antigo'] == true;
        pedidos.concluidoNoServidor(p, aoVivo: !antigo);
        if (antigo) ConversasRepo.aoConcluir?.call();
        return;
    }
    if (tipo != 'msg' &&
        tipo != 'valor' &&
        tipo != 'novo_valor' &&
        tipo != 'aceitou_proposta' &&
        tipo != 'encerrada_sem_resposta' &&
        tipo != 'encerrado' &&
        tipo != 'profissional_cancelou') {
      return;
    }
    final c = _conversa;
    if (c == null) return _fila.add(r);
    switch (tipo) {
      case 'profissional_cancelou':
        // RN-44: nada cobrado; a reserva é liberada.
        conversas.profissionalCancelou(c);
        pedidos.profissionalCancelou(c.nome);
      case 'encerrado':
        final fim = FimAtendimento.de(r['fim']);
        if (fim == null) return;
        final cobrado = (r['cobrado'] as num? ?? 0).toDouble();
        final km = (r['km'] as num?)?.toDouble();
        conversas.profissionalCancelou(c, cobrado: cobrado, km: km);
        pedidos.encerradoPeloProfissional(
          c.nome,
          fim,
          cobrado: cobrado,
          km: km,
          pedido: r['pedido'] as String?,
        );
        ConversasRepo.aoConcluir?.call();
      case 'encerrada_sem_resposta':
        conversas.encerrarSemResposta(c); // RN-325
      case 'msg':
        conversas.receberMensagem(
          c,
          r['texto'] as String,
          em: DateTime.tryParse(r['em'] as String? ?? '')?.toLocal(),
        );
      case 'valor':
        conversas.receberValor(
          c,
          visita: (r['visita'] as num).toDouble(),
          servico: (r['servico'] as num).toDouble(),
          sinal: (r['sinal'] as num? ?? 0).toDouble(),
          em: DateTime.tryParse(r['em'] as String? ?? '')?.toLocal(),
          antigo: r['antigo'] == true,
        );
      case 'novo_valor':
        // RN-32: no meio do serviço.
        final n = NovoValor.doRecado(r);
        if (n == null || r['cliente'] == false) return;
        conversas.receberNovoValorNoServico(c, n, antigo: r['antigo'] == true);
      case 'aceitou_proposta':
        final visita = c.valor?.visita ?? 0;
        final total = (r['total'] as num).toDouble();
        conversas.receberValor(
          c,
          visita: visita <= total ? visita : 0,
          servico: total - (visita <= total ? visita : 0),
          sinal: (r['sinal'] as num? ?? 0).toDouble(),
          em: DateTime.tryParse(r['em'] as String? ?? '')?.toLocal(),
          antigo: true,
        );
        conversas.confirmarValor(c);
    }
  }
}

final ladoCliente = LadoCliente();
