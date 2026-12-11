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
   pg_cron / pg_net ── tarefas de tempo em tempo e chamadas às funções
   SMS dos contatos ── fila no banco; serviço de SMS a escolher (antes do M4)
```

## 2. Serviços

| Serviço | Para quê | Plano | Onde fica a configuração |
|---|---|---|---|
| **Supabase** (projeto `qtnbnzkitctrywskjlcj`) | Banco Postgres com RLS, login por código, Storage, Edge Functions, pg_cron, pg_net | Grátis | Painel do Supabase; banco em `supabase/migrations/` |
| **Firebase** (`tatu-badf3`, app `com.tatu.tatu`) | Avisos no Android (FCM) e, no futuro, monitor de erros (Crashlytics) | Grátis | `app/chaves.json` (`FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_SENDER_ID`, `FIREBASE_PROJECT_ID`; sem `google-services.json`); segredo `FCM_CONTA_SERVICO` na função |
| **Web Push (VAPID)** | Avisos no link de teste | Grátis | Chaves criadas pela própria função na 1ª vez, guardadas na tabela `chaves_push` (só o servidor lê) |
| **Google Maps Platform** (projeto "Tatu") | Busca de endereço, mapa, rua pelo pino | Teste grátis até ~08/03/2027 | `app/chaves.json` (`GOOGLE_MAPS_KEY`); chave presa ao site e aos serviços de mapa |
| **E-mail do código** | Código de acesso (modelo em `docs/email/codigo-de-acesso.html`, imagens no bucket público `email`) | Hoje SMTP do Gmail do Tatu (provisório, desde 08/12/2026); Resend no M1 | Painel do Supabase (Authentication → Emails → SMTP e Email Templates); com o Resend, segredos da função `enviar-email` (já escrita, ainda não publicada) |
| **GitHub** | Código, issues, marcos, quadro, PRs; link de teste pela branch `gh-pages`; APK do Android no release `app-android` | Grátis | `gustavo-bercacollo/tatu` (repositório público) |
| **Pagamento** (M2) | Pix, cartão, reserva, repasse | A escolher | — |
| **SMS** (antes do M4) | Avisar contatos de confiança (RN-330) | A escolher | — |

## 3. Ambientes

- **Hoje:** um projeto Supabase só, usado para teste.
- **M1:** dois projetos, **teste** e **produção**. O app passa a escolher o projeto pelo `chaves.json` de cada build (hoje o endereço está fixo em `login.dart`). Nada é testado em produção.

## 4. Banco de dados

- Toda mudança é uma migração nova em `supabase/migrations/AAAAMMDDNNNNNN_nome.sql`. **Nunca editar uma migração já aplicada:** cria-se outra.
- **Hoje:** aplicada à mão no SQL Editor (o `PROGRESSO.md` marca "falta aplicar").
- **M1:** aplicada por comando (`supabase link` + `supabase db push`), primeiro no teste e depois em produção. Uma migração só conta como aplicada quando o comando roda sem erro.
- Regras de acesso (RLS) em todas as tabelas. O app só chama funções (`rpc`) e lê o que a regra permite.
- Funções que o app não pode chamar ficam no esquema `private` ou sem permissão para `anon` e `authenticated`.
- Números ajustáveis em `configuracoes` / `private.config` (RN-247).

## 5. Segredos (o que nunca vai para o app nem para conversas)

| Segredo | Onde fica |
|---|---|
| Chave `service_role` / secret do Supabase, senha do banco | Só no painel do Supabase |
| Conta de serviço do Firebase | Segredo `FCM_CONTA_SERVICO` da função |
| Chave do serviço de e-mail, segredo do gancho de envio | Segredos da função `enviar-email` |
| Segredo do `enviar-avisos` | Vault do Supabase (RN-353) |
| Chaves públicas do app: Maps e Firebase | `app/chaves.json`, fora do git |
| Endereço e chave publishable do Supabase (pública por natureza; a segurança é a RLS) | No código, `app/lib/data/login.dart` |

## 6. App

- Flutter/Dart, pacote `tatu`. Pastas principais: `lib/core` (tema, medidas, som, localização), `lib/shared/widgets` (componentes únicos), `lib/features/entrada|cliente|profissional`, `lib/data` (conversa com o servidor e regras locais).
- Componentes e medidas: ver `CLAUDE.md` e `docs/guia-de-design.md`. Nunca escrever medida solta na tela.
- Testes em `app/test`; testes do banco em `supabase/tests/`. `flutter analyze` e `flutter test` vão rodar a cada PR (M1, GitHub Actions; hoje só à mão).
- Dados guardados no celular (RN-355): `lib/data/guardado/` (cofre criptografado, chave no Keystore/Keychain).

## 7. Como publicar

| Onde | Como |
|---|---|
| Link de teste (GitHub Pages) | Build web com `--base-href /tatu/` e `chaves.json`, `tool/versionar_web.py`, copiar para a branch `gh-pages` (detalhes no `CLAUDE.md`). https://gustavo-bercacollo.github.io/tatu/ |
| Celular na mesma rede | Build web e `tool/serve_web.py` |
| Android (APK) | `flutter build apk --release --dart-define-from-file=chaves.json` e subir no release `app-android` do GitHub (`gh release upload app-android tatu.apk --clobber`). Link fixo: https://github.com/gustavo-bercacollo/tatu/releases/download/app-android/tatu.apk . O Android SDK já está instalado; o Android Studio não |
| Play Store (M4 teste fechado, M5 produção) | Play Console; conta pessoal ou de empresa (decisão no M3) |

## 8. Custos e datas a vigiar

- Supabase grátis: limites de banco, arquivos e funções. Ligar o limite de gasto se passar para o Pro.
- Google Cloud: teste grátis acaba por volta de 08/03/2027. Ativar faturamento com alerta de orçamento antes.
- E-mail e SMS: custo por envio; limites nas RN-345 e RN-349.
