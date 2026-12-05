// MODO DE TESTE "duas telas": o que o cliente faz com os recados do
// profissional. Guarda o que chegar antes de a conversa existir.
import '../conversas.dart';
import 'ponte.dart';

class LadoCliente {
  Conversa? _conversa;
  final _fila = <Recado>[];

  void ligar(Ponte p) => p.recados.listen(_receber);

  /// O cliente aceitou o profissional: a conversa começou.
  void comecou(Conversa c) {
    // Quem manda o valor é a outra janela, não o exemplo pronto.
    c.valor = null;
    _conversa = c;
    _fila
      ..forEach(_receber)
      ..clear();
  }

  void restaurar() {
    _conversa = null;
    _fila.clear();
  }

  void _receber(Recado r) {
    final tipo = r['tipo'];
    // Chamado novo aceito: o que veio antes era da conversa anterior.
    if (tipo == 'aceito') return restaurar();
    if (tipo != 'msg' && tipo != 'valor' && tipo != 'aceitou_proposta') return;
    final c = _conversa;
    if (c == null) return _fila.add(r);
    switch (tipo) {
      case 'msg':
        conversas.receberMensagem(c, r['texto'] as String);
      case 'valor':
        conversas.receberValor(
          c,
          visita: (r['visita'] as num).toDouble(),
          servico: (r['servico'] as num).toDouble(),
        );
      case 'aceitou_proposta':
        final visita = c.valor?.visita ?? 0;
        final total = (r['total'] as num).toDouble();
        conversas.receberValor(
          c,
          visita: visita <= total ? visita : 0,
          servico: total - (visita <= total ? visita : 0),
        );
        conversas.confirmarValor(c);
    }
  }
}

final ladoCliente = LadoCliente();
