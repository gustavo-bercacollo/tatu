# Registro: o que é teste, o que muda e o que fica para depois

Atualizado em 06/12/2026. Objetivo atual: **no computador**, o cliente numa janela e o profissional na outra, com chamado, aceite e negociação.

## Fase 0 (05/12/2026): app sem dados de exemplo

Sem `?tela=`, o app abre vazio: nenhuma pessoa, pedido, valor ou contagem inventados e nenhuma simulação automática (`comecarSemExemplos()` em `app/lib/app_real.dart`). O que ainda não tem servidor fica vazio. Os dados de exemplo só existem nos testes e capturas (`Exemplos.ligados`).

O modo de duas telas continua como **modo de teste**: a janela do cliente entra com conta de exemplo (`conta.restaurar()`) e a do profissional com `profissional.demo()`. Desde a Fase 3b o app de verdade usa o servidor no lugar da outra janela (`PonteServidor`).

**Ainda simulado** (depende de serviço externo, troca por fase):

| O que | Onde | Troca por |
| --- | --- | --- |
| Busca de endereço (lista fixa de 7 ruas) e localização atual | `cliente/endereco/` | Serviço de mapas/geocodificação |
| Consulta de CPF (inventa um nome) | `ConsultaCpf` | Serviço de CPF |
| Registro profissional, sugestão do serviço (IA), melhorar texto | `ConsultaRegistro`, `SugestaoServico`, `MelhoriaTexto` | Serviço/IA no servidor |
| Moderação de arquivos e links | `ModeracaoArquivoMock`, `VerificaLink` | Função no servidor |
| Resposta pronta do suporte | chat de suporte | Atendimento de verdade |
| Esperas da página do Pix e análise das fotos de trabalho | `pagar_pix_sheet.dart`, `fotos_trabalho.dart` | Empresa de pagamento / revisão |

### Fase 1 (05/12/2026): login e conta de verdade

Entrar e cadastrar pelo **e-mail** usam o Supabase: o código vai por e-mail, a conta (`pessoas`) é criada no 1º código e lida do servidor, e a sessão fica guardada no aparelho (`shared_preferences`): fechou e abriu, continua logado. "Sair da conta" encerra a sessão. Decidido com o Gustavo: **e-mail agora, SMS antes de publicar**.

Pendente da Fase 1:

- **Celular (SMS):** precisa de um serviço de SMS no Supabase (ex.: Twilio). Até lá, "Continuar" no celular mostra "Por enquanto, entre pelo e-mail." e não aceita código falso.
- **E-mail (RN-02, RN-345; decidido em 10/12/2026):** o código sai por um serviço de e-mail do Tatu (Resend), pelo gancho de envio de e-mail do Supabase (Edge Function `enviar-email`); o Gmail sai. A função confere a assinatura do gancho, conta os pedidos de código por e-mail (3 a cada 15 min e 10 por dia; passou, o app mostra "Muitos códigos pedidos · Peça outro às [hora]") e manda o modelo `docs/email/codigo-de-acesso.html` (cópia dentro da função: `py tool/copiar_modelo_email.py`). Código com 6 números, vale 10 minutos. **Até o Gustavo criar a conta no Resend e ligar o gancho, o código continua saindo pelo SMTP configurado no painel** (passo a passo no `PROGRESSO.md`).
- **Cadastro no 1º "Chamar" (RN-274), feito:** "Falta pouco" pede o e-mail e o código de verdade; "Quase lá" grava CPF e nascimento no servidor (`salvar_meus_dados`, `supabase/migrations/20261205000001_conta.sql`). Quem já tem CPF só entra. CPF de outra conta: "Este CPF já tem uma conta. Entre com o e-mail dela." (RN-01).
- **Nome e CPF, provisório:** sem a Receita (RN-111, Serpro), o servidor guarda o que a pessoa digitou. Pelo "Chamar" o nome fica vazio (a Home diz só "Oi!"); pela tela "Seus dados" (C09) vai o nome digitado, mas sem data de nascimento, então a idade não é conferida. **Decidido com o Gustavo (05/12/2026), provisório:** por enquanto a C09 continua pedindo o nome (a RN-111/RN-274 dizem que o nome vem da Receita); quando a consulta à Receita existir, voltar a seguir a regra.
- **Excluir conta, feito:** apaga a pessoa e o login no servidor (`excluir_minha_conta`, RN-15). Com pedido em andamento, recusa. **Pendente:** conta com histórico (pedidos) é recusada até existir a regra de guardar só o que a lei exige (LGPD art. 16).
- **Trocar e-mail/celular no Perfil:** ainda simulado.
- RN-02 (5 códigos errados bloqueiam 15 min) e RN-248 (limite de envios): hoje valem os limites do próprio Supabase e o contador do app.

