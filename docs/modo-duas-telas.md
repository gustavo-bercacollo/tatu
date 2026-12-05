# Registro: o que é teste, o que muda e o que fica para depois

Atualizado em 04/12/2026. Objetivo atual: **no computador**, o cliente numa janela e o profissional na outra, com chamado, aceite e negociação.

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

Para recomeçar, recarregar as duas janelas. Sem `?tela=`, o app é a demonstração de sempre.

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
| Login por e-mail, desligado (`--dart-define=SUPABASE=true`), sessão só em memória | `app/lib/data/login.dart` | Celular (RN-274) |

## O que vamos mudar depois

- Trocar a ponte entre janelas pelo servidor, usando o Supabase (tabelas em `supabase/migrations`).
- Ligar as telas ao banco, uma parte por vez.
- Login por celular no lugar do e-mail.
- Decidir o servidor: `backend/` e `CLAUDE.md` ainda falam em FastAPI + MongoDB; o banco criado é Supabase.

## O que ficou para depois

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
