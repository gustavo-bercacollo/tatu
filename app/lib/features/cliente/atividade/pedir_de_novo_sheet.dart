import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../core/theme/tatu_colors.dart';
import '../../../core/theme/tatu_medidas.dart';
import '../../../core/theme/tatu_texto.dart';
import '../../../data/chamar_de_novo.dart';
import '../../../data/conversas.dart';
import '../../../data/enderecos.dart';
import '../../../data/exemplos.dart';
import '../../../data/retorno.dart' show diaHora;
import '../../../data/pedidos.dart';
import '../../../shared/widgets/avatar_iniciais.dart';
import '../../../shared/widgets/folha.dart';
import '../../../shared/widgets/opcao_selecionavel.dart';
import '../chamar/chamar.dart';
import '../chamar/conferir_antes.dart';
import '../chamar/procurando_page.dart';
import '../endereco/onde_sheet.dart';
import '../../../data/plano_fixo.dart';
import '../plano_fixo/plano_fixo.dart';

import 'package:clock/clock.dart';

/// RN-176: folha "Pedir de novo": chamar o mesmo profissional (se estiver
/// online) ou qualquer um do serviço. Serviço, descrição e endereço vêm do
/// pedido anterior; o endereço pode ser trocado. RN-177: com a mesma
/// pessoa, o chamado é só dela por 2 min ("Chamando a [nome]").
Future<void> abrirPedirDeNovo(BuildContext context, PedidoConcluido p) async {
  final escolha = await mostrarFolha<(bool, String, bool)>(
    context,
    builder: (_) => _FolhaPedirDeNovo(pedido: p),
  );
  if (escolha == null || !context.mounted) return;
  final (mesmo, endereco, fixo) = escolha;
  // RN-144: "Precisa toda semana? Tornar [nome] fixa".
  if (fixo) {
    return tornarFixo(
      context,
      profissional: p.profissional,
      profissao: p.profissao,
      feminino: p.feminino,
      endereco: p.endereco,
    );
  }
  // Issue #167: sem internet, nem conta a visita nem abre a busca.
  if (!await conferirAntesDeChamar(context) || !context.mounted) return;
  // RN-145: no máximo 2 dias por semana com a mesma pessoa. No app de
  // verdade, a folha já veio do servidor com a resposta.
  if (mesmo &&
      Exemplos.ligados &&
      !planosFixos.pedirAvulso(p.profissional, clock.now())) {
    return mostrarLimiteSemana(context);
  }
  if (mesmo) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProcurandoPage(
          servico: p.servico,
          endereco: endereco,
          distancia: p.endereco == 'À distância',
          direto: p.primeiroNome,
          diretoFeminino: p.feminino,
          descricao: p.descricao,
          deNovo: p,
        ),
      ),
    );
  } else {
    // RN-176: "Chamar qualquer": pedido normal, já preenchido.
    await chamarProfissional(
      context,
      p.servico,
      endereco: endereco,
      distancia: p.endereco == 'À distância',
      descricao: p.descricao,
    );
  }
}

class _FolhaPedirDeNovo extends StatefulWidget {
  const _FolhaPedirDeNovo({required this.pedido});

  final PedidoConcluido pedido;

  @override
  State<_FolhaPedirDeNovo> createState() => _FolhaPedirDeNovoState();
}

class _FolhaPedirDeNovoState extends State<_FolhaPedirDeNovo> {
  /// RN-238: depois de "Sem acordo", a mesma pessoa só a partir daqui.
  late final DateTime? _liberaEm = conversas.chamarDeNovoEm(
    widget.pedido.profissional,
  );

  /// Mesmo profissional (só se estiver online e liberado) ou qualquer um.
  late bool _mesmo = _da;

  /// O que o servidor respondeu (nulo = ainda conferindo).
  ChamarDeNovo? _agora;
  bool get _real => !Exemplos.ligados;
  bool get _online => _real ? _agora?.da ?? false : widget.pedido.online;
  bool get _da => _online && _liberaEm == null;
  bool _tocou = false;

  /// RN-144: "Precisa toda semana?" escolhido (borda só ao tocar).
  bool _fixo = false;
  late String _endereco = widget.pedido.endereco;

  @override
  void initState() {
    super.initState();
    if (!_real) return;
    // O chamado vai para o endereço em uso: o do pedido anterior, se
    // ainda estiver salvo; senão, o atual (é ele que aparece aqui).
    if (_endereco != 'À distância') {
      final salvo = enderecos.salvos
          .where((e) => e.rua == _endereco)
          .firstOrNull;
      if (salvo != null && enderecos.atual?.rua != _endereco) {
        enderecos.usar(salvo);
      }
      _endereco = enderecos.atual?.rua ?? _endereco;
    }
    _conferir();
  }

  Future<void> _conferir() async {
    final r = await conferirChamarDeNovo(
      widget.pedido.profissional,
      onde: widget.pedido.endereco == 'À distância' ? null : enderecos.atual,
    );
    if (!mounted) return;
    setState(() {
      _agora = r ?? const ChamarDeNovo(SituacaoChamar.semResposta);
      if (!_da) _mesmo = false;
      if (_da && !_tocou) _mesmo = true;
    });
  }