### Fase 3a (05/12/2026): posição e quem está perto

`supabase/migrations/20261205000003_perto.sql` (aplicada): PostGIS; `profissionais` ganhou `posicao`, `posicao_em` e `raio_km` (10 km); `ficar_online` agora recebe a posição do aparelho; `perto_de_mim(lat, lng)` (aberta também a quem não tem conta, RN-271) devolve só números por profissão: ativos perto, quantos atendem a região, à distância e minutos. O app manda a posição ao ficar online e de novo a cada 5 min; o servidor só conta quem mandou há menos de 15 min. A Home lê os números ao trocar de endereço e a cada minuto.

Endereço pelo **Google Maps** (decidido com o Gustavo): busca (Places API New), posição do lugar escolhido e o endereço da localização atual (Geocoding). A chave vem de `app/chaves.json` (fora do git) no build.

- **Pendente (Gustavo):** criar a chave no Google Cloud (projeto, faturamento, ativar "Places API (New)" e "Geocoding API", chave presa ao site `gustavo-bercacollo.github.io/*` e a essas duas APIs) e colar em `app/chaves.json`. Sem a chave, só "Usar minha localização atual" funciona (sem o nome da rua).
- **Provisório:** minutos de chegada = distância do mais perto a ~25 km/h + 5 min; raio do profissional fixo em 10 km (sem tela para mudar no servidor); endereços salvos antes desta fase não têm posição (escolher de novo); sem endereço, a Home diz "O Tatu ainda não chegou aqui".
- **Não testado no aparelho:** o GPS do navegador e as chamadas ao Google (só com servidor falso nos testes). CORS do Geocoding no navegador ainda não conferido.
- **Feito na Fase 3b** (abaixo): o pedido indo ao mesmo tempo para os ativos perto, o raio que cresce e o aceite único.

### Home à distância (05/12/2026)

`supabase/migrations/20261205000011_a_distancia.sql` (aplicada): `a_distancia_agora(p_profissao)` (aberta também a quem não tem conta, RN-271) conta quem está online à distância de todo o Brasil (RN-93: sem raio) e quantos atendem à distância, por profissão. Com a profissão, devolve também até 3 online (os mais bem avaliados primeiro, RN-94) e alguns que atendem, só com primeiro nome, iniciais, nota e serviços concluídos (RN-317); nunca sobrenome, foto, posição ou contato. "Online" = mesma regra do No local (online, posição de menos de 15 min, livre). A Home lê ao abrir a aba "À distância", ao escolher a profissão e a cada minuto (`aDistancia` em `app/lib/data/a_distancia.dart`).

- **Provisório:** "respondem em ~X min" = mediana do tempo entre criar o pedido à distância e o aceite, nos últimos 30 dias. Sem nenhum pedido medido, não aparece (nunca número inventado). Como o aceite volta a nulo quando o cliente troca de profissional, pedidos trocados ficam fora da conta.
- **Provisório:** no lugar das fotos, iniciais (as fotos de perfil são privadas no Storage; o app ainda mostra outras pessoas só com iniciais).
- **Provisório:** "Avisar quando chegar" à distância guarda a profissão com a região "À distância" (só no aparelho, como no No local; RN-315 pendente no servidor).
- O "+N" do resumo do card soma os online das outras profissões (assim 18 + 12 + 9 + 15 = 54, como na tela 30).
- **Conferido no banco** (transação desfeita): online × offline × só no local; ordem pela nota; tempo nulo sem pedidos e "~5 min" com um aceite em 4,5 min. Esse teste achou e corrigiu o tempo que vinha "1 min" sem nenhum pedido.

### Quando o profissional fica ocupado e saídas automáticas (06/12/2026, RN-325)

