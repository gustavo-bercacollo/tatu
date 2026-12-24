import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import 'dicas.dart';
import 'partes.dart';

/// RN-280: Dicas do profissional. O texto é o de
/// `docs/dicas-profissional.md`: mudou lá, muda aqui (e nunca nas telas).

/// #112: com o plano fixo escondido, sai o artigo dele.
List<SecaoDicas> get dicasProfissional => [
  for (final s in secoesDicasProfissional)
    s.com([
      for (final a in s.artigos)
        if (a.id != 'fixo' || Partes.planoFixo) a,
    ]),
];

const secoesDicasProfissional = [
  SecaoDicas(
    nome: 'Ganhar mais chamados',
    frase: 'Ser escolhido pelo cliente',
    icone: TablerIcons.trending_up,
    artigos: [
      ArtigoDica(
        id: 'aceita',
        titulo: 'Quem aceita primeiro, leva',
        resumo: 'O pedido vai para todos ao mesmo tempo. A rapidez vale ouro.',
        dicas: [
          'Fique online só quando puder sair na hora.',
          'Leia o pedido e aceite em segundos: o primeiro que aceita fala '
              'com o cliente.',
          'Aceite só o que vai fazer. Cancelar depois baixa sua posição na '
              'fila.',
        ],
        ilustracao: IlustracaoTipo.aceita,
      ),
      ArtigoDica(
        id: 'fotos',
        titulo: 'Fotos que vendem por você',
        resumo: 'O cliente olha suas fotos antes de decidir se fica com você.',
        dicas: [
          'Mostre o trabalho pronto, de perto e de longe.',
          'Antes e depois convence mais que qualquer texto.',
          'Luz boa, sem rosto, sem endereço e sem telefone (são recusadas).',
        ],
        ilustracao: IlustracaoTipo.fotos,
      ),
    ],
  ),
  SecaoDicas(
    nome: 'Negociar bem',
    frase: 'Combinar o valor certo',
    icone: TablerIcons.wallet,
    artigos: [
      ArtigoDica(
        id: 'visita',
        titulo: 'A visita paga sua ida',
        resumo: 'Use a visita para nunca sair de casa no prejuízo.',
        dicas: [
          'Coloque na visita o custo da ida e do seu tempo.',
          'Se o cliente estiver lá e o serviço não sair, a visita é sua.',
          'Se ele não estiver, você recebe o deslocamento.',
        ],
        ilustracao: IlustracaoTipo.visita,
      ),
      ArtigoDica(
        id: 'valor',
        titulo: 'O valor que o cliente aceita de primeira',
        resumo: 'Pergunte antes de mandar o valor.',
        dicas: [
          'Faça 1 ou 2 perguntas e peça uma foto do problema.',
          'Separe visita e serviço e diga em uma frase o que está incluso.',
          'Responda rápido: o valor vale 30 minutos.',
        ],
        ilustracao: IlustracaoTipo.valor,
      ),
      ArtigoDica(
        id: 'cresceu',
        titulo: 'O serviço cresceu? Novo valor no app',
        resumo: 'Nunca combine a mais por fora.',
        dicas: [
          'Achou mais problema? Mande um novo valor pelo chat.',
          'O cliente aprova e o pagamento sobe na hora.',
          'Se ele recusar, faça só o combinado ou encerre cobrando a visita.',
        ],
        ilustracao: IlustracaoTipo.cresceu,
      ),
    ],
  ),
  SecaoDicas(
    nome: 'Não perder dinheiro',
    frase: 'Proteger o que é seu',
    icone: TablerIcons.shield_check,
    artigos: [
      ArtigoDica(
        id: 'garantido',
        titulo: 'Só saia com "Pagamento garantido"',
        resumo: 'Se a tela não mostrar, não vá.',
        dicas: [
          '"Aguardando o pagamento": espere, não saia ainda.',
          '"Pagamento garantido · pode ir": o dinheiro já está reservado.',
          'Sem pagamento em 10 minutos, você fica livre, sem falta.',
        ],
        ilustracao: IlustracaoTipo.garantido,
      ),
      ArtigoDica(
        id: 'espera',
        titulo: 'Cliente não apareceu? Espere no endereço',
        resumo: 'Os 10 minutos só contam com você lá.',
        dicas: [
          'Toque em "Cheguei" e mande mensagem ou ligue pelo app.',
          'Se se afastar, o tempo para. Mais de 5 min longe, o atendimento '
              'acaba.',
          'Depois de 10 min: "Cliente não apareceu" e você recebe o '
              'deslocamento.',
        ],
        ilustracao: IlustracaoTipo.espera,
      ),
      ArtigoDica(
        id: 'fora',
        titulo: 'Pagamento por fora é golpe contra você',
        resumo: 'Fora do app, ninguém garante seu dinheiro.',
        dicas: [
          'Sem pagamento garantido: o cliente pode não pagar.',
          'Comprovante de Pix falso é o golpe mais comum.',
          'Serviço por fora não vira avaliação nem selo.',
        ],
        ilustracao: IlustracaoTipo.fora,
      ),
    ],
  ),
  SecaoDicas(
    nome: 'Ter clientes fixos',
    frase: 'Cliente que volta sempre',
    icone: TablerIcons.users,
    artigos: [
      ArtigoDica(
        id: 'denovo',
        titulo: 'O que faz o cliente chamar de novo',
        resumo: 'O cliente volta por 3 motivos.',
        dicas: [
          'Chegar na hora (ou avisar pelo app se atrasar).',
          'Deixar o lugar limpo como encontrou.',
          'Explicar o que fez e mostrar a foto do serviço pronto.',
        ],
        ilustracao: IlustracaoTipo.deNovo,
      ),
      ArtigoDica(
        id: 'fixo',
        titulo: 'Plano fixo: dinheiro certo toda semana',
        resumo: 'Cliente que chama sempre pode virar fixo.',
        dicas: [
          'Sugira no chat: "Quer me deixar fixa? Toque em Tornar fixa."',
          'O valor é por visita e cai a cada visita feita.',
          'Até 2 dias por semana na mesma casa. Não vai? Avise antes.',
        ],
        ilustracao: IlustracaoTipo.fixo,
      ),
    ],
  ),
];
