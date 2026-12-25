# Tatu · Guia de design (Flutter / Dart)

Atualizado em 11/12/2026. Só o visual: princípios, tema, componentes e textos-chave. O que o app faz está em `docs/regras-de-negocio.md`; decisões em aberto, nas regras (seção 10) e nas issues com a etiqueta `decisão`. Telas de referência em `design/` (SVG e PNG, 393×852).

---

## 1. Princípios

1. **Velocidade acima de tudo.** O cliente pede ajuda "agora". Menos campos, menos toques, nunca silêncio ou tela travada.
2. **Uma escolha por vez.** Um caminho principal por tela, um botão principal por tela.
3. **Mostrar o que vem a seguir.** Cadastro com passos e tempo estimado, linhas do tempo, textos que dizem o próximo passo.
4. **Honestidade.** Estimativas são chamadas de estimativa, taxas aparecem antes, erros explicam o motivo.
5. **Estilo iPhone / Mac, minimalista.** Branco, cinzas translúcidos, texto preto, botões pretos em pílula. Sem cor de marca por enquanto.

---

## 2. Tema

### 2.1 Cores

| Token | Valor | Uso |
|---|---|---|
| bg | `#FFFFFF` | Fundo das telas |
| surfaceGrouped | `#F2F2F7` | Fundo de listas agrupadas (Atividade, Perfil) |
| surfaceTab | `#F9F9F9` (94%) | Barra de abas |
| fill | `#787880` a 12% | Campos, chips, cartões suaves |
| fillStrong | `#787880` a 16% | Botão secundário, botões redondos |
| textPrimary | `#000000` | Texto principal |
| textSecondary | `#8E8E93` | Texto de apoio, legendas |
| action | `#1C1C1E` | Botão principal, chip selecionado |
| onAction | `#FFFFFF` | Texto sobre `action` |
| online | `#34C759` | Ponto "online", "Pago", ✓ de passou |
| hairline | `#3C3C43` a 29% | Divisores de 0,5 px |
| scrim | `#000000` a 38% | Fundo escurecido atrás de folhas |
| verified | `#007AFF` | Selo de verificado, links, "Editar" |
| warning | `#FF9F0A` (texto `#A85F00`) | Aguardando, atenção, "refazer" |
| danger | `#FF3B30` | Erros, "Sair da conta", "Desativadas" |

### 2.2 Tipografia

Fonte: SF Pro no iOS. No Android, embutir **Inter** para manter a mesma aparência.

| Estilo | Tamanho / linha | Peso |
|---|---|---|
| Título grande (cadastro) | 30–32 / 36–38, tracking −2% | Bold |
| Título de folha | 20–22 / 26 | Bold |
| Título de item | 17 / 22 | Semibold |
| Corpo | 17 / 24 | Regular |
| Corpo pequeno | 15 / 21 | Regular |
| Rótulo | 15 / 20 | Medium |
| Legenda | 13 / 18 | Regular |
| Botão | 17 / 24 | Semibold |
| Tab | 11 / 13 | Medium |

### 2.3 Medidas

Nunca escrever medida solta na tela: tudo vem de `app/lib/core/theme/tatu_medidas.dart` (`TatuMedidas`) e os textos de `tatu_texto.dart` (`TatuTexto`).

- Margem lateral: **20** (telas internas, Home, Perfil, folhas); cadastro e entrada: **24**. Topo 20, base 24.
- **Home do cliente, espaços:** topo → caixa 32; caixa 172 de altura, 20 por dentro; caixa → Serviço 32; Serviço → chips 18; entre chips 12; chips → card 32. Sem conta, ou em tela com menos de 700 de altura, os três 32 viram 24.
- Espaços: entre itens **12**, entre seções **24**.
- Alturas: botão **56**, campo **62**, busca **48**, chip **38**, linha de lista **52**.
- Raios: botão e chips **pílula**, cartão **18**, campo **16**, opção **22**, caixinha de dados **14**, folha **30** (só no topo).
- Textos: título de folha 22 · corpo 15 · detalhe 15 cinza · nota 13 cinza · seção 13 em maiúsculas.
- Ícones: traço fino (`flutter_tabler_icons`), 22–24 px, pretos.
- Divisor: 0,5 px.

