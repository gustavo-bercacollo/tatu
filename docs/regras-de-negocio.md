# Tatu · Regras de negócio

Atualizado em 08/12/2026 (v72)

Este documento é a fonte única das regras do Tatu: o que o app faz, o que permite e o que proíbe. Se uma tela ou o código discordar daqui, vale o que está aqui.

## Como usar

- Cada regra tem um número fixo (RN-01, RN-02…). O número nunca muda nem é reaproveitado, para telas, código e conversas poderem citá-lo.
- Regra que mudou: a linha é reescrita.
- Regra ainda não decidida fica em Decisões em aberto, não nas seções.
- Problemas que o Tatu pode ter ficam em Problemas mapeados. Quando um é resolvido, as regras entram nas seções e o problema sai da lista.
- Valores marcados como exemplo (taxa de 10%, prazos) são provisórios até a decisão final.
- Regras marcadas com **(fase 2)** já estão decididas, mas só entram no app depois da primeira versão.
- Termos de Uso (`docs/termos-de-uso.md`) e Política de Privacidade (`docs/politica-de-privacidade.md`) são escritos a partir destas regras. Toda mudança de regra que afete cliente ou profissional atualiza esses documentos na mesma mudança (RN-150).
- Princípio que vale para tudo: o Tatu é prático e rápido. Menos telas, menos toques; caso raro se resolve dentro da tela que já existe.

## 1. Contas e cadastro

Uma pessoa tem uma conta só, que pode ter os dois perfis: cliente e profissional. O app primeiro mostra o que oferece e só pede cadastro quando é preciso (RN-271 a RN-278).

| RN | Regra |
| --- | --- |
| RN-01 | Uma conta por pessoa (CPF). A mesma conta pode ter perfil de cliente e de profissional. |
| RN-02 | Não existe senha. Entrar e cadastrar é por código enviado por SMS ou e-mail. Cinco códigos errados bloqueiam novas tentativas por 15 minutos. |
| RN-03 | O cadastro do cliente acontece no primeiro "Chamar", pelo celular (RN-274). E-mail é opcional, depois, no Perfil (recibos e recuperação da conta). |
| RN-04 | Trocar de perfil é direto, sem tela de escolha. Só aparece aviso quando há serviço em andamento ou o profissional está online. |
| RN-05 | Foto do perfil: foto própria ou um dos avatares prontos do Tatu. |
| RN-06 | O profissional passa por verificação com documento e selfie antes de receber chamados. A recusa pode ser corrigível (envia de novo) ou definitiva. |
| RN-07 | O profissional pode ter até 3 profissões, com até 3 especialidades cada. |
| RN-08 | O profissional recebe só por Pix, numa chave do mesmo CPF dele. |
| RN-09 | Nome, CPF e nascimento do profissional vêm do documento e ficam travados. Mudar o nome exige enviar novo documento. |
| RN-10 | O app do profissional sempre abre offline. Ficar online é uma escolha dele a cada uso. |
| RN-11 | Com mais de uma profissão, uma linha no painel do Início mostra em quais ele recebe chamados (ícones e nomes, ex.: "Encanador e Designer gráfico ›"; com 3 ou mais: "Encanador, Eletricista e mais 1 ›"), offline e online. Sem chips no painel. "Ficar online" entra direto com a última escolha, sem popup. Tocar na linha abre a folha "Receber chamados de", com uma chave por profissão e onde atende (no local ou à distância). A mudança vale na hora, também online. Pelo menos uma fica ligada (a última chave não desliga). O app lembra a escolha. Com uma profissão só, a linha não aparece. |
| RN-12 | "Sobre você": até 300 caracteres. Não aceita telefone, e-mail nem rede social. |
| RN-13 | Fotos de trabalhos: até 12, revisadas antes de aparecer. Recusadas se mostram rosto de pessoa ou endereço. |
| RN-14 | Encerrar o perfil profissional mantém a conta de cliente. Para voltar, ele refaz a verificação. |
| RN-15 | Excluir a conta apaga os dois perfis. Com pedido em andamento, a exclusão espera ele terminar; com dinheiro a receber, espera o último Pix. Com dívida (RN-192), a exclusão é aceita: o perfil some e o Tatu guarda só o necessário (dívida, provas e registros que a lei exige), como permite a LGPD (art. 16). A dívida continua ligada ao CPF dentro do Tatu. |
| RN-97 | No cadastro de cada profissão, o profissional marca como atende: no local, à distância ou os dois. Pode mudar depois no Perfil. |
| RN-110 | O Tatu é só para maiores de 18 anos, cliente e profissional. Não existe conta de menor nem "permissão dos pais": o adulto pede pela conta dele, com o endereço e o cartão dele. |
| RN-111 | No primeiro "Chamar", o cliente informa CPF e data de nascimento. O app consulta a Receita (Consulta CPF do Serpro, versão 3, que exige os dois dados) e recebe o nome e a idade. Não pedimos o nome. Menor de 18 vê "O Tatu é para maiores de 18 anos" e não entra. O cartão também precisa ser de um adulto (CPF do titular). |
| RN-112 | O profissional passa pela mesma consulta do CPF no passo 1 e vê a mesma tela de bloqueio se for menor de 18. A verificação com documento confirma a idade. |
| RN-156 | Profissões reguladas (lista em `docs/profissoes-reguladas.md`) exigem registro no conselho ou órgão competente. Ao escolher uma delas, o profissional informa conselho, estado e número. Não pedimos foto da carteirinha. |
| RN-157 | O Tatu confere o registro na consulta pública do conselho (até 2 dias úteis, exemplo). Até conferir, a profissão fica "Em análise" e não recebe chamados; as outras profissões dele seguem ativas. O nome do registro precisa ser o mesmo do documento da verificação. |
| RN-158 | Registro não encontrado: o profissional vê "Não encontramos seu registro" e pode corrigir o número ou falar com o suporte. |
| RN-159 | Registro conferido aparece no perfil para o cliente: "Registro conferido · [conselho] [número]/[UF]". |
| RN-160 | Registro cancelado, suspenso ou vencido (ex.: CNH) pausa só aquela profissão. O Tatu confere de novo periodicamente e antes do vencimento. Profissões da seção "Fora do Tatu por enquanto" não podem ser cadastradas. |
| RN-161 | No cadastro, a escolha da profissão segue o mesmo padrão do pedido do cliente: as principais aparecem como botões e "Outros" abre todas as profissões do Tatu separadas por segmento, com as mais procuradas no topo e busca (aceita sinônimos, ex.: "bombeiro hidráulico" → Encanador). A lista vem de `docs/catalogo-de-servicos.md`. **"Outros" não é profissão:** o botão é branco, com contorno cinza e uma seta para baixo, nunca fica preto (selecionado) e só abre a lista "Outras profissões". |
| RN-162 | Não achou a profissão: "Não achei a minha · Sugerir uma profissão ao Tatu". A sugestão fica em análise (até 2 dias úteis, exemplo) e, aprovada, entra no catálogo para todos. |
| RN-114 | O cadastro atende ao ECA Digital (Lei 15.211/2025, em vigor desde 17/03/2026): a idade é verificada de forma confiável, não só declarada. Revisar com advogado junto com os termos (RN-108). |


### Entrar sem cadastro

O app vende antes de pedir dados. Cadastro só quando é preciso, e com o mínimo.

| RN | Regra |
| --- | --- |
| RN-271 | **Sem cadastro.** O app abre direto na Home do cliente, sem conta. Dá para descrever o problema, escolher o serviço, ver os profissionais ativos e o catálogo. No topo, "Entrar" no lugar da foto, para quem já tem conta. A Home tem também o link "Quer trabalhar no Tatu?" para a área do profissional (RN-276). |
| RN-272 | **Card "Agora perto de você"** na Home: total de profissionais ativos agora no raio da busca (RN-19), fotos de alguns deles, tempo médio de chegada ("chegam em ~15 min") e quantos há de cada profissão. Números sempre reais, atualizados ao abrir a tela. |
| RN-273 | **Depois de descrever:** "[N] [profissão] ativos · chegam em ~[X] min" e os profissionais mais perto, com foto, primeiro nome, selo de verificado, nota e distância arredondada. Nunca a localização exata. **1 ativo:** um card largo com foto, nome, "★ nota · N serviços · X km" e o tempo de chegada num selo verde ("~18 min"); título "1 [profissão] ativo · chega em ~[X] min". **2 ativos:** dois cards lado a lado (foto, nome, nota e "X km de você"). **3 ou mais:** os 3 mais perto, com nome e, embaixo, "★ nota · X km" numa linha só (a nota nunca fica por cima da distância). **Nenhum:** RN-314. O botão "Chamar [profissão]" fica sempre no mesmo lugar. |
| RN-274 | **Cadastro no primeiro "Chamar",** em 2 passos, numa folha por cima da Home. **Passo 1 · "Falta pouco":** celular e código por SMS ("Sem senha. Você entra sempre pelo código."). **Passo 2 · "Quase lá":** CPF e data de nascimento ("Seu nome e sua idade vêm do CPF, direto da Receita."), endereço vindo do GPS, sempre mostrado como rua e número ("Rua Bruno Lobo, 29 · Vila Mariana · São Paulo"; nunca "Localização atual"), com "Alterar" à direita (abre a folha da RN-327) e o complemento opcional logo abaixo, no mesmo bloco, botão "Chamar [profissão]" e o aviso "Ao continuar, você aceita os Termos e a Privacidade.". Nunca pedimos nome, e-mail nem senha. CPF e data que não batem: "Confira o CPF e a data de nascimento"; 3 erros bloqueiam por 15 minutos. O pagamento é pedido no primeiro valor confirmado. |
| RN-275 | **(substituída pela RN-273)** Não existe mais o card laranja "Ainda estamos chegando aqui". Com 1 ou 2 ativos, o cliente vê esses profissionais normalmente, sem aviso. Com nenhum, vale a RN-314. |
| RN-276 | **Profissional sem cadastro:** tela "Quanto você pode ganhar no Tatu?" com a região (pelo GPS), botões de profissão, pedidos daquela profissão na região nos últimos 7 dias, valor médio por serviço (últimos 30 dias) e a lista "Pedidos agora" com tipo de serviço, bairro e há quanto tempo, com cadeado. Botão "Quero atender esses pedidos". Com poucos dados, "Seja um dos primeiros [profissão] de [bairro]". |
| RN-277 | **"3 passos para receber pedidos":** celular com código, documento e selfie ("Protege você e o cliente · 2 min"; nome, CPF e nascimento vêm do documento, RN-09) e chave Pix só no primeiro recebimento ("depois"). Profissão regulada segue a RN-156. |
| RN-328 | **O outro perfil aproveita a conta.** Quem já é cliente e decide trabalhar não digita de novo o que a conta tem: nome, CPF e celular aparecem preenchidos no passo "Seus dados" (o CPF fica travado, RN-01) e o código não é pedido de novo. Sobram profissões, documento e selfie (RN-06) e o Pix (RN-08). No sentido contrário, o profissional que chama um serviço pela primeira vez segue direto, sem o cadastro do cliente (RN-274), porque a conta já tem celular e CPF. O documento da verificação precisa ser da pessoa da conta: CPF diferente do da conta é recusado ("Este documento é de outra pessoa. Cada pessoa precisa da própria conta."). Quem usa o celular de outra pessoa da família sai da conta e cria a sua ("Não é você? Sair e criar a sua conta"). |
| RN-278 | **Privacidade dos números.** Contagens e médias são agregadas. Os pedidos mostrados ao profissional sem cadastro nunca têm a descrição escrita pelo cliente, endereço ou nome. De quem navega sem conta, o servidor não guarda dados ligados à pessoa; a localização serve só para os números da região. |

## 2. Pedido e busca

O cliente descreve o problema e toca em Chamar. O app avisa todos os profissionais perto ao mesmo tempo, e o primeiro que aceitar fala com ele.

