import 'package:clock/clock.dart';

import '../shared/formatadores.dart';
import 'base_tecnica.dart';
import 'canal_tatu.dart';
import 'conta.dart';
import 'ganhos.dart';
import 'profissional.dart';
import 'retorno.dart';

/// Liga o retorno (RN-183 a RN-196) ao resto do app: faltas e dívida do
/// profissional, repasses presos e as mensagens do canal do Tatu.
/// Versão simulada: cliente e profissional estão no mesmo aparelho; cada
/// lado só recebe o que é dele (pelo nome da conta).

bool _ehOProfissional(String nome) =>
    profissional.nome.isNotEmpty && nome == profissional.nome;

bool _ehOCliente(String nome) => nome == conta.nomeCompleto;

/// RN-185/RN-188: repasses presos que cobrem a devolução. Do profissional
/// da demo, o que ele tem a receber; dos outros (simulados), o valor preso.
double saldoPresoDe(String nome) {
  final presos = retornos.presosDe(nome);
  if (!_ehOProfissional(nome)) return presos;
  final aReceber = ganhos.semana.aReceber;
  return presos < aReceber ? presos : aReceber;
}

/// RN-193: soma 1 falta ao profissional.
void faltaNoRetorno(String nome) {
  if (_ehOProfissional(nome)) profissional.registrarFalta();
}

/// RN-188: confere os prazos (48 h, 7 dias, não veio, "Resolveu?").
void conferirPrazosRetorno({DateTime? agora}) {
  final antes = {for (final r in retornos.retornos) r: r.situacao};
  retornos.conferirPrazos(agora: agora, falta: faltaNoRetorno);
  for (final r in retornos.retornos) {
    if (antes[r] != r.situacao &&
        r.situacao == SituacaoRetorno.resolvidoAutomatico) {
      _cobrar(r, RegrasRetorno.devolucao(r.valorServico));
      _avisarResolvidoAutomatico(r);
    }
  }
  // RN-215: lembretes na véspera e 1 hora antes, para os dois.
  final hoje = agora ?? clock.now();
  for (final r in retornos.retornos) {
    for (final d in retornos.lembretesDevidos(r, agora: hoje)) {
      _lembrar(r, d, hoje);
    }
  }
  // RN-199: fotos guardadas além do prazo são apagadas.
  retornos.apagarFotosAntigas(agora: agora);
}

/// RN-215: lembrete do retorno marcado, pelo canal do Tatu de cada lado.
void _lembrar(PedidoRetorno r, Duration antes, DateTime agora) {
  final m = r.marcadoPara!;
  final q = quandoRetorno(m);
  final quando = '${q[0].toLowerCase()}${q.substring(1)}';
  final resumo = antes >= const Duration(hours: 24)
      ? 'Retorno amanhã'
      : 'Retorno em 1 hora';
  final id =
      'retorno-lembrete-${r.servico}-${m.toIso8601String()}-'
      '${antes.inMinutes}';
  if (_ehOCliente(r.cliente)) {
    canalTatu.cliente.receber(
      MensagemTatu(
        id: '$id-cliente',
        em: agora,
        resumo: '$resumo com ${r.oProfissional}',
        texto:
            'Lembrete: o retorno com ${r.oProfissional} é $quando. Na hora, '
            'passe o código ${r.codigo}.',
      ),
    );
  }
  if (_ehOProfissional(r.profissional)) {
    canalTatu.profissional.receber(
      MensagemTatu(
        id: '$id-profissional',
        em: agora,
        resumo: '$resumo com ${r.oCliente}',
        texto:
            'Lembrete: o retorno com ${r.oCliente} é $quando. Peça o código '
            'na porta para começar.',
      ),
    );
  }
}

/// P157 · RN-198: o profissional recebe a decisão automática pelo canal
/// do Tatu, com "Pedir revisão".
void _avisarResolvidoAutomatico(PedidoRetorno r) {
  if (!_ehOProfissional(r.profissional)) return;
  canalTatu.profissional.receber(mensagemResolvidoAutomatico(r));
}

/// P157 · "Resolvido automaticamente · Devolução de R$ X · 1 falta".
MensagemTatu mensagemResolvidoAutomatico(PedidoRetorno r) {
  final em = r.decididoEm ?? clock.now();
  final motivo = switch (r.falha) {
    FalhaProfissional.naoMarcou => 'você não escolheu um horário no prazo',
    FalhaProfissional.naoVeio => 'você não veio no horário marcado',
    FalhaProfissional.semHorarioQueSirva => 'nenhum horário serviu para você',
    // RN-235: conta suspensa com o caso aberto.
    FalhaProfissional.suspenso => 'sua conta foi suspensa',
    _ =>
      'você não respondeu em '
          '${RegrasRetorno.respostaProfissional.inHours} horas',
  };
  return MensagemTatu(
    id: 'automatico-${r.servico}',
    em: em,
    resumo: 'Devolução automática',
    texto:
        'Oi, ${profissional.primeiroNome}! ${r.clienteFeminina ? 'A' : 'O'} '
        '${r.primeiroCliente} disse que algo deu errado no serviço de '
        '${r.diaServico} e $motivo.',
    decisao: DecisaoTatu(
      titulo: 'Devolução de ${reais(r.valorServico)}',
      texto: 'Sai do valor retido ou dos seus próximos repasses.',
      rodape: r.contouFalta ? '1 falta registrada' : 'Sem falta',
      rodapeAviso: r.contouFalta,
      automatica: true,
      revisaoServico: r.servico,
      revisaoEm: em,
      revisaoQuem: r.profissional,
    ),
    textoDepois:
        'Algo impediu sua resposta? Peça revisão em até '
        '${RegrasRetorno.prazoRevisao.inDays} dias. Uma pessoa do Tatu '
        'analisa.',
  );
}

