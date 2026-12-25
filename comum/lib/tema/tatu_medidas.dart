/// Medidas padrão do Tatu. Toda tela usa estes valores; nada de números
/// soltos de margem, raio ou altura nas telas.
class TatuMedidas {
  TatuMedidas._();

  // Margens laterais
  static const margem = 20.0; // telas internas, Home, Perfil, folhas
  static const margemCadastro = 24.0; // entrada e cadastro (guia de design)

  // Respiro vertical das telas
  static const topo = 20.0; // acima do botão de voltar / topo
  static const base = 24.0; // abaixo do último botão

  // Espaços entre blocos
  static const entreItens = 12.0; // campos e cartões seguidos
  static const entreSecoes = 24.0; // seções (ex.: lista → botão tracejado)
  static const tituloSecao = 8.0; // título em maiúsculas → cartão

  // Raios
  static const raioCartao = 18.0; // cartões, listas agrupadas, caixas
  static const raioCampo = 16.0; // campos de texto e busca
  static const raioOpcao = 22.0; // cartões grandes de escolha (Boas-vindas)
  static const raioFolha = 30.0; // topo das folhas
  static const raioCodigo = 14.0; // caixinhas do código
  static const raioBalao = 10.0; // "Colar" embaixo das caixas (RN-371)
  static const raioCaixa =
      14.0; // caixinhas de dados (nota, serviços, estimativa)
  static const raioSegmento = 12.0; // seletor Recebidas/Enviadas

  // Tela do código (RN-371): 6 caixas, 3 + 3.
  static const vaoCodigo = 8.0;
  static const vaoMeioCodigo = 18.0;
  static const ateCaixasCodigo = 36.0; // do e-mail até as caixas
  static const ateLinhaCodigo = 18.0; // das caixas até a linha
  static const larguraCursorCodigo = 2.0;
  static const alturaCursorCodigo = 26.0;
  static const alturaColar = 40.0; // balão "Colar"
  static const alturaPilulaColar = 44.0; // "Colar código"
  static const acimaTeclado = 20.0;
  static const areaToque = 48.0; // mínimo para o dedo

  // Folha em passos (RN-373, trocar o e-mail). Os passos têm a mesma altura.
  static const topoAlca = 10.0; // topo da folha → alça
  static const ateBarraFolha = 18.0; // alça → barrinhas
  static const ateTituloFolha = 20.0; // barrinhas → título
  static const ateCampoFolha = 22.0; // título → campo
  static const ajudaCampo = 42.0; // campo → botão, com o texto no meio
  static const baseCodigoFolha = 16.0; // linha do código → fim da folha
  static const basePilulaFolha = 28.0; // "Colar código" → fim da folha
  static const saidaPasso = 40.0; // quanto anda o passo que sai
  static const entradaPasso = 44.0; // de onde vem o que entra

  // Alturas
  static const alturaBotao = 56.0;
  static const alturaBotaoMenor = 48.0; // "Ligar 193" (RN-260)
  static const alturaCampo = 62.0;
  static const alturaBusca = 48.0;
  static const alturaDescricao =
      150.0; // caixa de texto grande (sugestão, relatos)

