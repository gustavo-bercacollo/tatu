# Roteiro de teste de ponta a ponta (M1)

O que só dá para testar com duas pessoas e dois celulares Android de verdade (issue do teste de ponta a ponta, marco M1). Ir marcando; o que der errado vira issue `bug`. Cada parte nova do app acrescenta aqui o que precisa ser testado. Nada ainda foi marcado como conferido em celular.

## Já conferido no servidor (sem telas)
Em 06/12/2026, no SQL Editor, com cliente, profissional e um estranho simulados (tudo desfeito no fim): conta e CPF repetido recusado; cadastro aprovado e online; "perto de mim"; chamado chega, aceite, "Ver outro" (não volta para o mesmo); chat (link recusado, estranho não lê); valor, "pedir outro" e aceite; endereço só depois do valor; código só para o cliente, errado conta e certo começa; concluir e confirmar; avaliações (cliente edita, profissional não avalia duas vezes, contestação uma vez); histórico; recusar o valor (sem acordo); cancelar com e sem deslocamento. Passou tudo. Falta a lista abaixo: telas, e-mail chegando e duas pessoas de verdade.

## Antes de começar
- [x] E-mail do código pelo Resend (gancho do Supabase → função `enviar-email`; desde 15/12/2026).
- [ ] Duas contas, com dois e-mails diferentes, em dois aparelhos ou em dois navegadores diferentes. Abas do mesmo navegador dividem o login, então não servem.
- [ ] Conta A = cliente. Conta B = profissional, cadastrado e aprovado (o aprovar sozinho está ligado).
- [ ] O APK mais recente instalado nos dois celulares: https://github.com/gustavo-bercacollo/tatu/releases/download/app-android/tatu.apk

## 1. Entrar (Fase 1)
- [ ] Sem conta, app recém-instalado: a caixa mostra "Oi, eu sou o Tatu!" e troca para a pergunta. Fecha e abre: "Bom dia!", "Boa tarde!" ou "Boa noite!".
- [ ] O código chega por e-mail nas duas contas e a pessoa entra.
- [ ] Fechar e abrir o app: continua logado.
- [ ] Digitar o último número já envia: o brilho passa e o app entra, sem tocar em nada.
- [ ] Código errado: fica vermelho, treme, vibra e limpa sozinho.
- [ ] Sem internet: não fica vermelho; "Tentar de novo" funciona quando a internet volta.
- [ ] Copiar o código no e-mail e voltar ao app: aparece "Colar código". Segurar as caixas mostra "Colar".
- [ ] Errar 5 vezes: cartão vermelho "Muitas tentativas erradas".
- [ ] Trocar o e-mail: o campo abre vazio. O código do atual chega; certo, o do novo sai sozinho. No fim, Dados da conta mostra o novo.
- [ ] Escrever "nome@gmailcom": aparece "Você quis dizer nome@gmail.com?" e o toque corrige.
- [ ] Ir ao Gmail no meio e voltar: o pop-up continua no mesmo passo.
- [ ] Mudar um dado da conta: pílula com ✓ verde, sem tampar o botão de voltar.

## 2. Profissional (Fase 2 e 3a)
- [ ] Sem conta, "Quer trabalhar no Tatu?": escolher 3 serviços, ver a tela da região, tocar em "Cadastrar", escolher as especialidades, preencher os dados e fazer a selfie. São 3 barrinhas, sem Pix no meio.
- [ ] B termina o cadastro e vê "Cadastro aprovado!".
- [ ] B fica online (permitir localização).
- [ ] Android: B fica online com "Permitir sempre". O aviso fixo mostra o ícone do Tatu no topo da tela, não um quadrado preto.
- [ ] A vê na Home que há profissional perto.

## 3. Pedido e aceite (Fase 3b)
- [ ] A chama. O chamado chega para B em poucos segundos.
- [ ] B aceita. A vê "Profissional encontrado" com o nome de B.
- [ ] "Ver outro": o pedido volta a buscar.
- [ ] A escolhe B e os dois vão para o chat.