| RN | Regra |
| --- | --- |
| RN-16 | O cliente descreve o problema e a IA sugere o serviço, que ele pode trocar. Com "Não sei qual serviço", a IA descobre pela descrição: ao identificar com certeza, "Não sei" deixa de ficar selecionado, a profissão encontrada fica selecionada (com o ícone de sugestão da IA; fora dos botões principais, aparece no lugar de "Outros") e o botão vira "Chamar [profissão]". Nunca fica "Chamar profissional". Quando a IA não tem certeza: RN-256 a RN-261. |
| RN-256 | **Certeza da IA.** A IA classifica cada descrição em 3 níveis: **certeza** (segue a RN-16, com o botão "Chamar [profissão]"), **dúvida** entre 2 ou 3 profissões (RN-257) ou **sem palpite** (RN-258). Nunca chama um profissional sozinha quando não tem certeza. |
| RN-257 | **Em dúvida.** Abaixo da caixa: "Qual destes resolve?" e "Pelo que você contou, pode ser um destes.", com 2 ou 3 profissões, cada uma com ícone e uma linha que ajuda a escolher (ex.: "Vazamento em cano dentro da parede"). Tocar marca a opção e o botão vira "Chamar [profissão]". "Nenhum destes" leva à RN-258. |
| RN-258 | **Sem palpite.** "Me conta um pouco mais" com uma pergunta só. No local: "Onde é o problema?" com [Água ou cano] [Luz ou tomada] [Porta ou fechadura] [Móvel ou montagem] [Limpeza] [Outro] e "Ou mande uma foto do problema · A gente vê o que é pela foto". À distância: "Sobre o que é?" com [Design] [Programação] [Aulas] [Contabilidade] [Vídeo e foto] [Outro]. Na caixa aparece em cinza a dica "+ o que quebrou, onde fica e o que acontece" (à distância: "+ o que é, para quando e o que você já tem"). Aparece no máximo uma vez por pedido. |
| RN-259 | **Ainda incerto.** Abre "Escolha o serviço": "Mais prováveis para o seu problema" no topo, depois todos os segmentos (busca no topo). No fim, só no local: "Não achei · Chamar um faz-tudo" com "Ele vê sua descrição e diz se consegue resolver antes de combinar o valor." Depois disso não há mais perguntas. Nada é cobrado antes de um valor confirmado, então um profissional errado só recusa. |
| RN-260 | **Perigo primeiro.** Se a descrição fala de cheiro de gás, faísca, fumaça, fio solto ou choque, aparece antes de tudo o aviso vermelho "Cheiro de gás? Primeiro, segurança." (texto conforme o risco) com "Saia do local, não acenda a luz nem use fogo. Depois ligue 193." e o botão "Ligar 193". A IA sugere a profissão certa (ex.: Instalador de gás, Eletricista) e o Faz-tudo nunca é oferecido. |
| RN-261 | **Aprender com as dúvidas.** Quando o pedido passa pela RN-258 ou RN-259, o app guarda a descrição e a profissão escolhida, sem nome, endereço nem fotos, para melhorar a IA e achar profissões que faltam no catálogo (RN-162). |
| RN-17 | O pedido usa o endereço do topo da Home. O app não pergunta o endereço a cada pedido. |
| RN-18 | O pedido vai ao mesmo tempo para todos os profissionais ativos perto. O primeiro que aceitar fala com o cliente. |
| RN-19 | O raio amplia sozinho em 3 etapas (1, 2 e 3 km). O cliente não escolhe o raio. |
| RN-20 | A busca continua em segundo plano. O cliente recebe notificação quando alguém aceitar, mesmo com o app fechado. |
| RN-21 | O cliente tem 3 minutos para aceitar o profissional encontrado. Passou o prazo, o profissional é liberado e o pedido continua salvo. |
| RN-22 | "Ver outro profissional" libera o atual e chama outro (até 3 vezes por pedido, RN-239). |
| RN-302 | **Profissional esperando o cliente escolher** (os 3 minutos da RN-21). O chat ainda não abre. O painel do Início mostra "Aguardando a [cliente]" com o relógio, "Ela está vendo seu perfil.", o resumo do pedido (profissão, descrição, bairro, distância e tempo, sem endereço exato), a rota no mapa até o bairro e o botão "Desistir". Desistir nessa hora não tem penalidade e o pedido segue para outro profissional. Enquanto espera, ele não recebe outros chamados. |
| RN-303 | Na espera, o profissional pode navegar pelo app. Nas outras abas aparece uma faixa preta no topo, "Aguardando a [cliente] · 2:15 ›", que volta para o painel. A faixa some quando o cliente responde. |
| RN-304 | **Cliente escolheu:** som de mensagem, vibração e o chat abre sozinho com o selo verde "A [cliente] escolheu você" e "Combinem os detalhes e o valor por aqui." Com o app fechado, chega notificação. |
| RN-305 | **Cliente escolheu outro, recusou ("Ver outro profissional") ou o tempo acabou:** o profissional volta a ficar online sozinho e vê no painel o aviso "A [cliente] escolheu outro profissional. Não conta contra você." (some com o X ou no próximo chamado). Não conta como recusa, cancelamento nem abandono. |
| RN-306 | **X na tela "Encontramos um(a) [profissão]".** O X só fecha a tela: não cancela, não recusa e não troca de profissional. A cliente volta ao Início. |
| RN-307 | Com a tela fechada, o Início mostra uma faixa preta no topo: foto, "Encontramos a [nome]", "Escolha em m:ss" e o relógio. Um toque reabre a tela. O relógio continua correndo e o profissional continua esperando (RN-302). |
| RN-308 | **O tempo para escolher acabou** (RN-21). O profissional é liberado (RN-305) e o pedido fica salvo. A cliente recebe notificação e vê a tela "O tempo para escolher acabou" ("A [nome] foi liberada para outros chamados. Seu pedido continua salvo."), com "Buscar de novo" e "Cancelar pedido" (grátis, ninguém saiu de casa). Se ela não abrir, o Início mostra uma faixa laranja, "Tempo para escolher acabou · [profissão] · pedido salvo ›", que leva a essa tela. |
| RN-309 | "Buscar de novo" conta como uma das 3 trocas do pedido (RN-239). Sem trocas sobrando, a tela mostra só "Cancelar pedido". |
| RN-310 | **O que o profissional vê no Novo chamado:** profissão e título curto do pedido; a descrição da cliente inteira, como ela escreveu (ou o texto do áudio); as fotos e arquivos em miniatura (toque abre em tela cheia; RN-139); tempo e km até lá; o bairro; urgência; foto ou inicial, primeiro nome, nota da cliente e número de pedidos no Tatu; "Endereço depois do valor" (RN-28) e a estimativa da região. Nunca mostra o endereço exato, o sobrenome nem o telefone. |
| RN-311 | **Busca em segundo plano na Atividade** (RN-20). Em "Em andamento", o pedido aparece como uma linha só: ponto verde pulsando, "Buscando [profissão]", "Avisamos quando alguém aceitar" e ›. Sem botões no card. Um toque abre a tela da busca (mapa com o raio), onde fica "Cancelar pedido". Não existe "Tentar de novo": a busca continua sozinha. |
| RN-312 | **Card de valor no chat.** Card branco com borda fina, no lugar em que foi enviado (RN-230). Pendente: "VALOR DO SERVIÇO", selo laranja "até [hora]" (RN-229), valor grande com centavos menores, a divisão ("Visita R$ 45 + serviço R$ 400") só quando as duas partes têm valor, uma linha única de pagamento ("Visa •••• 4242 · À vista ›") que abre a folha "Pagamento" (cartão ou Pix e parcelas, RN-91), "Reservamos agora, cobramos no fim", o botão "Confirmar R$ [valor]" e "Pedir outro valor" em preto. Confirmado: o mesmo card mais curto, com o selo verde "Confirmado", o valor, a divisão e "Visa •••• 4242 · cobramos no fim". Sem azul. |
| RN-313 | **Home sem profissionais ativos** (completa a RN-272). Nunca mostra "0 profissionais ativos". (1) Ninguém ativo agora, mas a região tem profissionais: ponto cinza, "Ninguém ativo neste momento", "[N] profissionais atendem sua região" e "Peça mesmo assim: avisamos quem ficar online". (2) Cidade sem profissionais: "O Tatu ainda não chegou aqui", "Serviços à distância funcionam em qualquer cidade" e o link "Avisar quando chegar". |
| RN-314 | **Profissão escolhida sem ativos.** (1) A região tem, mas ninguém está ativo: ponto cinza, "Nenhum [profissão] ativo agora" e, no lugar dos cards, as iniciais de alguns, "[N] [profissão] atendem sua região" e "Peça mesmo assim: avisamos quem ficar online". O botão "Chamar [profissão]" continua e o pedido vai para a busca em segundo plano (RN-20). (2) Nenhum na região: "Ainda sem [profissão] na sua região" e o botão vira "Avisar quando chegar". |
| RN-315 | **"Avisar quando chegar"** guarda a cidade e a profissão (sem cadastro, só no aparelho; com conta, na conta) e manda notificação quando o primeiro profissional começar a atender ali. O total de pedidos por cidade e profissão ajuda a escolher onde recrutar. |
| RN-316 | **Card da Home à distância** (aba "À distância", RN-92). Mesmo card do No local, adaptado: ponto verde, "Online agora · de todo o Brasil", "[N] profissionais online", fotos de alguns, "respondem em ~[X] min" e quantos há de cada profissão. Sem ninguém online: ponto cinza, "Ninguém online neste momento", "[N] profissionais atendem à distância" e "Peça mesmo assim: avisamos quem ficar online". Não existe "o Tatu não chegou aqui": à distância vale para qualquer cidade (RN-93). Números sempre reais. |
| RN-317 | **Profissão escolhida à distância.** "[N] [profissão] online · respondem em ~[X] min" e até 3 profissionais com foto, primeiro nome, selo de verificado, nota e número de serviços feitos (no lugar da distância). Sem ninguém online: ponto cinza, "Nenhum [profissão] online agora", iniciais de alguns, "[N] [profissão] atendem à distância", "Peça mesmo assim" e o botão "Chamar [profissão]" continua. Nenhum cadastrado no Tatu: "Ainda sem [profissão] no Tatu" e o botão vira "Avisar quando chegar" (RN-315). |
| RN-318 | **Chips de serviço da Home: sempre 2 linhas, "Outros" no fim da 2ª.** Vale para No local e À distância. O app percorre a lista de prioridade e põe cada profissão onde couber inteira; o que não cabe é pulado e entra a próxima, de nome menor. Na 2ª linha, o espaço do "Outros" fica reservado. Nunca diminui a fonte, nunca corta o nome com "…" e nunca abre 3ª linha. Em tela pequena cabem menos profissões, e tudo bem. Prioridade à distância: Designer, Programador, Professor, Advogado, Contador, Tradutor. Profissão escolhida em "Outros" entra no lugar da última profissão da 2ª linha, antes do "Outros". |
| RN-319 | **Menu ⋯ do chat** (canto direito do topo; o nome e a foto continuam abrindo o perfil). Menu suspenso, ícone à direita de cada item. Cliente: Ver perfil da [nome] (pessoa) · Tornar [nome] fixa ou Ver plano fixo (calendário com repetição) · Ligar para [nome] (telefone; só durante o atendimento, RN-140) · Ver pedido (relógio) · Ajuda com o pedido (interrogação) · separador · **Cancelar pedido** (X, vermelho; some depois do código, RN-169) · Denunciar (bandeira, vermelho). Profissional: Ligar para [cliente] · Ver chamado (documento) · Ver plano fixo (se houver) · Ajuda · separador · Cancelar atendimento (X, vermelho; RN-44) · Denunciar cliente (bandeira, vermelho). |
| RN-320 | **Folha "Cancelar pedido?"** (cliente). Foto e "[profissão] · [nome]". Bloco "Custo para cancelar agora": "R$ 0,00" com selo verde "Grátis", ou "R$ X" com selo laranja "Ele(a) já andou N km" (RN-43, RN-250, RN-252), e duas linhas do que acontece com o dinheiro ("A [nome] é avisada na hora · A reserva de R$ X é liberada" ou "R$ X de deslocamento vão para a [nome] · R$ Y da reserva são liberados"). Motivo opcional, só o Tatu vê: Resolvi sozinho · Achei caro · Está demorando · Outro. Botão principal "Manter pedido"; "Cancelar pedido" em texto vermelho embaixo. |
| RN-321 | **Depois de cancelar.** O chat fica só para leitura, com o divisor "Você cancelou · [hora]" ou "A [cliente] cancelou · [hora]" e um resumo cinza "Pedido cancelado". Cliente: "Cobrado R$ X" e "Reserva de R$ Y · Liberada"; no lugar do campo, "Conversa encerrada · o banco pode levar 2 dias" e o botão "Pedir de novo". Profissional: notificação; no chat, "Você recebe R$ X" e "Conta contra você: Não", com "Voltar ao início". Se ele já estava a caminho, abre a tela cheia "A [cliente] cancelou · Pode parar o deslocamento", "Você recebe R$ X · deslocamento de N km · sem taxa do Tatu", "Não conta contra você. Você continua online." e um só botão, "Voltar ao início". O motivo do cliente nunca aparece para o profissional. |
| RN-322 | **Atividade → Concluídos (cliente).** Agrupado por mês. Card: foto, nome, "[profissão] · [dia]", valor e "Pago" (ponto verde) ou "Cancelado" (cinza; valor "—" sem custo, ou o deslocamento cobrado). Chips: Pedir de novo (escuro, ícone de atualizar) · Recibo (só se houve cobrança) · Avaliar (só se não avaliou; depois, as estrelas no lugar). Sem "Tornar fixa" no card. Tocar no card abre o detalhe, inclusive no cancelado. **Pedido cancelado:** foto e nome, "O que aconteceu" (linha do tempo: Pedido feito, Valor combinado, Saiu para o endereço, Você cancelou, com horários), Serviço (riscado), Deslocamento, Pagamento e Total, e os botões "Pedir de novo" e "Preciso de ajuda com este pedido". Sem "Algo errado": não houve serviço. |
| RN-323 | **Pedido concluído (cliente).** Mesmo visual da RN-322: foto, nome e "Sua avaliação"; logo abaixo, o card do "Algo errado" (RN-45): nas primeiras 24 horas, verde, "Pagamento protegido por 24h · Algo errado? Avise até [hora]"; depois, branco, "O problema voltou? Avise sem custo até [data]" (ícone de repetir), que abre o retorno (RN-183 a RN-196). Em seguida, "O que aconteceu" (até "Você confirmou e pagou", com check verde), Endereço, Pagamento e Total, e os botões "Pedir de novo" e "Preciso de ajuda com este pedido". |
| RN-324 | **Atividade → Concluídos (profissional).** Agrupado por mês, com "R$ X recebidos" à direita do mês. Linha: foto, nome da cliente, "[profissão] · [dia, hora]", valor recebido e selo: "Pago" (verde), "Aguardando" (laranja), "Deslocamento" (verde) ou "Cancelado" (cinza, R$ 0). O grupo "Aguardando pagamento" continua no topo quando houver. Tocar na linha abre **"Detalhes do chamado"**: foto e nome, "O que aconteceu" (linha do tempo), Serviços, Gorjetas (100% suas) ou Deslocamento, Taxa do Tatu, e "Recebido" ou "A receber" em verde, com a data do Pix (e "não conta contra você" no cancelado). Botões: "Avaliar cliente" (só se não avaliou) e "Preciso de ajuda com este chamado". |
| RN-326 | **Onde ficam as dicas** (além da conversa do Tatu, RN-279). (1) **Segurar a conversa do Tatu** em Mensagens abre o menu de contexto (o mesmo da RN-208): Ver dicas (brilho) · Central de ajuda (interrogação) · Falar com o suporte (fone) · Avisos do Tatu (sino; abre Notificações, onde liga e desliga dicas e novidades). (2) **Perfil**, cliente e profissional: linha "Dicas Tatu" (brilho) logo acima de "Ajuda", com selo verde "Novo" nos primeiros 7 dias. (3) **Na hora certa**: no máximo um link pequeno por tela, que abre o artigo direto. Ex.: folha "Cancelar pedido?" → "Quanto custa cancelar?"; card de valor → "Como funciona a reserva?"; profissional antes de sair → "Só saia com Pagamento garantido". (4) **Telas vazias**: Atividade sem pedidos (cliente) → card "Primeiro pedido? Veja como descrever e escolher bem"; Início offline do profissional até o primeiro serviço → card "Primeiros dias no Tatu? Como receber mais chamados". Some depois do primeiro serviço. Dicas nunca aparecem na Home do cliente. "Sair da conta" fica centralizado. |
| RN-327 | **Folha "Onde vai ser o serviço?"** (aberta pelo endereço no topo da Home e pelo "Alterar" do cadastro e do pedido). Campo de busca por rua e número; "Usar localização atual" (seta verde) com a rua encontrada pelo GPS; "Endereços salvos" quando houver; resultados com rua e número em cima, bairro e cidade embaixo; e o link "Não achou? Ajuste o pino no mapa". Se o GPS não achar a rua, o campo do cadastro mostra "Confirme o endereço" e o botão "Chamar" só libera depois. |
| RN-23 | Se o cliente já tem um pedido ativo do mesmo serviço, o app pergunta antes de chamar outro. |
| RN-24 | Fora da área atendida, o app avisa e oferece "Me avise quando chegar". |
| RN-25 | Sem localização ativa, o cliente usa um endereço salvo. |
| RN-92 | Todo pedido é "No local" ou "À distância". O cliente escolhe na Home, num seletor acima dos serviços. O padrão é No local. |
| RN-93 | No pedido à distância o endereço e a localização não contam. O chamado vai para profissionais online de qualquer cidade que atendem à distância naquela profissão. |
| RN-94 | A busca à distância não usa raio. Vai em ondas: primeiro os mais bem avaliados que estão online, depois todos os online. |