  // Home do cliente (RN-370)
  static const homeVao = 32.0; // topo → caixa → Serviço; chips → card
  static const homeVaoMenor = 24.0; // os mesmos, sem conta ou em tela baixa
  static const homeTelaBaixa = 700.0; // altura que conta como tela baixa
  static const homeAlturaCaixa = 172.0; // caixa "O que está acontecendo?"
  static const homeTextoCaixa = 20.0; // borda da caixa → texto
  static const homeBotoesCaixa = 16.0; // borda da caixa → botões
  static const homeServicoChips = 18.0; // "Serviço" → chips
  static const alturaChip = 38.0;
  static const alturaChipPequeno = 34.0; // botões dentro de cartões
  static const alturaBotaoCartao =
      44.0; // botão preto dentro de cartão (RN-130)
  static const alturaLinha = 52.0;
  static const alturaCardAtivo = 108.0; // RN-273: 1, 2 ou 3 cards, mesma altura
  static const avatarProposta = 32.0; // card do plano no chat (RN-211)
  static const avatarPropostaPequeno = 26.0; // proposta encolhida (RN-212)
  static const diaSemana = 30.0; // bolinhas D S T Q Q S S do plano (RN-211)
  static const bolinhaRodada = 8.0; // ● ○ ○ da rodada (RN-211)
  static const alturaHorario =
      38.0; // quadradinho da grade de horários (RN-213)
  static const raioHorario = 10.0; // quadradinho da grade (RN-213)
  static const larguraDiaGrade = 94.0; // coluna dos dias na grade (RN-213)
  static const alturaCaixaHora = 40.0; // "9h" nas folhas do retorno (RN-213)
  static const alturaCaixaDia =
      52.0; // "Sáb 28" e "Manhã 8h–12h" (RN-213/RN-214)
  static const larguraCaixaDia = 61.0; // "Sáb 28" (RN-213/RN-214)
  static const raioCaixaHora = 12.0; // caixas de dia, período e hora (RN-213)
  static const alturaVisitaPlano = 52.0; // quadradinho da visita paga (RN-233)
  static const raioVisitaPlano = 12.0; // quadradinho da visita paga (RN-233)
  static const seloPequeno = 16.0; // selos no card de quem aceitou (RN-219)
  static const seloCartao = 36.0; // selo no card do perfil (RN-219)
  static const seloGrande = 40.0; // "Seus selos" do profissional (RN-219)
  static const raioSelo = 10.0; // selos "até 13:29" e "Confirmado" (RN-312)
  static const qrPix = 190.0; // QR code da folha "Pagar com Pix" (RN-224)
  static const iconeProfissaoSelecao =
      52.0; // quadrado cinza na seleção (RN-227)
  static const iconeProfissaoCard =
      40.0; // círculo cinza em cards e listas (RN-227)
  // Tela da região do cadastro (RN-276): cartão grande, cartão por caso e
  // duas profissões no mesmo cartão.
  static const iconeRegiao = 48.0;
  static const iconeRegiaoMenor = 44.0;
  static const iconeRegiaoPar = 32.0;
  static const iconeProfissaoTexto = 16.0; // junto de texto (RN-227)
  static const relogioEspera = 52.0; // relógio dos 3 min no painel (RN-302)
  static const relogioEsperaPequeno = 20.0; // relógio na faixa preta (RN-303)
  static const alturaFaixaEspera = 44.0;
  static const alturaFaixaEscolha =
      56.0; // faixa "Encontramos a Luiza" (RN-307)
  static const avatarFaixa = 32.0; // foto/ícone na faixa do Início (RN-307)
  static const miniaturaChamado = 74.0; // fotos no Novo chamado (RN-310)
  static const pontoBuscando =
      40.0; // ponto verde da busca na Atividade (RN-311)
  static const relogioFaixa = 24.0; // anel do relógio na faixa (RN-307) // faixa "Aguardando a Ana" (RN-303)
  static const iconeProfissaoLinha =
      30.0; // círculos sobrepostos na linha do Início (RN-11)
  static const alturaOpcaoLista = 46.0; // motivos de denúncia (RN-133)
  static const larguraMenu = 244.0; // menu ⋯ do chat (RN-319)
  static const separadorMenu =
      8.0; // faixa cinza entre os grupos do menu (RN-319)
  static const botaoTopo = 36.0; // voltar e ⋯ no topo
  static const alturaSegmento = 36.0;
  static const alturaSegmentoPequeno = 28.0; // "No local | À distância"
  static const larguraSegmentoPequeno = 196.0;

  /// Largura máxima do conteúdo (no computador a tela não estica).
  static const larguraMax = 430.0;

  /// Até onde a tela cede para o lado ao arrastar (`Elastico`, #433).
  static const elasticoLado = 60.0;

  // Avatares e foto do perfil
  static const avatarPerfil = 76.0; // topo do Perfil
  static const avatarGrande = 124.0; // prévia em "Escolha um avatar"
  static const avatarOpcao = 80.0; // cada avatar para escolher (3 por fileira)
  static const aroAvatar = 3.0; // aro preto do avatar escolhido
  static const circuloRecorte = 300.0; // círculo de "Ajustar foto"
  static const quadradoFoto = 64.0; // quadrado tracejado de foto (contestação)