## 4. Chat e valor (Fase 4)
- [ ] Mensagens vão e voltam na hora.
- [ ] A escreve: B vê "digitando…" na lista, no topo e nos pontinhos. A para: some em 5 s.
- [ ] B está com o app aberto em outra tela: a mensagem de A mostra dois risquinhos. B abre a conversa: ficam azuis.
- [ ] Receber mensagem em outra tela: pílula com a foto; tocar abre a conversa.
- [ ] Cancelar um pedido: pílula **cinza**.
- [ ] B sem internet: um risquinho só. A internet volta: dois.
- [ ] Mensagem com telefone ou link é bloqueada.
- [ ] B manda o valor; A pede outro; B aceita ou manda outro (até 3).
- [ ] A confirma. B só vê o endereço exato depois disso.
- [ ] Recusar o valor encerra sem acordo.

## 5. Andamento no local
- [ ] B: "Estou a caminho". A vê que saiu.
- [ ] B: "Cheguei". A vê o código.
- [ ] B vê na mesma tela o código, o tempo, mensagem e ligar. Depois de 10 minutos, "Cliente não apareceu" entra no lugar do tempo.
- [ ] B digita o código errado: conta o erro. Três erros bloqueiam.
- [ ] Sem internet, B digita o código da porta: pílula **vermelha**.
- [ ] B digita o código certo: o serviço começa.
- [ ] B: "Concluir serviço". A recebe para confirmar.
- [ ] A: "Sim, confirmar". B vê a confirmação.

## 6. Avaliações e histórico (Fase 6)
- [ ] A avalia B (estrelas, elogios, comentário). Aparece "Avaliação enviada".
- [ ] B avalia A.
- [ ] A edita a avaliação dela no Concluído. Muda.
- [ ] B não consegue avaliar de novo.
- [ ] B abre "Minhas avaliações": aparece a nota de A, com o nome curto ("Ana M.").
- [ ] A abre Perfil → Avaliações: aparece a de B (recebida) e a dela (enviada).
- [ ] Nota 1 ou 2: B contesta, a contestação vai, e uma 2ª contestação não é aceita.
- [ ] Fechar e abrir o app: o Concluído de A e as avaliações continuam lá.
- [ ] Chamar B de novo: "Profissional encontrado" mostra a nota e os serviços feitos de B.

## 7. Fotos (Fase 5)
- [ ] A chama com 1 ou 2 fotos na descrição. O Novo chamado de B mostra as fotos.
- [ ] A chama sem fotos: o chamado chega normalmente (sem esperar).
- [ ] A troca a foto do perfil. Sai e entra de novo (ou entra em outro aparelho): a foto volta.
- [ ] A escolhe um avatar pronto: o avatar volta ao entrar de novo.
- [ ] Novo profissional (conta C, se der) tira documento e selfie e envia. No painel do Supabase → Storage → `verificacao` aparecem as 3 fotos.

## 8. Ditado
- [ ] No celular (Chrome ou Safari), microfone na caixa "o que está acontecendo" e no chat: o texto aparece.

## 9. Home à distância (RN-316, RN-317)
- [ ] B fica online com uma profissão "à distância" ou "os dois" (ex.: Designer). A, sem conta ou com conta, abre a aba "À distância": "Online agora · de todo o Brasil", "1 profissional online", as iniciais de B e "Designer 1".
- [ ] B fica offline. A abre a aba de novo (ou espera 1 min): "Ninguém online neste momento" e "1 profissional atende à distância." (nunca "0 profissionais").
- [ ] Com B online, A escreve "preciso de um logo" e escolhe Designer: "1 designer online", o card de B com o primeiro nome, a nota (se tiver) e os serviços feitos, sem km.
- [ ] Com B offline: "Nenhum designer online agora", "1 designer atende à distância." e o botão "Chamar designer" continua.
- [ ] A escolhe uma profissão à distância que ninguém tem: "Ainda sem [profissão] no Tatu" e o botão "Avisar quando chegar" (depois "Vamos te avisar").
- [ ] "respondem em ~X min" só aparece depois de algum pedido à distância aceito nos últimos 30 dias.

