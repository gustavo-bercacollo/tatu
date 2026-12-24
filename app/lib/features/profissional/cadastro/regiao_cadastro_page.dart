import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/caso_regiao.dart';
import '../../../data/profissional.dart';
import '../../../shared/widgets/barrinhas_cadastro.dart';
import '../../../shared/widgets/cadastro_scaffold.dart';
import '../../../shared/widgets/icone_profissao.dart';
import '../../../shared/widgets/perto_de_voce.dart' show plural;
import 'especialidades_page.dart';

/// T2 a T11 · RN-276: como está a região para as profissões escolhidas. É
/// só informação: continua na barrinha dos serviços e nada é tocável.
class RegiaoCadastroPage extends StatefulWidget {
  const RegiaoCadastroPage({super.key});

  @override
  State<RegiaoCadastroPage> createState() => _RegiaoCadastroPageState();
}

class _RegiaoCadastroPageState extends State<RegiaoCadastroPage> {
  /// Decidido ao abrir: a tela não troca de título enquanto a pessoa lê.
  late final _casos = casosDaRegiao([
    for (final p in profissional.profissoes) p.nome,
  ]);

  String get _titulo => switch (_casos.first.$1) {
    CasoRegiao.concorrenciaZero => 'Chegue primeiro\nna sua região',
    CasoRegiao.pertoDeCasa => 'Trabalhe\nperto de casa',
    CasoRegiao.distancia => 'Trabalhe\nde onde quiser',
  };

  String get _subtitulo {
    if (_casos.length > 1) return 'Veja como está cada profissão.';
    final (caso, nomes) = _casos.single;
    if (nomes.length > 1) {
      return 'Nas ${nomes.length} profissões que você escolheu.';
    }
    final p = nomes.single;
    return switch (caso) {
      CasoRegiao.concorrenciaZero => 'Ainda não tem ${plural(p, 1)} por aqui.',
      CasoRegiao.pertoDeCasa => 'Chamados de ${_noMeio(p)} na sua região.',
      CasoRegiao.distancia => '$p, à distância.',
    };
  }

  @override
  Widget build(BuildContext context) => CadastroScaffold(
    passo: ParteCadastro.regiao,
    titulo: _titulo,
    subtitulo: _subtitulo,
    botao: 'Cadastrar',
    onBotao: () => Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const EspecialidadesPage(indice: 0)),
    ),
    children: _casos.length == 1
        ? [
            _CartaoGrande(_casos.single.$1, _casos.single.$2),
            const SizedBox(height: TatuMedidas.entreSecoes),
            const _Linha(
              TablerIcons.clock,
              'Você escolhe quando trabalha',
              'Fica online só quando quiser',
            ),
            const _Linha(
              TablerIcons.lock,
              'O valor fica reservado',
              'Assim que o cliente confirma',
            ),
            _Linha(
              TablerIcons.wallet,
              'Você recebe no Pix',
              'Já sem a taxa de ${(taxaTatu * 100).round()}%. '
                  'Gorjeta é toda sua',
            ),
          ]
        : [
            for (final (caso, nomes) in _casos) ...[
              _CartaoCaso(caso, nomes),
              const SizedBox(height: TatuMedidas.entreItens),
            ],
          ],
  );
}

/// "encanador", "DJ e som": o nome da profissão no meio da frase.
String _noMeio(String p) => p.startsWith('DJ') ? p : p.toLowerCase();

/// "Encanador, pintor e diarista".
String _juntos(List<String> nomes) {
  final n = [nomes.first, for (final p in nomes.skip(1)) _noMeio(p)];
  if (n.length == 1) return n.single;
  return '${n.sublist(0, n.length - 1).join(', ')} e ${n.last}';
}

/// T2, T3, T5, T6 e T11: um caso só para tudo o que a pessoa escolheu.
class _CartaoGrande extends StatelessWidget {
  const _CartaoGrande(this.caso, this.nomes);

  final CasoRegiao caso;
  final List<String> nomes;