Motivo: um pedido de teste parado em "negociando" prendia o profissional para sempre (sumia do "perto de você" e não recebia chamados). `supabase/migrations/20261206000002_ocupado_e_parados.sql` (aplicada pelo SQL Editor):
- **Bloqueia** (`private.ocupado`): esperando a escolha do cliente (só nos 3 min); negociando (uma por vez, só com movimento nos últimos 30 min); valor confirmado, a caminho, chegou e em serviço (no local).
- **Saídas automáticas** (`private.liberar_parados`, a cada minuto pelo `pg_cron`, job `tatu-liberar-parados`): negociação sem valor confirmado e sem mensagem nem valor por 30 min é encerrada (`cancelado_por = 'tatu'`), sem custo, sem contar para ninguém e fora dos Concluídos; os dois chats mostram "Conversa encerrada por falta de resposta" (recado `encerrada_sem_resposta`). Valor confirmado sem "Estou a caminho" em 15 min (RN-76 + RN-77) volta à busca sem ele, conta um abandono (tabela `abandonos`, o app não lê) e 3 em 30 dias pausam a conta (RN-79).
- **Conferido no banco** (transação desfeita): escolha bloqueia e libera depois de 3 min; negociando bloqueia e some do "perto de você"; parada há 30 min libera, é encerrada, o cliente vê `por = 'tatu'` e não entra em Concluídos; 3 abandonos voltam à busca (sem reenviar ao mesmo), pausam a conta e tiram do online.
- **Provisório:** a caminho, chegou e em serviço ainda sem saída automática (dependem do profissional ou de o cliente cancelar; decisão pendente com o Gustavo). Pedido agendado não existe; à distância não bloqueia depois do valor. A notificação com o app fechado fica para a Fase 8. Os apps continuam com os próprios relógios do "Ainda vai?" (RN-76/77); o servidor é quem decide.

### Cancelar pedido e Concluídos (06/12/2026, regras v68, RN-319 a RN-324)

`supabase/migrations/20261206000001_cancelar_atendimento.sql` (aplicada pelo SQL Editor): colunas novas em `pedidos` (`valor_confirmado_em`, `cancelado_em`, `cancelado_por`, `deslocamento_centavos`, `deslocamento_km`), tabela `motivos_cancelamento` (só o Tatu vê; o app não lê), gatilho que marca a hora do valor confirmado, `private.taxa_deslocamento` e `cancelar_atendimento(p_pedido, p_motivo)`: o cliente cancela da negociação até "Cheguei"; grátis até 2 min depois de "Estou a caminho"; depois, o deslocamento (RN-43, RN-250, RN-252). `conversa_do_pedido` passa a mandar o `cancelamento` (o profissional fica sabendo) e `meus_pedidos_concluidos` traz os cancelados e as horas das etapas.

No app: menu ⋯ do chat (cliente e profissional), folha "Cancelar pedido?" com o custo antes de confirmar, chat só para leitura com o resumo, tela cheia "A [cliente] cancelou" para o profissional a caminho, "Detalhes" do pedido (cliente) e do chamado (profissional).

- **Conferido no banco** com um bloco de teste (transação desfeita: "TUDO CERTO"): grátis antes de sair, grátis nos 2 primeiros minutos, deslocamento depois, motivo guardado, estranho recusado. O teste achou que criar a pessoa em `auth.users` já cria `acessos` e `pessoas` sozinho (o teste lê em vez de inserir).
- **Provisório:** os km do deslocamento são a rota inteira (`chamados.distancia_km`), não o que ele já andou (falta o GPS do caminho no servidor). Nada é cobrado de verdade (a reserva e a cobrança ainda são simuladas, RN-222 a RN-226).
- **Pendente:** aviso (notificação) ao profissional com o app fechado; Concluídos do profissional pelo servidor (hoje vazio no app de verdade, só exemplos nos testes); notificação local do cliente.
- **Não testado com duas pessoas de verdade** (falta o e-mail próprio): testes em `app/test/cancelar_pedido_test.dart`.

### Ditado de verdade (05/12/2026)

Ditado na descrição do pedido (RN-137) e no chat (RN-138) com o reconhecimento de fala do próprio aparelho (`DitadoAparelho`, pacote `speech_to_text`): Android e iPhone usam o do sistema; no link, o do navegador. Sem custo e sem chave; o Tatu não guarda nem envia áudio, só o texto. Permissões: `RECORD_AUDIO` no Android, microfone e reconhecimento de fala no iPhone. Celular sem reconhecimento de fala: "Este celular não faz ditado. Escreva o que precisa." O aparelho para de ouvir num silêncio; a escuta recomeça sozinha até a pessoa tocar em parar (no Android pode tocar um bipe a cada recomeço).

- **Não testado num celular de verdade** (o app do Android ainda não foi compilado); no link, funciona no Chrome e no Safari, não no Firefox.

### Fase 5 (05/12/2026): fotos no servidor (Storage)

`supabase/migrations/20261205000010_arquivos.sql` (aplicada): quatro pastas privadas no Storage, com quem pode enviar e ver decidido no servidor: `pedidos/{pedido}` (envia o cliente; vê o cliente, quem atende e quem recebeu o chamado), `chat/{pedido}` (as duas partes), `perfil/{pessoa}` (só a própria pessoa) e `verificacao/{pessoa}` (a pessoa só envia; só a equipe vê, pelo painel). Funções `anexar_ao_pedido` / `anexos_do_pedido` (fotos do pedido; o profissional espera até 30 s pelo envio), `salvar_foto` (foto ou avatar do perfil), `registrar_verificacao` (documento e selfie) e `enviar_foto` (foto no chat, já pronta no servidor).

