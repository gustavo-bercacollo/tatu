# Tatu · Time e pipeline

Versão 1.0 · 24/12/2026 · aprovado pelo Gustavo

**A ideia em uma frase:** robôs usam o app como gente, tentam quebrar tudo, e só chega no Gustavo o que passou.

Android e iPhone lançam juntos. Todo teste vale para os dois, e para um conversando com o outro.

**Gasto: zero até a publicação nas lojas** (Gustavo, 24/12/2026). Tudo que entrar no plano tem que caber no grátis: repositório público no GitHub e 2 projetos no Supabase (o de hoje e a sandbox). Se algo for custar, avisar antes e trazer uma opção grátis.

---

## 1. A pipeline (o caminho de toda mudança)

1. **Construção faz.** Uma coisa por vez, em PR pequeno, com teste.
2. **Sandbox confere.** Revisor, Testes e Segurança. Um falhou: volta para a Construção.
3. **Gustavo olha.** No Android e no iPhone. Só o que robô não sente: beleza, sensação, uso na rua.
4. **No ar, aos poucos.** Nas duas lojas. Deu problema, para antes de chegar em todo mundo.
5. **Plantão vigia.** Erro no celular das pessoas, servidor caído, cópia de segurança.

Os testes rápidos rodam a cada mudança. Os completos rodam de madrugada.

## 2. A sandbox

Um Tatu de mentira: servidor, pessoas e dinheiro falsos. Os robôs quebram à vontade, e ela volta ao zero com um comando.

- É um projeto Supabase só dela, separado do servidor de teste do Gustavo e, no futuro, do servidor de gente de verdade.
- Nada sai de lá: e-mail, aviso no celular, SMS, Didit e IA ficam desligados.
- Dado de gente de verdade nunca entra nela.

## 3. O time

| Time | O que faz | Quando trabalha | Hoje |
|---|---|---|---|
| **Gustavo** | Decide | — | — |
| **Produto** | Filtra as ideias dos times e organiza a fila | Sempre | Existe (chat do claude.ai e agente `produto`) |
| **Construção** | Programa | Sempre | Existe (Claude Code) |
| **Revisor** | Confere o código. Nunca é quem escreveu | Toda mudança | Falta |
| **Testes** | Cliente, profissional, bagunceiro, vários celulares, erro antigo | Toda mudança e de madrugada | Falta (o agente `qa-tester` só opina) |
| **Segurança** | Pensa como ladrão: ver dado alheio, dar golpe, entrar em conta de outra pessoa, achar senha vazada. **Único que barra uma publicação sozinho** | Toda mudança em servidor, dinheiro ou dados | Falta (o agente `seguranca-dados` só opina) |
| **Design** | Aponta o que está feio, confuso ou repetido | 1 vez por semana | Existe, só opina (`design-ux`) |
| **Plantão** | Cuida do app no ar e avisa | Quando houver gente de verdade | Falta |
| **Jurídico** | Termos, LGPD e perguntas para o advogado. Não substitui o advogado | Quando precisa | Falta |
| **Suporte** | Junta as reclamações e vê o que se repete | Quando houver gente de verdade | Falta |
| **Custos** | Vigia os gastos com serviços | 1 vez por mês | Falta |
| **Marketing** | Lojas e lançamento | Perto do lançamento | Falta |

Pessoas de verdade que o Tatu ainda precisa: advogado, contador e um especialista em invasão, este antes de entrar dinheiro de verdade.

**Como uma ideia chega no Gustavo:** o time conta para o Produto, que corta o repetido e o fraco. Na segunda, o Gustavo recebe no máximo 5 e responde sim, não ou depois. O "sim" vira issue. Erro vira issue na hora. **Falha de segurança nunca vira issue:** o repositório é público e todo mundo leria. Ela vai para a área privada do GitHub (Security → Advisories) até ser consertada.

## 4. Os testes

- **Cliente e profissional:** um pede, o outro aceita, e fazem o serviço inteiro até a avaliação. Em três duplas: Android com Android, iPhone com iPhone, Android com iPhone.
- **Bagunceiro:** toca duas vezes, corta a internet, fecha o app no meio.
- **Vários celulares:** telas pequenas e grandes, sistemas antigos e novos. Primeiro virtuais, depois de verdade na nuvem.
- **Erro antigo:** todo erro consertado ganha um teste que falha sem o conserto.

Teste que falha mostra o vídeo.

## 5. A ordem

Um passo só começa quando o anterior funciona.

1. Sandbox, e o app abrindo no Android e no iPhone virtuais.
2. Robôs cliente e profissional no Android, com aviso no celular do Gustavo quando falharem.
3. Os mesmos robôs no iPhone.
4. Android com iPhone.
5. Segurança.
6. O resto do time, com o plantão.

**Até o passo 2 ficar pronto, nada de novidade no app.** Só erro grave: perigo, dinheiro errado, dado perdido ou app que não abre.

## 6. Como o time funciona de verdade (aprovado em 24/12/2026)

Ninguém fica ligado o tempo inteiro. São três jeitos de trabalhar:

| Jeito | Quem | Gasta uso do Claude? |
|---|---|---|
| **Robô simples**, no GitHub | Testes e o vigia do Plantão | Não |
| **Agente chamado** pela sessão do Claude Code, faz a parte dele e sai | Revisor, Segurança, Jurídico | Só quando é chamado |
| **Agente com hora marcada**, roda uma vez e para | Design, Produto, Custos | Pouco, 1 vez por semana ou por mês |

**Plantão:** quem vigia é um alarme comum, sem IA: um robô que confere se o servidor responde e o painel de erros do app. O Claude só entra quando o alarme toca, para achar a causa.

**Como o Gustavo é avisado:** pelo app do GitHub no celular, num lugar só, a lista "Esperando você" (issues com a etiqueta `gustavo`). Falha de segurança chega pela área privada, com um aviso sem detalhe.

| Tipo | Quando chega | O que ele faz |
|---|---|---|
| **Urgente:** app fora do ar, falha de segurança | Na hora, no celular e por e-mail | Nada, ou aprova o conserto |
| **Precisa de ok:** versão pronta, decisão que trava | No máximo 1 aviso por dia, com tudo junto | Responde na própria issue |
| **Ideias:** design, melhorias | Segunda, no máximo 5, com imagem | Sim, não ou depois |

Os avisos têm que ser criados pelo robô do GitHub, não pela conta do Gustavo: o GitHub não avisa a pessoa do que ela mesma fez.

## 7. A fila (vale desde 24/12/2026)

Tudo que o Gustavo vê vira issue, com um print. Nada é feito na hora só porque apareceu. O Claude responde em uma linha onde a coisa entra.

| Etiqueta | Quer dizer |
|---|---|
| `1-urgente` | Perigo, dinheiro errado, dado perdido ou app que não abre. Passa na frente de tudo |
| `2-próximo` | Sem isso, o marco atual não fecha |
| `3-depois` | Pode esperar: melhoria, acabamento, ideia |

- **Segunda:** o Gustavo e o Claude escolhem o que entra na semana.
- **Quer furar a fila?** É só dizer "faz agora". O Claude avisa em uma linha o que vai atrasar.

## 8. Como conferir (vale desde 24/12/2026)

Toda regra nova e toda issue dizem **como conferir**: de 1 a 5 frases do tipo "quando faço isto, acontece aquilo", que uma pessoa ou um robô consiga checar.

- O teste nasce dessas frases, com o número da regra no nome.
- Sem "como conferir", não começa a programar.
- Exemplo (RN-372): "Quando o outro está digitando, os três pontinhos se mexem. Com as animações do celular desligadas, eles acendem um depois do outro."
