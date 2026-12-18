import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../shared/formatadores.dart';
import 'ajuda.dart';
import 'atendimento_profissional.dart';
import 'conversas_profissional.dart';
import 'exemplos.dart';
import 'pedidos.dart';

const _maximo = 10;

/// #246: "Qual pedido?" do suporte mostra os pedidos de verdade da pessoa,
/// os mais novos primeiro (os de exemplo ficam só nos testes).
List<PedidoRecente> recentesDaAjuda(ConteudoAjuda conteudo) {
  if (Exemplos.ligados) return conteudo.recentes;
  final lista = conteudo.profissional
      ? [
          for (final c in [
            ...conversasProfissional.emAndamento,
            ...conversasProfissional.anteriores,
          ])
            _chamado(c),
        ]
      : [
          for (final p in pedidos.andamentos)
            PedidoRecente(
              servico: p.servico,
              profissional: p.primeiroNome,
              resumo: p.descricao,
              descricao: p.descricao,
              quando: 'Agora',
              saudacao:
                  'Vi seu pedido com ${p.artigoNome.toLowerCase()[0]}'
                  '${p.artigoNome.substring(1)}. Como ajudo?',
            ),
          for (final p in pedidos.concluidos)
            PedidoRecente(
              servico: p.servico,
              profissional: p.profissional.split(' ').first,
              resumo: p.descricao,
              descricao: p.descricao,
              quando: p.dia,
              saudacao:
                  'Vi seu pedido com ${p.feminino ? 'a' : 'o'} '
                  '${p.profissional.split(' ').first}. Como ajudo?',
            ),
        ];
  return lista.take(_maximo).toList();
}

PedidoRecente _chamado(ConversaProfissional c) {
  final valor = c.concluidaPor ?? 0;
  return PedidoRecente(
    rotulo: 'Chamado',
    servico: c.nome,
    profissional: '',
    titulo: valor > 0 ? '${c.nome} · ${reaisInteiros(valor)}' : c.nome,
    iniciais: c.nome,
    resumo: c.chamado.resumo,
    descricao: c.chamado.resumo,
    quando: c.quando,
    icone: TablerIcons.user,
    saudacao: 'Como posso ajudar com esse chamado?',
  );
}

/// O atendimento de agora do profissional (código da porta bloqueado).
PedidoRecente? chamadoDeAgora() => switch (conversasProfissional.doCliente(
  atendimentoProfissional.servico?.cliente,
)) {
  final c? => _chamado(c),
  null => null,
};
