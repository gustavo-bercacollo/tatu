import 'package:flutter/material.dart';

import 'tatu_colors.dart';

/// Estilos de texto padrão do Tatu (medidos nos desenhos). Usar estes em vez
/// de tamanhos soltos nas telas.
class TatuTexto {
  TatuTexto._();

  /// Endereço no topo da Home: um pouco menor e levemente transparente,
  /// para não roubar o destaque de "O que está acontecendo?".
  static const endereco = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: Color(0xD9000000), // preto a 85%
  );

  /// "O que está acontecendo?", dentro da caixa da Home (RN-370).
  static const perguntaCaixa = TextStyle(
    fontSize: 21,
    height: 27 / 21,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.4,
    color: TatuColors.textoApoio,
  );

  /// "Oi, Ana", no mesmo lugar da pergunta (RN-370).
  static const oiCaixa = TextStyle(
    fontSize: 21,
    height: 27 / 21,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.4,
    color: TatuColors.textPrimary,
  );

  /// Pergunta da IA na Home ("Qual destes resolve?", RN-257).
  static const pergunta = TextStyle(fontSize: 17, fontWeight: FontWeight.w700);

  /// Nome de uma opção em cartão (profissão possível).
  static const opcao = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);

  /// Título grande de aba (ex.: "Atividade").
  static const tituloGrande = TextStyle(
    fontSize: 34,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.8,
  );

  /// Título das telas do retorno ("O que deu errado?").
  static const tituloPagina = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.7,
  );

  /// Título de folha e de estado vazio.
  static const tituloFolha = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
  );

  /// Texto explicativo de folhas e estados vazios (centralizado).
  static const corpo = TextStyle(
    fontSize: 15,
    height: 1.4,
    color: TatuColors.textSecondary,
  );

  /// Retorno (RN-207, RN-362): a frase do estado e o texto embaixo dela, no
  /// card e na página.
  static const fraseCard = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.25,
    height: 22 / 17,
  );
  static const frasePagina = TextStyle(
    fontSize: 19,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    height: 24 / 19,
  );
  static const apoioCard = TextStyle(
    fontSize: 14,
    letterSpacing: -0.1,
    height: 19.5 / 14,
    color: TatuColors.textoApoio,
  );
  static const apoioPagina = TextStyle(
    fontSize: 14.5,
    letterSpacing: -0.1,
    height: 20.5 / 14.5,
    color: TatuColors.textoApoio,
  );

  /// Embaixo das fotos de agora (RN-265).
  static const legendaFoto = TextStyle(
    fontSize: 12.5,
    letterSpacing: 0,
    color: TatuColors.textoApoio,
  );

  /// "O que deu errado?" e pop-ups do retorno.
  static const frase = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    height: 1.2,
  );
  static const apoio = TextStyle(
    fontSize: 15,
    height: 1.4,
    color: TatuColors.textoApoio,
  );
  static const apoioMenor = TextStyle(
    fontSize: 13,
    height: 1.4,
    color: TatuColors.textoApoio,
  );

  /// Linha cinza de detalhe (ex.: "Vence 08/28", "Oi, Ana", "4,8 · 23 pedidos").
  static const detalhe = TextStyle(
    fontSize: 15,
    color: TatuColors.textSecondary,
  );

  /// Título dos passos de uma folha (RN-373).
  static const tituloPasso = TextStyle(
    fontSize: 26,
    height: 32 / 26,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.6,
  );

  /// Ajuda ou erro embaixo de um campo (RN-373).
  static const ajudaCampo = TextStyle(
    fontSize: 14,
    height: 20 / 14,
    color: TatuColors.textoApoio,
  );

  /// Tela do código (RN-371).
  static const apoioCodigo = TextStyle(
    fontSize: 15,
    height: 22 / 15,
    letterSpacing: -0.1,
    color: TatuColors.textoApoio,
  );
  static const destinoCodigo = TextStyle(
    fontSize: 15,
    height: 22 / 15,
    letterSpacing: -0.1,
    fontWeight: FontWeight.w600,
    color: TatuColors.textPrimary,
  );
  static const linhaCodigo = TextStyle(
    fontSize: 14,
    height: 20 / 14,
    letterSpacing: -0.1,
    color: TatuColors.textoApoio,
  );
  static const numeroCodigo = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w600,
    color: TatuColors.textPrimary,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// Comentário de avaliação nos cartões.
  static const comentario = TextStyle(fontSize: 16, height: 1.35);

  /// Título de grupo numa lista (ex.: "Novembro", "Em andamento").
  static const grupo = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: TatuColors.textSecondary,
  );

  /// Avisos e dicas pequenas (cadeado, "Toque para editar"…).
  /// Legenda pequena cinza (ex.: "Transcrito do áudio · confira").
  static const legenda = TextStyle(
    fontSize: 12,
    color: TatuColors.textSecondary,
  );

  /// RN-372: a hora dentro do balão.
  static const horaBalao = TextStyle(fontSize: 11.5);

  /// "digitando…" embaixo do nome, no topo da conversa.
  static const digitando = TextStyle(
    fontSize: 13,
    height: 1.35,
    fontWeight: FontWeight.w500,
    color: TatuColors.onlineTexto,
  );

  static const nota = TextStyle(
    fontSize: 13,
    height: 1.35,
    color: TatuColors.textSecondary,
  );

  /// Título de seção em maiúsculas (ex.: SALVOS, CONTA).
  static const secao = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.4,
    color: TatuColors.textSecondary,
  );

  /// RN-39: código da porta no app do cliente ("4 8 2 1").
  static const codigo = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w800,
    letterSpacing: 12,
    height: 1.1,
  );

  /// RN-312: valor no card do chat ("R$ 445,00": moeda e centavos menores).
  static const valorGrande = TextStyle(
    fontSize: 44,
    fontWeight: FontWeight.w700,
    letterSpacing: -1.5,
    height: 1,
  );
  static const valorPequeno = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    height: 1,
  );

  /// Selo pequeno do card do valor ("até 13:29", "Confirmado").
  static const selo = TextStyle(fontSize: 13, fontWeight: FontWeight.w600);

  /// Dígito nas caixas e no teclado numérico do profissional.
  static const digito = TextStyle(fontSize: 28, fontWeight: FontWeight.w700);
  static const tecla = TextStyle(fontSize: 26, fontWeight: FontWeight.w400);

  /// Pílula do aviso no topo (RN-374).
  static const tituloAviso = TextStyle(
    fontSize: 15,
    height: 20 / 15,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
    color: TatuColors.textPrimary,
  );
  static const textoAviso = TextStyle(
    fontSize: 13,
    height: 17 / 13,
    letterSpacing: 0,
    color: TatuColors.textoApoio,
  );
}
