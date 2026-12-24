/// #335: como o profissional encerra o atendimento sem concluir. Quem
/// decide se pode, e quanto é cobrado, é o servidor.
enum FimAtendimento {
  /// RN-33: não houve serviço; o cliente paga só a visita.
  soVisita('so_visita', 'encerrar_so_visita'),

  /// RN-81/RN-250: esperou 10 min; o cliente paga só o deslocamento.
  naoApareceu('nao_apareceu', 'cliente_nao_apareceu'),

  /// RN-253: longe do endereço por mais de 5 min; nada é cobrado. Só o
  /// servidor encerra assim.
  longe('longe', null);

  const FimAtendimento(this.nome, this.funcao);

  /// O nome no servidor (`pedidos.encerramento`).
  final String nome;
  final String? funcao;

  static FimAtendimento? de(Object? nome) =>
      values.where((f) => f.nome == nome).firstOrNull;
}

/// Pede o fim ao servidor e devolve quanto foi cobrado do cliente. Nulo =
/// sem internet: o pedido foi para a fila e vai sozinho depois. Recusa =
/// ErroLogin (nada mudou). Sem servidor (exemplos e testes), é nulo.
Future<double?> Function(FimAtendimento fim)? encerrarNoServidor;
