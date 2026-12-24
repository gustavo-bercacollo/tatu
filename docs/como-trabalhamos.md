# Tatu · Como trabalhamos

Versão 1.1 · 24/12/2026

Projeto de uma pessoa só (Gustavo) com duas sessões do Claude. Este documento diz quem faz o quê, por onde cada coisa passa e quando está pronta.

---

## 1. Quem faz o quê

| Quem | Onde | Faz |
|---|---|---|
| **Gustavo** | — | Decide, aprova telas e regras, testa no celular, mexe nos painéis (Supabase, Google, Firebase, Resend, Play) e fala com advogado e contador |
| **Claude · produto** | Chat no claude.ai, projeto "Tatu" | Regras (RN), telas, textos legais, manual de suporte. Entrega **zip + prompt** |
| **Claude · código** | Claude Code no computador do Gustavo | Programa, testa, abre PR, cuida das issues e atualiza `PROGRESSO.md` |

## 2. Onde fica cada coisa

| O quê | Onde |
|---|---|
| O que o app faz (fonte única) | `docs/regras-de-negocio.md` (RN-xx, com versão vXX) |
| O que vem primeiro e quando | `docs/roteiro.md` e os Milestones M1 a M5 do GitHub |
| Tarefas | Issues do GitHub, no quadro (Project) "Tatu" |
| O time, a sandbox, os testes, a fila e o "como conferir" | `docs/time-e-pipeline.md` |
| Decisões tomadas e o porquê | `docs/decisoes.md` |
| Decisões em aberto | Regras, seção 10, e issues com a etiqueta `decisão` |
| Como o sistema é montado | `docs/arquitetura.md` |
| Onde paramos | `PROGRESSO.md` (curto). O histórico fica em `docs/historico.md` |
| Visual | `docs/guia-de-design.md` e `design/` |
| Textos legais | `docs/termos-de-uso.md`, `docs/politica-de-privacidade.md`, `docs/perguntas-para-o-advogado.md` |
| Suporte | `docs/suporte/manual-de-suporte.md` |
| Teste com duas pessoas | `docs/roteiro-de-teste.md` |

## 3. Caminho de cada coisa (colunas do quadro)

**Ideias → Desenhando → Aprovado → Programando → Testar no celular → Pronto**

1. **Ideias:** qualquer ideia, bug ou pendência vira issue. Sem marco certo, vai para o "Depois".
2. **Desenhando:** o Claude de produto escreve a regra e as telas. No máximo 3 ao mesmo tempo.
3. **Aprovado:** o Gustavo viu as telas e disse "pode fechar". O zip e o prompt ficam anexados na issue.
4. **Programando:** o Claude de código faz. **Uma por vez.**
5. **Testar no celular:** o Gustavo confere num celular de verdade.
6. **Pronto:** PR com "Fecha #N" fechou a issue.

## 4. Pronto quer dizer

- regra escrita (ou atualizada) e versão das regras subiu;
- código com teste; `flutter analyze` e `flutter test` passando no PR;
- migração aplicada no projeto de teste e, quando for para valer, no de produção;
- Termos e Política atualizados junto, se a regra mexe com cliente ou profissional (RN-150);
- `PROGRESSO.md` atualizado;
- testado no celular pelo Gustavo;
- issue fechada pelo PR.

## 5. Zips do Claude de produto

- Cada zip tem um nome, diz a versão das regras e de qual versão parte (ex.: "v82, parte da v81").
- **Um zip por vez:** o próximo só é aplicado depois que o anterior entrou no GitHub.
- Zip esperando vira issue no marco certo, com o zip anexado e a ordem anotada.
- O commit diz a versão: "regras v82".

## 6. Rotina

| Quando | Quanto | O quê |
|---|---|---|
| Segunda | 30 min | Perguntar ao Claude de produto "o que falta para o marco atual?". Escolher o que entra na semana e pôr em "Desenhando" ou "Aprovado" |
| Sexta | 15 min | Testar no celular o que ficou pronto. Mover para "Pronto" ou abrir bug |
| Ao fechar um marco | 1 hora | Rever datas no `roteiro.md`, limpar o que ficou velho, escolher o que sobe do "Depois" |

## 7. Etiquetas

- **Área:** `cliente`, `profissional`, `servidor`, `design`, `jurídico`, `infraestrutura`.
- **Tipo:** `funcionalidade`, `bug`, `melhoria`, `decisão`, `ideia`.
- **Quem:** `gustavo` (só ele pode fazer: painéis, contas, advogado, teste no celular).

## 8. Conversas com o Claude

- **Um chat por tema.** Conversa muito longa é resumida e perde detalhe.
- Começar dizendo o tema e o número da issue.
- O Claude sempre confere o GitHub antes de propor tela ou botão. Nunca inventa o que já existe.
- Respostas curtas, em português. Dúvida vira pergunta rápida de múltipla escolha.

## 9. Segurança

- Nunca colocar no app nem em conversas: chave secreta, `service_role`, senha do banco, token do Twilio ou do serviço de e-mail.
- Chaves do app ficam em `app/chaves.json` (fora do git). Segredos do servidor ficam nos segredos das funções ou no Vault do Supabase.
