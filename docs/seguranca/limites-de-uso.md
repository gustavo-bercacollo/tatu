# Tatu · Limites de uso (contra abuso e excesso)

Versão 1.0 · 10/12/2026 · regras v80 (RN-344 a RN-353) · base: código do repositório

**Problema:** sem limite, uma pessoa (de propósito ou por um erro do app) pode repetir uma ação sem parar. O servidor fica lento para todo mundo e o Tatu paga a mais (Supabase, Google, SMS, e-mail).

**Princípios**

1. **O limite vale no servidor.** O app só ajuda: avisa antes e evita toque repetido. Quem chama o servidor direto, sem o app, bate no mesmo limite.
2. **Todo número é exemplo e fica na configuração do servidor** (RN-247): muda sem versão nova do app.
3. **Segurança nunca é limitada.** Botão de segurança, alerta silencioso, compartilhar atendimento e ligar 190/192/193/180 não entram em nenhum limite.
4. **O limite não pune sozinho.** Quem passa do limite espera e tenta de novo. Uso fora do normal vai para o time olhar (RN-198); nada de suspensão automática por isso.
5. **Mensagem clara.** Quem passa do limite vê o que aconteceu e quando pode tentar de novo. Nunca um erro genérico.

---

## 1. O que o Supabase já limita (sem fazermos nada)

| O quê | Limite pronto | Observação |
|---|---|---|
| Pedir código (e-mail) | 60 s entre um envio e outro para a mesma pessoa | O app já mostra "Reenviar em 0:42" |
| Entrar e pedir código, por IP | 30 a cada 5 min | Vários clientes da mesma operadora podem dividir um IP; não baixar |
| Conferir código, por IP | 30 a cada 5 min | **Não bloqueia a conta** depois de 5 erros (ver P-50) |
| Renovar sessão, por IP | 150 a cada 5 min | |
| E-mails de autenticação | Com SMTP próprio, o teto por hora é o que configurarmos | Hoje: Gmail, cerca de 500 por dia no total |
| Tamanho de arquivo | Por pasta (bucket), já configurado: perfil 5 MB; pedidos, chat e verificação 10 MB | No plano grátis, nenhum arquivo passa de 50 MB |
| Tipo de arquivo | Por pasta, já configurado | |
| Edge Functions | **Nenhum limite** para quem chama de fora | Cada chamada é cobrada, mesmo recusada |
| Funções do banco (RPC) | **Nenhum limite** | Precisamos criar |
| Storage (quantos arquivos) | **Nenhum limite** | Precisamos criar |

**Já limitado no nosso código (servidor):** 5 anexos por pedido, 3 rodadas de valor, 3 trocas, 3 erros do código da porta, 5 contatos, 20 endereços, 500 caracteres da descrição, 4.000 da mensagem, 1.000 da avaliação, mensagem sem link.

**Só no app hoje (precisa ir para o servidor):** códigos por e-mail (RN-248), 5 pedidos por hora (RN-248), 3 erros de CPF (RN-274), cartões recusados (RN-248).

---

## 2. Tudo que chega ao servidor e o limite de cada um

"Já" = já existe. "Novo" = criar. Janela = tempo em que se conta.

### 2.1 Entrar