/// RN-235: profissional suspenso ou banido: os retornos abertos dele
/// vão na hora para a resolução automática.
void retornosDoSuspenso(String nome) {
  for (final r in retornos.profissionalSuspenso(nome)) {
    _cobrar(r, RegrasRetorno.devolucao(r.valorServico));
    _avisarResolvidoAutomatico(r);
  }
}

/// RN-188: o profissional não apareceu no retorno marcado.
void naoVeioNoRetorno(PedidoRetorno r) {
  retornos.naoVeio(r, falta: faltaNoRetorno);
  _cobrar(r, RegrasRetorno.devolucao(r.valorServico));
  _avisarResolvidoAutomatico(r);
}

/// RN-263: "Devolvo o dinheiro".
bool devolverDinheiro(PedidoRetorno r) {
  if (!retornos.devolver(r)) return false;
  _cobrar(r, RegrasRetorno.devolucao(r.valorServico));
  return true;
}

/// RN-264: nenhum horário serve: devolução, sem falta.
bool nenhumHorarioServe(PedidoRetorno r) {
  if (!retornos.nenhumHorarioServe(r)) return false;
  _cobrar(r, RegrasRetorno.devolucao(r.valorServico));
  _avisarResolvidoAutomatico(r);
  return true;
}

/// RN-192: o que o profissional recebeu sai dos presos; sem saldo, vira
/// dívida ligada à conta dele no Tatu. A comissão o Tatu devolve.
void _cobrar(PedidoRetorno r, Devolucao d) {
  if (!_ehOProfissional(r.profissional) || d.total <= 0) return;
  // Devolução com chave única: nunca desconta duas vezes.
  if (idempotencia.jaFeita('devolucao:${r.servico}')) return;
  idempotencia.executar('devolucao:${r.servico}', () => true);
  final saldo = saldoPresoDe(r.profissional);
  final falta = d.doProfissional - saldo;
  if (falta > 0) profissional.registrarDivida(falta);
}

/// RN-266: a pessoa do Tatu decide. Encerra o caso, desconta do
/// profissional, conta a falta e avisa os dois pelo canal do Tatu.
void decidirRetorno(PedidoRetorno r, DecisaoMediacao d, {DateTime? agora}) {
  if (r.situacao != SituacaoRetorno.emMediacao) return;
  retornos.decidir(r, d, agora: agora, falta: faltaNoRetorno);
  if (d.fracao > 0) {
    _cobrar(r, RegrasRetorno.devolucao(r.valorServico, fracao: d.fracao));
  }
  final em = agora ?? clock.now();
  if (_ehOCliente(r.cliente)) {
    canalTatu.cliente.receber(mensagemDecisaoCliente(r, d, em));
  }
  if (_ehOProfissional(r.profissional)) {
    canalTatu.profissional.receber(mensagemDecisaoProfissional(r, d, em));
  }
}

/// RN-266: aviso legal no fim de toda decisão.
const avisoDecisao =
    'A decisão vale para o valor retido no app. Seus direitos no Procon e '
    'na Justiça continuam.';

/// Decisão para o cliente.
MensagemTatu mensagemDecisaoCliente(
  PedidoRetorno r,
  DecisaoMediacao d,
  DateTime em,
) {
  final valor = reais(r.valorServico * d.fracao);
  return MensagemTatu(
    id: 'decisao-cliente-${r.servico}',
    em: em,
    resumo: 'Decisão do Tatu sobre o seu aviso',
    texto:
        'Oi, ${r.primeiroCliente}! Olhamos o que você avisou sobre o '
        'serviço ${r.profissionalFeminino ? 'da' : 'do'} '
        '${r.primeiroProfissional} (${r.diaServico}).',
    decisao: d == DecisaoMediacao.semDefeito
        ? const DecisaoTatu(
            titulo: 'Não encontramos defeito',
            texto: 'O serviço ficou como o combinado.',
            rodape: 'O caso foi encerrado',
          )
        : DecisaoTatu(
            titulo: 'Devolvemos $valor',
            texto: 'No ${r.pagamento}, em até 7 dias.',
            rodape: 'O caso foi encerrado',
          ),
    textoDepois: avisoDecisao,
  );
}

/// Decisão para o profissional.
MensagemTatu mensagemDecisaoProfissional(
  PedidoRetorno r,
  DecisaoMediacao d,
  DateTime em,
) {
  final valor = reais(r.valorServico * d.fracao);
  return MensagemTatu(
    id: 'decisao-profissional-${r.servico}',
    em: em,
    resumo: 'Decisão do Tatu sobre um serviço',
    texto:
        'Oi, ${profissional.primeiroNome.isEmpty ? r.primeiroProfissional : profissional.primeiroNome}! '
        'Olhamos o que ${r.clienteFeminina ? 'a' : 'o'} ${r.primeiroCliente} '
        'avisou (serviço de ${r.diaServico}).',
    decisao: d == DecisaoMediacao.semDefeito
        ? const DecisaoTatu(
            titulo: 'Não tem defeito',
            texto: 'O valor é seu. Nada será descontado.',
            rodape: 'O caso foi encerrado',
          )
        : DecisaoTatu(
            titulo: 'Devolução de $valor',
            texto: 'Sai do valor retido ou dos seus próximos repasses.',
            rodape: d == DecisaoMediacao.temDefeito
                ? '1 falta registrada'
                : 'Ninguém foi punido',
            rodapeAviso: d == DecisaoMediacao.temDefeito,
          ),
    textoDepois: avisoDecisao,
  );
}