## 3. Valor, visita e pagamento

Todo dinheiro sai do cliente e passa pelo app. O Tatu só paga do próprio bolso num caso: o refazer do retorno (RN-188), coberto pela reserva (RN-196).

| RN | Regra |
| --- | --- |
| RN-26 | O valor é combinado no chat. O profissional define dois valores: Visita (pode ser zero) e Serviço. O cliente confirma o total uma vez. |
| RN-27 | São até 3 rodadas de proposta. Sem acordo, o chamado é encerrado e nada é cobrado; a mesma pessoa só pode ser chamada de novo depois de 24 horas (RN-238). No 3º valor, o cliente confirma ou recusa (RN-300). |
| RN-28 | O endereço exato só vai para o profissional depois que o valor é confirmado. Antes disso, ele vê só o bairro e a distância. |
| RN-29 | Pagamento só pelo app: cartão ou Pix. Não existe pagamento "por fora" nem em dinheiro. |
| RN-30 | Ao confirmar o valor, o total fica reservado no cartão padrão. Não é cobrado ainda. |
| RN-31 | Quando o profissional toca em "Concluir serviço", o cliente confirma ("A [nome] concluiu o serviço. Está tudo certo?"). "Sim, confirmar" cobra na hora; "Algo errado" segura o valor e abre a contestação (RN-45). Sem resposta em 2 horas (exemplo), a conclusão é confirmada sozinha e o cliente é cobrado. Não existe tela de pagamento nem botão "Pagar". |
| RN-32 | Se o serviço for maior que o descrito, o profissional manda um novo valor pelo chat. Se o cliente aceita, a reserva sobe. Se recusa, o profissional faz só o combinado ou encerra cobrando só a visita. Limite de novos valores: RN-240. |
| RN-33 | A visita é cobrada quando o cliente está no local e o serviço não acontece. Se o cliente não estiver, vale só a taxa de deslocamento (RN-250). |
| RN-34 | O Tatu cobra comissão sobre todo serviço, visita incluída. Valor de exemplo: 10%. |
| RN-35 | O dinheiro fica retido por 24 horas depois da conclusão e então cai no Pix do profissional, já sem a comissão. |
| RN-36 | Reembolso volta pelo mesmo meio do pagamento: estorno no cartão ou devolução do Pix. |
| RN-87 | Cada valor combinado é um pagamento. O profissional pode enviar um novo valor na mesma conversa quantas vezes precisar: outro dia, outra etapa ou outro serviço. |
| RN-88 | O Tatu cobra a comissão em cada valor combinado. |
| RN-89 | Nenhum valor fica aberto por mais de 7 dias (exemplo). Passou disso, o app pede para concluir ou dividir o trabalho em partes. Não existe chamado aberto por meses. |
| RN-90 | Um valor em aberto não impede o profissional de ficar online e atender outros clientes. O cliente também pode ter vários profissionais ao mesmo tempo. |
| RN-91 | Valores altos podem ser parcelados no cartão. Exemplo: a partir de R$ 300, em até 6 vezes. |
| RN-141 | Gorjeta ("pagar um café") é opcional e só aparece na tela de avaliação, depois do serviço concluído: R$ 2, R$ 5, R$ 10 ou outro valor (até R$ 100, exemplo). Nunca no chat nem antes do serviço. |
| RN-142 | A gorjeta é cobrada no mesmo cartão, junto com o envio da avaliação. O Tatu não cobra comissão: 100% vai para o profissional, descontada só a taxa do cartão. Vai no Pix com o próximo repasse. |
| RN-143 | A gorjeta não muda a nota e não aparece para outros clientes. O profissional é avisado por notificação ("Ana deixou R$ 5 de gorjeta"). |
| RN-144 | Plano fixo: o cliente toca em "Tornar [nome] fixa" (no perfil aberto pelo chat, no menu do chat, segurando a conversa ou na opção "Precisa toda semana? Tornar a [nome] fixa" da folha "Pedir de novo", que aparece em qualquer profissão quando ainda não há plano com a pessoa; RN-208 e RN-209) e escolhe Mensal ou Semanal, 1 ou 2 vezes por semana, dia e horário. O profissional responde com o valor por visita e o valor pode ser negociado (RN-210); com o valor confirmado pelo cliente, o plano fica ativo. Ninguém renegocia a cada visita. |
| RN-145 | Limite legal: a mesma profissional vai no máximo 2 vezes por semana ao mesmo endereço pelo Tatu, somando plano fixo e pedidos avulsos, para qualquer serviço na casa. A 3ª visita na semana é bloqueada com o aviso: "Pelo Tatu, a mesma profissional pode vir até 2 vezes por semana. Para mais que isso, a lei exige contratação com carteira assinada." (Lei Complementar 150.) |
| RN-146 | O valor do plano é de pacote de visitas (valor por visita × visitas do período), combinado entre cliente e profissional; o Tatu não define. O valor de cada visita é **reservado na véspera** e **cobrado quando a visita é concluída**, como no avulso; o cliente vê o resumo do período (ex.: "8 visitas · R$ 1.200"). Comissão normal do Tatu em cada visita. Reserva recusada suspende a visita (RN-225). |
| RN-147 | O profissional pode avisar "Não vou nesta semana" sem penalidade: a visita não é cobrada e o Tatu avisa o cliente pelo canal oficial. Faltar sem avisar segue as regras de abandono (RN-76 a RN-79). Avisos seguidos: RN-242. |
| RN-148 | Cliente e profissional podem pausar (até 60 dias, RN-242) ou cancelar o plano quando quiserem, valendo a partir do próximo período. Mudar o valor exige nova proposta (mesma negociação da RN-210) e aceite dos dois. |
| RN-149 | Nos termos de uso, o cliente declara que contrata um serviço autônomo, que o Tatu só intermedia e que está ciente do limite de 2 visitas por semana. Revisar com advogado trabalhista. |
| RN-300 | No 3º valor, "Pedir outro valor" vira "Recusar valor" (vermelho) e o cartão avisa antes: "Último valor. Se recusar, a conversa com a [nome] termina sem custo." Recusar abre a folha "Recusar o valor?" com três saídas: "Recusar e chamar outro" (o pedido volta à busca, RN-18 a RN-20), "Recusar e cancelar pedido" (volta para a Home com "Pedido cancelado. Nada foi cobrado.") e "Voltar". Nada é cobrado, nem a visita, e o endereço exato nunca chega ao profissional (RN-28). |
| RN-301 | Depois da recusa, o profissional vê "Sem acordo de valor" ("A [cliente] recusou o último valor. O chamado foi encerrado sem custo e não conta contra você.") e continua online. Ele não recebe de novo o mesmo pedido. Sem acordo não conta como cancelamento (RN-64) nem como abandono (RN-79) para nenhum dos dois. A conversa fica nas Mensagens dos dois só para leitura, com "Sem acordo de valor". |

### Identificação do plano fixo

| RN | Regra |
| --- | --- |
| RN-200 | **Um selo só: "Plano fixo"**, cinza, com ícone de repetição, igual para cliente e profissional. Fica embaixo do nome ou da última mensagem, no mesmo lugar das pílulas de status ("Valor combinado", "Proposta 2 de 3"), nunca ao lado do nome (onde fica o selo de verificado). Não existe seção própria de fixos. |
| RN-201 | Onde o selo aparece. **Cliente:** Mensagens (lista) e Atividade → Concluídos (cobrança do plano). No card de Atividade → Em andamento, o selo tem outro formato (RN-206). **Profissional:** Mensagens (lista) e Atividade (card da visita e a lista "Próximas visitas do plano"). |
| RN-202 | **Chat com plano:** o topo mostra "[profissão] · Plano fixo" (para o cliente) ou "Cliente · Plano fixo" (para o profissional). Logo abaixo, uma barra fixa: **"Plano fixo · [dia], [hora] · Próxima: [data] ›"**, que abre a tela do plano. A tela do plano tem o botão **"Mensagem"**, que volta para o chat com a pessoa. |
| RN-203 | **Fixo × avulso com a mesma pessoa.** Visita do plano: card "Plano fixo · visita X de Y" sem valor; divisor no chat "Visita do plano · [data] · feita"; nos concluídos, o mês do plano aparece no card da RN-233. Serviço avulso: segue como hoje, com "avulso" na linha da Atividade e "Valor combinado · avulso" no card de valor. |
| RN-204 | **Dia da visita:** a Home do cliente mostra a faixa "A [nome] vem hoje às [hora]" · "[profissão] · Plano fixo · ver plano". O profissional vê as visitas na Atividade → "Próximas visitas do plano". |
| RN-205 | **Estados do plano** (selo · barra no chat). Aguardando o valor: sem selo · "Plano fixo · aguardando o valor da [nome]". Valor enviado: sem selo · cliente vê "Plano fixo · confirme o valor ›" em laranja, profissional vê "aguardando a [cliente] confirmar". Ativo: "Plano fixo" · "toda [dia], [hora] · Próxima: [data]". Sem visita na semana: "Plano fixo" · "Sem visita nesta semana · Próxima: [data]". Pausado: "Plano pausado" (cinza apagado) · "Plano pausado · volta quando quiser ›". Cancelado: "Plano até [data]" · "Plano termina em [data]". Encerrado: sem selo e sem barra; fica só o divisor "Plano fixo encerrado · [data]" no chat. **Laranja só quando o cliente precisa agir.** |
| RN-206 | **Card da visita do plano em Atividade → Em andamento (cliente).** Mesma estrutura dos outros cards: foto com as iniciais do nome (ex.: "JC"), nome em cima, profissão embaixo e status à direita. O plano aparece como um **selo de repetição no canto da foto** e no texto "[profissão] · Plano fixo". **Visita agendada:** pílula clara "Hoje, [hora]" e, embaixo, a barra do mês (um segmento por visita: feitas em preto, a de hoje em cinza, as próximas em cinza claro) com "Visita X de Y de [mês]" e "toda [dia]". **A caminho em diante:** pílula escura com o tempo ("8 min"), subtítulo "[profissão] · visita X de Y" e a linha de etapas Agendada → A caminho → Serviço → Feita (a etapa "Feita" inclui a cobrança da visita). O card tem a mesma altura nos dois estados. |
| RN-208 | **Segurar a conversa** (Mensagens, cliente): segurar uma conversa abre um menu com "Ver perfil da [nome]", "Tornar [nome] fixa" (ou "fixo") e "Pedir de novo". Vale para qualquer profissão. Se já existe plano com a pessoa, o item vira "Ver plano fixo". |
| RN-209 | **(substituída pela RN-322)** O card de Concluídos não tem mais "Tornar fixa": fica só Pedir de novo, Recibo e Avaliar (ou as estrelas). Tornar fixa continua no menu ⋯ do chat, no perfil, segurando a conversa e na folha "Pedir de novo" ("Precisa toda semana?"). |
| RN-210 | **Negociação do valor do plano**, igual ao avulso (RN-27): até **3 propostas**, sempre pelo **valor por visita** (o total do mês aparece calculado). (1) A profissional envia o valor. (2) O cliente toca em "Confirmar plano" ou "Pedir outro valor" (botão cinza dentro do card, abaixo de "Confirmar plano") e digita quanto quer pagar por visita. (3) A profissional toca em "Aceitar R$ X por visita" ou "Enviar outro valor" (a última proposta). Na última, o cliente vê "Proposta 3 de 3 · última" em laranja, com "Confirmar plano" ou "Recusar". Sem acordo, o plano não começa e serviços avulsos continuam valendo. O card mostra "Proposta X de 3". A barra do chat mostra "Plano fixo · confirme o valor" (cliente) ou "Plano fixo · responda" (profissional) em laranja, com o valor por visita. |
| RN-211 | **Card do plano no chat.** Topo: foto e nome de quem propôs ("propôs um plano mensal", "pediu outro valor", "enviou a última proposta") e as bolinhas da rodada (● ○ ○ "1 de 3"; na última, "Última" em laranja). Corpo: total do mês em destaque ("R$ 1.200 por mês"), "8 visitas × R$ 150 · cobrado a cada visita", os 7 dias da semana em bolinhas (D S T Q Q S S) com os dias do plano marcados em preto, e "Sex e sáb, às 9h · 1ª visita: 28 nov". Para o cliente, quando já houve serviço avulso com a pessoa: selo verde "Economia de R$ X por mês vs. avulso" (avulso × visitas − total do plano). Embaixo, o cartão e os botões da rodada (RN-210). A proposta de quem está vendo aparece à direita, sem botões, com "Aguardando a [nome] responder". |
| RN-212 | **Histórico da negociação e card que não some.** Quando chega uma proposta nova, a anterior encolhe para uma linha cinza ("Luiza · R$ 150 por visita · Proposta 1 · substituída"); só o card da vez fica grande. Confirmado o plano, o card **fica no chat** com contorno cinza, selo verde "Confirmado" e o botão "Ver plano". Sem acordo, as propostas ficam encolhidas (a última como "recusada") com o aviso "Sem acordo · o plano não começou". Vale para todos os cards de valor do chat: nenhum some depois de combinado. |

## 4. Atendimento

Do valor confirmado até a avaliação, o atendimento segue sempre a mesma ordem: a caminho, chegou, em serviço, concluído.

