# Tatu · Como o sistema é montado

Versão 1.1 · 11/12/2026 · conferido contra o repositório em 11/12/2026.

Para quem chega agora (ou para um dev contratado no futuro): o que existe, onde fica e como mexer sem quebrar.

---

## 1. Visão geral

```
            Celular (Android)                     Navegador (link de teste)
                   │                                       │
                   └──────────── App Flutter (um app só: cliente e profissional)
                                     │
        ┌──────────────┬─────────────┼────────────────┬──────────────────┐
        │              │             │                │                  │
   Supabase       Google Maps     Firebase         E-mail            (M2) Pagamento
 (banco, login,  (busca, mapa,   (avisos no       do código         Pix e cartão
  arquivos,       pino)           Android)        (Resend)          (a escolher)
  funções)
        │
   Edge Functions ── enviar-avisos (push) · enviar-email (código; RN-345)
                     verificar-identidade (Didit) · avisar-time (e-mail de caso novo)
                    identificar-profissao (Claude Haiku; desligada)
```

Pastas do código (16/12/2026):

```
app/      o aplicativo (cliente e profissional; Android e link de teste)
painel/   Painel do time, só no navegador (painel.apptatu.com.br; #202)
comum/    pacote tatu_comum: tema, login por código e conversa com o servidor
          (o app e o painel dependem dele; nenhum depende do outro; nada só
          de celular: câmera, GPS, Firebase e ditado ficam no app)
supabase/ banco, funções e testes do servidor
   pg_cron / pg_net ── tarefas de tempo em tempo e chamadas às funções
   SMS dos contatos ── fila no banco; serviço de SMS a escolher (antes do M4)
```

## 2. Serviços