No app: `app/lib/data/arquivos_servidor.dart` envia e baixa com a sessão; `app/lib/data/fotos_servidor.dart` cuida do perfil e da verificação. As fotos do pedido vão logo depois de criar o pedido (sem atrasar a busca) e o Novo chamado do profissional aparece já com elas; foto que falhar fica de fora. A foto ou o avatar escolhidos vão ao servidor e voltam ao entrar em outro aparelho. Documento e selfie são enviados antes do cadastro; se falharem, o cadastro não vai e a pessoa tenta de novo.

- **Conferido no banco** com cliente, profissional com o chamado e um estranho (transação desfeita): o cliente envia as fotos do pedido e o profissional vê; o estranho não vê nem lê a lista; perfil só da própria pessoa; documento e selfie só são enviados (a pessoa não vê depois). Esse teste achou e corrigiu uma permissão que faltava (`papel_no_pedido` para as regras do Storage).
- **Ver o documento e a selfie** (análise à mão): painel do Supabase → Storage → `verificacao` → pasta com o id da pessoa. Os caminhos também ficam em `profissionais.documento_frente`, `documento_verso` e `selfie`.
- **Provisório:** só fotos: arquivo (PDF) anexado ao pedido ainda não vai (o app não guarda o conteúdo dele). Sem moderação de verdade (RN-120: vírus, nudez), sem compressão extra das fotos e sem apagar fotos antigas do perfil.
- **Pendente:** fotos no chat (o servidor já aceita; falta o chat do profissional mostrar fotos e os dois lados mandarem e receberem); fotos de trabalhos do profissional (RN-67) no perfil público; a outra pessoa ver a foto do perfil (hoje as outras pessoas aparecem com iniciais); fotos do "Algo errado" (RN-45).
- **Não testado com duas pessoas de verdade** (falta o e-mail próprio, SMTP): testes com servidor e Storage falsos em `test/fotos_servidor_test.dart`.

### Fase 6 (05/12/2026): avaliações e histórico pelo servidor

`supabase/migrations/20261205000009_avaliacoes.sql` (aplicada): `avaliar` (pedido concluído; uma avaliação de cada lado por atendimento, RN-236; o cliente troca a dele por 7 dias, o profissional não, RN-41), `contestar_avaliacao` (o profissional, uma vez por avaliação, com motivo e relato, RN-48/RN-241), `minhas_avaliacoes` (recebidas, só as que contam, e enviadas; nome com a inicial do sobrenome, RN-74) e `meus_pedidos_concluidos` (Concluídos do cliente, com o valor confirmado e a avaliação dele). Escrever avaliação só pelas funções (o app não grava direto na tabela).

No app (`app/lib/data/avaliacoes_servidor.dart`): "Como foi com a [nome]?" do cliente e do profissional e "Contestar avaliação" mandam ao servidor (erro aparece no topo e nada muda); ao entrar ou abrir o app chegam as avaliações (Perfil → Avaliações do cliente e "Minhas avaliações" do profissional, que também atualiza ao abrir) e os Concluídos do cliente. A nota e os serviços feitos em "Profissional encontrado" já vinham do servidor.

- **Conferido no banco** com cliente e profissional simulados (transação desfeita): avaliar, editar (só o cliente), nota inválida, contestar uma vez (só o profissional), nomes curtos e histórico.
- **Provisório:** RN-249 só confere o código na porta: ainda não exige pagamento pelo app (fase de pagamentos), nem entrega aprovada à distância, nem barra contas ligadas (RN-218). A revisão da contestação é feita à mão pela equipe no SQL Editor: `update public.avaliacoes set conta_na_nota = false where id = 'ID';` (sai da nota e do perfil). Cartão do Concluído sem forma de pagamento (fase de pagamentos) e com número `#TT-` tirado do id.
- **Pendente:** histórico do profissional (Atividade → Concluídos e Ganhos) pelo servidor, junto com a fase de pagamentos; "Algo errado" pelo servidor; aviso da decisão da contestação (Fase 8); dica da IA nas notas baixas ("Clientes citaram…") e variação da nota com mais dados; lembrete para avaliar (Fase 8); plano fixo (uma avaliação por mês, RN-236).
- **Não testado com duas pessoas de verdade** (falta o e-mail próprio, SMTP): testes com servidor falso em `test/avaliacoes_servidor_test.dart`.