## 10. Cancelar pedido (RN-319 a RN-324)
- [ ] A chama, B aceita e manda o valor. A abre o ⋯ do chat: "Ver perfil", "Ver pedido", "Ajuda", "Cancelar pedido" e "Denunciar" (vermelhos embaixo).
- [ ] A cancela antes de confirmar o valor: a folha mostra "R$ 0,00 · Grátis". O chat de A fica só para leitura com "Pedido cancelado" e "Pedir de novo"; o de B, com "Você recebe R$ 0,00 · Conta contra você: Não".
- [ ] De novo, A confirma o valor e B toca "Estou a caminho". A cancela em menos de 2 min: grátis ("Ainda é grátis por m:ss"). B vê a tela cheia "A [nome] cancelou".
- [ ] De novo, A cancela mais de 2 min depois de B sair: a folha mostra o deslocamento ("Ela já andou N km"). Provisório: os km são a rota inteira.
- [ ] Em Atividade → Concluídos, A vê o card cancelado; tocar abre "Pedido cancelado" com "O que aconteceu", o serviço riscado e o deslocamento.
- [ ] No banco (SQL Editor): `select * from motivos_cancelamento` mostra o motivo escolhido.

## 11. Ocupado e conversas paradas (RN-325)
- [ ] B aceita o chamado de A e eles conversam: outro cliente C não vê B no "perto de você" nem recebe B.
- [ ] A e B param de conversar por 30 min (sem confirmar valor): os dois chats mostram "Conversa encerrada por falta de resposta"; A vê "Pedir de novo" e "Nada foi cobrado."; B vê "Não conta contra você. Você continua online." e volta a aparecer para C. Não aparece em Concluídos.
- [ ] A confirma o valor e B não toca "Estou a caminho" em 15 min: o pedido de A volta a procurar e não chega de novo para B. No banco: `select * from abandonos` mostra 1.

## 12. Notificações e contatos de confiança (issue #82, RN-329, RN-330)
- [ ] A muda as notificações (cliente e profissional: avisos, som, vibração), fecha o app e abre de novo: as escolhas continuam. Entrando com a conta de A em outro navegador, também.
- [ ] A abre Contatos de confiança → "Adicionar contato": o botão só libera com Nome, Celular e "Quem é?". Adiciona "Carla" (Irmã): a lista mostra "SMS enviado" e aparece "Carla foi adicionada e recebeu um SMS.".
- [ ] A tenta o mesmo número ("A Carla já está nos seus contatos"), o próprio celular ("Use o celular de outra pessoa") e um número curto ("Confira o número").
- [ ] Fecha e abre o app: Carla continua na lista. Remove Carla pelo ⋯: some também ao abrir de novo.
- [ ] No SQL Editor, `select * from sms_saida` mostra o texto da RN-330 com o primeiro nome de A.
- [ ] Simula SAIR (`select contato_respondeu_sair('NUMERO');`): ao abrir o app, Carla sumiu, o canal do Tatu mostra "Carla saiu dos seus contatos de confiança" e adicionar o número de novo avisa que ele pediu para sair.
- [ ] No Chrome do Android, "Escolher da agenda" abre os contatos do celular; contato com dois números pergunta qual usar.

