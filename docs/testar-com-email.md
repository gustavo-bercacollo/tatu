# O que testar quando o e-mail (SMTP) estiver pronto

Lista do que só dá para testar com duas pessoas de verdade. Ir marcando. Cada fase nova acrescenta aqui o que precisa ser testado.

## Já conferido no servidor (sem telas)
Em 06/12/2026, no SQL Editor, com cliente, profissional e um estranho simulados (tudo desfeito no fim): conta e CPF repetido recusado; cadastro aprovado e online; "perto de mim"; chamado chega, aceite, "Ver outro" (não volta para o mesmo); chat (link recusado, estranho não lê); valor, "pedir outro" e aceite; endereço só depois do valor; código só para o cliente, errado conta e certo começa; concluir e confirmar; avaliações (cliente edita, profissional não avalia duas vezes, contestação uma vez); histórico; recusar o valor (sem acordo); cancelar com e sem deslocamento. Passou tudo. Falta a lista abaixo: telas, e-mail chegando e duas pessoas de verdade.

## Antes de começar
- [ ] SMTP próprio configurado no Supabase (Authentication → Emails → SMTP).
- [ ] Duas contas, com dois e-mails diferentes, em dois aparelhos ou em dois navegadores diferentes. Abas do mesmo navegador dividem o login, então não servem.
- [ ] Conta A = cliente. Conta B = profissional, cadastrado e aprovado (o aprovar sozinho está ligado).
- [ ] O link https://gustavo-bercacollo.github.io/tatu/ aberto nos dois.

## 1. Entrar (Fase 1)
- [ ] O código chega por e-mail nas duas contas e a pessoa entra.
- [ ] Fechar e abrir o app: continua logado.

## 2. Profissional (Fase 2 e 3a)
- [ ] B termina o cadastro e vê "Cadastro aprovado!".
- [ ] B fica online (permitir localização).
- [ ] A vê na Home que há profissional perto.

## 3. Pedido e aceite (Fase 3b)
- [ ] A chama. O chamado chega para B em poucos segundos.
- [ ] B aceita. A vê "Profissional encontrado" com o nome de B.
- [ ] "Ver outro": o pedido volta a buscar.
- [ ] A escolhe B e os dois vão para o chat.

## 4. Chat e valor (Fase 4)
- [ ] Mensagens vão e voltam (cerca de 3 s).
- [ ] Mensagem com telefone ou link é bloqueada.
- [ ] B manda o valor; A pede outro; B aceita ou manda outro (até 3).
- [ ] A confirma. B só vê o endereço exato depois disso.
- [ ] Recusar o valor encerra sem acordo.

## 5. Andamento no local
- [ ] B: "Estou a caminho". A vê que saiu.
- [ ] B: "Cheguei". A vê o código.
- [ ] B digita o código errado: conta o erro. Três erros bloqueiam.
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
