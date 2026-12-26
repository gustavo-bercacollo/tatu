import 'conversas.dart';
import 'enderecos.dart';
import 'exemplos.dart';
import 'login.dart';
import 'pedido_servidor.dart' show minutosAte;

/// RN-176: dá para chamar a mesma pessoa agora? Quem diz é o servidor.
enum SituacaoChamar { online, ocupado, limite, longe, offline, semResposta }

class ChamarDeNovo {
  const ChamarDeNovo(this.situacao, {this.km});

  factory ChamarDeNovo.doServidor(Object? j) {
    if (j is! Map) return const ChamarDeNovo(SituacaoChamar.offline);
    return ChamarDeNovo(
      SituacaoChamar.values.asNameMap()[j['situacao']] ??
          SituacaoChamar.offline,
      km: (j['km'] as num?)?.toDouble(),
    );
  }

  final SituacaoChamar situacao;
  final double? km;

  bool get da => situacao == SituacaoChamar.online;

  String get texto => switch (situacao) {
    SituacaoChamar.online when km != null =>
      'Online · chega em ~${minutosAte(km!)} min',
    SituacaoChamar.online => 'Online agora',
    SituacaoChamar.ocupado => 'Em outro atendimento agora',
    // RN-145: 2 dias por semana com a mesma pessoa.
    SituacaoChamar.limite => 'Já são 2 dias nesta semana. Ver o porquê',
    SituacaoChamar.longe => 'Longe deste endereço agora',
    SituacaoChamar.offline => 'Offline agora',
    SituacaoChamar.semResposta => 'Não deu para conferir agora',
  };
}

/// Pergunta ao servidor; nulo nos testes com exemplos (vale o do card).
Future<ChamarDeNovo?> conferirChamarDeNovo(
  String nome, {
  Endereco? onde,
}) async {
  if (Exemplos.ligados || !login.ativo) return null;
  final id = conversas.conversas
      .where((c) => c.nome == nome)
      .firstOrNull
      ?.idServidor;
  if (id == null) return const ChamarDeNovo(SituacaoChamar.offline);
  try {
    return ChamarDeNovo.doServidor(
      await login.chamarFuncao('da_para_chamar', {
        'p_conversa': id,
        'p_lat': onde?.lat,
        'p_lng': onde?.lng,
      }),
    );
  } on ErroLogin {
    return const ChamarDeNovo(SituacaoChamar.semResposta);
  }
}