| RN | Regra |
| --- | --- |
| RN-37 | O Tatu não tem GPS próprio. "Abrir rota" abre o app de navegação que o profissional escolher (Google Maps, Waze ou Apple Mapas), e ele pode deixar um como padrão. |
| RN-38 | O botão "Cheguei" só libera quando o profissional está perto do endereço. Para isso, a localização dele precisa estar ativa. |
| RN-39 | Código na porta: o cliente vê um código de 4 dígitos e passa para o profissional pessoalmente, na chegada. O profissional digita o código no app e o serviço começa sozinho ("Em andamento"). Sem o código certo o serviço não começa. Vale para todo atendimento no local. |
| RN-234 | **Só menor em casa.** O código na porta é passado pelo titular da conta, que é adulto (RN-110). O adulto precisa estar no início para passar o código; depois pode sair (ex.: babá). Se só um menor de idade estiver em casa, o profissional não entra e o serviço não começa: segue como cliente ausente (RN-80 e RN-81), com só a visita cobrada. No retorno, vale a RN-187 (cliente ausente). |
| RN-40 | Serviço no local: ao tocar "Concluir serviço", o profissional tira **1 foto obrigatória do serviço pronto**, pela câmera do app. Fotos ao chegar continuam opcionais. Todas as fotos do app levam data e hora e servem de prova no retorno e na mediação. |
| RN-41 | Ao concluir, os dois se avaliam (uma avaliação por atendimento, RN-236). O cliente pode editar a avaliação até 7 dias depois. |
| RN-42 | Depois de concluído, a conversa continua aberta. Cliente e profissional voltam a se falar por ela quando quiserem. Mensagem é só conversa: serviço novo só por "Pedir de novo" ou por novo valor confirmado no chat (RN-175 a RN-182). |
| RN-95 | Serviço à distância não tem Visita, rota, "Cheguei" nem código na porta. O valor tem só o Serviço. Confirmado o valor, o pedido vai direto para Em andamento. |
| RN-96 | A entrega à distância é feita pelo chat, com arquivos. O profissional toca em "Enviar entrega", mas quem conclui é o cliente (RN-100). |
| RN-98 | Serviço à distância não mostra o botão de segurança (ninguém vai até ninguém). Denúncia continua pelo menu do chat. |
| RN-99 | À distância, o profissional pode mandar prévias protegidas à vontade, antes da entrega. A prévia abre só no app: não dá para baixar nem encaminhar, print e gravação de tela ficam pretos e a imagem leva uma marca d'água com o nome do cliente. Expira em 24 horas (exemplo). |
| RN-100 | À distância, quem conclui é o cliente. Em cada entrega ele escolhe Aprovar (é cobrado o restante) ou, conforme a entrega, Pedir ajuste ou Pedir reembolso. Sem resposta em 48 horas (exemplo), a entrega é aprovada sozinha. |
| RN-101 | São no máximo 2 entregas por valor. Depois da 1ª: Aprovar ou Pedir ajuste. Depois da 2ª: Aprovar ou Pedir reembolso. |
| RN-102 | Ao enviar o valor à distância, o profissional pode pedir um sinal de até 30% (exemplo). O sinal paga o tempo dele, como a visita no serviço no local. |
| RN-103 | O sinal é cobrado quando o cliente confirma o valor e fica guardado. Vai para o profissional quando ele manda a 1ª entrega, mesmo que o cliente não aprove. |
| RN-104 | No pedido de reembolso, o suporte decide pelo chat (pedido, prévias, ajustes, entregas) em até 2 dias úteis (exemplo): devolve tudo, parte ou nada do restante. O restante fica guardado até a decisão. O sinal fica com o profissional. |
| RN-105 | Se o prazo do valor (RN-89) acabar sem nenhuma entrega, o cliente pode tocar em "Pedir sinal de volta". O pedido vai para o suporte e, sem entrega, o sinal volta para o cliente. O Tatu não paga nada: o sinal ainda estava guardado. |

### Pedir de novo × mensagem no chat (depois do serviço)

| RN | Regra |
| --- | --- |
| RN-175 | Depois de um serviço concluído existem dois caminhos, e só dois: **"Pedir de novo"** (um chamado novo) e a **mensagem no chat** (só conversa). Mandar mensagem nunca cria chamado, valor nem cobrança. |
| RN-176 | "Pedir de novo" fica na Atividade (card e detalhe do concluído) e no chat. Abre o pedido já preenchido com profissão, descrição e endereço do anterior (o cliente pode trocar o endereço). O cliente escolhe "Chamar a [nome]" (se ela estiver online) ou "Chamar qualquer [profissão]". Profissional offline: a primeira opção aparece desativada. |
| RN-177 | Chamando a mesma pessoa, o chamado fica **só para ela por 2 minutos**. O cliente vê "Chamando a [nome]". Se ela recusar ou não responder, o chamado vai para outros profissionais perto, como um pedido normal. |
| RN-178 | O profissional recebe o chamado na tela normal de novo chamado, com a etiqueta verde **"Pediu você de novo · atendeu a [cliente] em [data]"** e o aviso **"Só para você por 2 min. Depois vai para outros."** |
| RN-179 | Aceito, o pedido segue o fluxo normal: valor, confirmação, código, conclusão, cobrança, comissão e avaliação. A conversa é a mesma, mas o atendimento é novo: no chat aparece o divisor **"Novo pedido · [data] · [descrição]"** e a Atividade ganha um card novo. |
| RN-180 | Mensagem no chat de um serviço concluído chega ao profissional como **notificação de mensagem**, nunca como chamado. Para o cliente, acima do campo de mensagem aparece a dica **"Precisa de um novo serviço? Pedir de novo"**. |
| RN-181 | Serviço novo combinado pelo chat: no chat de um serviço concluído, o profissional pode enviar um **Novo valor** (com a descrição do serviço novo). Ele vê "Aguardando [cliente] confirmar · Só vira serviço quando a [cliente] confirmar." Confirmado pelo cliente, aparece no chat o card preto **"Novo serviço iniciado pelo chat · R$ X"** com "Ele aparece na sua Atividade." Vira um atendimento novo nos dois lados, com código, cobrança, comissão e avaliação normais. Sem confirmação, nada é cobrado e nada aparece na Atividade. |
| RN-182 | Não existe serviço no Tatu sem valor confirmado pelo cliente no app. Todo serviço, venha do "Pedir de novo" ou do chat, passa pela confirmação do valor; serviço combinado só na mensagem, sem valor confirmado, não tem garantia, contestação nem cobrança pelo Tatu (ver RN-83 a RN-86 sobre fechar por fora). |

**Textos**

| Situação | Cliente vê | Profissional vê |
| --- | --- | --- |
| Pedir de novo (mesma pessoa) | "Chamando a Luiza" · "Se ela não aceitar em 2 min, chamamos outro encanador perto de você." | Novo chamado com "Pediu você de novo · atendeu a Ana em 12 nov" e "Só para você por 2 min. Depois vai para outros." |
| Pedido aceito | Divisor no chat: "Novo pedido · 24 nov · Vazamento no banheiro" | O mesmo divisor no chat |
| Mensagem depois do serviço | Dica: "Precisa de um novo serviço? Pedir de novo" | Notificação: "Ana: Pode vir sexta trocar o registro?" |
| Novo valor enviado no chat | "Luiza enviou um novo valor" · card "Novo serviço · troca de registro · R$ 150,00" · botão "Confirmar valor" | "Novo valor · R$ 150,00 · Aguardando a Ana confirmar" · "Só vira serviço quando a Ana confirmar." |
| Novo valor confirmado | Card preto "Novo serviço iniciado pelo chat · R$ 150,00" · "Ele aparece na sua Atividade." | O mesmo card preto · serviço novo na Atividade |

## 5. Cancelamentos e contestação

Quem cancela ou falha não transfere o custo para o outro lado nem para o Tatu.

| RN | Regra |
| --- | --- |
| RN-43 | O cliente pode cancelar sem taxa até 2 minutos depois de "Estou a caminho". Depois, paga só o deslocamento já feito (RN-252). O profissional é avisado na hora. |
| RN-44 | Se o profissional cancela ou some antes de começar, o app chama outro automaticamente e nada é cobrado do cliente. |
| RN-45 | "Algo errado?" funciona durante todo o prazo de retorno (RN-183), com motivo, descrição e fotos tiradas na hora pela câmera do app. Nas primeiras 24 horas aparece como "Pagamento protegido por 24h"; depois, como "O problema voltou?". É um fluxo só (RN-183 a RN-196). |
| RN-46 | Pedido feito nas primeiras 24 horas: o valor do serviço continua retido até o caso terminar (risco zero para o Tatu). A visita e a gorjeta nunca entram. |
| RN-47 | Todo pedido vai primeiro ao profissional (RN-263). O Tatu só decide em 2 casos (RN-190), uma vez por serviço, com 3 respostas possíveis (RN-266). |
| RN-48 | O profissional pode contestar uma avaliação injusta, uma vez por avaliação (RN-241). O suporte revisa em até 3 dias úteis e, se for injusta, ela sai da nota. |
| RN-49 | Contadores automáticos de abuso, para cliente e profissional (RN-193). Ao passar do limite, perde o retorno mediado pelo app ou tem a conta pausada. |
| RN-107 | Depois das 24 horas, o Tatu continua no caso: o cliente pede retorno pelo app até o fim do prazo (RN-183), e o Tatu acompanha, resolve sozinho os casos claros e media os outros. Substitui a regra anterior ("depois de 24 horas o problema é entre cliente e profissional"). |
| RN-108 | O app nunca diz que a garantia acaba em 24 horas. A garantia legal (CDC: 30 dias para serviço não durável, 90 para durável, vício oculto contado da descoberta) é obrigatória e não pode ser reduzida nos termos. O pagamento protegido e o retorno mediado são extras do Tatu, que se somam a ela (CDC, art. 50). Validação jurídica pendente: J-01 a J-05 em `perguntas-para-o-advogado.md`. |
| RN-109 | **(fase 2)** O profissional pode informar no perfil uma garantia própria (ex.: 30 dias). Dentro desse prazo, o cliente que chamar de volta pelo mesmo chat não paga o reparo. A garantia aparece na busca e no perfil. |
| RN-76 | Depois de combinar o valor, o profissional tem 10 minutos para tocar "Estou a caminho". Sem isso, o app pergunta "Ainda vai?" e o cliente vê "Ainda não saiu". |
| RN-77 | Sem resposta ao "Ainda vai?" em 5 minutos, ou com "Não consigo ir", o pedido volta à busca automaticamente e nada é cobrado do cliente. Isso conta como abandono para o profissional. |
| RN-78 | Se o profissional passar do dobro do tempo previsto de chegada, o cliente pode chamar outro sem pagar nada, nem a visita. |
| RN-80 | Quando o profissional toca em "Cheguei", o cliente é avisado e os dois veem um contador de 10 minutos de espera. O tempo só conta com o profissional no endereço (RN-253). |
| RN-81 | Se o cliente não aparecer em 10 minutos, o profissional pode tocar em "Cliente não apareceu": o chamado é encerrado e só a taxa de deslocamento é cobrada (RN-250), não a visita. |
| RN-250 | **Taxa de deslocamento.** R$ 5 + R$ 1 por km, até R$ 20. Os km são a rota calculada no aceite, do ponto onde o profissional estava até o endereço, e não mudam depois. Se a visita for maior que zero e menor que a taxa, cobra o valor da visita. Sai da reserva do cliente; o resto é liberado na hora. Vai 100% para o profissional, sem taxa do Tatu (só a taxa do cartão, como na gorjeta). |
| RN-251 | **Aviso na primeira confirmação.** Na primeira vez que o cliente confirma um valor, aparece a folha "Antes de confirmar" com as 3 regras (cancelar grátis até 2 min depois da saída; depois, só o deslocamento; ausente, só o deslocamento) e o botão "Entendi, confirmar R$ X". Aparece uma vez por conta. A regra fica também nos Termos e na Ajuda. |
| RN-252 | **Cancelar com o profissional a caminho.** Grátis até 2 minutos depois de "Estou a caminho", com "Ainda é grátis por m:ss" na folha de cancelar. Depois, cobra R$ 5 + R$ 1 por km já percorrido (rota inicial menos a que falta), até a taxa cheia, com "Cancelar agora custa R$ X · [nome] já andou N km até você". Se o profissional não se aproximou pelo menos 0,5 km, cancelar continua grátis. |
| RN-253 | **Espera no endereço.** O tempo de espera só conta com o profissional a até 200 m do endereço. Se ele se afastar, o tempo para e aparece "Você saiu do endereço · Volte em m:ss". Voltando em até 5 minutos, o tempo continua. Longe por mais de 5 minutos, o atendimento acaba: nada é cobrado do cliente, ele recebe o aviso de imprevisto (RN-44) e o profissional leva 1 abandono. "Cliente não apareceu" só libera depois de 10 minutos de espera contados. |
| RN-254 | **Valor mínimo.** O primeiro valor de um atendimento (o que cria a reserva) é de no mínimo R$ 30, também na contraproposta do cliente. Abaixo disso, "O valor mínimo no Tatu é R$ 30,00" e o envio fica bloqueado. Novos valores durante o serviço e gorjeta não têm mínimo. |
| RN-255 | **Ausências suspeitas.** Profissional com 3 "Cliente não apareceu" em 30 dias, com clientes que não têm ausências com outros profissionais, tem a conta pausada (RN-244). O cliente ausente conta ausência (RN-82). No retorno sem custo, cliente ausente continua sendo "retorno cumprido", sem taxa (RN-187). |

### Algo errado e retorno (depois do serviço)