## 13. Avisos com o app fechado (issue #87)
- [ ] Android (Play Store, depois do Firebase configurado): B fica online, o Android pergunta se pode mandar notificações → Permitir. B fecha o app. A chama: o celular de B mostra "Novo chamado · [profissão] · X km" com a descrição. Tocar abre o app.
- [ ] Link de teste (Chrome do Android): o mesmo, com o pedido de permissão do Chrome.
- [ ] B aceita com o app de A fechado: A recebe "[nome] aceitou seu pedido · Você tem 3 minutos para escolher.".
- [ ] Com o app fechado, chegam: valor enviado, outro valor pedido, valor confirmado, "está a caminho", "chegou", "Confirme o serviço" e mensagens novas.
- [ ] A desliga "Mensagens" em Notificações: mensagens de B não chegam mais com o app fechado; o resto continua.
- [ ] Com o app aberto e na frente (link de teste), não aparece aviso repetido do sistema.
- [ ] A sai da conta: o aparelho para de receber os avisos de A.
- [ ] No banco: `select tipo, pessoa_id from aparelhos_push` mostra o aparelho; `select titulo, enviado_em from avisos_push order by id desc limit 5` mostra os avisos enviados.

## 14. Aviso do chamado chamativo (RN-336, RN-339 a RN-341)
- [ ] Android: B online fecha o app. A chama: o celular de B mostra só "Novo chamado · [profissão] · X km" (sem descrição nem bairro), com o som do chamado repetindo e vibração longa até tocar no aviso.
- [ ] Ninguém toca: o aviso some sozinho em 45 s.
- [ ] "Ver chamado": o app abre online, direto no chamado.
- [ ] "Recusar" com o app fechado: o chamado sai e não volta para B. No banco: `select situacao from chamados order by enviado_em desc limit 1` = recusado.
- [ ] Dois profissionais recebem; um aceita: o aviso some do outro celular. Se ele abrir pelo aviso antes de sumir: "Este chamado não está mais disponível".
- [ ] A cancela durante a busca: o aviso some do celular de B.
- [ ] B troca o som em "Som do novo chamado" (e desliga "Vibrar também"): o próximo chamado chega com o som novo e sem vibrar.
- [ ] Notificações → "Testar som do chamado": chega um aviso igual ao de um chamado. Com o tipo "Chamados" desligado nos ajustes do Android: aparece "Os chamados do Tatu estão silenciados" e "Abrir ajustes" abre os ajustes do Tatu.
- [ ] Celular no silencioso ou no Não perturbe: o aviso aparece sem som (RN-339).

## 15. Limite da descrição (RN-342)
- [ ] A escreve na caixa da Home: o contador só aparece a partir de 400 ("100 restantes"); em 500 o teclado não escreve mais.
- [ ] A cola um texto grande: entra cortado em 500 e aparece "Cortamos em 500 caracteres. Mande o resto no chat.".
- [ ] A dita um texto longo: em 500 o microfone para e aparece "O ditado parou em 500 caracteres. Mande o resto no chat.".
- [ ] Com 500 caracteres, Chamar funciona; no banco, `select char_length(descricao) from pedidos order by criado_em desc limit 1` = 500.

## 16. Chamado com 90 segundos e "Quanto tempo tocar" (RN-18, RN-339)
- [ ] B recebe um chamado: o card "Novo chamado" conta 1:30. Abrindo pelo aviso depois de uns segundos, o relógio começa do que falta.
- [ ] "Até eu responder" (padrão), app fechado: o som toca até B abrir a barra de notificações, tocar no aviso ou os 90 s acabarem.
- [ ] B escolhe "Só no começo (30 s)": o som toca 30 s e para; o aviso fica na tela em silêncio até os 90 s.
- [ ] "Testar som do chamado" toca do jeito escolhido.
- [ ] O raio continua ampliando a cada 30 s (2, 5, 10 e 20 km) para outros profissionais, só até a região que cada um escolheu (RN-356).
- [ ] No banco: `update configuracoes set valor = 60 where chave = 'chamado_segundos'`; o próximo chamado conta 1:00. Voltar para 90.