  Future<void> _trocarEndereco() async {
    await abrirOndeServico(context);
    if (!mounted) return;
    setState(() => _endereco = enderecos.atual?.rua ?? _endereco);
    if (_real) _conferir().ignore();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.pedido;
    final artigo = p.feminino ? 'a' : 'o';
    final servico = p.servico.toLowerCase();
    final tornarFixoTexto = textoTornarFixo(
      p.profissional,
      p.feminino,
    ).replaceFirst('Tornar ', 'Tornar $artigo ');
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          TatuMedidas.margemCadastro,
          10,
          TatuMedidas.margemCadastro,
          TatuMedidas.base,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AlcaFolha(),
            const SizedBox(height: TatuMedidas.entreSecoes),
            const Text(
              'Pedir de novo',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              [
                p.servico,
                if (p.descricao.trim().isNotEmpty) p.descricao,
              ].join(' · '),
              style: TatuTexto.detalhe,
            ),
            const SizedBox(height: TatuMedidas.entreSecoes),
            // Apagada quando não dá, mas com o motivo sempre legível.
            _Opcao(
              apagada: !_da,
              selecionado: _mesmo && !_fixo,
              onTap: _da
                  ? () => setState(() {
                      _tocou = true;
                      _mesmo = true;
                      _fixo = false;
                    })
                  : _agora?.situacao == SituacaoChamar.limite
                  ? () => mostrarLimiteSemana(context)
                  : null,
              icone: _AvatarStatus(nome: p.profissional, online: _online),
              titulo: 'Chamar $artigo ${p.primeiroNome}',
              detalhe: _liberaEm != null
                  // RN-238: desativado por 24 h depois de "Sem acordo".
                  ? 'Vocês não chegaram a um valor. Você pode chamar '
                        '$artigo ${p.primeiroNome} de novo a partir de '
                        '${diaHora(_liberaEm)}.'
                  : _real
                  ? _agora?.texto ?? 'Conferindo…'
                  : p.online
                  ? 'Online · chega em ${p.chegaEm}'
                  : 'Offline agora',
            ),
            const SizedBox(height: TatuMedidas.entreItens),
            _Opcao(
              selecionado: !_mesmo && !_fixo,
              onTap: () => setState(() {
                _tocou = true;
                _mesmo = false;
                _fixo = false;
              }),
              icone: Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: TatuColors.bg,
                  shape: BoxShape.circle,
                ),
                child: const Icon(TablerIcons.users, size: 22),
              ),
              titulo: 'Chamar qualquer $servico',
              detalhe: 'Quem estiver mais perto',
            ),
            // RN-144: quem chama sempre a mesma pessoa pode tornar o
            // serviço fixo daqui (só sem plano com ela).
            if (planosFixos.planoCom(p.profissional) == null) ...[
              const SizedBox(height: TatuMedidas.entreItens),
              _Opcao(
                selecionado: _fixo,
                onTap: () => setState(() => _fixo = true),
                icone: Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: TatuColors.bg,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(TablerIcons.calendar_repeat, size: 22),
                ),
                titulo: 'Precisa toda semana?',
                detalhe: tornarFixoTexto,
              ),
            ],
            const SizedBox(height: TatuMedidas.entreItens + 4),
            Row(
              children: [
                const Icon(
                  TablerIcons.map_pin,
                  size: 18,
                  color: TatuColors.textSecondary,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(_endereco, style: TatuTexto.detalhe)),
                GestureDetector(
                  onTap: _trocarEndereco,
                  behavior: HitTestBehavior.opaque,
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Text(
                      'Trocar',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: TatuColors.verified,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: TatuMedidas.entreItens + 4),
            FilledButton(
              onPressed: () =>
                  Navigator.of(context)
                      .pop((_mesmo && !_fixo, _endereco, _fixo)),
              child: Text(
                _fixo
                    ? tornarFixoTexto
                    : _mesmo
                    ? 'Chamar $artigo ${p.primeiroNome}'
                    : 'Chamar qualquer $servico',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Opcao extends StatelessWidget {
  const _Opcao({
    required this.selecionado,
    required this.onTap,
    required this.icone,
    required this.titulo,
    required this.detalhe,
    this.apagada = false,
  });

  final bool apagada;

  final bool selecionado;
  final VoidCallback? onTap;
  final Widget icone;
  final String titulo;
  final String detalhe;

  @override
  Widget build(BuildContext context) {
    return OpcaoSelecionavel(
      selecionado: selecionado,
      rotulo: titulo,
      onTap: onTap ?? () {},
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Opacity(opacity: apagada ? 0.5 : 1, child: icone),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      titulo,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: apagada ? TatuColors.textSecondary : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detalhe,
                    style: apagada
                        ? TatuTexto.nota.copyWith(color: TatuColors.textPrimary)
                        : TatuTexto.nota,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Opacity(
              opacity: apagada ? 0.5 : 1,
              child: BolinhaEscolha(selecionado: selecionado),
            ),
          ],
        ),
      ),
    );
  }
}

/// Iniciais com a bolinha de online (verde) ou offline (cinza).
class _AvatarStatus extends StatelessWidget {
  const _AvatarStatus({required this.nome, required this.online});

  final String nome;
  final bool online;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 44,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AvatarIniciais(nome: nome, tamanho: 44, foto: conversas.fotoDe(nome)),
          Positioned(
            right: -1,
            bottom: 0,
            child: Container(
              width: 13,
              height: 13,
              decoration: BoxDecoration(
                color: online ? TatuColors.online : TatuColors.textSecondary,
                shape: BoxShape.circle,
                border: Border.all(color: TatuColors.bg, width: 2),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