### 2.4 Esqueleto em Dart

```dart
import 'package:flutter/material.dart';

class TatuColors {
  static const bg = Color(0xFFFFFFFF);
  static const surfaceGrouped = Color(0xFFF2F2F7);
  static const fill = Color(0x1F787880);        // 12%
  static const fillStrong = Color(0x29787880);  // 16%
  static const textPrimary = Color(0xFF000000);
  static const textSecondary = Color(0xFF8E8E93);
  static const action = Color(0xFF1C1C1E);
  static const onAction = Color(0xFFFFFFFF);
  static const online = Color(0xFF34C759);
  static const verified = Color(0xFF007AFF);
  static const warning = Color(0xFFFF9F0A);
  static const danger = Color(0xFFFF3B30);
  static const hairline = Color(0x4A3C3C43);
  static const scrim = Color(0x61000000);
}

ThemeData tatuTheme() => ThemeData(
  useMaterial3: true,
  scaffoldBackgroundColor: TatuColors.bg,
  fontFamily: 'Inter',
  colorScheme: const ColorScheme.light(
    primary: TatuColors.action,
    onPrimary: TatuColors.onAction,
    surface: TatuColors.bg,
    error: TatuColors.danger,
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(56),
      shape: const StadiumBorder(),
      textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
    ),
  ),
  dividerTheme: const DividerThemeData(thickness: 0.5, color: TatuColors.hairline),
);
```

---

## 3. Componentes reutilizáveis

A lista completa e atual dos componentes únicos (`app/lib/shared/widgets/`) está no `CLAUDE.md`, seção "Padronização visual". Tela nova reaproveita esses; o que se repete vira componente.