  @override
  Widget build(BuildContext context) {
    final (titulo, texto) = switch (caso) {
      CasoRegiao.concorrenciaZero => (
        'Concorrência zero',
        'Quando alguém pedir, o chamado vai direto para você.',
      ),
      CasoRegiao.pertoDeCasa => (
        'Você escolhe até onde vai',
        'De 2 a 20 km. Só chega chamado dentro da distância que você '
            'escolher.',
      ),
      CasoRegiao.distancia => (
        'Clientes do Brasil todo',
        'Você atende pelo app, sem sair de casa.',
      ),
    };
    return Container(
      padding: const EdgeInsets.all(TatuMedidas.margem),
      decoration: BoxDecoration(
        color: TatuColors.surfaceGrouped,
        borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Row(
              spacing: 8,
              children: [
                for (final p in nomes)
                  IconeProfissaoCirculo(
                    p,
                    fundo: TatuColors.bg,
                    tamanho: TatuMedidas.iconeRegiao,
                  ),
              ],
            ),
          ),
          const SizedBox(height: TatuMedidas.entreItens + 4),
          if (nomes.length > 1) ...[
            Text(_juntos(nomes), style: TatuTexto.nota),
            const SizedBox(height: 2),
          ],
          Text(titulo, style: TatuTexto.tituloFolha),
          const SizedBox(height: 6),
          Text(
            texto,
            style: TatuTexto.corpo.copyWith(color: TatuColors.textoApoio),
          ),
        ],
      ),
    );
  }
}

/// T8 e T9: um cartão por caso, quando as profissões são diferentes.
class _CartaoCaso extends StatelessWidget {
  const _CartaoCaso(this.caso, this.nomes);

  final CasoRegiao caso;
  final List<String> nomes;

  @override
  Widget build(BuildContext context) {
    final (titulo, texto) = switch (caso) {
      CasoRegiao.concorrenciaZero => (
        'Concorrência zero',
        'O chamado vai direto para você',
      ),
      CasoRegiao.pertoDeCasa => (
        'Trabalhe perto de casa',
        'Você escolhe até onde vai',
      ),
      CasoRegiao.distancia => (
        'Clientes do Brasil todo',
        'Você atende pelo app, sem sair de casa',
      ),
    };
    return Container(
      padding: const EdgeInsets.all(TatuMedidas.entreItens + 4),
      decoration: BoxDecoration(
        color: TatuColors.surfaceGrouped,
        borderRadius: BorderRadius.circular(TatuMedidas.raioCartao),
      ),
      child: Row(
        children: [
          ExcludeSemantics(child: _icones()),
          const SizedBox(width: TatuMedidas.entreItens),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_juntos(nomes), style: TatuTexto.nota),
                const SizedBox(height: 2),
                Text(
                  titulo,
                  style: TatuTexto.tituloFolha.copyWith(fontSize: 21),
                ),
                const SizedBox(height: 2),
                Text(
                  texto,
                  style: TatuTexto.nota.copyWith(
                    fontSize: 14,
                    color: TatuColors.textoApoio,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Uma profissão no centro ou duas em diagonal (3 nunca chegam aqui:
  /// seriam um caso só).
  Widget _icones() {
    if (nomes.length == 1) {
      return SizedBox(
        width: TatuMedidas.iconeRegiao,
        child: Center(
          child: IconeProfissaoCirculo(
            nomes.single,
            fundo: TatuColors.bg,
            tamanho: TatuMedidas.iconeRegiaoMenor,
          ),
        ),
      );
    }
    return SizedBox(
      width: TatuMedidas.iconeRegiao,
      height: TatuMedidas.iconeRegiao + 8,
      child: Stack(
        children: [
          for (final (i, p) in nomes.indexed)
            Align(
              alignment: i == 0 ? Alignment.topLeft : Alignment.bottomRight,
              child: IconeProfissaoCirculo(
                p,
                fundo: TatuColors.bg,
                tamanho: TatuMedidas.iconeRegiaoPar,
              ),
            ),
        ],
      ),
    );
  }
}

/// Ícone num círculo cinza, título e detalhe.
class _Linha extends StatelessWidget {
  const _Linha(this.icone, this.titulo, this.texto);

  final IconData icone;
  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Row(
      children: [
        Container(
          width: TatuMedidas.iconeProfissaoCard,
          height: TatuMedidas.iconeProfissaoCard,
          decoration: const BoxDecoration(
            color: TatuColors.surfaceGrouped,
            shape: BoxShape.circle,
          ),
          child: Icon(icone, size: 20),
        ),
        const SizedBox(width: TatuMedidas.entreItens),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titulo, style: TatuTexto.opcao),
              Text(texto, style: TatuTexto.nota),
            ],
          ),
        ),
      ],
    ),
  );
}