## 17. Tocar no aviso abre a tela dele (#87)
- [ ] A (cliente) com o app fechado; B manda mensagem: tocar no aviso abre a conversa com B.
- [ ] Com o app de A em segundo plano, o mesmo; tocar de novo não abre a conversa duas vezes.
- [ ] B (profissional) com o app fechado; A confirma o valor: tocar em "[A] confirmou o valor" abre o chat do pedido.
- [ ] Aparelho no modo cliente recebe um aviso do modo profissional: tocar troca para o modo profissional e abre o chat.
- [ ] Valor enviado: abre a conversa do pedido.
- [ ] #116: B sai, chega e conclui com o app de A fechado: cada aviso abre o acompanhamento (mapa, código, "Está tudo certo?"), não o chat.
- [ ] #116: A deixa o tempo de escolha acabar com o app fechado: chega "Pedido pausado" e o toque abre "O tempo para escolher acabou".
- [ ] #116: o time responde no Painel: o aviso "Suporte do Tatu" abre o chat do suporte.
- [ ] #116: com o chat de B aberto e o app em segundo plano, o aviso de mensagem de C abre a conversa com C.
- [ ] #116: B a caminho, com o app de A fechado: a menos de 2 minutos chega "[B] está chegando", uma vez só, e o toque mostra o código.
- [ ] RN-305: B aceita e fecha o app; A toca em "Ver outro profissional", deixa o tempo acabar ou cancela: B recebe o aviso certo, e o toque abre o Início do profissional. Se B desistir, não chega nada.

## 18. Pedido pausado e reabrir o app no meio da busca (RN-308, RN-343)
Antes: aplicar `20261209000006_meu_pedido_buscando.sql` no SQL Editor.
- [ ] A pede; ninguém aceita; A fecha o app e abre de novo: Início com a faixa preta "Procurando [profissão] · Avisamos quando alguém aceitar · Ver ›"; "Ver" abre a busca.
- [ ] B aceita com o app de A fechado: chega "B aceitou seu pedido · Toque para ver e escolher em até 3 minutos."; tocar abre "Encontramos…" com o relógio no ponto certo.
- [ ] A abre o app sozinho (sem tocar no aviso) dentro dos 3 min: abre direto em "Encontramos…" com o relógio certo; o X volta ao Início com a faixa preta.
- [ ] A não abre: faltando 1 minuto chega "Falta 1 minuto para escolher a/o B."; se A já tinha aberto a tela, esse aviso não chega.
- [ ] Os 3 min acabam: chega "Pedido pausado · O tempo para escolher a/o B acabou. Toque para buscar de novo."; o pedido NÃO volta a buscar sozinho (B não recebe de novo) e B fica livre na hora.
- [ ] Abrir o app (ou tocar no aviso) com o pedido pausado: abre "O tempo para escolher acabou" com o selo "Pausado"; voltar mostra a faixa laranja "Pedido pausado · [profissão] · o tempo para escolher acabou ›".
- [ ] "Buscar de novo" volta a buscar no mesmo pedido e conta 1 troca; na 3ª troca só aparece "Cancelar pedido".
- [ ] "Cancelar pedido" com o pedido pausado: "Pedido cancelado. Nada foi cobrado."

## Limites de uso (RN-344 a RN-353, 10/12/2026)
- [ ] Tocar duas vezes rápido em "Chamar": só um pedido aparece na Atividade.
- [ ] Com 3 pedidos abertos, o 4º mostra a folha "Você já tem 3 pedidos abertos"; "Ver pedidos" abre a Atividade.
- [ ] Pedir o código 4 vezes em 15 minutos: no lugar da linha de reenviar aparece o cartão laranja "Muitos códigos pedidos · Peça outro às [hora]" (só depois do gancho do e-mail ligado).
- [ ] Mandar 21 mensagens em 1 minuto na mesma conversa: a 21ª não vai e aparece "Muitas mensagens seguidas".
- [ ] Mandar várias mensagens seguidas: o outro recebe um aviso só, "[nome] mandou N mensagens".
- [ ] Os avisos no celular continuam chegando normalmente (a função de avisos agora exige o segredo do banco).