### Andamento no local pelo servidor (05/12/2026)

`supabase/migrations/20261205000008_andamento.sql` (aplicada): ao confirmar o valor no local, o servidor gera o código da porta (RN-39), que só o cliente recebe (em `conversa_do_pedido`; ninguém lê direto da tabela). `estou_a_caminho` (RN-76), `cheguei` (RN-80), `conferir_codigo` (certo começa o serviço; 3 erros bloqueiam, RN-167), `concluir_servico` (RN-31/RN-171) e `confirmar_conclusao` (cliente). Cada etapa só vale na ordem; fora dela: "Esta etapa do serviço já passou." A tabela de pedidos deixou de mostrar a posição exata a quem consulta direto (RN-28).

No app, os botões do profissional ("Estou a caminho", "Cheguei", "Concluir serviço") mandam os recados `a_caminho`, `cheguei`, `concluiu`; o código digitado é conferido no servidor (`codigoNoServidor`). O cliente recebe o código e cada etapa (`codigo_porta`, `a_caminho`, `cheguei`, `codigo_certo`, `concluiu`) e o "Sim, confirmar" vai ao profissional (`conclusao_confirmada`), que vê o valor confirmado. Os mesmos recados também passam no modo duas telas.

- **Conferido no banco** com cliente e profissional simulados (transação desfeita): código só para o cliente, endereço só depois do valor, código errado e certo, conclusão confirmada.
- **Provisório:** sem Realtime (consulta a cada 3 s); fechar e abrir o app no meio do serviço perde a etapa na tela (o servidor guarda).
- **Pendente:** à distância (RN-95) pelo servidor; cobrar de verdade ao confirmar (fase de pagamentos); prazos automáticos no servidor (RN-76 a RN-82: "ainda vai?", atraso, cliente ausente) e a confirmação sozinha em 2 h (RN-31; hoje só o relógio do app do cliente); "Algo errado" pelo servidor (avaliações: Fase 6); posição do profissional no mapa do cliente; "Cliente não apareceu" e "só a visita" pelo servidor.
- **Não testado com duas pessoas de verdade** (falta o e-mail próprio, SMTP): testes com servidor falso em `test/pedido_servidor_test.dart` (grupo "andamento no local") e `test/acompanhar_codigo_test.dart`.

### Fase 4 (05/12/2026): chat e valor pelo servidor

`supabase/migrations/20261205000005_conversa.sql` (aplicada): `enviar_mensagem` (link é recusado, RN-124; conta suspensa deixa só leitura, RN-132), `enviar_valor` (visita + serviço, até 3 valores, RN-26/RN-27; o anterior pendente é substituído), `pedir_outro_valor` (não no 3º valor, RN-300), `confirmar_valor` (o cliente confirma o valor do profissional ou o profissional aceita o valor pedido pelo cliente), `recusar_valor` (sem acordo, nada cobrado, RN-301) e `conversa_do_pedido` (mensagens do outro lado, os valores e, ao profissional, o endereço exato só com o valor confirmado, RN-28). O valor vale 30 min no chamado imediato e 24 h à distância (RN-229).

No app, o mesmo `PonteServidor` leva os recados do chat (`msg`, `valor`, `contraproposta`, `confirmado`, `aceitou_proposta`, `recusado`) para essas funções e consulta a conversa do pedido a cada 3 s. As telas do chat não mudaram; o card "Endereço liberado" do profissional usa o endereço que veio do servidor.

- **Provisório:** sem Realtime (consulta a cada 3 s); uma conversa por vez por aparelho (a do último pedido escolhido); fechar e abrir o app perde o chat na tela (as mensagens ficam no servidor, mas o app ainda não lê a conversa ao abrir). Erro do servidor no chat (ex.: só leitura) não aparece na tela ainda (recado `erro_chat`).
- **Pendente:** reservar o valor no cartão ao confirmar (RN-30, fase de pagamentos: hoje o pagamento aparece como garantido); validade do valor vencendo sozinha no servidor (hoje só é conferida ao confirmar); novo valor durante o serviço (RN-32/RN-240); fotos e arquivos no chat (Fase 5); lista de Mensagens lida do servidor.
- **Não testado com duas pessoas de verdade:** só com servidor falso (`test/pedido_servidor_test.dart`, grupo "chat").

### Fase 3b (05/12/2026): pedido ao mesmo tempo e aceite único