- **Botões** (pílula, 56): principal preto; secundário (`tatuBotaoSecundario`), contorno, perigo e vermelho cheio. Texto muda com o contexto ("Chamar encanador", "Aceitar Luiza").
- **Chip** (`TatuChip`, pílula, 38): cinza; selecionado preto com ✓ ou ✦ (sugerido pela IA; ao ser escolhido, um brilho como o do esqueleto passa uma vez); com ícone da profissão.
- **Folha** (`mostrarFolha`, `confirmar`, `perguntar`): raio 30 no topo, alça de 36×5. **Preferir folha (pop-up) a tela nova:** se a ação cabe numa folha, ela sobe por cima de onde a pessoa está. Uma folha troca de conteúdo no lugar; nunca abrir folha sobre folha.
- **Pop-up de horário** (RN-213, `design/user/21 - Algo errado e retorno/03` e `12`): grade de 7 dias × Manhã, Tarde e Noite. Coluna do dia 88, células 84×44, raio 10, vão 6. Livre `#EEEEF1`, marcada `#1C1C1E` com check branco, indisponível `#FAFAFB`, oferecida com "Pode". Horas 52×44, raio 12. É o único jeito de escolher horário no app.
- **Caixas do código** (RN-371, `design/user/01 - Entrada e cadastro/04b` a `04j`): 6 caixas na largura toda, 3 + 3, altura 62, raio 14, vão 8 e 18 no meio; número 26/600; cursor piscando na caixa da vez. Certo: só o brilho, sem mudar de cor. Errado: vermelho e tremida de 420 ms. Uma linha de texto embaixo, que muda conforme o momento.
- **Cadastro do profissional** (RN-276/RN-277, `design/worker/01 - Cadastro/quer-trabalhar/` T1 a T13): 3 barrinhas ao lado do voltar em todas as telas; a da vez enche aos poucos e recua ao voltar. Sem "Passo X de Y" escrito.
- **Trocar e-mail** (RN-373, `design/user/05 - Atividade, mensagens e perfil/48` a `48h`): uma folha com 3 passos e `BarraPassos` em cima. O teclado não fecha entre os passos.
- **Toda interação tem uma reação** (#433): na Home do cliente, no cadastro, nas permissões, nas boas-vindas e nas telas vazias, arrastar dá uma esticadinha suave nos elementos, igual à aba Mensagens no Android, e eles voltam ao soltar (`Elastico`). A página nunca sai do lugar nem abre espaço em branco; o botão principal e as abas ficam parados (nas boas-vindas, os botões esticam junto). Dentro de `AbasDeslizantes`, o lado continua trocando de aba. Mapa, câmera e ligação ficam de fora.
- **Aviso no topo** (RN-374, `design/user/23 - Aviso no topo`, `design/worker/18 - Aviso no topo`): pílula branca no meio, raio 27, até 340 de largura; ícone de 30 em círculo colorido, título 15/600, texto 13. Tipos: `certo`, `erro`, `cancelado`, `info` e mensagem.
- **Barrinhas das etapas** (RN-363): uma por etapa, altura 4, raio 2, vão 6. `#E5E5EA` vazia, `#1C1C1E` cheia, `#34C759` só em Resolvido. Nomes 12 à esquerda de cada barra, só na página.
- **Retorno, letras:** no card, frase 17 e texto 14; na página, frase 19 e texto 14,5. Botões 46.
- **Miniatura de foto enviada** (RN-265): a mesma da Home (46, raio 10), sem X.
- **Linha que abre e fecha** ("O que aconteceu"): cartão de 54 com setinha para baixo à direita; fechada por padrão.
- **Campo de texto** (`TatuField`, `CampoTexto`): fundo `fill`, rótulo cinza dentro; texto livre com sublinhado de correção, dados sem correção (RN-354).
- **Lista agrupada** (`GrupoLista`/`ItemLista`, `GrupoCartao`): estilo Ajustes do iPhone.
- **Chat** (`TelaChat`, `BalaoChat`, `BarraMensagem`, `CartaoPedidoChat`). Hora dentro do balão (11,5) e risquinhos nas minhas mensagens; balão de três pontinhos e "digitando…" em verde (`onlineTexto`) (RN-372, `design/user/15 - Mensagens/170` a `172`, `design/worker/08 - Mensagens/110` a `112`).
- **Selo de verificado**: selo azul recortado com ✓, o mesmo ao lado do nome do Tatu, dos profissionais e dos clientes (`SeloVerificado`; com o nome, `NomeVerificado`). Nunca uma bolinha lisa. Na lista de Mensagens, só o Tatu tem o selo (RN-115); o das pessoas fica no topo da conversa.
- **Avatar** (`AvatarUsuario`): foto (câmera ou galeria) ou avatar 3D pronto (`assets/avatares/`); sem nenhum, iniciais.
- **Esqueleto** (`BlocoEsqueleto`, `EsqueletoLista`, `EsqueletoChat`): blocos cinza no formato da tela na 1ª vez (RN-355).
- **Abas**: cliente com Início, Atividade, Mensagens e Perfil; profissional com Início, Atividade, Ganhos e Mensagens (Perfil pela foto da Home).

---

## 4. Textos-chave (português)

- Home: "Oi, Ana" (sem conta: "Oi, eu sou o Tatu!" ou "Bom dia!") → "O que está acontecendo?" (os dois dentro da caixa, RN-370) / "Serviço" / "Escolha um serviço" → "Chamar encanador" / "Profissionais ativos perto de você". Não existe mais "Do que você precisa?".
- Busca: "Procurando um profissional" / "Expandindo a busca para sua região…" / "Ninguém ativo nesse momento" / "Cancelar pedido".
- Profissional encontrado: "Aceitar Luiza" / "Ver outro profissional" / "Estimativa na sua região: R$ 80 a R$ 250".
- Chat: "Você aceitou a Luiza. Combinem os detalhes e o valor por aqui." / "Valor combinado" / "Confirmar valor" / "Pedir outro valor".
- Valor: "Luiza enviou um valor" / "Visita R$ 40 · Serviço R$ 150" / "Reservamos agora. Só cobramos no fim." / "Quanto vai custar?" / "Material incluso" / "Você recebe" / "Taxa do Tatu (10%)" / "No seu Pix".
- Cadastro profissional: "Trabalhe com o que você sabe fazer" / "O cadastro leva uns 5 minutos" / "Seus dados" / "Qual é a sua profissão?" / "Escolha até 3 em que você manda muito bem." / "Onde você quer receber?" / "Vamos confirmar que é você" / "Cadastro aprovado!" / "Precisamos de uma nova foto".
