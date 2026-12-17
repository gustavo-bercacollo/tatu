# Progresso

Onde paramos. Curto: no máximo 40 linhas. O que já foi feito está em `docs/historico.md`; o plano, em `docs/roteiro.md`; como trabalhamos, em `docs/como-trabalhamos.md`.

## Estado atual (16/12/2026)
- **Marco atual:** M1 · Fluxo no local em 2 celulares (até 15/01/2027). Aba "Marco atual" do quadro "Tatu".
- **Regras:** v87 · Termos 1.14 · Política 1.8.
- **Verificação pelo Didit (#208):** decisão registrada (#193) e regras, Termos e Política atualizados (#196; RN-357 verificação, RN-358 antecedentes, desligados até o advogado). Conta no Didit e chave de teste prontas (#195). Base do servidor no ar (#198: tabela `verificacoes` e função `verificar-identidade`, por enquanto só CPF na Receita). O "Quase lá" do primeiro Chamar já confere CPF e nascimento na Receita pelo servidor (#199; tela C1). Telas da verificação e do Painel do time em `design/` (#197). Cadastro do profissional só com selfie, comparada com a foto do governo (#200; telas V1, V2, V4, V6; prova de vida + Unico pelo Didit; modo de teste sempre aprova; o servidor não aprova mais sozinho). Início do profissional mostra "Em análise" ou "Falta um passo" com o prazo, e avisa quando a análise termina (#217). Plano B com documento (#201: V7; documento, CPF da conta e rosto conferidos pelo Didit). Painel do time (#202): projeto próprio `painel/` com código comum em `comum/`; entra só quem está em `time_tatu`; fila, caso, aprovar, pedir selfie e recusar com motivo; aviso por e-mail de caso novo; testes no GitHub Actions. Custos da verificação (#206): custo de cada consulta, teto de 200 consultas pagas por dia no Tatu inteiro, alerta por e-mail quando o mês passar de US$ 50 (`verif_alerta_mes`) e consulta `supabase/consultas/custos_verificacao.sql`. Antecedentes (#204): certidão da Polícia Federal na aprovação e renovação a cada 12 meses, prontas mas **desligadas** até o advogado responder (`verif_antecedentes_ligado` = 0); "consta", inconclusiva ou falha vão para a Revisão do painel, nunca recusa sozinho. Cliente verificada (#203, C3): para usar a preferência por mulheres, a cliente tira só uma selfie, comparada com a foto do governo (sem documento); o selo vem do servidor. Próximo: chave real do Didit (#205, depende de crédito).
- **Suporte de verdade (#225, 1º passo da #135):** "Falar com uma pessoa" no chat do suporte abre um caso no servidor, que chega ao Painel do time (aba Suporte: fila por prioridade e prazo, conversa com o que a pessoa já falou com o assistente). A resposta volta para o app (lida a cada 5 s com o chat aberto) e avisa no celular; caso novo manda e-mail ao time. O assistente continua respondendo pela Ajuda; a IA de verdade e as decisões D-01 a D-16 vêm depois.
- **Funciona de verdade (Supabase):** entrar com código no e-mail (Resend, `codigo@mail.apptatu.com.br`, desde 15/12/2026), cadastro do cliente e do profissional com verificação, Home e pedido com fotos e ditado, busca com raio que expande (2, 5, 10 e 20 km, até a região de cada profissional), "Ficar online" na hora, chamado tocando, aceite e escolha do cliente, pedido pausado, chat e valor, andamento no local (a caminho, código, concluir), avaliações, Atividade e Mensagens, avisos no celular (Android e navegador), contatos de confiança, limites de uso, dados guardados no celular.
- **Ainda simulado:** pagamento (reserva, cobrança, Pix, repasse), IA que marca o serviço (palavras-chave), suporte (respostas fixas), SMS dos contatos (fica na fila), aprovação do profissional (automática), consulta do CPF, partes do plano fixo, retorno e à distância (ficam para depois).
- **App:** link https://gustavo-bercacollo.github.io/tatu/ · APK https://github.com/gustavo-bercacollo/tatu/releases/download/app-android/tatu.apk

## Próximos 3 passos (M1, em "Aprovado")
1. #100 Limites de uso: o que falta (telas L2, L5 a L9, novas tentativas, registro dos limites).
2. #105 E-mail do código pelo Resend: no ar e testado (chegou; 4º pedido em 15 min recusado). Também chegou na caixa de entrada no Gmail de outra pessoa e no Outlook.
3. #108 Conferir e aplicar as migrações marcadas como "falta aplicar".

## Na fila
- Nenhum zip esperando. Os quatro últimos (limites de uso v80, correção ao digitar, dados no celular, e-mail do código) já entraram.

## Links
- `docs/roteiro.md` · `docs/como-trabalhamos.md` · `docs/historico.md` · `docs/decisoes.md` · `docs/arquitetura.md` · `docs/roteiro-de-teste.md`