| RN | Regra |
| --- | --- |
| RN-183 | **Prazo de retorno** por profissão, no catálogo: **90 dias** para serviço durável e **30 dias** para não durável, contados da conclusão. Na dúvida, 90. O cliente vê só a data ("até 02 fev"). Pedido aberto dentro do prazo segue até o fim, mesmo que a data passe (CDC, art. 26, §2º, I). Depois do prazo, defeito que só apareceu agora (vício oculto) vai pela Ajuda. Garantia própria maior do profissional (RN-109, fase 2) vale no lugar. |
| RN-184 | Um pedido de retorno por serviço, no mesmo endereço. Fotos **só pela câmera do app**, com data e hora; fotos da galeria não são aceitas. |
| RN-185 | **Repasse preso:** com retorno aberto, os próximos repasses do profissional ficam presos até o valor do serviço. Ganhos mostra "R$ X presos · Retorno da [cliente] aberto · solta ao resolver". Com retorno aberto ou dívida, o profissional não consegue encerrar o perfil. |
| RN-186 | **Substituída pela RN-263** (v56): o profissional responde com Volto e arrumo, Devolvo o dinheiro ou Não concordo. |
| RN-187 | Retorno aceito: card "Retorno · sem custo" na Atividade dos dois. Sem cobrança, sem comissão e sem visita. Começa com o **código na porta** (RN-39). No fim, o cliente responde "Resolveu?"; sem resposta em 48 horas, conta como resolvido. Cliente ausente no dia (fluxo da RN-80 e RN-81): o retorno é dado como cumprido. |
| RN-188 | **Resolução automática a favor do cliente, sem suporte,** quando o profissional não responde em 48 horas, não consegue nenhum dos horários do cliente (RN-264), não aparece (sem código na porta) ou é suspenso (RN-235). Devolve o valor do serviço pelos repasses presos; se não cobrirem, o Tatu devolve pela reserva (RN-196) e o valor vira dívida do profissional (RN-192). Conta 1 falta, menos quando nenhum horário serviu (RN-264). |
| RN-189 | **Substituída pela RN-263** (v56): "Não concordo" vai direto para a decisão do Tatu. |
| RN-190 | **O Tatu decide só em 2 casos:** o profissional toca em "Não concordo" (RN-267) ou o cliente responde "Não" em "Resolveu?" depois da volta (RN-265). Uma decisão por serviço. |
| RN-191 | Para a decisão, a IA monta o resumo (foto do serviço pronto, fotos do problema e do local, chat, valor combinado, histórico dos dois). A pessoa do Tatu escolhe uma das 3 respostas da RN-266, em até 3 dias úteis. A decisão chega pelo chat do Tatu e encerra o caso no app, sem recurso. |
| RN-192 | **Dinheiro:** só o valor do serviço volta; visita e gorjeta, nunca. Do profissional se desconta o que ele recebeu; o Tatu devolve a comissão dele. O desconto sai dos repasses presos e futuros. Dívida sem saldo fica ligada à conta do profissional no Tatu (identificada pelo CPF, só dentro do Tatu; não é negativação em birô de crédito): ele não recebe chamados nem abre outra conta até quitar. Quando o Tatu cobre do próprio bolso, cobre em serviço (outro profissional), nunca em dinheiro. |
| RN-193 | **Faltas e abuso.** Profissional: 1 falta por não responder, não marcar, não aparecer, recusa derrubada na mediação ou "É outro problema" derrubado; 3 faltas em 90 dias (exemplo) pausam a conta. Cliente: 2 decisões "sem defeito" em 6 meses (exemplo, RN-268) tiram o retorno mediado pelo app por 6 meses; reclamações seguem pela Ajuda e os direitos legais continuam. |
| RN-194 | **Chargeback:** o app guarda sozinho o pacote de provas de cada serviço (valor confirmado, código na porta, fotos, chat, confirmação da conclusão) para responder a contestações no cartão. |
| RN-195 | À distância: depois da entrega aprovada, "Algo errado?" funciona igual, mas o retorno é uma nova entrega pelo chat (sem visita nem código). |
| RN-196 | **Reserva:** o Tatu separa todo mês uma reserva (ex.: 1% da comissão) para cobrir os serviços pagos por ele (RN-188) e acompanha esse número. |
| RN-197 | **Termo de garantia no recibo** (CDC, art. 50, parágrafo único): o recibo de cada serviço mostra o bloco "Garantia": "Retorno sem custo até [data] ([30 ou 90] dias)", "Como pedir: Atividade → serviço → Algo errado?", "Seus direitos pelo Código do Consumidor continuam." e o link "Ver termo de garantia" (texto da seção 11 dos Termos). Vai também no PDF e no e-mail do recibo. |
| RN-198 | **Revisão de decisão automática** (LGPD, art. 20): toda decisão tomada só pelo sistema no retorno (devolução automática, falta, retorno dado como cumprido, "resolvido" por falta de resposta, pausa por faltas) mostra **"Pedir revisão"**. O pedido vale por 7 dias e uma pessoa do Tatu revisa em até 3 dias úteis. A decisão da mediação (RN-191) já é de uma pessoa e não tem nova revisão. |
| RN-199 | **Fotos e provas:** as fotos do serviço e do retorno são usadas só como prova (retorno, mediação, chargeback). Ficam guardadas por [5 anos] (exemplo, prazo do CDC para ações por danos, art. 27), com acesso restrito ao suporte, e depois são apagadas. A IA da mediação só resume e sugere; quem decide é uma pessoa. |
| RN-207 | **Card do retorno em Atividade → Em andamento (cliente).** Mesma estrutura dos outros cards: foto com as iniciais, nome e profissão. **Agendado:** pílula clara "Agendado" à direita; no meio, a data e a hora completas com ícone de calendário ("Sexta, 27 nov · 13h") e "Código 0417 · passe para a [nome] na hora". **A caminho em diante:** pílula escura com o tempo ("8 min") e a linha de etapas Agendado → A caminho → Retorno → Feito. Nos dois estados, **rodapé** com linha divisória, a pílula verde "Retorno · sem custo" à esquerda e "do serviço de [data]" à direita (mesmo lugar onde o card do plano mostra a visita do mês). |
| RN-213 | **Agendar o retorno.** No passo 2 do pedido de retorno, o cliente escolhe **até 3 horários** numa grade dos próximos 7 dias por período: **manhã (8h–12h), tarde (12h–18h) e noite (18h–21h)**; horários que já passaram ficam apagados. Chave **"É urgente? Pedir para hoje, se der"**. Ao aceitar, o profissional escolhe uma das opções e a hora dentro do período ("Aceitar · sexta, 27 nov, 9h"): fica marcado, sem confirmação do cliente. Se nenhuma serve, toca em "Sugerir outro horário" e escolhe dia e hora até 7 dias depois do pedido; o cliente recebe no chat "[nome] sugeriu outro horário" com "Confirmar horário" ou "Escolher outro" (volta à grade). Sem horário combinado até o fim do prazo, vale a RN-188 (não marcou). Limites das sugestões: RN-243. Desde a v56 não existe "Sugerir outro horário": vale a RN-264. |
| RN-214 | **Remarcar o retorno:** cliente e profissional podem remarcar **uma vez cada**, até **12 horas antes**, com o novo dia dentro do prazo. Quem pede escolhe o dia e o período; o outro escolhe a hora e confirma. Não existe segunda remarcação: faltou, vale a RN-187 (cliente ausente) ou a RN-188 (profissional não veio). |
| RN-243 | **Substituída pela RN-264** (v56): sem vai e volta de horários. |
| RN-215 | **Lembretes e urgência:** os dois recebem lembrete na véspera e 1 hora antes do retorno. Pedido marcado como urgente aparece para o profissional em destaque: "Urgente · a [cliente] pediu hoje, se der". |
| RN-216 | **Deslizar entre abas em Atividade** (cliente e profissional): além de tocar em "Em andamento" e "Concluídos", dá para trocar de aba deslizando o dedo para os lados. A marcação da aba acompanha o dedo. O gesto não começa na borda esquerda (para não brigar com o "voltar" do iPhone) e não dispara durante a rolagem vertical. **Em Ganhos não:** Dia, Semana e Mês continuam só por toque (deslizar ali, no futuro, seria para ir ao período anterior ou ao próximo). |
| RN-235 | **Profissional suspenso ou banido com retorno aberto:** o pedido vai na hora para a resolução automática (RN-188), sem esperar as 48 horas. Conta pausada continua fazendo o retorno (a pausa só impede chamados novos, RN-128). |


### Algo errado: fluxo simples (v56)

Tudo se resolve entre os dois, em no máximo 3 passos. Quem não responde, perde. O Tatu só decide uma vez, e só com provas.

| RN | Regra |
| --- | --- |
| RN-262 | **Pedido.** Vale nas primeiras 24 horas e durante todo o prazo de retorno (RN-183), sempre do mesmo jeito. Tela "O que deu errado?": motivo (Ficou mal feito · Não terminou o serviço · Cobrou diferente do combinado · Outro motivo), fotos só pela câmera e texto opcional. Botão "Enviar para a [nome]". O valor fica retido (primeiras 24 horas) ou os próximos repasses do profissional ficam presos (RN-185). |
| RN-263 | **Resposta do profissional, em 48 horas,** com uma de 3 opções: **Volto e arrumo** (sem custo, RN-264), **Devolvo o dinheiro** (o valor do serviço volta e o caso acaba) ou **Não concordo** (RN-267). Sem resposta, devolução automática (RN-188). O cliente vê "Enviado para a [nome] · Ela responde até [dia, hora]". |
| RN-264 | **Volto e arrumo.** O cliente marca até 3 horários nos próximos 7 dias (grade da RN-213) e o profissional escolhe um. Se nenhum servir, vira devolução, sem falta. Se o cliente não marcar em 48 horas, o caso fecha e o valor vai para o profissional. O cliente pode tocar em "Prefiro o dinheiro de volta": o profissional escolhe entre Devolvo o dinheiro e Não concordo, em 48 horas. A volta é sem custo e começa com o código na porta; cliente ausente, o caso fecha e o valor vai para o profissional. |
| RN-265 | **Resolveu?** Depois da volta, o cliente responde. "Sim" ou sem resposta em 48 horas: o caso fecha. "Não": vai direto para a decisão do Tatu (RN-266). Não existe segunda volta. |
| RN-266 | **Decisão do Tatu,** uma vez por serviço, só com provas (fotos pela câmera, chat, valor combinado). Três respostas: **Tem defeito** → devolve o valor do serviço e o profissional leva 1 falta. **Não tem defeito** → o valor vai para o profissional e o cliente leva 1 marca (RN-268). **Não dá para saber** → metade para cada um, sem punir ninguém; sem foto do problema tirada pela câmera, esta resposta não existe. As telas da decisão terminam com "A decisão vale para o valor retido no app. Seus direitos no Procon e na Justiça continuam." |
| RN-267 | **Não concordo.** O profissional explica por que está tudo certo e pode tirar foto do serviço agora (só pela câmera). Aviso antes de enviar: "Se o Tatu achar defeito, o valor volta para a [cliente] e você leva 1 falta." O cliente vê "A [nome] não concordou · O Tatu decide em até 3 dias úteis". |
| RN-268 | **Abuso.** Cliente com 2 decisões "Não tem defeito" em 6 meses perde a decisão do Tatu por 6 meses (reclamações seguem pela Ajuda e os direitos legais continuam). Profissional: faltas da RN-193. |
| RN-269 | **Dinheiro.** Volta só o valor do serviço; visita e gorjeta não (confirmar com o advogado, J-14). Sai do valor retido, dos repasses presos ou dos futuros (RN-185, RN-192). No cartão, em até 7 dias. |
| RN-270 | **Se a Justiça decidir diferente,** o Tatu cumpre, e o valor sai de quem a Justiça disser que errou. Se for o profissional, sai dos repasses dele (RN-192). |

### Selos do profissional