  // Acompanhar o profissional (RN-165) e código na porta (RN-39)
  static const avatarAcompanhar = 48.0; // cartão do profissional no mapa
  static const marcadorMapa = 40.0; // foto da pessoa no mapa
  static const linhaRota = 5.0; // espessura da rota no mapa (#262)
  static const botaoCirculo = 44.0; // Mensagem e Ligar no cartão
  static const codigoDigitarAltura = 76.0; // caixas onde o profissional digita
  static const teclaAltura = 58.0; // teclado numérico
  static const botaoRedondo = 44.0; // mensagem e ligar, na tela do código
  static const raioTecla = 8.0;

  /// RN-206: parte de baixo do card da visita do plano (barra do mês ou
  /// etapas): a mesma altura nos dois estados.
  static const progressoCartao = 46.0;

  /// RN-207: parte de baixo do card do retorno (data e dica, ou etapas):
  /// a mesma altura nos dois estados.
  static const progressoRetorno = 62.0;

  /// RN-206: selo de repetição no canto da foto.
  static const seloFoto = 18.0;

  /// Mínimo da linha da lista que fica para o valor à direita: o rótulo
  /// ("Profissões") cabe inteiro e o valor longo ganha "…".
  static const fracaoValorLinha = 0.3;

  // RN-355: esqueleto cinza da primeira vez e carregando discreto.
  static const linhaEsqueleto = 14.0; // uma linha de texto
  static const fotoEsqueleto = 44.0; // foto da linha de lista
  static const balaoEsqueleto = 40.0; // balão do chat

  // RN-372: risquinhos e "digitando…".
  static const risquinho = 16.0;
  static const risquinhoLista = 17.0;
  static const alturaHoraFoto = 22.0; // pílula da hora sobre a foto
  static const larguraDigitando = 68.0;
  static const alturaDigitando = 44.0;
  static const pontoDigitando = 8.0;
  static const vaoDigitando = 5.0;
  static const entreLinhas = 8.0; // entre as linhas de texto
  static const duracaoBrilho = Duration(
    milliseconds: 1500,
  ); // uma passada do brilho
  static const linhaCarregando = 2.0; // linha fina do topo
  static const cartaoEsqueleto = 112.0; // card "Agora perto de você"
  static const avatarTopo = 36.0; // foto do topo da Home (AvatarUsuario)

  // Retorno em um card só (RN-207, RN-213, RN-362, RN-363)
  static const larguraDiaPopup = 88.0; // coluna do dia no pop-up de horário
  static const alturaCelula = 44.0; // quadradinho e hora do pop-up
  static const vaoCelula = 6.0;
  static const larguraHora = 52.0; // "9h" no pop-up
  static const alturaBarrinha = 4.0; // barrinhas das etapas
  static const vaoBarrinhas = 6.0;
  static const vaoMiniaturas = 10.0; // fotos de agora (RN-265)
  static const alturaBotaoRetorno = 46.0; // botão no card e na página
  static const larguraCodigo = 58.0; // caixinha do código no card
  static const alturaCodigo = 60.0;
  static const fotoProblema = 56.0; // foto do problema
  static const fotoPedidoRetorno = 60.0; // fotos em "O que deu errado?"
  static const alturaFotoPronto = 150.0; // foto que o profissional tirou
  static const alturaFotoAntes = 112.0; // "Antes" e "Agora"

  /// #287: ida (ou volta) do pulso dos anéis do mapa do profissional.
  static const duracaoPulsoMapa = Duration(milliseconds: 1800);

  // Aviso no topo (RN-374): pílula branca no meio da tela.
  static const topoPilula = 10.0; // barra do celular → pílula
  static const larguraPilula = 340.0; // no máximo
  static const raioPilula = 27.0;
  static const iconePilula = 30.0;
  static const glifoPilula = 19.0;
  static const fotoPilula = 36.0; // mensagem (RN-360)
  static const vaoPilula = 10.0; // ícone → texto
  static const descidaPilula = 110.0;
  static const aparecePilula = Duration(milliseconds: 120);

  /// Desfoque 30 do desenho (no Flutter, a mesma sombra pede 25).
  static const desfoquePilula = 25.0;
}
