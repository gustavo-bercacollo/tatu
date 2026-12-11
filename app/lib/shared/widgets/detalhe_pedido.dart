import 'package:flutter/material.dart';

import '../../core/theme/tatu_medidas.dart';
import '../../core/theme/tatu_texto.dart';
import 'avatar_iniciais.dart';
import 'estrelas.dart';
import 'grupo_cartao.dart';
import 'linha_do_tempo.dart';
import '../../data/foto_perfil.dart';

/// RN-322 a RN-324: topo do detalhe de um pedido (cliente) ou chamado
/// (profissional): foto, nome e "[profissão] · [dia, hora]"; com
/// [avaliacao], a linha "Sua avaliação" com as estrelas.
class CartaoPessoaPedido extends StatelessWidget {
  const CartaoPessoaPedido({
    super.key,
    required this.nome,
    required this.detalhe,
    this.avaliacao,
    this.foto,
  });

  final String nome;
  final String detalhe;
  final int? avaliacao;

  /// RN-05: foto ou avatar; nulo = as iniciais.
  final FotoPerfil? foto;

  @override
  Widget build(BuildContext context) => GrupoCartao(
    linhas: [
      Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            AvatarIniciais(nome: nome, tamanho: 44, foto: foto),
            const SizedBox(width: TatuMedidas.entreItens),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nome,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(detalhe, style: TatuTexto.nota),
                ],
              ),
            ),
          ],
        ),
      ),
      if (avaliacao != null)
        SizedBox(
          height: TatuMedidas.alturaOpcaoLista,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const Expanded(
                  child: Text('Sua avaliação', style: TextStyle(fontSize: 15)),
                ),
                Estrelas(nota: avaliacao!, tamanho: 18),
              ],
            ),
          ),
        ),
    ],
  );
}

/// RN-322 a RN-324: "O que aconteceu" (título de seção e cartão com a
/// linha do tempo). Sem etapas, não aparece.
class SecaoOQueAconteceu extends StatelessWidget {
  const SecaoOQueAconteceu({
    super.key,
    required this.etapas,
    required this.fim,
  });

  final List<(String, String)> etapas;
  final FimHistorico fim;

  @override
  Widget build(BuildContext context) {
    if (etapas.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: TatuMedidas.entreSecoes),
      child: GrupoCartao(
        titulo: 'O que aconteceu',
        linhas: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 16, 8),
            child: HistoricoPedido(etapas: etapas, fim: fim),
          ),
        ],
      ),
    );
  }
}
