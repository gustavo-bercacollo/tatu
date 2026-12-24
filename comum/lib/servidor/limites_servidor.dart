import 'dart:convert';
import 'dart:math';

/// RN-344 a RN-353: avisos de limite que vêm do servidor (HTTP 429, código
/// do aviso na mensagem e `libera_em` no detalhe). Textos das regras
/// (tabela "Quando cada aviso aparece"); `[hora]` vira a hora de Brasília.
const textosLimite = {
  'muitas_acoes': 'Muitas ações seguidas. Tente em 1 minuto.',
  'muitos_codigos':
      'Muitos códigos pedidos. Peça outro às [hora]. O último código que '
      'enviamos ainda vale.',
  // #368 (RN-373).
  'muitas_trocas_email':
      'Você já trocou de e-mail 3 vezes. Tente de novo em [dia].',
  'muitos_pedidos': 'Muitos pedidos seguidos. Tente de novo às [hora].',
  'pedidos_abertos':
      'Você já tem 3 pedidos abertos. Termine ou cancele um deles para fazer '
      'outro pedido.',
  'muitas_mensagens':
      'Muitas mensagens seguidas. Espere alguns segundos para mandar a '
      'próxima.',
  'mensagens_do_dia': 'Muitas mensagens hoje. Você pode mandar mais amanhã.',
  'muitos_arquivos': 'Muitos arquivos seguidos. Tente de novo às [hora].',
  'arquivos_do_chat': 'Este chat chegou ao limite de 100 arquivos.',
  'arquivos_do_dia': 'Você enviou muitos arquivos hoje. Tente amanhã.',
  'muitos_contatos':
      'Muitos contatos adicionados hoje. Por segurança, dá para adicionar '
      'outro amanhã.',
  'muitos_enderecos':
      'Muitos endereços salvos seguidos. Tente de novo às [hora].',
  'muitas_trocas_online':
      'Você ligou e desligou muitas vezes. Tente de novo às [hora].',
  'muitas_alteracoes_cadastro':
      'Muitas alterações seguidas. Tente de novo às [hora].',
  'muitos_envios_verificacao': 'Você já enviou 5 vezes hoje. Tente amanhã.',
  'muitas_fotos_perfil': 'Você trocou a foto muitas vezes hoje. Tente amanhã.',
  'muitas_tentativas_cpf': 'Muitas tentativas. Tente em 15 minutos.',
  'consultas_cpf': 'Muitas consultas de CPF hoje. Tente amanhã.',
  // #231 (RN-173).
  // #235 (RN-256).
  'muitas_perguntas_ia':
      'Muitas perguntas à IA hoje. Escolha o serviço na lista.',
  'muitas_sugestoes':
      'Você já enviou 5 sugestões hoje. Obrigado! Mande mais amanhã.',
  // #229 (RN-359).
  'muitas_mudancas_profissoes':
      'Você já mudou suas profissões 3 vezes nos últimos 30 dias. Pode mudar '
      'de novo em [data].',
  'profissao_em_servico':
      'Você tem um serviço em andamento desta profissão. Termine antes de '
      'remover.',
};

/// Dia de Brasília ("15/01").
String dataBrasilia(DateTime d) {
  final b = d.toUtc().subtract(const Duration(hours: 3));
  return '${b.day.toString().padLeft(2, '0')}/'
      '${b.month.toString().padLeft(2, '0')}';
}

const _meses = [
  'janeiro',
  'fevereiro',
  'março',
  'abril',
  'maio',
  'junho',
  'julho',
  'agosto',
  'setembro',
  'outubro',
  'novembro',
  'dezembro',
];

/// Dia de Brasília por extenso ("22 de janeiro").
String diaBrasilia(DateTime d) {
  final b = d.toUtc().subtract(const Duration(hours: 3));
  return '${b.day} de ${_meses[b.month - 1]}';
}

/// Hora de Brasília ("14:35"), que é a do aviso (RN-344: "no dia" vai de
/// 00:00 a 23:59 de Brasília, UTC−3 o ano todo).
String horaBrasilia(DateTime d) {
  final b = d.toUtc().subtract(const Duration(hours: 3));
  return '${b.hour.toString().padLeft(2, '0')}:'
      '${b.minute.toString().padLeft(2, '0')}';
}

/// Meia-noite de hoje em Brasília (início do "no dia").
DateTime inicioDoDiaBrasilia(DateTime agora) {
  final b = agora.toUtc().subtract(const Duration(hours: 3));
  return DateTime.utc(b.year, b.month, b.day).add(const Duration(hours: 3));
}

/// Texto do aviso [codigo], com a hora em que libera. Sem hora, a frase
/// sem o "às [hora]" vira "mais tarde".
String textoLimite(String codigo, DateTime? liberaEm) {
  final t = textosLimite[codigo] ?? textosLimite['muitas_acoes']!;
  if (t.contains('[dia]')) {
    return liberaEm == null
        ? t.replaceAll('em [dia]', 'mais tarde')
        : t.replaceAll('[dia]', diaBrasilia(liberaEm));
  }
  if (t.contains('[data]')) {
    return liberaEm == null
        ? t.replaceAll('em [data]', 'mais tarde')
        : t.replaceAll('[data]', dataBrasilia(liberaEm));
  }
  if (!t.contains('[hora]')) return t;
  return liberaEm == null
      ? t.replaceAll('às [hora]', 'mais tarde')
      : t.replaceAll('[hora]', horaBrasilia(liberaEm));
}

/// Lê o corpo de uma resposta 429 do banco: (código, libera_em).
(String, DateTime?) lerLimite(String corpo) {
  String codigo = 'muitas_acoes';
  DateTime? libera;
  try {
    final j = jsonDecode(corpo) as Map;
    final m = j['message'];
    if (m is String && textosLimite.containsKey(m)) codigo = m;
    final d = j['details'];
    if (d is String && d.isNotEmpty) {
      final l = (jsonDecode(d) as Map)['libera_em'];
      if (l is String) libera = DateTime.tryParse(l);
    }
  } catch (_) {}
  return (codigo, libera);
}

final _sorteio = Random.secure();

/// RN-352: chave única de uma ação (uuid v4). Gerada no toque e reaproveitada
/// se a mesma ação for mandada de novo: o servidor cria uma vez só.
String novaChave() {
  final b = List<int>.generate(16, (_) => _sorteio.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}