## Localização na Home (#407, 24/12/2026)
- [ ] App recém-instalado, "Preciso de um serviço": o oi aparece e, depois, o aviso do celular. Em nenhum momento aparece "O Tatu ainda não chegou aqui".
- [ ] Permitir: a rua entra no topo e o cartão mostra quem está perto, sem digitar nada.
- [ ] Permitir só a aproximada: aparece o bairro, e "Chamar" pede para confirmar o endereço.
- [ ] Não permitir: "Onde você está?"; tocar, colocar um endereço e ver os profissionais dele.
- [ ] Abrir de novo sem ter permitido: o aviso não volta sozinho.
- [ ] Localização do celular desligada: em até 10 segundos aparece "Onde você está?".
- [ ] Com endereço salvo, ou na aba "À distância": nenhum aviso.

## Novo valor no meio do serviço (2 celulares, #417)

- [ ] Com o serviço em andamento, o profissional toca em "Precisa mudar o valor?", digita um valor maior e envia: o cliente recebe o aviso, também com o app fechado.
- [ ] O cliente confirma no chat: o total muda nos dois celulares e na conclusão.
- [ ] O cliente recusa: continua o combinado nos dois.
- [ ] Na 2ª recusa, o cartão do profissional fica apagado e diz por quê.
- [ ] Concluir com um novo valor esperando: cobra o combinado, e o cliente não consegue mais confirmar.

## Dia da visita do plano fixo (2 celulares, #147)

- [ ] No dia da visita, o profissional abre Atividade → a visita → "Estou a caminho": o cliente recebe o aviso, também com o app fechado, e o toque abre o plano com o código.
- [ ] "Concluir visita" abre a câmera; voltar sem foto não conclui; com a foto, aparece "Visita concluída".
- [ ] Na porta, depois de 10 minutos, "Ninguém atende" → "Encerrar visita": o cliente recebe "Você paga só o deslocamento: R$ X".
- [ ] Na véspera e 1 hora antes da visita, os dois recebem o lembrete; o toque abre o plano de cada um.
- [ ] A caminho: o cliente vê os minutos na Home, na Atividade e no plano; a menos de 2 minutos, recebe "está chegando".
- [ ] "Cheguei" longe do endereço não deixa (com "Pagar como teste" ligado, deixa).
- [ ] Código errado 3 vezes bloqueia e oferece o suporte; o código certo começa o serviço.
- [ ] "Concluir visita": aparece como feita nos dois celulares.
- [ ] "Ninguém atende" só aparece depois de 10 minutos na porta.
- [ ] Com outro serviço em andamento, "Estou a caminho" avisa para terminar antes.

## À distância, do valor à entrega (2 celulares, #146)
- [ ] B manda o valor com sinal: o cartão de A diz até quando vale ("até amanhã, 10:00") e "Como funciona o sinal?".
- [ ] A confirma: "Pedido" mostra "Entrega até" com a data; B vê a mesma data em "Em andamento".
- [ ] B manda uma prévia: A vê, sem baixar, e o print sai preto.
- [ ] B manda a entrega 1: a Atividade de A diz "Entrega para aprovar"; "Pedido" tem "Ver entrega" e não tem "Cancelar pedido".
- [ ] A pede ajuste, B manda a entrega 2 e A aprova: o pedido vai para Concluídos.
- [ ] Outro pedido: A cancela antes da entrega; a folha diz se perde o sinal ou se ele volta, antes de confirmar.
- [ ] A paga no Pix um valor com sinal, fecha e reabre o app: o chat diz "Pix pago", "Pedido" diz "Pago no Pix" e a hora do valor não mudou.
- [ ] A cancela esse pedido: o app diz quanto do Pix volta.
- [ ] Depois de aprovado, B manda "Novo valor" na mesma conversa e A confirma: o pedido novo fica em andamento e B consegue mandar a entrega.
- [ ] Num "Novo valor", A escolhe Pix, confirma e fecha a folha sem pagar: o card fica no fim da conversa e diz "Falta pagar o Pix", sem falar em cartão recusado.
- [ ] Com A de app fechado, B manda mensagem; A abre 5 minutos depois: a hora é a do envio.
