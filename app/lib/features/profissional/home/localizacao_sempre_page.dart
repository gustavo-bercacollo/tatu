import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/localizacao_fundo.dart';
import '../../../core/theme/tatu_colors.dart';
import '../../../shared/widgets/tela_permissao.dart';

/// RN-337: na primeira vez que fica online (só no app do Android), explica
/// e pede a localização "Permitir sempre". Depois disso, nunca mais.
Future<void> explicarLocalizacaoSempre(BuildContext context) async {
  final f = localizacaoFundo;
  if (!f.possivel || await f.temSempre() || await f.jaExplicou()) return;
  await f.marcarExplicado();
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const LocalizacaoSemprePage()),
  );
}

class LocalizacaoSemprePage extends StatelessWidget {
  const LocalizacaoSemprePage({super.key});

  @override
  Widget build(BuildContext context) {
    return TelaPermissao(
      icone: const IconePermissao(
        TablerIcons.map_pin,
        cor: TatuColors.textPrimary,
      ),
      titulo: 'Para receber chamados com o app fechado',
      texto:
          'Permita a localização "Permitir sempre".\n'
          'Ela só é usada enquanto você está online.',
      principal: 'Permitir sempre',
      onPrincipal: () async {
        await localizacaoFundo.pedirSempre();
        if (context.mounted) Navigator.of(context).pop();
      },
      alternativa: 'Agora não',
      onAlternativa: () => Navigator.of(context).pop(),
    );
  }
}