| RN | Regra |
| --- | --- |
| RN-217 | **Selos, não medalhas.** O Tatu não tem pontos, níveis, ranking, sequência de dias nem medalhas para clientes. O profissional pode ter, além de "Verificado" e "Registro conferido", 3 selos: **Pontual** (chegou no horário combinado em pelo menos 95% dos serviços agendados, entre os últimos 20; só conta serviço com hora marcada: retorno, plano fixo e serviço agendado), **Resolve de primeira** (pelo menos 20 serviços nos últimos 90 dias e nenhum retorno com decisão contra ele, na mediação ou na resolução automática; o pedido de retorno sozinho não conta) e **Clientes voltam** (pelo menos 30% dos clientes, com no mínimo 10 clientes diferentes, pediram de novo ou viraram plano fixo). |
| RN-218 | **Como os selos funcionam.** Calculados só pelo app (código na porta, horários, decisões de retorno, pagamentos), em janela móvel de 90 dias: vêm e vão sozinhos. Não contam clientes ligados ao profissional (mesmo CPF, cartão, aparelho ou endereço). Conta pausada ou suspensa perde todos os selos. |
| RN-219 | **Onde aparecem.** Perfil do profissional (seção "Selos", com uma frase de explicação em cada um) e, em tamanho pequeno, no card de quem aceitou o chamado. O profissional vê "Seus selos" no Perfil, com como cada um funciona e "Você tem" ou "Ainda não", **sem barra de progresso nem "faltam X"**. Selos **só informam**: não mudam quem recebe chamados, não dão desconto nem prioridade. |
| RN-220 | **Visual.** Selo ondulado (mesmo formato do "Verificado"), preto com o ícone branco: Pontual = cronômetro com ✓; Resolve de primeira = alvo com flecha no centro; Clientes voltam = pessoa com seta de volta; Registro conferido = carteirinha com ✓. "Verificado" continua azul. "Ainda não" = selo cinza claro com ícone cinza. Arquivos em `design/icones-selos/`. |
| RN-221 | **Borda animada na caixa da Home (cliente).** A caixa "O que está acontecendo?" tem uma borda de 2 px em grafite (#1C1C1E) com um brilho claro (branco no centro) que dá **uma volta só (8 segundos) quando o app abre** e depois a borda fica grafite parada; voltar para a Home não gira de novo. Só gira com a caixa vazia e sem foco; ao tocar para digitar, para e fica grafite. Com "Reduzir movimento" ligado, fica parada. É o único elemento animado desse tipo no app. Alternativa guardada: versão metálica (prata). |

### Pagamento recusado

| RN | Regra |
| --- | --- |
| RN-222 | **Regra de ouro:** o profissional só começa com o pagamento garantido (valor reservado no cartão ou Pix pago). Assim que isso acontece, o card do valor mostra para ele **"✓ Pagamento garantido · pode ir"**. Antes disso, vê "Aguardando o pagamento da [cliente]" e "Não saia ainda". O profissional **nunca vê "cartão recusado"** (privacidade). |
| RN-223 | **Reserva recusada ao confirmar o valor:** o próprio card mostra ao cliente "Cartão recusado · [cartão] · nada foi cobrado" com "Usar outro cartão" e "Pagar com Pix". O atendimento fica parado. Sem pagamento em **10 minutos** (exemplo), o valor expira, o profissional fica livre e ninguém leva falta. **Novo valor durante o serviço** (RN-32) recusado: só a parte nova para; o que já estava combinado continua. |
| RN-224 | **Pix:** pago na confirmação do valor; o código vale **30 minutos**. Pago, o valor fica guardado pelo Tatu até a conclusão (o profissional não recebe antes). Código vencido sem pagamento = mesma regra da RN-223. Devolução, quando houver, volta pelo Pix (RN-36). |
| RN-225 | **Plano fixo:** a reserva de cada visita é feita **na véspera**. Se for recusada, a visita fica **suspensa**: o cliente vê no chat "Não conseguimos reservar R$ X · a visita está suspensa" com "Atualizar pagamento" e o prazo ("até quinta, 20h"); a barra do chat mostra "Visita de [dia] suspensa · Atualizar" em laranja. A profissional vê "Visita de [dia] suspensa · Não precisa ir" e é avisada se o cliente resolver no prazo. Sem resolver, a visita não acontece, ninguém leva falta e não há cobrança. |
| RN-226 | **Cobrança ao concluir:** com a reserva válida, não falha (o dinheiro já estava separado). Falha técnica: o Tatu tenta de novo sozinho, **o profissional recebe normalmente** (o valor estava reservado) e o cliente só vê "Pagamento pendente · Atualize o cartão para fazer novos pedidos" na Home se as tentativas não derem certo; com pendência, não faz pedido novo. **Gorjeta recusada:** "Não deu para enviar a gorjeta. Tentar outro cartão?"; o profissional não é avisado. |
| RN-227 | **Ícones das profissões.** Cada uma das 75 profissões do catálogo tem um ícone próprio (24 × 24, traço 1,8, pontas arredondadas, sem preenchimento, cor do texto), em `design/icones-profissoes/` com o mapa `icones-profissoes.json`. Tamanhos: 52 px na seleção (quadrado arredondado cinza), 40 px em cards e listas (círculo cinza) e 16 px junto de texto. **Sem ícone próprio** (profissão nova ou sugerida): usa o ícone do segmento (9 segmentos); sem segmento, o crachá. O botão "Outros" usa a grade de quadradinhos. Profissão nova no catálogo só entra com ícone, ou cai na alternativa. |
| RN-228 | **Profissão de outro modo na busca.** A busca de profissão procura nos dois modos. As do modo atual aparecem normalmente; as do outro vêm numa seção "Só à distância" (ou "Só no local"), com etiqueta cinza no item e a dica "Tocar muda o pedido para À distância". Tocar no item troca o modo e já seleciona a profissão: a chave No local / À distância desliza e fica destacada por 1 segundo, e a linha cinza abaixo dos serviços diz "[Profissão] é só à distância." (ou "só no local"). **Sem card ou aviso flutuante.** A descrição escrita não se perde. Para desfazer, basta tocar no outro modo na chave. Profissão que atende nos dois modos não troca o modo. Sem resultado em nenhum modo: "Sugerir esse serviço ao Tatu" (RN-162). |
| RN-229 | **Validade do valor enviado.** Todo card de valor mostra "Vale até [hora]". Prazos: **30 minutos** para chamado imediato e para novo valor durante o serviço; **24 horas** para serviço agendado, à distância e plano fixo (exemplos). O valor também expira quando a mesma pessoa envia outro valor ou o pedido é cancelado. Expirado, o card encolhe para uma linha cinza ("[nome] · R$ X · Valor expirado · [hora]") com "Pedir de novo" (uma vez, RN-237), que avisa o profissional. |
| RN-230 | **Ordem no chat.** Cards de valor, de plano e de retorno ficam **no lugar em que foram enviados**, em ordem como qualquer mensagem; nunca presos no fim da conversa. Enquanto houver um valor pendente que saiu da tela, aparece a barra laranja fixa no topo: "Valor pendente · R$ X · vale até [hora] ›"; tocar rola até o card. Confirmado ou expirado, a barra some. |
| RN-231 | **Card do retorno no chat.** Um card só, que muda de estado (não existe bloco verde solto). Topo: ícone do serviço, "Pedido de retorno", "[profissão] · serviço de [data]" e pílula de status (**Aguardando** laranja, **Aceito** verde, **Recusado** e **Sem resposta** cinza, **Feito** verde). Meio: a descrição entre aspas e as fotos. Embaixo, aguardando: até quando o profissional responde e os horários do cliente; aceito: data e hora em destaque, "Código [0000] · passe na hora", selo "Sem custo" e "Remarcar". A aceitação vira um aviso pequeno entre as mensagens ("A [nome] aceitou · [dia], [hora]"). |
| RN-232 | **Ganhos (profissional), parte de baixo.** "Ver todos" fica no título "Últimos recebimentos", à direita, como link. A explicação da taxa fica num ⓘ na própria linha "Taxa do Tatu (10%)" do resumo: tocar abre uma folha com "10% sobre o valor do serviço", "A visita também tem 10%", "Gorjetas são 100% suas, sem taxa" e "A taxa já sai descontada no Pix". Não há mais links soltos no fim da tela. |
| RN-233 | **Plano fixo em Atividade → Concluídos (cliente).** Um card por plano e por mês: foto com o selo do plano, nome, "[profissão] · Plano fixo", o total do mês e "[N] visitas pagas" à direita. No meio, cada visita num quadradinho cinza com a data ("07 nov") e "✓ R$ 150" em verde (visita suspensa ou não feita aparece apagada, sem valor). Embaixo, "Ver plano" (preto) e "Recibos". Substitui a linha "Plano fixo · N visitas" da RN-203. |

**Textos**

| Situação | Cliente vê | Profissional vê |
| --- | --- | --- |
| Até 24 horas | "Pagamento protegido por 24h · Algo errado? Avise até hoje, 14:20." | — |
| Depois de 24 horas | "O problema voltou? Peça um retorno sem custo até 02 fev." | — |
| Pedido enviado | "Pedido de retorno · Aguardando a Luiza · até 26 nov, 21:00" | "Pedido de retorno · Responda até 26 nov, 21:00" · "Aceitar retorno" · "É outro problema · enviar valor" · "Recusar" · "Sem custo e sem taxa. Marque o retorno em até 7 dias." |
| Retorno aceito | "Retorno aceito · sem custo · Sexta, 28 nov · 14h · Na hora, passe o código para a Luiza." | "Retorno aceito · sem custo · Na hora, peça o código à Ana para começar." |
| Recusa | "Recusado: “não é o mesmo problema”" · "Quer ajuda do Tatu?" · "Pedir ajuda ao Tatu" · "Ok, entendi" | "Por que vai recusar?" · "A Ana pode pedir ajuda ao Tatu. Recusar sem motivo conta como falta." |
| Sem resposta | "A Luiza não respondeu em 48 horas" · "Devolvemos R$ 150,00 · No Visa 4242, em até 7 dias." | Desconto nos repasses e 1 falta |
| Não veio, sem saldo | "O Tatu paga outro encanador · Até R$ 150,00, sem custo para você." | Dívida na conta do Tatu e 1 falta |
| Cliente ausente | "Você não estava no retorno · O retorno foi dado como cumprido." | — |
| Mediação | "O Tatu vai analisar · Respondemos em até 3 dias úteis, pelo chat do Tatu." | — |
| Decisão | "Decisão do Tatu · Devolvemos R$ 150,00" | "Decisão do Tatu · Devolução de R$ 150,00 · O valor será descontado dos seus próximos repasses." · "Esta decisão encerra o pedido." |
| Retorno feito | "A Luiza fez o retorno · O problema foi resolvido?" · "Sem resposta em 48 horas, damos como resolvido." | — |
| Recibo | Bloco "Garantia": "Retorno sem custo até 02 fev (90 dias)" · "Como pedir: Atividade → serviço → Algo errado?" · "Seus direitos pelo Código do Consumidor continuam." · "Ver termo de garantia" | — |
| Decisão automática | "Não foi isso? Pedir revisão" | "Resolvido automaticamente · Devolução de R$ 150,00 · 1 falta registrada · Pedir revisão" · "Algo impediu sua resposta? Peça revisão em até 7 dias. Uma pessoa do Tatu analisa." |
| Repasse preso | — | "R$ 150,00 presos · Retorno da Ana aberto · solta ao resolver" |
| Foto ao concluir | — | "Foto do serviço pronto · Obrigatória para concluir · Ela protege você se a Ana reclamar depois." |

## 6. Segurança e atendimento entre mulheres

A segurança vem de saber quem é cada pessoa, não de confiar no que ela declara.

| RN | Regra |
| --- | --- |
| RN-50 | Cliente e profissional têm um botão de segurança (escudo) em todas as telas de atendimento. Ele abre: Ligar 190, Ligar 180, Alerta silencioso, Compartilhar atendimento e Sair agora (profissional) ou Encerrar atendimento (cliente). |
| RN-51 | Segurar o escudo por 3 segundos dispara o alerta silencioso, sem som e sem mudar a tela. |
| RN-52 | O alerta silencioso avisa os contatos de confiança e a central do Tatu, com a localização ao vivo. |
| RN-53 | Cada pessoa pode ter até 5 contatos de confiança. Eles são avisados por SMS quando são adicionados. |
| RN-54 | O link de acompanhamento abre no navegador, sem precisar do app. Mostra localização ao vivo, quem é o profissional e o status. Não mostra telefone, CPF, valor nem o chat. Para de funcionar quando o atendimento termina. |
| RN-55 | "Sair agora" ou "Encerrar atendimento" não tem penalidade para quem usa. A outra parte é bloqueada para ela e o suporte entra em contato. |
| RN-56 | Denúncia de assédio ou discriminação bloqueia os dois um para o outro na hora. O acusado fica suspenso enquanto o caso é analisado. |
| RN-57 | A cliente pode preferir só profissionais mulheres. A profissional pode atender só clientes mulheres. As duas opções ficam em Perfil → Segurança → Preferências de atendimento. |
| RN-58 | O gênero é informado pela própria pessoa (Mulher, Homem, Pessoa não binária, Prefiro não dizer) e só é usado para essas preferências. |
| RN-59 | Para usar qualquer preferência por mulheres, a pessoa verifica a identidade com documento e selfie ao vivo. Sem verificação, a preferência não liga. |
| RN-60 | Quem usar identidade falsa para chegar a uma mulher é banido e denunciado à polícia. Uma denúncia de "não era mulher" suspende a conta até a análise. |
| RN-61 | Se não houver mulheres disponíveis, o app pergunta se a cliente quer chamar qualquer profissional. Ele nunca muda a escolha sozinho. |
| RN-62 | Recusar um chamado por segurança nunca penaliza o profissional. |
| RN-119 | Na conversa do chat só vale o básico: fotos, vídeos curtos e documentos (PDF, imagens). Nunca link, programa (.apk, .exe, .bat) ou script. Arquivo de trabalho grande vai pela entrega (RN-125), com limite maior (ex.: 100 MB). |
| RN-120 | Todo arquivo passa por antivírus e por detecção de nudez antes de chegar ao outro lado. Se for barrado, não é entregue e quem enviou vê "Imagem bloqueada · Só você vê este aviso". |
| RN-121 | Toda imagem e vídeo é comparado com bancos de material de abuso sexual infantil já conhecido (ex.: PhotoDNA, Safer, Content Safety API). Tolerância zero. |
| RN-122 | Se houver suspeita de abuso infantil: o arquivo é bloqueado, a conta é suspensa na hora sem explicar o motivo, as provas são guardadas em sigilo (não apagar) e o caso é comunicado às autoridades (Polícia Federal), como manda o ECA Digital. Nudez de adulto: arquivo bloqueado e aviso; se repetir, a conta é banida. |
| RN-123 | Ao segurar o dedo sobre um arquivo, aparece "Denunciar" (nudez ou conteúdo sexual, envolve menor de idade, arquivo suspeito ou vírus, outro). O arquivo some do chat de quem denunciou e vai para o suporte com prioridade máxima. |
| RN-124 | Links não são permitidos no chat: a mensagem com link não é enviada e aparece "Links não são permitidos no chat. Envie o arquivo direto aqui." Pedidos, descrições e perfis passam por filtro de palavras para impedir anúncio de venda ou troca de arquivos. |
| RN-125 | O que é arriscado só passa pela entrega à distância, nunca pela conversa. Na entrega, o profissional escolhe Arquivo ou Link do site. Link do site vale para qualquer serviço à distância; programa pronto (.apk, .exe) e script/código-fonte só nas profissões de tecnologia (ex.: Programador). |
| RN-126 | Proteções da entrega: antivírus em todo arquivo e verificação de site perigoso em todo link, antes de chegar ao cliente; se der problema, a entrega é barrada. O app nunca abre nem roda o arquivo: o cliente só baixa, depois do aviso "Arquivo executável · abra só se você pediu". A entrega fica registrada; se for vírus, a conta é banida (RN-122). |
| RN-127 | A prévia protegida (RN-99) aceita só imagem, vídeo, PDF ou link de teste. Nada executável. |
| RN-133 | Cliente e profissional podem denunciar um ao outro pelo menu do chat ("Denunciar" / "Denunciar cliente"). Motivos: comportamento inadequado, assédio ou discriminação, golpe ou pagamento por fora, perfil falso, outro. Dá para contar mais (opcional). A denúncia não é mostrada para o denunciado. |
| RN-134 | Qualquer mensagem pode ser denunciada: segurar a mensagem → "Denunciar mensagem". Motivos: assédio ou ofensa, conteúdo sexual, ameaça ou chantagem, golpe ou pagamento por fora, outro. A mensagem some da conversa de quem denunciou (vira "Mensagem denunciada · em análise") e o suporte recebe a mensagem com o contexto da conversa. |
| RN-135 | O suporte analisa toda denúncia. Assédio ou discriminação segue a RN-56 (bloqueio imediato entre os dois). Várias denúncias confirmadas levam a pausa ou suspensão (RN-128 a RN-132). Denúncia falsa feita de propósito e repetida também pune quem denunciou. |
| RN-136 | No chat, tocar no nome ou na foto do profissional (no topo) abre o perfil dele, com "Voltar para a conversa". O mesmo atalho fica no menu do chat ("Ver perfil da Luiza"). |

## 7. Bloqueios e penalidades

As penalidades existem para impedir abuso, nunca para punir quem se protegeu.

| RN | Regra |
| --- | --- |
| RN-63 | Muitas visitas sem serviço pausam a conta do profissional até ele falar com o suporte. Valor de exemplo: 5 das últimas 8 visitas. |
| RN-64 | Cancelar atendimentos com frequência baixa a posição do profissional na fila de chamados. |
| RN-65 | Conta pausada não fica online (profissional) nem faz pedidos (cliente). A volta segue a RN-244. |
| RN-66 | Banimento é para fraude, identidade falsa e assédio comprovado. |
| RN-79 | Três abandonos em 30 dias pausam a conta do profissional até ele falar com o suporte. |
| RN-82 | Três ausências em 30 dias pausam a conta do cliente até ele falar com o suporte. |
| RN-106 | O app acompanha sinais sem entrega e reembolsos à distância. Exemplo: 3 sinais sem entrega em 30 dias pausam a conta do profissional até falar com o suporte. Entregas vazias só para liberar o sinal contam igual. |
| RN-128 | Pausa (abandonos, ausências, sinais sem entrega, etc.) só impede novos pedidos ou chamados. O que já está em andamento continua normal até o fim. |
| RN-129 | Suspensão (casos graves: abuso, violência, golpe, vírus) encerra na hora todos os atendimentos em andamento da conta suspensa. Ela vê só "Conta suspensa", sem o motivo. |
| RN-130 | Profissional suspenso: o cliente recebe do Tatu no chat "A profissional não pode mais continuar este atendimento. Nada foi cobrado." e o botão "Chamar outro profissional", que abre a busca com o mesmo pedido preenchido. Valor reservado é liberado; sinal guardado (sem entrega) volta ao cliente; repasse de serviço concluído há menos de 24 horas fica preso até o suporte decidir. |
| RN-131 | Cliente suspenso: o profissional recebe do Tatu "Este atendimento foi encerrado pelo Tatu" e recebe pelo que já fez, tirado da reserva do cartão do cliente: a visita se já estava a caminho ou no local; o serviço se já concluiu. O Tatu não paga nada. |
| RN-132 | Nos dois casos o chat fica só para leitura, o nome vira "Conta indisponível" e o histórico é guardado como prova. Parcelas futuras de serviços longos são canceladas; o que já foi pago pelo trabalho feito continua valendo. |

### Limites contra loops e abuso

Todo processo do app tem fim. Os limites valem para o processo do app, nunca para os direitos da pessoa (CDC): quem terminar sem acordo ainda pode ir ao Procon ou à Justiça.

| RN | Regra |
| --- | --- |
| RN-237 | **"Pedir de novo" no valor expirado** (RN-229) funciona uma vez por card. Tocado, vira "Pedido enviado à [nome]" e não avisa de novo. |
| RN-238 | **Depois de "Sem acordo"** no valor (RN-27), "Chamar a [nome]" fica desativado por 24 horas, com "Vocês não chegaram a um valor. Você pode chamar a [nome] de novo a partir de [dia], [hora]." "Chamar qualquer [profissão]" continua. No plano fixo (RN-210), nova proposta para a mesma pessoa só depois de 7 dias ("Você pode propor de novo a partir de [data]"); serviços avulsos com ela continuam. |
| RN-239 | **Trocas de profissional:** "Ver outro profissional" (RN-22) vale até 3 vezes por pedido. Depois, o botão some e o cliente aceita o profissional atual ou cancela o pedido. "Buscar de novo" depois do tempo acabar também conta (RN-309). |
| RN-240 | **Novo valor durante o serviço** (RN-32 e RN-87): só um novo valor pendente por vez. Com 2 novos valores recusados no mesmo atendimento, o botão "Novo valor" fica desativado nele, com "A [cliente] recusou 2 valores. Conclua o combinado ou encerre cobrando a visita." Não vale para serviço novo depois de concluído (RN-181). |
| RN-241 | **Um pedido por decisão.** Cada avaliação pode ser contestada uma vez (RN-48). Cada decisão automática tem uma revisão (RN-198). Denúncias repetidas da mesma pessoa sobre o mesmo atendimento ou a mesma mensagem viram uma só ("Você já denunciou isto · em análise"). |
| RN-242 | **Plano fixo sem visitas.** Com "Não vou nesta semana" (RN-147) em 2 semanas seguidas, o cliente recebe no chat "A [nome] não vem há 2 semanas", com "Pausar plano" e "Encerrar plano". Na 3ª semana seguida, o plano pausa sozinho e os dois são avisados. **Pausa:** no máximo 60 dias; 7 dias antes do fim, os dois recebem "O plano pausado termina em [data]"; sem retomar, o plano encerra. |
| RN-244 | **Voltar de uma pausa** (RN-63, RN-79, RN-82, RN-106, RN-193). 1ª pausa em 6 meses: a pessoa vê o motivo, toca em "Entendi" e a conta volta sozinha depois de 7 dias, sem falar com o suporte. 2ª pausa em 6 meses: volta depois de 30 dias. 3ª: a conta fica parada até o suporte analisar (pode haver banimento, RN-66). Substitui o "até falar com o suporte" dessas regras. |
| RN-248 | **Limites contra robôs e teste de cartão.** Código de acesso (RN-02): até 3 envios por número a cada 15 minutos e 10 por dia, também por aparelho. Cartão: com 3 cartões recusados na mesma conta em 24 horas, só Pix até o dia seguinte. Pedidos: até 5 pedidos novos por hora por conta. |

## 8. Avaliações, perfil e anúncios

| RN | Regra |
| --- | --- |
| RN-67 | Antes de aceitar, o cliente vê do profissional: nota, número de serviços, distância, tempo de chegada, fotos de trabalhos, "Sobre" e avaliações. |
| RN-68 | O profissional vê as próprias avaliações em Perfil → Minhas avaliações: média, distribuição por estrelas, elogios mais citados e comentários com filtros. |
| RN-69 | Profissional não responde publicamente às avaliações. Discordância vai pela contestação (RN-48). |
| RN-236 | **Uma avaliação por atendimento.** Cada atendimento (cada card na Atividade) tem a sua avaliação, feita ao concluir. Novos valores no mesmo atendimento (RN-32) não abrem outra. No plano fixo, uma avaliação por mês, pedida depois da última visita do mês. A nota do profissional é a média das avaliações válidas (RN-249). |
| RN-249 | **Avaliação que conta.** Só conta para a nota e aparece no perfil a avaliação de atendimento pago pelo app, com código na porta (ou, à distância, com entrega aprovada). Avaliação entre contas ligadas (mesmo CPF, cartão, aparelho ou endereço, como na RN-218) não conta e não aparece. |
| RN-70 | Anúncios aparecem em dois lugares só: na Home, acima do botão Chamar, e na tela de busca, abaixo da barra de carregamento. |
| RN-71 | O espaço de anúncio mede 353 × 76 e leva o selo "Patrocinado". Sem anúncio, o espaço some. Na Home, some também enquanto o cliente digita. |
| RN-83 | **(adiado)** "Seus profissionais" (lista em Atividade com quem já atendeu o cliente e o botão Chamar) saiu do app por enquanto. Proposta guardada em Decisões em aberto. |
| RN-84 | **(fase 2)** Só serviços feitos pelo app contam para a nota do profissional e para a posição dele nos chamados. |
| RN-115 | Toda conta tem uma conversa oficial com o Tatu, com selo de verificado, fixada no topo de Mensagens, para cliente e profissional. Ela não pode ser apagada. |
| RN-116 | A primeira mensagem que a pessoa recebe no app é a do Tatu: boas-vindas e um atalho para as Dicas Tatu. Ela chega logo depois do cadastro, antes de qualquer pedido ou chamado. |
| RN-117 | A conversa do Tatu é o canal principal de comunicação do Tatu, como o canal oficial de uma empresa no WhatsApp: novidades, mudanças nas regras e avisos importantes chegam por ela. Só o Tatu envia; a pessoa não responde por ali (suporte continua na Ajuda). |
| RN-118 | Dicas Tatu são separadas por perfil (RN-279): o profissional vê as Dicas do profissional (RN-280) e o cliente, as Dicas do cliente (RN-281). |
| RN-279 | **Dicas por perfil.** Cada perfil vê só as suas dicas, no mesmo estilo: fundo cinza, ícone num círculo branco no topo, título grande centralizado e cards brancos arredondados. Início → seção → artigo. Nenhum código de regra aparece na tela. |
| RN-280 | **Dicas do profissional:** 4 seções e 10 artigos, conteúdo em `docs/dicas-profissional.md`. **Ganhar mais chamados:** Quem aceita primeiro, leva · Fotos que vendem por você. **Negociar bem:** A visita paga sua ida · O valor que o cliente aceita de primeira · O serviço cresceu? Novo valor no app. **Não perder dinheiro:** Só saia com "Pagamento garantido" · Cliente não apareceu? Espere no endereço · Pagamento por fora é golpe contra você. **Ter clientes fixos:** O que faz o cliente chamar de novo · Plano fixo: dinheiro certo toda semana. Cada artigo: título, resumo de uma linha, uma ilustração (animação curta em "Quem aceita primeiro", "O serviço cresceu?" e "Cliente não apareceu?"), 3 dicas numeradas e "Isso ajudou? Sim · Não" (o app conta as respostas por artigo). Quando uma regra citada no documento muda, o artigo é revisado junto. |
| RN-281 | **Dicas do cliente:** 4 seções e 10 artigos, conteúdo em `docs/dicas-cliente.md`, no mesmo formato da RN-280. **Pedir e escolher bem:** Descreva e mande uma foto · Escolha pelo perfil, não só pelo preço · Gostou? Chame de novo ou deixe fixo. **Preço sem surpresa:** O valor é combinado antes · Cancelou ou não estava? Quanto custa. **Sua segurança:** O código é só na porta · Pague só pelo app · Prefere ser atendida por uma mulher?. **Se der problema:** "Algo errado": seu dinheiro fica guardado · Até quando vale a garantia. Animações curtas em "Gostou? Chame de novo" e "O código é só na porta". |
| RN-173 | Cliente e profissional podem enviar sugestões ao Tatu em Perfil → Enviar sugestão: tipo (ideia, algo não funciona, outro), texto de até 500 caracteres e print opcional (passa pela verificação de arquivos, RN-120). A sugestão vai para uma fila do time do Tatu, com o tipo de conta (cliente/profissional). Se virar novidade, o Tatu avisa pelo canal oficial. |
| RN-174 | No modo profissional, a barra de baixo tem 4 abas: Início, Atividade, Ganhos e Mensagens. O Perfil não é aba: abre pela foto no canto da Home. Atividade mostra só serviços (em andamento e concluídos), sem valores. Ganhos concentra o financeiro: total de hoje, da semana ou do mês (já descontada a taxa), próximo Pix, já no Pix, a receber, gorjetas, taxa do Tatu, onde receber e extrato de repasses. |
| RN-155 | A aba Mensagens mostra um contador vermelho com o total de mensagens não lidas, somando todas as conversas, inclusive a do Tatu (acima de 9 aparece "9+"). Já no primeiro acesso aparece "1" (a boas-vindas do Tatu, RN-116). O número diminui ao abrir cada conversa e some quando tudo foi lido. O mesmo número aparece no ícone do app no celular, quando as notificações estão permitidas. |
| RN-165 | Depois do valor confirmado, o cliente acompanha o profissional: "vai sair já" (com o tempo para sair, RN-76), mapa ao vivo com rota e previsão de chegada, "chegando" (menos de 2 min, notificação e código na tela) e "chegou" ("Passe o código"). Enquanto o profissional está a caminho, a Home mostra a faixa "[nome] chega em X min", que abre o mapa. |
| RN-166 | A localização do profissional só é mostrada ao cliente entre "Estou a caminho" e a digitação do código (ou "Cliente não apareceu"). Depois disso para de ser compartilhada. |
| RN-167 | O código errado 3 vezes bloqueia novas tentativas e o app oferece falar com o suporte. O código nunca deve ser passado por mensagem; o app avisa o cliente. Enquanto o código não é digitado, o tempo de espera do cliente (RN-80) continua contando. |
| RN-168 | Ao confirmar o primeiro valor de um atendimento no local, o app sai do chat sozinho: o cliente vai para o acompanhamento ("[nome] vai sair já") e o profissional vai para "Saia em até 10 min", com endereço e "Estou a caminho". À distância, o cliente vai para "Pedido em andamento". O chat continua a um toque (Mensagem). Valores novos durante o serviço continuam sendo confirmados no chat. |
| RN-169 | Depois do código digitado, o cliente vê "A [nome] está trabalhando": hora de início e tempo correndo, Mensagem e Ligar, valor combinado ("cobrado quando você confirmar"), aviso de que novo valor é aprovado no chat e o escudo de segurança. Sem botão de cancelar. A faixa da Home vira "[nome] está trabalhando · X min". |
| RN-170 | Com mais de um profissional ao mesmo tempo, a faixa da Home mostra "X profissionais com você" e abre a Atividade → Em andamento, com um card por profissional e a situação de cada um ao vivo. Com um só profissional, a faixa abre direto a tela dele. Cada atendimento continua separado (código, cobrança e avaliação). |
| RN-171 | Depois de "Concluir serviço", o profissional vê "Aguardando [cliente] confirmar" (com o tempo das 2 horas) e já pode ficar online. Confirmado, vê o valor que vai para o Pix. O "Algo errado?" (RN-45) continua valendo depois da confirmação, até o fim do prazo de retorno (RN-183). |
| RN-172 | A confirmação da conclusão não é um pop-up que some: é uma tela própria ("Serviço concluído", com a contagem das 2 horas). Enquanto o cliente não responder, ela continua disponível pela faixa verde da Home ("Confirme o serviço da [nome]"), pelo card na Atividade ("Aguardando sua confirmação") e pela notificação. Voltar não descarta a confirmação. |
| RN-137 | Acessibilidade · ditado na descrição do pedido: o microfone (à direita na caixa) transforma a fala em texto, que aparece enquanto a pessoa fala; ela confere e edita antes de chamar. Nenhum áudio é enviado. A sugestão de serviço usa o texto. |
| RN-138 | Acessibilidade · ditado no chat (cliente e profissional): o microfone ao lado do campo transforma a fala em texto no próprio campo; a pessoa confere e envia como mensagem de texto. O chat não tem mensagem de áudio. |
| RN-139 | Na descrição do pedido, a caixa tem câmera e clipe à esquerda e microfone à direita. O clipe abre "Escolher da galeria" ou "Arquivo (PDF, documento)". Fotos e arquivos aparecem como miniaturas com X para excluir. Até 5 anexos por pedido (exemplo). Valem os tipos e as verificações do chat (RN-119 a RN-122). O profissional vê os anexos no Novo chamado. |
| RN-140 | Ligação só pelo app e só durante o atendimento: o botão de ligar aparece no topo do chat quando o valor é confirmado e some quando o serviço é concluído. Antes disso não existe botão de ligar (nem no menu do chat). A ligação não mostra o número de ninguém (internet ou número intermediário). |

## 9. Privacidade e dados (LGPD)

Cada dado é usado só para o motivo pelo qual foi pedido.

| RN | Regra |
| --- | --- |
| RN-72 | Qualquer pessoa pode baixar uma cópia dos próprios dados, recebida por e-mail em até 15 dias. Também pode corrigir os dados e excluir a conta. |
| RN-73 | A selfie da verificação é dado biométrico (sensível pela LGPD). Serve só para confirmar a identidade e para apurar denúncias. |
| RN-74 | O gênero informado não aparece para ninguém. |
| RN-75 | Telefone, e-mail e CPF de uma parte nunca aparecem para a outra. O contato acontece pelo chat do Tatu. |
| RN-85 | **(fase 2)** No chat, telefone, e-mail, @ de rede social e links aparecem como "contato oculto". Quem tenta enviar vê o aviso de que o contato não é enviado e por quê. |
| RN-86 | **(fase 2)** O Tatu não pune quem fecha por fora, porque não dá para provar. Ele torna o app a opção mais vantajosa: garantia só pelo app, pagamento garantido ao profissional e o "Pedir de novo" (RN-175 a RN-182). |
| RN-150 | Os Termos de Uso e a Política de Privacidade ficam em `docs/` (fonte única) e são lidos no app em Perfil → Privacidade e termos, para cliente e profissional: versão e data, "O essencial em 1 minuto", índice e cada seção. O aceite é ativo: no cadastro do cliente, caixa desmarcada "Li e concordo com os Termos de Uso e a Política de Privacidade" (com links) e o resumo "O essencial do Tatu"; o botão só libera depois de marcar. O profissional confirma de novo no fim da verificação, com os pontos principais (autônomo, taxa, Pix em 24h, pagamento só pelo app). Versão e data do aceite ficam registradas. |
| RN-151 | Mudança relevante nos documentos é avisada pelo canal oficial do Tatu com pelo menos 15 dias de antecedência (salvo exigência legal ou de segurança). Ao abrir o app depois da data, a pessoa vê "Atualizamos os Termos de uso" com o que mudou e só continua depois de "Concordo e continuar". Pedidos em andamento seguem a versão em que foram feitos. |

### Base técnica

| RN | Regra |
| --- | --- |
| RN-245 | **Fuso horário.** Prazos são guardados como um instante único. Todo horário (vale até, responde até, visita, lembrete) aparece no fuso do aparelho de quem está vendo. As faixas do retorno (manhã, tarde, noite, RN-213) usam o fuso do endereço do serviço. |
| RN-246 | **Linha do tempo do atendimento.** Cada etapa (valor enviado, confirmado, reservado, a caminho, cheguei, código, novo valor, concluído, confirmado, cobrado, repasse, retorno, decisões) fica guardada com data, hora e quem fez, sem poder ser editada nem apagada, pelo mesmo prazo das fotos (RN-199). É a base das provas da RN-194 e da mediação (RN-191). |
| RN-247 | **Números ajustáveis.** Todo prazo, limite, valor e percentual marcado como exemplo nestas regras fica numa configuração do servidor e muda sem nova versão do app. Mudança que afete cliente ou profissional segue a RN-151 (aviso antes). |

## 10. Decisões em aberto

O que ainda não foi decidido. Quando decidir, a regra sobe para a seção certa e sai daqui.

- [ ] **Foto da cliente no modo só mulheres.** Recomendação: a profissional vê só o selo "Cliente verificada", nunca a selfie. Opcional: a cliente escolhe mostrar uma foto de perfil conferida com a selfie. As telas atuais ainda mostram a foto.
- [ ] **Parcelamento.** Valor mínimo, número de parcelas e quem paga os juros (o Tatu não paga). Hoje: a partir de R$ 300, até 6 vezes, como exemplo.
- [ ] **Valor da comissão.** 10% é exemplo.
- [ ] **Visão anual em Ganhos.** Hoje Ganhos mostra hoje, semana e mês. Avaliar depois se o profissional precisa do total do ano (RN-174).
- [ ] **Prazos finais.** Tempo do profissional para aceitar um chamado, tempo do cliente para aceitar (hoje 3 minutos), retenção antes do repasse (hoje 24 horas).
- [ ] **Recuperação de conta.** O que fazer quando a pessoa perde o celular: recuperar pelo e-mail, selfie para profissional, "Sair de todos os aparelhos".
- [ ] **Conta bancária.** Hoje o profissional recebe só por Pix. Avaliar conta bancária depois.
- [ ] **Abandono à distância.** O que acontece quando o profissional aceita e não responde no chat. Sugestão: mesmo "Ainda vai?" da RN-77 e contar como abandono.
- [ ] **Profissões à distância no lançamento.** As telas usam Designer, Programador, Professor, Contador e Advogado como exemplo.
- [ ] **Arquivos e links no chat à distância.** Como conviver com o contato oculto (RN-85, fase 2).
- [ ] **Print no iPhone.** O Android bloqueia print de verdade. O iPhone não deixa bloquear, só esconder o conteúdo no print e na gravação. Foto com outro celular sempre funciona, por isso a marca d'água com o nome do cliente.
- [ ] **Números do serviço à distância.** Sinal de até 30%, prévia de 24 horas, aprovação automática em 48 horas, resposta do suporte em 2 dias úteis: todos são exemplos.
- [ ] **Conferir a idade pelo CPF.** Escolher o serviço que consulta o CPF na Receita e devolve a data de nascimento (ex.: Consulta CPF do Serpro ou outro fornecedor; custo por consulta).
- [ ] **Canal do Tatu.** Se a pessoa pode silenciar o canal e quantas mensagens por mês no máximo.
- [ ] **Moderação de arquivos.** Escolher os fornecedores (antivírus, nudez, abuso infantil), quanto tempo guardar as provas e como fazer a comunicação às autoridades. Revisar com advogado.
- [ ] **Acessibilidade · próximas ideias** (registradas, não implementar agora):
  - "Ouvir mensagem": ao segurar uma mensagem, o celular lê em voz alta (baixa visão, dificuldade de leitura).
  - Aviso de acessibilidade no perfil (opcional): "Sou surdo(a) · prefiro mensagens", "Tenho baixa visão", "Uso cadeira de rodas · posso demorar para abrir a porta". Aparece para o outro lado no pedido e no chat; quem demora para abrir a porta ganha mais tempo antes de contar ausência (ex.: 20 min em vez de 10).
  - Base técnica: leitor de tela (VoiceOver/TalkBack) com nome em todos os botões, inclusive mapa e contadores; respeitar o tamanho de letra e o alto contraste do celular; botões grandes; avisos importantes também vibram.
- [ ] **Perfil por seções e certificações (adiado).** Perfil do profissional estilo LinkedIn: cada seção (sobre, especialidades, fotos, certificações) só aparece se estiver preenchida; avaliações e verificação sempre aparecem. Certificações com selo "Informado pelo profissional" ou "Conferido pelo Tatu". Telas de prévia feitas em 17/11/2026, não aprovadas para agora.
- [ ] **Contas com CNPJ (adiado).** Proposta: a conta continua sendo de uma pessoa verificada (CPF); o CNPJ entra como dado opcional. Profissional MEI/CNPJ recebe no Pix do CNPJ e emite nota (selo "Emite nota fiscal"); cliente pode pedir nota para CNPJ (condomínio, loja). Profissional sem CNPJ: avisar "Este profissional não emite nota fiscal". Empresa com equipe e conta de empresa com vários usuários: fase 2. Nota do serviço é do profissional; o Tatu emite só a da comissão. Confirmar com contador.
- [ ] **Plano fixo · detalhes.** Comissão menor no plano fixo como incentivo?
- [ ] **Termos e Política · dados para publicar.** Razão social, CNPJ, endereço, e-mails de suporte e do encarregado (DPO), fornecedores (pagamento, consulta de CPF, verificação, moderação, ditado, ligação, nuvem), prazos de guarda e URL pública. Revisão por advogado antes de publicar.
- [ ] **Entrar com Google e Apple (adiado).** Proposta: "Continuar com Google" e "Continuar com Apple" (a Apple exige a dela se houver login social), aproveitando nome, e-mail confirmado e foto; falta só CPF e aceite; celular confirmado antes do primeiro pedido; e-mail que já tem conta vincula com código, sem duplicar. Layout das telas ainda não aprovado (opções A: folha na boas-vindas, B: tela com 3 botões, C: celular com ícones).
- [ ] **Antecedentes criminais (adiado).** Pedir certidão de antecedentes de quem cuida de criança, idoso ou pessoa com deficiência, ou de todos que vão até a casa do cliente. Atualizar a Política de Privacidade se for adotado.
- [ ] **Uso fora da finalidade (adiado).** Proposta: (1) IA confere se o pedido é um serviço do catálogo e bloqueia termos proibidos ("Esse pedido não é um serviço do Tatu"); (2) profissões sensíveis (ex.: massagem) com regra extra e "acompanhante" fora do catálogo; (3) trava de autopagamento (mesmo CPF, celular, aparelho, cartão ou Pix dos dois lados); (4) revisão de serviços sem chegada/código, valores muito acima do normal e muitos serviços caros entre as mesmas pessoas; (5) teto de valor e sem parcelamento nos primeiros serviços de conta nova; (6) fila de revisão, banimento e comunicação às autoridades; parceiro de pagamentos com antifraude.
- [ ] **Números do retorno.** Exemplos a confirmar: 48 horas para o profissional responder, 7 dias para marcar, 48 horas para o cliente responder "Resolveu?", 12 horas de antecedência para remarcar, 3 dias úteis de mediação, 3 faltas em 90 dias, 3 "não procede" em 6 meses, reserva de 1% da comissão. Tempo para pagar depois de recusado: 10 minutos (exemplo). Validade do valor enviado: 30 minutos (imediato) e 24 horas (agendado, à distância, plano) (exemplos). Classificação 30/90 dias do catálogo a validar com o advogado. Prazo de guarda das fotos (5 anos é exemplo, J-06). Limites da auditoria (exemplos): 24 horas e 7 dias depois de "Sem acordo", 3 trocas de profissional, 2 novos valores recusados, 2 sugestões de horário, pausa do plano de 60 dias, volta da pausa em 7 e 30 dias, limites de SMS, cartão e pedidos (RN-237 a RN-248).
- [ ] **Seus profissionais (adiado).** Lista em Atividade com quem já atendeu o cliente e botão Chamar (RN-83). Saiu do app em 24/11/2026; decidir depois se volta e como.
- [ ] **Último valor sem resposta.** O que acontece quando o cliente não confirma nem recusa o 3º valor. Sugestão: depois de um prazo (ex.: 10 minutos) vale como recusa e o pedido volta à busca (RN-300).
- [ ] **Mais lugares para "Tornar fixa" (adiado).** Ideias avaliadas e guardadas: sugestão "Quer a [nome] sempre?" depois de avaliar com 4 ou 5 estrelas; dica "Chama a [nome] sempre?" no chat a partir do 2º serviço. Testar a de depois de avaliar primeiro se poucos clientes criarem plano.
- [ ] **Números dos selos.** Exemplos a confirmar: 95% de pontualidade nos últimos 20 agendados; 20 serviços em 90 dias sem retorno contra; 30% de recontratação com mínimo de 10 clientes. Validar com o advogado (J-07).
- [ ] **Ligação pelo app.** Escolher como fazer a ligação sem mostrar o número: pela internet (mais barato) ou número intermediário (custo por minuto).

## 11. Problemas mapeados

Situações que podem dar errado no uso real do app. Resolvemos um por vez, em ordem.

| Nº | Problema | Situação | Regras |
| --- | --- | --- | --- |
| P-03 | Cliente e profissional fecham por fora na próxima vez, sem o app. | Decidido · fase 2 | RN-83 a RN-86 |
| P-04 | O profissional quebra algo na casa durante o serviço. | Adiado: fora do escopo por enquanto | — |
| P-05 | O problema volta dias depois do serviço; o profissional se recusa a voltar; brechas e excesso de análises no suporte. | Resolvido · validação jurídica pendente (J-01 a J-05) | RN-40, RN-45 a RN-49, RN-107, RN-108, RN-183 a RN-199 |
| P-06 | Preço abusivo, principalmente em emergência. | Adiado · decidir depois | — |
| P-07 | Material comprado no meio do serviço, fora do combinado. | A resolver | — |
| P-10 | Fraude no cadastro do profissional (documento de outra pessoa). | A resolver | — |
| P-11 | Sem internet no local para tocar "Concluir serviço". | A resolver | — |
| P-19 | Acessibilidade. | Em parte · ditado feito; outras ideias em Decisões em aberto | RN-137, RN-138 |
| P-23 | Termos de Uso e Política de Privacidade completos e sempre atualizados. | Rascunho v1.0 feito · revisão jurídica pendente | RN-150, RN-151 |
| P-34 | Medalhas e conquistas: reconhecer bons profissionais sem incentivar pressa, volume ou fraude. | Resolvido · validação jurídica pendente (J-07) | RN-217 a RN-220 |
| P-41 | O limite de 2 visitas conta visitas e não dias, e não define a semana; o retorno pode virar a 3ª visita e ficar bloqueado. | A resolver · telas | RN-145 |
| P-42 | "Cliente não apareceu" (e "só menor em casa") sem defesa do cliente. | Resolvido · a ausência rende só o deslocamento | RN-81, RN-234, RN-250 a RN-255 |
| P-43 | A reserva no cartão vence antes do serviço marcado para muitos dias depois. | A resolver · telas | RN-30 |
| P-44 | Pagamento por intermediador autorizado (split), Banco Central, tributos e margem real (taxa, antecipação, parcelamento). | A resolver · advogado e contador (J-09, J-10) | RN-29 a RN-36 |
| P-45 | Cartão roubado, profissional laranja, chargeback (quem paga) e reserva pequena. | A resolver | RN-194, RN-196 |
| P-46 | Profissões reguladas pagando comissão (OAB, saúde) e profissões com pessoas vulneráveis sem antecedentes. | A resolver · advogado (J-11, J-12) | RN-156 a RN-160 |
| P-47 | Denúncia usada como arma; suspensão na hora e "não era mulher". | A resolver · advogado (J-13) | RN-56, RN-60 |
| P-48 | Escopo do lançamento grande demais e suporte manual para uma pessoa só. | A resolver | — |
| P-49 | Conta roubada (troca de chip), sem recuperação de conta definida. | A resolver | RN-02 |
