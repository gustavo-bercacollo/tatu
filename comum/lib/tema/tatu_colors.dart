import 'package:flutter/material.dart';

/// Cores do Tatu (docs/guia-de-design.md, seção 2.1).
class TatuColors {
  TatuColors._();

  static const bg = Color(0xFFFFFFFF);
  static const surfaceGrouped = Color(0xFFF2F2F7);
  static const fill = Color(0x1A787880); // 10%: cartões de opção
  static const fillStrong = Color(0x29787880); // 16%
  static const textPrimary = Color(0xFF000000);
  static const textSecondary = Color(0xFF8E8E93);
  static const chevron = Color(0xFFC7C7CC);
  // RN-372: risquinhos de "lida".
  static const risquinhoLida = Color(0xFF5AB8FF); // no balão preto
  static const risquinhoLidaClaro = Color(0xFF0A84FF); // em fundo claro
  static const horaNoPreto = Color(0x9EFFFFFF); // branco 62%
  static const fundoHoraFoto = Color(0x80000000); // pílula sobre a foto

  static const textoApoio = Color(
    0xFF6C6C70,
  ); // textos do retorno: mais escuro, para ler fácil (RN-369)
  static const celula = Color(0xFFEEEEF1); // horário livre (RN-213)
  static const celulaApagada = Color(0xFFFAFAFB); // horário que não dá
  static const codigoApagado = Color(0xFFF5F5F7); // caixas bloqueadas (L2)
  static const codigoPulso = Color(0xCC96969C); // números conferindo (RN-371)
  static const etiquetaFoto = Color(0x8C000000); // "Antes" / "Agora" (RN-362)
  static const textoTerciario = Color(
    0xFFAEAEB2,
  ); // linha de baixo das propostas encolhidas (RN-212)
  static const contornoClaro = Color(
    0xFFD1D1D6,
  ); // contorno das propostas encolhidas (RN-212)
  static const textDisabled = Color(0xFFB0B0B5);
  static const circle = Color(0xFFE4E4E7); // avatar e botões redondos
  static const maisAnexos = Color(
    0xFF6E6E73,
  ); // "+2" nas fotos do Novo chamado (RN-310)
  static const tabBar = Color(0xFFF9F9F9);
  static const tabBarLine = Color(0xFFD9D9DC);
  static const action = Color(0xFF1C1C1E);
  static const onAction = Color(0xFFFFFFFF);
  static const online = Color(0xFF34C759);
  static const onlineSoft = Color(0xFFE8F7EC); // fundo do ícone de sucesso
  static const onlineTexto = Color(0xFF248A3D); // texto verde em fundo claro
  static const verified = Color(0xFF007AFF);
  static const verifiedSoft = Color(
    0xFFEAF2FF,
  ); // fundo azul claro (dica da IA)
  static const warning = Color(0xFFFF9F0A); // também as estrelas
  static const warningSoft = Color(0xFFFFF1DB); // fundo do ícone de atenção
  static const warningTexto = Color(0xFFA85F00); // ícone/texto de atenção
  static const trilho = Color(0xFFE5E5EA); // fundo de seletor e de barras
  static const danger = Color(0xFFFF3B30);

  /// Fundo de erro e do botão de remover.
  static const dangerSoft = Color(0xFFFFE5E5);
  static const dangerTexto = Color(
    0xFFD70015,
  ); // texto vermelho em fundo claro (cartão recusado)

  /// Fundo do teclado numérico (código na porta, RN-39).
  static const teclado = Color(0xFFD1D3D9);
  static const hairline = Color(0x4A3C3C43);
  static const scrim = Color(0x61000000);

  /// Atrás do menu ⋯ do chat (RN-319).
  static const scrimLeve = Color(0x1F000000);

  /// Mapa ilustrativo (até termos o serviço de mapas).
  static const mapaFundo = Color(0xFFE9E9EE);
  static const mapaVerde = Color(0xFFDDEBD9);
  static const mapaAgua = Color(0xFFD5E3EE);
  static const radar = Color(0x1F34C759); // círculos da busca no mapa
  static const appGoogle = Color(0xFF34A853); // ícone do Google Maps
  static const appWaze = Color(0xFF33CCFF); // ícone do Waze
  static const appApple = Color(0xFF5E9BEB); // ícone do Apple Mapas
  static const preferencia = Color(0xFFC2367F); // selo "Só mulheres"
  static const preferenciaSoft = Color(0xFFFCE7F3); // fundo do selo
  static const avisoEscuro = Color(0xFF1C1C1E); // aviso fixo no topo do mapa
  static const avisoEscuroTexto = Color(0xFFAEAEB2); // texto menor nele
  static const ligacaoBotao = Color(
    0xFF3A3A3C,
  ); // Mudo e Viva-voz na ligação (RN-140)

  /// Editor de foto (tela escura).
  static const editorFundo = Color(0xFF2C2C2E);
  static const editorSombra = Color(0xBF2C2C2E); // fora do círculo
  static const previaFundo = Color(
    0xFFF9E6EC,
  ); // arte de exemplo da prévia (mock)
  static const previaArte = Color(0xFFE8608A);
  static const marcaDagua = Color(0x668E8E93); // marca d'água da prévia (RN-99)
  static const sombra = Color(0x2E000000); // sombra de avisos flutuantes
  static const editorTrilho = Color(0xFF48484A);

  // Pílula do aviso no topo (RN-374).
  static const contornoPilula = Color(0x0F000000); // preto 6%
  static const sombraPilula = Color(0x24000000); // preto 14%
}