`supabase/migrations/20261205000004_pedido.sql` (aplicada): `criar_pedido` (endereço do topo, RN-17; o endereço exato fica à parte, RN-28), `acompanhar_pedido`, `escolher_profissional`, `ver_outro`, `cancelar_pedido` (cliente) e `meus_chamados`, `aceitar_chamado` (só o 1º vale, RN-20), `recusar_chamado`, `desistir_chamado`, `meu_aceite` (profissional). O pedido vai ao mesmo tempo a todos os ativos da profissão no raio (RN-18); o raio cresce sozinho: 1 km até 30 s, 2 km até 60 s, 3 km depois (RN-19). Quem aceitou espera a escolha por 3 minutos (RN-21); depois, o pedido volta a buscar. Ocupado (esperando ou atendendo) não recebe outros. `perto_de_mim` passou a contar no raio de 3 km e sem os ocupados.

No app, `PonteServidor` (`app/lib/data/pedido_servidor.dart`) faz o papel da outra janela do modo duas telas: as telas mandam e ouvem os mesmos recados, que viram chamadas ao banco. Sem `?tela=`, o app usa o servidor. "Profissional encontrado" mostra quem aceitou de verdade (nota "Novo" sem avaliações; chegada pela distância); "Ver outro" volta a buscar no mesmo pedido. O Novo chamado do profissional não mostra estimativa (ainda sem servidor) nem endereço.

- **Provisório:** sem Realtime: o cliente consulta o pedido a cada 3 s e o profissional online consulta os chamados a cada 4 s (essas consultas também distribuem e expiram). Um chamado vale 45 s para aceitar. Com o app do cliente fechado, a busca continua quando um profissional abre o app (até 1 dia).
- **Correção (teste do Gustavo, 05/12/2026):** abrir o app de novo com a mesma conta deixava o profissional offline no servidor enquanto a outra tela seguia "online", e os pedidos não chegavam. `20261205000007_online_pela_consulta.sql` (aplicada): cada consulta de chamados (só feita com o app online) mantém o online no servidor. Conferido no banco com dois clientes simulados (transação desfeita): o pedido chega, o aceite vale e o cliente vê quem aceitou.
- **Para testar:** duas contas (dois e-mails) em dois aparelhos ou navegadores diferentes (abas do mesmo navegador dividem o login). O pedido nunca vai para a própria pessoa. A contagem "atende sua região" da Home ainda inclui a própria pessoa, se ela também for profissional.
- **Provisório:** "Outro profissional aceitou antes" aparece como "escolheu outro profissional" no painel do profissional. Recusar no Novo chamado não avisa o servidor (o chamado só vence).
- **Pendente:** aviso quando alguém aceitar com a busca em segundo plano (Fase 8, notificações; hoje aparece ao abrir a busca de novo); anexos do pedido: só fotos desde a Fase 5 (PDF ainda não); estimativa de preço da plataforma no servidor; "Pedir de novo" ao mesmo profissional (RN-177) pelo servidor; preferência por mulheres (RN-90) e limite de trocas (RN-239) conferidos no servidor.
- **Não testado com duas pessoas de verdade:** só com servidor falso nos testes (`test/pedido_servidor_test.dart`, `test/pedido_servidor_telas_test.dart`). Para testar: duas contas, uma de profissional aprovada e online, a outra chamando perto.

### Fase 2 (05/12/2026): cadastro do profissional no servidor

Funções em `supabase/migrations/20261205000002_profissional.sql` (aplicadas pelo SQL Editor): `salvar_cadastro_profissional` (Pix e profissões, vai para análise), `meu_cadastro_profissional` (lido ao entrar e ao abrir o app) e `ficar_online` (só com cadastro aprovado, RN-06/RN-10). "Seus dados" (P02) grava nome e CPF na conta; sem conta logada, entra pelo código do e-mail.

- **MODO DE TESTE ligado (05/12/2026, pedido do Gustavo): aprovar sozinho.** `20261205000006_aprovar_sozinho.sql`: todo cadastro que vai para análise é aprovado na hora pelo servidor (o app abre direto "Cadastro aprovado!"). **Desligar antes de publicar** (RN-06), no SQL Editor: `update private.ajustes set ligado = false where nome = 'aprovar_sozinho';`. Substituir por um painel de análise com as fotos (Fase 5).
- **Aprovar à mão (com o modo de teste desligado):** no SQL Editor, `update public.profissionais set verificacao = 'aprovada' where pessoa_id = (select id from public.pessoas where email = 'EMAIL');`. O app vê a aprovação ao abrir de novo. Reprovar: `recusada_corrigivel` ou `recusada_definitiva`.
- **Provisório:** sem SMS, o celular do P02 fica guardado sem código; sem conta, o P02 mostra um campo de e-mail.
- **Pendente:** painel de análise com as fotos (desde a Fase 5 o documento e a selfie vão para o Storage); conferir o registro do conselho no servidor (RN-157); trocar profissões, Pix e "Sobre" no Perfil depois do cadastro (só no aparelho); posição e raio para receber chamados (Fase 3); nota, serviços feitos e avaliações do profissional vêm do servidor desde a Fase 6; aviso quando o cadastro for aprovado (Fase 8).