| Serviço | Para quê | Plano | Onde fica a configuração |
|---|---|---|---|
| **Supabase** (projeto `qtnbnzkitctrywskjlcj`) | Banco Postgres com RLS, login por código, Storage, Edge Functions, pg_cron, pg_net | Grátis | Painel do Supabase; banco em `supabase/migrations/` |
| **Firebase** (`tatu-badf3`, app `com.tatu.tatu`) | Avisos no Android (FCM) e, no futuro, monitor de erros (Crashlytics) | Grátis | `app/chaves.json` (`FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_SENDER_ID`, `FIREBASE_PROJECT_ID`; sem `google-services.json`); segredo `FCM_CONTA_SERVICO` na função |
| **Web Push (VAPID)** | Avisos no link de teste | Grátis | Chaves criadas pela própria função na 1ª vez, guardadas na tabela `chaves_push` (só o servidor lê) |
| **Google Maps Platform** (projeto "Tatu") | Busca de endereço, mapa, rua pelo pino, rota até o cliente (Routes API; limite `rotas_dia_total` no servidor) | Teste grátis até ~08/03/2027 | `app/chaves.json` (`GOOGLE_MAPS_KEY`); chave presa ao site e aos serviços de mapa |
| **E-mail do código** | Código de acesso (modelo em `docs/email/codigo-de-acesso.html`, imagens no bucket público `email`) | Resend, desde 15/12/2026: domínio `apptatu.com.br` (Registro.br), envio por `mail.apptatu.com.br`, remetente `Tatu <codigo@mail.apptatu.com.br>`, sem rastreio de cliques e aberturas | Gancho Authentication → Hooks → Send Email hook (HTTPS) chama a função `enviar-email`, publicada sem exigir JWT (confere a assinatura do gancho). DNS no Registro.br (modo avançado): DKIM `resend._domainkey.mail`, CNAME `rsend.mail` e `send.mail`, DMARC `_dmarc.mail` com `p=none`. O SMTP do Gmail continua ligado no painel, sem uso: desligar o SMTP próprio baixaria o limite do projeto para 2 e-mails por hora |
| **E-mail que recebe** (`@apptatu.com.br`) | Receber no domínio raiz (ex.: `contato@apptatu.com.br`), pedido para criar a conta no Didit com e-mail corporativo | Grátis: encaminhamento para o Gmail do Gustavo (serviço de encaminhamento, ex.: ImprovMX), decidido em 15/12/2026 (#195) | Registros MX e SPF do serviço no domínio raiz, no Registro.br. Não mexe no envio do código, que fica em `mail.apptatu.com.br` |
| **IA das profissões** (#235, RN-256) | Quando o celular não sabe a profissão, pergunta ao Claude Haiku 5.5 (só profissões do catálogo) | Anthropic, pago por uso (~US$ 0,10 por milhão de tokens de entrada); desligada até ter crédito | Função `identificar-profissao` (exige login), segredo `ANTHROPIC_API_KEY`. Liga com `ia_haiku_ligada` = 1 em `configuracoes`; limites `ia_haiku_dia_pessoa` (10) e `ia_haiku_dia_total` (2.000); respostas guardadas em `private.ia_respostas` (90 dias). Antes de ligar: pôr a Anthropic na lista de fornecedores da Política. Teste do banco: `supabase/tests/ia_profissao.sql` |
| **Verificação de identidade** (#208) | CPF na Receita, selfie comparada com a base oficial, documento + selfie (plano B) e antecedentes da Polícia Federal | Didit, pago por consulta; sandbox grátis; consultas de base oficial em produção exigem plano pago ou recarga | Segredo `DIDIT_API_KEY` (chave de teste `tatu-supabase`, sandbox) da função `verificar-identidade` (exige login; #198). Tabela `verificacoes` (só o resumo; a pessoa lê as próprias, nunca antecedentes); preços e limites em `configuracoes` (`verif_*`). Teste do banco: `supabase/tests/verificacoes.sql` |
| **GitHub** | Código, issues, marcos, quadro, PRs; link de teste pela branch `gh-pages`; APK do Android no release `app-android` | Grátis | `gustavo-bercacollo/tatu` (repositório público) |
| **Pagamento** (M2) | Pix, cartão, reserva, repasse | A escolher | — |
| **SMS** (antes do M4) | Avisar contatos de confiança (RN-330) | A escolher | — |

## 3. Ambientes

- **Hoje:** um projeto Supabase usado para teste (link e APK) e a sandbox.
- **Sandbox** (#382; plano em `docs/time-e-pipeline.md`): projeto só dos robôs, com dados inventados. Nada sai dela: as funções do servidor não são publicadas lá e `private.servidor` fica vazio, então e-mail, aviso, SMS, Didit e IA não funcionam. O número do projeto está em `supabase/sandbox/projeto.json`; a senha do banco, só no segredo `SANDBOX_DB_SENHA` do GitHub.
  - **Zerar ou atualizar:** GitHub → Actions → Sandbox → Run workflow (`zerar` ou `migrar`). O comando é `tool/sandbox.py`; ele confere o número do projeto e se recusa em qualquer outro.
  - **Código de entrada:** o gancho de e-mail do Auth aponta para `public.sandbox_guardar_codigo` (`supabase/sandbox/preparar.sql`, fora das migrações), que guarda o código em vez de mandar. O teste lê com uma senha que vale só para a rodada.
  - **Ajustes feitos no painel do Supabase da sandbox** (refazer se ela for recriada): Auth → Hooks → Send Email = `sandbox_guardar_codigo`; Auth → Email → tamanho do código = 6; Auth → Rate Limits → e-mails por hora = 300 (vem com 2, e o app mostra "Muitos códigos pedidos"); Edge Functions → `verificar-identidade` = `supabase/sandbox/funcoes/verificar-identidade.ts`, publicada à mão (não chama o Didit; só diz se a conta inventada já está aprovada no banco).
- **Celulares virtuais** (#382, #399): GitHub → Actions → Celulares virtuais → Run workflow. `entrar` usa `app/maestro/entrar.yaml`; `pedido` liga dois Androids ao mesmo tempo, com `pedido-cliente.yaml` e `pedido-profissional.yaml`, que combinam a vez por recados na sandbox (`recado.js`). Botão que surge com a tela em movimento é tocado por `tocar.yaml`. Uma rodada por vez. O vídeo fica na rodada, em "Artifacts". O Android virtual roda **sem Vulkan** (`-feature -Vulkan`): com ele e sem placa de vídeo, o programa do celular virtual fecha ao abrir a Home do cliente. No computador do Gustavo, ligar com `emulator -avd <nome> -gpu host`. `localizacao` abre a Home de quem chega com a localização permitida e negada (`localizacao-permitida.yaml`, `localizacao-negada.yaml`; #407).
  - **De madrugada** (#399): o `pedido` roda sozinho às 3h23, só com o que está na main. Falhou: `tool/robos.py` cria uma issue com a etiqueta `gustavo`, dizendo onde cada lado parou e com o link dos vídeos; com o mesmo motivo já aberto, só troca o link, sem novo aviso. Celular virtual que caiu não é falha do Tatu: a rodada recomeça uma vez. O motivo de cada lado fica em `motivo.txt`, junto do vídeo.
  - **Teste:** `.github/workflows/banco.yml` monta um banco do zero com todas as migrações e testa a trava.
- **Endereço do servidor no banco:** as funções que chamam Edge Functions leem de `private.servidor`. Projeto novo começa vazio (nada é chamado); na produção, pôr o endereço dela depois das migrações.
- **M1:** dois projetos, **teste** e **produção**. O app e o Painel escolhem o projeto no build (#106): `--dart-define=SUPABASE_URL=...` e `SUPABASE_CHAVE=...` (ou no `chaves.json`); sem eles, vale o servidor de hoje. Nada é testado em produção.

## 4. Banco de dados

- Toda mudança é uma migração nova em `supabase/migrations/AAAAMMDDNNNNNN_nome.sql`. **Nunca editar uma migração já aplicada:** cria-se outra.
- **Hoje:** aplicada à mão no SQL Editor (o `PROGRESSO.md` marca "falta aplicar").
- **M1:** aplicada por comando (`supabase link` + `supabase db push`), primeiro no teste e depois em produção. Uma migração só conta como aplicada quando o comando roda sem erro.
- Regras de acesso (RLS) em todas as tabelas. O app só chama funções (`rpc`) e lê o que a regra permite.
- Funções que o app não pode chamar ficam no esquema `private` ou sem permissão para `anon` e `authenticated`.
- Números ajustáveis em `configuracoes` / `private.config` (RN-247).
- **Chat ao vivo (#323):** o chat usa o Realtime do Supabase (Broadcast), num canal privado por conversa (`conversa:<id>`): só os dois da conversa entram. O canal só avisa que há novidade e leva o "digitando…"; o texto da mensagem nunca passa por ele. A consulta de tempos em tempos continua de reserva. O app só conecta logado e na tela (até 10 conversas: a aberta e as em andamento), renova a sessão antes de vencer e, ao voltar, busca uma vez (`app/lib/data/ao_vivo_servidor.dart`, pacote `realtime_client`).

## 5. Segredos (o que nunca vai para o app nem para conversas)

| Segredo | Onde fica |
|---|---|
| Chave `service_role` / secret do Supabase, senha do banco | Só no painel do Supabase |
| Conta de serviço do Firebase | Segredo `FCM_CONTA_SERVICO` da função |
| Chave do Resend (só envio, só o domínio `mail.apptatu.com.br`), remetente e segredo do gancho | Segredos das funções: `RESEND_API_KEY`, `EMAIL_REMETENTE`, `SEND_EMAIL_HOOK_SECRET` |
| Segredo do `enviar-avisos` | Vault do Supabase (RN-353) |
| Chaves públicas do app: Maps e Firebase | `app/chaves.json`, fora do git |
| Endereço e chave publishable do Supabase (pública por natureza; a segurança é a RLS) | No código, só em `comum/lib/servidor/login.dart` (padrão do build; #106) |

## 6. App

- Flutter/Dart, pacote `tatu`. Pastas principais: `lib/core` (tema, medidas, som, localização), `lib/shared/widgets` (componentes únicos), `lib/features/entrada|cliente|profissional`, `lib/data` (conversa com o servidor e regras locais).
- Componentes e medidas: ver `CLAUDE.md` e `docs/guia-de-design.md`. Nunca escrever medida solta na tela.
- Testes em `app/test`; testes do banco em `supabase/tests/`. `flutter analyze` e `flutter test` vão rodar a cada PR (M1, GitHub Actions; hoje só à mão).
- Dados guardados no celular (RN-355): `lib/data/guardado/` (cofre criptografado, chave no Keystore/Keychain).

## 7. Como publicar

**Main protegida (24/12/2026):** código só entra por PR, com "testes (comum)", "testes (app)", "testes (painel)" e "funcoes" verdes; vale também para o dono, sem aprovação de outra pessoa, sem force push e sem apagar. "do-zero" (workflow Banco) não é obrigatório: só roda quando o banco muda e travaria os outros PRs. Mudou o nome de um teste no workflow → mudar também na proteção. A `gh-pages` fica livre.

| Onde | Como |
|---|---|
| Painel do time (`painel.apptatu.com.br`) | `cd painel` → `flutter build web --release --no-web-resources-cdn`; copiar `build/web` para o repositório `tatu-painel` (só o site compilado; GitHub Pages pela branch `main`, com o arquivo `CNAME` e `.nojekyll`) e dar push. DNS: CNAME `painel` → `gustavo-bercacollo.github.io` no Registro.br. Usa só a chave pública; quem pode ver e decidir é o servidor (tabela `time_tatu`; `papel` = `gestor` vê o Dashboard; contas fora dos números em `contas_teste`) |
| Link de teste (GitHub Pages) | Build web com `--base-href /tatu/` e `chaves.json`, `tool/versionar_web.py`, copiar para a branch `gh-pages` (detalhes no `CLAUDE.md`). https://gustavo-bercacollo.github.io/tatu/ |
| Celular na mesma rede | Build web e `tool/serve_web.py` |
| Android (APK) | `flutter build apk --release --dart-define-from-file=chaves.json` e subir no release `app-android` do GitHub (`gh release upload app-android tatu.apk --clobber`). Link fixo: https://github.com/gustavo-bercacollo/tatu/releases/download/app-android/tatu.apk . O Android SDK já está instalado; o Android Studio não |
| Play Store (M4 teste fechado, M5 produção) | Play Console; conta pessoal ou de empresa (decisão no M3) |

## 8. Custos e datas a vigiar

Preços conferidos em 18/12/2026 (o Gustavo tem a planilha completa, com simulador).

- Supabase grátis: 500 MB de banco, 1 GB de arquivos, 5 GB baixados por mês, 50 mil pessoas ativas, 200 conexões ao vivo. **Sem cópia de segurança** e pausa com 1 semana sem uso: passar para o Pro (US$ 25/mês, com limite de gasto ligado) antes do lançamento.
- Google Cloud: teste grátis acaba por volta de 08/03/2027 e tudo para. Ativar faturamento com alerta de orçamento antes. Cota grátis por mês: 10 mil mapas no site, 10 mil buscas, 10 mil rotas; mapa no Android sem limite.
- GitHub Pages não permite uso comercial: trocar a hospedagem do site antes do lançamento.
- Resend: 3 mil e-mails por mês e 100 por dia grátis. SMS: sem cota grátis, cerca de US$ 0,06 cada (limites nas RN-345 e RN-349).
- Didit: US$ 10 de crédito por mês; cerca de US$ 0,55 por profissional.
- Pagamento: provedor a escolher; é o maior custo por pedido.

## 9. Como testar no computador (modo de duas telas)

Simula cliente e profissional em duas janelas do mesmo navegador, sem servidor (as janelas conversam por `BroadcastChannel`; código em `app/lib/data/duas_telas/`). Serve para ver o fluxo rápido; o teste de verdade é com dois celulares (`docs/roteiro-de-teste.md`).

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
3. Profissional: **Aceitar chamado**. Ele fica em "Aguardando a [cliente]" (RN-302).
4. Cliente: **Aceitar** o profissional; o chat do profissional abre sozinho (RN-304). "Ver outro" ou o fim do tempo de escolha devolvem o profissional ao online com o aviso "escolheu outro" (RN-305); "Desistir" no profissional faz o cliente voltar a procurar.
5. Profissional: **Enviar valor**. Cliente: confirmar ou pedir outro.

Para recomeçar, recarregar as duas janelas. Sem `?tela=`, o app abre normal.

O que é só deste modo: nada é salvo (recarregar apaga), o chamado se repete a cada 2 s até alguém aceitar, os dados do profissional e do chamado são de exemplo e o pagamento é simulado.
