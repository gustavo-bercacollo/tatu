import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import 'dicas.dart';
import 'partes.dart';

/// RN-281: Dicas do cliente. O texto é o de `docs/dicas-cliente.md`:
/// mudou lá, muda aqui (e nunca nas telas).

/// #112: com o plano fixo escondido, a dica fala só de "Pedir de novo".
List<SecaoDicas> get dicasCliente => [
  for (final s in secoesDicasCliente)
    s.com([
      for (final a in s.artigos)
        a.id == 'cliente-pedirdenovo' && !Partes.planoFixo
            ? ArtigoDica(
                id: a.id,
                titulo: 'Gostou? Chame de novo',
                resumo: a.resumo,
                dicas: a.dicas.sublist(0, 2),
                ilustracao: a.ilustracao,
              )
            : a,
    ]),
];

const secoesDicasCliente = [
  SecaoDicas(
    nome: 'Pedir e escolher bem',
    frase: 'Ser bem atendido de primeira',
    icone: TablerIcons.search,
    artigos: [
      ArtigoDica(
        id: 'cliente-descreva',
        titulo: 'Descreva e mande uma foto',
        resumo: 'O valor vem certo de primeira, sem vai e volta.',
        dicas: [
          'Diga o que quebrou, onde fica e o que acontece.',
          'Mande uma foto: o profissional entende antes de ir.',
          'Quanto mais claro, mais certo vem o valor.',
        ],
        ilustracao: IlustracaoTipo.descreva,
      ),
      ArtigoDica(
        id: 'cliente-perfil',
        titulo: 'Escolha pelo perfil, não só pelo preço',
        resumo: 'Três coisas mostram quem faz bem feito.',
        dicas: [
          'Veja a nota e quantos serviços a pessoa já fez.',
          'Olhe as fotos dos trabalhos e o selo de verificado.',
          'Não gostou? Toque em "Ver outro profissional".',
        ],
        ilustracao: IlustracaoTipo.perfil,
      ),
      ArtigoDica(
        id: 'cliente-pedirdenovo',
        titulo: 'Gostou? Chame de novo ou deixe fixo',
        resumo: 'A mesma pessoa, num toque.',
        dicas: [
          'Na Atividade ou no chat, toque em "Pedir de novo".',
          'O pedido já vem preenchido. É só chamar.',
          'Precisa toda semana? Segure a conversa e toque em "Tornar fixa".',
        ],
        ilustracao: IlustracaoTipo.pedirDeNovo,
      ),
    ],
  ),
  SecaoDicas(
    nome: 'Preço sem surpresa',
    frase: 'Saber o que vai pagar',
    icone: TablerIcons.wallet,
    artigos: [
      ArtigoDica(
        id: 'cliente-combinado',
        titulo: 'O valor é combinado antes',
        resumo: 'Nada muda sem você aprovar no app.',
        dicas: [
          'Você vê visita e serviço separados antes de confirmar.',
          'Se o serviço crescer, chega um novo valor e você decide.',
          'Sem a sua aprovação, a cobrança não muda.',
        ],
        ilustracao: IlustracaoTipo.combinado,
      ),
      ArtigoDica(
        id: 'cliente-cancelar',
        titulo: 'Cancelou ou não estava? Quanto custa',
        resumo: 'Quase sempre é grátis. Quando não é, é pouco.',
        dicas: [
          'Até 2 min depois que o profissional sair: grátis.',
          'Depois disso, você paga só o deslocamento, até R\$ 25.',
          'Ele chegou e você não estava? Também só o deslocamento.',
        ],
        ilustracao: IlustracaoTipo.cancelar,
      ),
    ],
  ),
  SecaoDicas(
    nome: 'Sua segurança',
    frase: 'Cuidados que importam',
    icone: TablerIcons.shield_check,
    artigos: [
      ArtigoDica(
        id: 'cliente-codigo',
        titulo: 'O código é só na porta',
        resumo: 'Ele prova que é a pessoa certa na sua casa.',
        dicas: [
          'O código aparece no app quando o profissional está chegando.',
          'Passe pessoalmente, conferindo a foto do perfil.',
          'Nunca mande por mensagem, nem se pedirem.',
        ],
        ilustracao: IlustracaoTipo.codigo,
      ),
      ArtigoDica(
        id: 'cliente-peloapp',
        titulo: 'Pague só pelo app',
        resumo: 'Fora do app, você perde a garantia e a proteção.',
        dicas: [
          'Pagamento só no app: cartão ou Pix.',
          'Fora do app, não existe "Algo errado" nem dinheiro guardado.',
          'Pediram pagamento por fora? Desconfie e denuncie.',
        ],
        ilustracao: IlustracaoTipo.peloApp,
      ),
      ArtigoDica(
        id: 'cliente-mulheres',
        titulo: 'Prefere ser atendida por uma mulher?',
        resumo: 'Você escolhe uma vez e vale para todos os pedidos.',
        dicas: [
          'Vá em Perfil → Segurança → Preferências de atendimento.',
          'Ligue "Só profissionais mulheres".',
          'Pode demorar um pouco mais para alguém aceitar.',
        ],
        ilustracao: IlustracaoTipo.mulheres,
      ),
    ],
  ),
  SecaoDicas(
    nome: 'Se der problema',
    frase: 'Seu dinheiro protegido',
    icone: TablerIcons.help_circle,
    artigos: [
      ArtigoDica(
        id: 'cliente-algoerrado',
        titulo: '"Algo errado": seu dinheiro fica guardado',
        resumo: 'Primeiro a profissional resolve. Se não, o Tatu decide.',
        dicas: [
          'Toque em "Algo errado?", conte o que houve e tire fotos.',
          'A profissional volta e arruma, ou devolve o dinheiro.',
          'Se ela não concordar, o Tatu decide pelas fotos e pela conversa.',
        ],
        ilustracao: IlustracaoTipo.algoErrado,
      ),
      ArtigoDica(
        id: 'cliente-garantia',
        titulo: 'Até quando vale a garantia',
        resumo: 'A data certa está no recibo de cada serviço.',
        dicas: [
          'Serviço que dura (ex.: elétrica): 90 dias.',
          'Serviço que não dura (ex.: faxina): 30 dias.',
          'Depois disso, seus direitos de consumidor continuam.',
        ],
        ilustracao: IlustracaoTipo.garantia,
      ),
    ],
  ),
];