| Ação | Limite | Onde vale | Quem passa vê |
|---|---|---|---|
| Pedir código | 3 a cada 15 min e 10 por dia, por e-mail (Novo no servidor). Por aparelho: app (já). 60 s entre envios (Supabase, já) | Gancho de envio de e-mail (D-L1) | Tela L1 |
| Trocar o e-mail (#368) | 3 trocas a cada 30 dias, por conta (`limite_trocas_email`). Os códigos também contam no limite acima | Gancho de envio de e-mail | "Você já trocou de e-mail 3 vezes. Tente de novo em [dia]." |
| Conferir código | 5 erros: 15 min sem tentar (RN-02). App conta por e-mail (Novo); servidor: 30 por IP a cada 5 min (Supabase, já) | App + Supabase | Tela L2 |
| Renovar sessão | 150 por IP a cada 5 min (Supabase, já). App renova no máximo 1 vez por erro (já) | Supabase | (nada) |

### 2.2 Cliente: pedido

| Ação (função) | Limite | Quem passa vê |
|---|---|---|
| Fazer pedido (`criar_pedido`) | 5 por hora por conta (RN-248, Novo no servidor) | Folha "Muitos pedidos seguidos" (já existe) |
| Pedidos abertos ao mesmo tempo | Até 3 (buscando, esperando escolha, pausado ou em atendimento) (Novo) | Tela L3 |
| Toque duplo em "Chamar" | Mesma chave = mesmo pedido, nunca dois (Novo) | Tela L9 (botão ocupado) |
| Anexar (`anexar_ao_pedido`) | 5 por pedido (já) + 5 arquivos na pasta do pedido no Storage (Novo) | "Até 5 anexos por pedido." (já existe) |
| Buscar de novo, Ver outro | 3 trocas (já, RN-239) | (já existe) |
| Acompanhar (`acompanhar_pedido`, a cada 3 s) | A busca por profissionais roda no máximo 1 vez a cada 5 s por pedido, mesmo que o app consulte mais (Novo) | (nada) |
| Cancelar, escolher, confirmar | Uma vez por pedido (já) | (já existe) |

### 2.3 Profissional

| Ação | Limite | Quem passa vê |
|---|---|---|
| Ficar online/offline (`ficar_online`) | 30 trocas por hora (Novo). Posição: no máximo 1 por minuto (app manda a cada 5 min, já) | "Você ligou e desligou muitas vezes. Tente de novo às [hora]." |
| Aceitar, recusar, desistir do chamado | Uma vez por chamado (já) | (já existe) |
| Salvar cadastro (`salvar_cadastro_profissional`) | 20 por hora (Novo) | "Muitas alterações seguidas. Tente de novo às [hora]." |
| Enviar documento e selfie (`registrar_verificacao`) | 5 envios por dia (Novo) | "Você já enviou 5 vezes hoje. Tente amanhã." |
| Código da porta (`conferir_codigo`) | 3 erros (já) | (já existe) |

### 2.4 Chat e valor

| Ação | Limite | Quem passa vê |
|---|---|---|
| Mensagem (`enviar_mensagem`) | 20 por minuto por conversa e 500 por dia por pessoa (Novo). 4.000 caracteres, sem link (já) | Tela L4; no dia: "Muitas mensagens hoje · Você pode mandar mais amanhã." |
| Foto no chat (`enviar_foto`) | 10 a cada 10 min por conversa e 100 por pedido (Novo) | "Muitos arquivos seguidos. Tente de novo às [hora]." / "Este chat chegou ao limite de 100 arquivos." |
| Valor (`enviar_valor`, `pedir_outro_valor`) | 3 rodadas (já) | (já existe) |
| Aviso (push) de mensagem | No máximo 1 aviso a cada 10 s por conversa; as seguintes entram no mesmo aviso ("Luiza mandou 3 mensagens") (Novo) | (nada) |

### 2.5 Endereço e Google Maps

O app chama o Google direto (busca de endereço, detalhes e endereço pelo pino). Cada chamada custa.

| Ação | Limite | Quem passa vê |
|---|---|---|
| Busca enquanto digita | Espera 400 ms (já), mínimo 3 letras (já), sessão do Google (já). Novo: 20 buscas por minuto e 200 por dia por aparelho | Tela L6; no dia: "Muitas buscas hoje · Ajuste o pino no mapa." |
| Endereço pelo pino | Só quando o mapa para (600 ms) e no máximo 1 por segundo (Novo) | (nada) |
| Chave do Google | Presa ao app (Android: pacote + SHA-1; iOS: bundle; site: domínio) e só às APIs usadas (Novo) | (nada) |
| Teto no Google Cloud | Cota por dia por API, cota por usuário por minuto e alerta de orçamento (Novo) | Se o teto do dia acabar: "Não deu para buscar. Ajuste o pino no mapa." |
| Salvar endereço (`salvar_endereco`) | 20 endereços (já) + 30 gravações por hora (Novo) | "Muitos endereços salvos seguidos. Tente de novo às [hora]." |

### 2.6 Contatos de confiança e SMS

| Ação | Limite | Quem passa vê |
|---|---|---|
| Adicionar contato (`adicionar_contato`) | 5 contatos (já) + 10 adições por dia (Novo) | Tela L5 |
| SMS para o contato | O mesmo número recebe no máximo 1 SMS de aviso da mesma pessoa a cada 30 dias (tirar e pôr de novo não manda outro) e no máximo 3 SMS do Tatu por dia, somando todo mundo (Novo) | (nada; o contato é salvo) |
| Teto de SMS do Tatu | Alerta ao time quando passar de 500 por dia (Novo) | (nada) |
| Alerta silencioso e compartilhar | **Sem limite** | — |

### 2.7 Conta, perfil e avisos

| Ação | Limite | Quem passa vê |
|---|---|---|
| CPF e data (`salvar_meus_dados`) | 3 erros: 15 min (RN-274, Novo no servidor). Consultas de CPF (pagas): 5 por dia por conta (Novo) | Erros: "Muitas tentativas. Tente em 15 minutos." (já existe). Consultas: "Muitas consultas de CPF hoje. Tente amanhã." |
| Foto do perfil (`salvar_foto`) | 10 trocas por dia (Novo) | "Você trocou a foto muitas vezes hoje. Tente amanhã." |
| Aparelhos para aviso (`registrar_aparelho_push`) | Até 10 por pessoa; o mais antigo sai (Novo) | (nada) |
| Escolhas de notificação | 2.000 caracteres (já) | — |
| Avaliar, contestar | 1 por pedido (já); comentário 1.000 (já) | (já existe) |

### 2.8 Quando forem para o servidor (hoje só no app)

| Ação | Limite |
|---|---|
| Sugestão (RN-173) | 5 por dia; 500 caracteres (já); 1 print de até 5 MB |
| Denúncia (RN-133, RN-134) | 1 por item (RN-241) e 10 por dia por pessoa |
| Chat do suporte | Igual ao chat (20 por minuto) |
| Pagamento | Cartões recusados (RN-248) e chave única por pagamento (nunca cobrar duas vezes) |

### 2.9 Sem conta (funções abertas)

| Ação | Limite |
|---|---|
| `perto_de_mim`, `a_distancia_agora` | 60 por minuto por aparelho e 600 por minuto por IP (Novo). Mesma região repete a resposta por 30 s (Novo) |
| Edge Function `enviar-avisos` | Hoje qualquer um pode chamar. Passa a exigir um segredo que só o banco conhece; sem ele, recusa na hora (Novo) |

### 2.10 Limite geral (rede de proteção)

| O quê | Limite |
|---|---|
| Qualquer chamada, por conta | 300 por minuto (o uso normal fica perto de 70). Passou: 1 min de espera |
| Uso fora do normal | A mesma conta bater 5 limites em 1 hora: aviso ao time. Nada é suspenso sozinho |
| Gasto | Supabase com limite de gasto ligado; Google Cloud com alerta de orçamento |

---

## 3. Arquivos (tamanho e quantidade)

| Pasta | Por arquivo | Tipos | Quantos |
|---|---|---|---|
| `pedidos` | 10 MB (já) | JPG, PNG, WEBP, HEIC, PDF (já) | 5 por pedido + 10 do retorno |
| `chat` | 25 MB (hoje 10 MB: mudar) | Imagens, PDF e vídeo curto até 30 s (hoje só imagens: incluir `application/pdf`, `video/mp4`, `video/quicktime`) | 100 por pedido |
| `perfil` | 5 MB (já) | JPG, PNG, WEBP (já) | 2 por pessoa (a atual e a nova) |
| `verificacao` | 10 MB (já) | JPG, PNG (já) | 6 por pessoa |
| Todas | — | — | 60 arquivos e 300 MB por pessoa por dia ("Você enviou muitos arquivos hoje. Tente amanhã.") |

- Arquivo enviado e não usado em 24 horas (não virou anexo, mensagem nem foto do perfil) é apagado sozinho.
- O app confere tamanho e tipo antes de enviar (já) e o servidor confere de novo (já, por pasta).
- Entrega à distância de 100 MB (RN-119) precisa do plano Pro: no grátis o teto é 50 MB.

---

## 4. Toque repetido e o app (não depender do servidor para tudo)

1. **Botão ocupado:** todo botão que chama o servidor fica apagado com um carregando até a resposta (tela L9). Um segundo toque é ignorado.
2. **Chave única:** fazer pedido, mandar mensagem, mandar foto, mandar valor, adicionar contato e pagar levam uma chave gerada no toque. Se a mesma chave chegar duas vezes (toque duplo, internet que voltou), o servidor devolve o mesmo resultado e não cria outro.
3. **Tentar de novo com calma:** falhou a internet, o app tenta sozinho no máximo 2 vezes (1 s e 3 s). Depois, "Não enviada · Tentar de novo" (já existe no chat).
4. **Esperar o que o servidor mandou:** ao passar do limite, o servidor diz até quando. O app não tenta antes disso e nunca repete em laço.
5. **Consultas em segundo plano:** as consultas a cada poucos segundos param com o app fechado ou em segundo plano e voltam ao abrir.
6. **Servidor sobrecarregado:** 3 falhas seguidas do servidor mostram a faixa "O Tatu está com muito movimento · Tentando de novo sozinho…" (tela L8). O app espera 2, 4, 8, 16 e depois 30 s entre tentativas. Some sozinha quando volta.

---

## 5. Mensagens e telas

| Tela | Quando | Texto |
|---|---|---|
| L1 | Pediu código demais | Cartão laranja no lugar da linha de reenviar: "Muitos códigos pedidos · Peça outro às 14:35. O último código que enviamos ainda vale." |
| L2 | 5 códigos errados | Caixas apagadas e cartão vermelho: "Muitas tentativas erradas · Por segurança, tente de novo às 14:50. Pedir outro código não libera antes." |
| L3 | 3 pedidos abertos | Folha: "Você já tem 3 pedidos abertos · Termine ou cancele um deles para fazer outro pedido." Botões "Ver pedidos" (abre Atividade) e "Entendi" |
| L4 | Mensagens demais | Cartão laranja acima da barra: "Muitas mensagens seguidas · Espere alguns segundos para mandar a próxima." Enviar fica apagado até liberar |
| L5 | Contatos demais no dia | Folha: "Muitos contatos adicionados hoje · Por segurança, dá para adicionar outro amanhã." "Entendi" |
| L6 | Buscas de endereço demais | Cartão laranja na lista: "Muitas buscas seguidas · Espere um minuto e continue digitando." O pino no mapa continua funcionando |
| L7 | Limite geral (300 chamadas por minuto) | Barra embaixo: "Muitas ações seguidas. Tente em 1 minuto." Só aparece se o app entrar em laço por um erro ou se alguém usar um robô. Os outros limites usam a mesma barra, com o texto próprio (2.3, 2.4, 2.5, 2.7) |
| L8 | Servidor sobrecarregado | Faixa no topo: "O Tatu está com muito movimento · Tentando de novo sozinho…" |
| L9 | Esperando a resposta | Botão apagado com carregando |

Códigos de erro do servidor (para `mensagensDoServidor`), um por aviso da tabela da seção 6: `muitas_acoes`, `muitos_pedidos`, `pedidos_abertos`, `muitas_mensagens`, `mensagens_do_dia`, `muitos_arquivos`, `arquivos_do_chat`, `arquivos_do_dia`, `muitos_contatos`, `muitos_enderecos`, `muitas_trocas_online`, `muitas_alteracoes_cadastro`, `muitos_envios_verificacao`, `muitas_fotos_perfil`, `muitas_tentativas_cpf`, `consultas_cpf`. Todos vêm com `libera_em` (data e hora) no detalhe.

## 6. Quando cada aviso aparece

Números de exemplo, configuráveis (RN-247). Como contar: "últimos N minutos" é uma janela que anda com o relógio; o aviso libera quando a ação mais antiga da conta sai da janela, e o servidor manda essa hora ("Tente de novo às [hora]"). "No dia" vai de 00:00 a 23:59, horário de Brasília; libera à meia-noite. Ação recusada pelo limite não conta.

| Aviso (o que a pessoa vê) | Aparece na | O que conta | Janela | Libera | Regra |
| --- | --- | --- | --- | --- | --- |
| "Muitos códigos pedidos" | 4ª vez | Códigos pedidos para o mesmo e-mail ou número, ou no mesmo aparelho | Últimos 15 minutos | 15 min depois do 1º dos 3 | RN-345 |
| "Muitos códigos pedidos" | 11ª vez | Os mesmos | No dia | Meia-noite | RN-345 |
| "Você já trocou de e-mail 3 vezes" | 4ª troca | Trocas de e-mail concluídas da mesma conta | Últimos 30 dias | 30 dias depois da 1ª das 3 | RN-345, RN-373 |
| "Muitas tentativas erradas" | 5º erro | Códigos errados seguidos do mesmo e-mail ou número | Até acertar | 15 min depois do 5º erro | RN-02, RN-345 |
| "Muitos pedidos seguidos" | 6º pedido | Pedidos novos da conta | Últimos 60 minutos | 60 min depois do 1º dos 5 | RN-248, RN-346 |
| "Você já tem 3 pedidos abertos" | 4º pedido | Pedidos abertos agora (buscando, esperando a escolha, pausado ou em atendimento) | Agora | Quando um termina ou é cancelado | RN-346 |
| "Muitas mensagens seguidas" | 21ª mensagem | Mensagens da pessoa na mesma conversa | Últimos 60 segundos | Em até 1 min | RN-347 |
| "Muitas mensagens hoje" | 501ª mensagem | Mensagens da pessoa em todas as conversas | No dia | Meia-noite | RN-347 |
| "Muitos arquivos seguidos" | 11º arquivo | Fotos e arquivos da pessoa na mesma conversa | Últimos 10 minutos | 10 min depois do 1º dos 10 | RN-347 |
| "Este chat chegou ao limite de 100 arquivos" | 101º arquivo | Arquivos do chat do pedido (dos dois) | O pedido todo | Não libera | RN-347 |
| "Muitas buscas seguidas" | 21ª busca | Buscas de endereço no Google, no mesmo aparelho | Últimos 60 segundos | Em até 1 min | RN-348 |
| "Muitas buscas hoje" | 201ª busca | As mesmas | No dia | Meia-noite | RN-348 |
| "Muitos endereços salvos seguidos" | 31ª vez | Endereços salvos ou mudados pela conta | Últimos 60 minutos | 60 min depois do 1º dos 30 | RN-350 |
| "Muitos contatos adicionados hoje" | 11º contato | Contatos adicionados pela pessoa (mesmo se removidos depois) | No dia | Meia-noite | RN-349 |
| "Você ligou e desligou muitas vezes" | 31ª troca | Trocas entre online e offline | Últimos 60 minutos | 60 min depois da 1ª das 30 | RN-350 |
| "Muitas alterações seguidas" | 21ª vez | Cadastro de profissional salvo | Últimos 60 minutos | 60 min depois do 1º dos 20 | RN-350 |
| "Você já enviou 5 vezes hoje" | 6º envio | Envios de documento e selfie | No dia | Meia-noite | RN-350 |
| "Você trocou a foto muitas vezes hoje" | 11ª troca | Fotos do perfil enviadas | No dia | Meia-noite | RN-350 |
| "Muitas tentativas. Tente em 15 minutos." | Depois do 3º erro | CPF ou data errados | Últimos 15 minutos | 15 min depois do 3º erro | RN-274, RN-350 |
| "Muitas consultas de CPF hoje" | 6ª consulta | Consultas de CPF da conta | No dia | Meia-noite | RN-350 |
| "Você enviou muitos arquivos hoje" | 61º arquivo ou passar de 300 MB | Todos os arquivos que a pessoa enviou | No dia | Meia-noite | RN-351 |
| "Muitas ações seguidas" | 301ª chamada | Todas as chamadas da conta ao servidor (sem conta: 61ª do aparelho ou 601ª do IP) | Últimos 60 segundos | Em até 1 min | RN-352, RN-353 |
| "O Tatu está com muito movimento" | 3ª falha seguida | Respostas do servidor com erro ou sem resposta em 15 s | Seguidas | Na 1ª resposta boa | RN-352 |

**Limites sem aviso** (a pessoa não vê nada): SMS para o mesmo número (1 da mesma pessoa a cada 30 dias; 3 do Tatu por dia); avisos de mensagem (1 a cada 10 segundos por conversa, os outros juntos); busca pelo pino (1 por segundo, depois que o mapa para); busca de profissionais do pedido (1 a cada 5 segundos); aparelhos para aviso (o 11º tira o mais antigo); quantidade de arquivos por pasta já avisada pelas telas que existem ("Até 5 anexos por pedido.").

---

## 7. Como aplicar no servidor (para quem implementa)

1. **Contador único:** tabela `private.limites_uso` (ação, chave, início da janela, contagem) e a função `private.limitar(acao, chave, maximo, janela)`. Passou: `raise` com o código da ação, o `libera_em` no detalhe e `sqlstate 'PT429'` (o PostgREST devolve HTTP 429).
2. **Números na configuração** (`private.config`, RN-247), um por limite.
3. **Cada função de escrita chama `private.limitar`** antes de gravar.
4. **Limite geral por conta e sem conta:** função de pré-requisição do PostgREST (`pgrst.db_pre_request`). Por IP: primeiro valor de `x-forwarded-for`. Atenção: chamada de leitura (função `stable`) roda só para leitura e não grava contagem. As funções abertas (`perto_de_mim`, `a_distancia_agora`) passam a `volatile`, ou a contagem delas fica numa função à parte.
5. **Storage:** as regras de envio (`storage.objects`) contam os arquivos da pasta e do dia da pessoa, com uma função `security definer`.
6. **Arquivos soltos:** tarefa do `pg_cron` de hora em hora apaga o que não foi usado em 24 h.
7. **Chave única:** coluna `chave uuid` com `unique (autor, chave)` em pedidos, mensagens, propostas e contatos; o parâmetro `p_chave` nas funções.
8. **Avisos de mensagem agrupados:** antes de chamar o `pg_net`, ver se já saiu aviso da mesma conversa nos últimos 10 s; se saiu, só junta.
9. **`enviar-avisos`:** exige o cabeçalho com o segredo (guardado no Vault, enviado só pelo banco). A chave de serviço nunca vai para o app.
10. **Código por e-mail:** gancho de envio de e-mail (Send Email Hook) conta os envios por e-mail e recusa acima do limite (D-L1).
11. **Registro:** tabela de ocorrências (quem bateu em qual limite, quando), guardada por 90 dias, para o alerta ao time.

---

## 8. Testes

**Servidor (SQL, `supabase test db`), para cada limite:**
- até o limite passa; um a mais é recusado com o código certo e o `libera_em`;
- depois da janela, passa de novo;
- o limite de uma pessoa não afeta outra;
- a mesma chave duas vezes cria uma coisa só;
- Storage: o 6º arquivo na pasta do pedido é recusado; o 61º arquivo do dia também;
- SMS: tirar e pôr o mesmo contato não cria outro SMS; o 4º SMS do dia para o mesmo número não sai;
- `enviar-avisos` sem segredo é recusada;
- segurança (alerta silencioso, compartilhar) nunca é recusada por limite.

**App (`flutter test`):**
- cada tela L1 a L9 aparece com o código de erro certo e mostra a hora do `libera_em`;
- toque duplo em "Chamar", "Enviar" e "Adicionar" faz uma chamada só;
- com 429, o app não tenta antes do `libera_em`;
- 3 falhas seguidas mostram a faixa L8, que some quando o servidor volta;
- consultas param em segundo plano.

**Carga (antes de lançar, num projeto de teste):** 500 aparelhos simulados consultando como o app faz por 10 minutos; o tempo de resposta não pode passar de 1 s.

---

## 9. Decisões tomadas (10/12/2026)

- **D-L1 · E-mail do código:** trocar agora. O envio passa a ser nosso (gancho de envio do Supabase + serviço de e-mail, ex.: Resend ou Brevo), para o servidor contar os códigos por e-mail. Sai o Gmail.
- **D-L2 · Pedidos abertos ao mesmo tempo:** até 3.
- **D-L3 · Arquivos no chat:** até 25 MB, com imagens, PDF e vídeo curto (até 30 s), como diz a RN-119.
- **D-L4 · CAPTCHA no login:** não agora; só se aparecer abuso (P-50).

## 10. Problema mapeado

- **P-50 · Bloqueio por conta depois de 5 códigos errados.** O Supabase limita por IP, não por conta. O app bloqueia por e-mail, mas quem chamar o servidor direto não é bloqueado por conta. Risco baixo (código de 6 dígitos, vale 10 minutos, 30 tentativas por IP a cada 5 minutos). Se virar problema: CAPTCHA (D-L4).