### Regras v65 (05/12/2026): sem ativos e "Avisar quando chegar"

- **Provisório:** sem profissionais no servidor, o app de verdade sempre mostra "O Tatu ainda não chegou aqui" (RN-313) e "Ainda sem [profissão] na sua região" (RN-314). As contagens da região (`regiao.totalAtivos`, `atendemRegiao`, `atendem`) só existem nos exemplos até a Fase 2/3.
- **RN-315, provisório:** o aviso fica só no aparelho (`data/avisos_chegada.dart`, `shared_preferences`) e guarda o bairro, não a cidade (o endereço ainda não tem cidade). **Pendente:** guardar na conta (servidor), a notificação quando o primeiro profissional começar a atender ali (Fase 8) e o total por cidade e profissão.

Fases seguintes: 1 login e conta · 2 profissional · 3 pedido ao vivo (Realtime, PostGIS, aceite único) · 4 chat e valor · 5 arquivos (Storage) · 6 Atividade, histórico e avaliações · 7 pagamento · 8 notificações.

## Como usar o modo de duas telas

Dentro de `app/`:

```powershell
flutter build web --release --no-web-resources-cdn
```

```powershell
py -m http.server 8090 --bind 127.0.0.1 -d build/web
```

Abrir **no mesmo navegador**, em duas janelas lado a lado:

- Cliente: http://localhost:8090/?tela=cliente
- Profissional: http://localhost:8090/?tela=profissional

1. Profissional: **Ficar online**.
2. Cliente: escolher o serviço e **Chamar**.
3. Profissional: **Aceitar chamado** (30 segundos). Ele fica em "Aguardando a [cliente]" (RN-302).
4. Cliente: **Aceitar** o profissional; o chat do profissional abre sozinho (RN-304). "Ver outro" ou o fim dos 3 minutos devolvem o profissional ao online com o aviso "escolheu outro" (RN-305); "Desistir" no profissional faz o cliente voltar a procurar.
5. Profissional: **Enviar valor**. Cliente: confirmar ou pedir outro.

Para recomeçar, recarregar as duas janelas. Sem `?tela=`, o app abre vazio (Fase 0).

## O que é de teste (provisório)

O chamado só chega se o profissional estiver online **naquela profissão e modo** (no local ou à distância). Na janela do profissional, ele atende Encanador (no local) e Designer (à distância); para outro serviço, o cliente continua procurando até "Ninguém ativo".

| O que | Onde | No app de verdade |
| --- | --- | --- |
| As janelas conversam pelo navegador (`BroadcastChannel`), sem servidor. Só no mesmo computador e navegador | `app/lib/data/duas_telas/` | Servidor |
| O chamado é repetido a cada 2 s até alguém aceitar | `procurando_page.dart` | Servidor envia a todos (RN-18) |
| O cliente entra sem cadastro | `main.dart` | RN-271 a RN-274 |
| Nome, foto e nota do profissional que o cliente vê são de exemplo (ex.: Luiza), não os da outra janela | fila de `encontrados.dart` | Dados do profissional que aceitou |
| Bairro, distância, nota do cliente e faixa de preço do chamado são de exemplo | `chamadoExemplo` | Calculados pelo servidor |
| O pagamento é simulado: confirmou, está garantido | `main.dart` | Empresa de pagamento (RN-222) |
| Sem a outra janela (demonstração), o cliente "escolhe" o profissional sozinho 6 s depois do aceite | `EsperaCliente.escolheEm` em `data/espera_cliente.dart` | Resposta do cliente pelo servidor |
| Nada é salvo: recarregou, sumiu | | Banco de dados |
| Login por e-mail de verdade desde a Fase 1; nos testes fica desligado | `app/lib/data/login.dart` | Celular (RN-274) |

## Contatos de confiança e SMS (08/12/2026, RN-329, RN-330)

`supabase/migrations/20261208000007_contatos_confianca.sql`. O SMS da RN-330 **não sai de verdade**: `private.enviar_sms` só põe o texto na tabela `sms_saida` como 'simulado'. Quando houver um serviço de SMS, uma Edge Function lê a fila, envia e, quando a resposta for SAIR, chama `contato_respondeu_sair` com a chave de serviço.

- Ver o SMS que "saiu": `select celular, texto, criado_em from public.sms_saida order by criado_em desc;`
- Simular a resposta SAIR (SQL Editor): `select public.contato_respondeu_sair('11988881234');` — o contato some da lista (ao abrir o app de novo), a pessoa recebe "[Nome] saiu dos seus contatos de confiança" no canal do Tatu e o número não pode ser adicionado por ela por 30 dias.
- Liberar antes dos 30 dias: `delete from public.contatos_bloqueados where pessoa_id = (select id from public.pessoas where email = 'EMAIL');`

## O que vamos mudar depois

- Trocar a ponte entre janelas pelo servidor, usando o Supabase (tabelas em `supabase/migrations`).
- Ligar as telas ao banco, uma parte por vez.
- Login por celular no lugar do e-mail.
- Servidor decidido em 05/12/2026: Supabase (`backend/` removido).

## O que ficou para depois

- **Até 3 negociações ao mesmo tempo** (pedido do Gustavo em 06/12/2026, RN-325): negociando não bloquearia; com 3 abertas, ele não recebe chamados novos e sai do "perto de você". Precisa que o app do profissional acompanhe várias conversas ao mesmo tempo (hoje `PonteServidor` segue um pedido só e `atendimentoProfissional` guarda um chamado). Por enquanto: uma negociação por vez, encerrada sozinha depois de 30 min parada.
- **Fluxo depois do valor confirmado** nas duas janelas: a caminho, código na porta, conclusão, cobrança e avaliação.
- Recusar chamado, cancelar, "Ver outro profissional", fotos e anexos entre as janelas.
- Chamado à distância e "Pedir de novo" no modo de duas telas.
- Dois aparelhos diferentes (celular e computador).
- RN-308: notificação ao cliente quando o tempo para escolher acaba (por enquanto só a faixa laranja no Início e a tela, com o app aberto).
- RN-306/RN-307: se o profissional desistir com a tela "Encontramos…" do cliente fechada, a faixa preta continua até o fim do prazo (a janela do cliente só ouve o "desistiu" com essa tela aberta).
- RN-304: notificação quando o cliente escolhe com o app fechado (só funciona com o app aberto por enquanto). A vibração só acontece no celular.
- "Pedir de novo" (RN-178) continua indo direto ao chat, sem a espera da RN-302: o cliente já escolheu aquela pessoa. Confirmar com o Gustavo.
- Envio do código por e-mail: o Supabase exige um servidor de e-mail próprio (SMTP) para mandar o código.
- No banco: plano fixo, arquivos e fotos, denúncias, contatos de confiança, notificações, gorjeta, catálogo, linha do tempo, navegação sem conta, código na porta.
- Funções de servidor: distribuir chamados, enviar e confirmar valor, pagamentos e "Algo errado".

## Som de mensagem

Mensagem nova com a pessoa no app, mas fora daquela conversa: toca `assets/sons/mensagem.wav` (madeira) e, no cliente, conta como não lida (RN-155). Dentro da conversa, não toca. Com o app fechado, o aviso será notificação do celular (depois).

## Problemas conhecidos

- Resolvido em 05/12/2026: com o chat do profissional fechado, as mensagens e a negociação do cliente ficam guardadas na conversa (aba Mensagens, com não lidas) e aparecem ao reabrir. Na janela do profissional, a lista de Mensagens começa vazia (sem conversas de exemplo), como no cliente.
- No chat do profissional, ao aceitar a contraproposta, o total muda mas a linha "Visita · Serviço" continua com os valores antigos (já era assim na demonstração).
- RN-150 pede caixa de aceite; RN-274 pede só o aviso "Ao continuar, você aceita". Falta decidir.

## Testes automatizados

- `app/test/duas_telas_test.dart`: recados entre as janelas, chamado, aceite e valores.
- `app/test/escolha_cliente_test.dart`: X só fecha, faixa preta reabre no mesmo tempo, tempo acaba com a tela fechada (faixa laranja), "Buscar de novo" conta troca, sem trocas só "Cancelar pedido" (RN-306 a RN-309).
- `app/test/espera_cliente_test.dart`: espera do profissional (RN-302 a RN-305): painel, faixa nas outras abas, escolheu, escolheu outro, tempo acabou, desistir.
- `app/test/login_test.dart`: login desligado por padrão, código certo e errado.
- Banco: conferido à mão em 04/12/2026 (acesso entre usuários fictícios, desfeito no fim). **Ainda não é um teste automatizado.**
- O fluxo completo nas duas janelas foi conferido à mão no navegador.

Rodar tudo, dentro de `app/`:

```powershell
flutter test
```
