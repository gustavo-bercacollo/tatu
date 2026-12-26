import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'conexao.dart';
import 'limites_servidor.dart';

/// Login por código (RN-02), numa camada separada: o e-mail é provisório e
/// pode ser trocado por celular (RN-274) sem mexer nas telas.
///
/// Fase 1 (05/12/2026): no app de verdade (`comecarSemExemplos`) o login
/// é o do Supabase, por e-mail. Nos testes fica desligado (qualquer código
/// de 6 dígitos é aceito), para as telas poderem ser testadas sem rede.
abstract class Login {
  /// Falso = testes e capturas: qualquer código de 6 dígitos é aceito.
  bool get ativo;

  Future<void> enviarCodigo(String destino);

  /// Confere o código e guarda a sessão no aparelho.
  Future<void> confirmar(String destino, String codigo);

  /// Ao abrir o app: volta a sessão guardada. Falso = ninguém logado (ou
  /// a sessão venceu). Sem internet lança [ErroSemConexao]: a pessoa
  /// continua na conta (RN-355).
  Future<bool> retomar();

  /// A pessoa logada, lida do servidor (tabela `pessoas`, só a própria
  /// pelo RLS). Nulo sem sessão.
  Future<PessoaServidor?> minhaPessoa();

  /// Sai da conta neste aparelho.
  Future<void> sair();

  /// Função do banco (`supabase/migrations`), com a sessão. Devolve o
  /// JSON da resposta (nulo se vazia). Erro do servidor vira [ErroLogin]
  /// com a mensagem em português.
  Future<Object?> chamarFuncao(String nome, [Map<String, Object?> dados]);

  /// Função do banco aberta a quem não tem conta (RN-271, ex.:
  /// `perto_de_mim`). Erro vira [ErroLogin].
  Future<Object?> chamarPublica(String nome, [Map<String, Object?> dados]);
}

/// Códigos de erro das funções do banco → texto da tela.
const mensagensDoServidor = {
  'cpf_em_uso': 'Este CPF já tem uma conta. Entre com o e-mail dela.',
  'cpf_ja_definido': 'Sua conta já tem outro CPF.',
  'cpf_invalido': 'Confira o CPF.',
  // RN-110 (trigger exigir_maioridade).
  'O Tatu é para maiores de 18 anos': 'O Tatu é para maiores de 18 anos.',
  // RN-15.
  'pedido_em_andamento':
      'Você tem um pedido em andamento. Dá para excluir quando ele terminar.',
  'tem_historico': 'Ainda não dá para excluir pelo app uma conta com pedidos.',
  'sem_conta': 'Entre na sua conta de novo.',
  'troca_vencida': 'O código venceu. Volte e peça outro.',
  // RN-342.
  'descricao_longa':
      'A descrição passou de 500 caracteres. Mande o resto no chat.',
  // Fase 2: cadastro do profissional.
  'sem_cpf': 'Falta o CPF da sua conta.',
  'profissoes_invalidas': 'Escolha de 1 a 3 profissões.',
  'pix_invalido': 'Confira a chave Pix.',
  'sobre_longo': 'O texto passou de 300 caracteres.',
  'raio_invalido': 'Escolha uma das distâncias.',
  'cadastro_reprovado': 'Seu cadastro não foi aprovado.',
  'sem_cadastro': 'Termine o cadastro de profissional.',
  'cadastro_em_analise':
      'Seu cadastro ainda está em análise. Avisamos quando for aprovado.',
  'conta_pausada': 'Sua conta está pausada.',
  'sem_localizacao': 'Permita a localização para ficar online.',
  // Fase 3b: pedido e aceite.
  'endereco_sem_posicao': 'Escolha o endereço de novo para chamar.',
  'tempo_acabou': 'O tempo para escolher acabou.',
  // RN-145.
  'limite_da_semana':
      'Você já chamou esta pessoa em 2 dias nesta semana. Dá para chamar de '
      'novo a partir de segunda.',
  'chamado_indisponivel': 'Outro profissional aceitou antes.',
  'pedido_nao_encontrado': 'Este pedido não está mais disponível.',
  // Fase 4: chat e valor.
  'chat_bloqueado': 'Esta conversa está só para leitura.',
  'sem_rodadas': 'Já foram os 3 valores deste pedido.',
  'valor_indisponivel': 'Este valor não vale mais. Peça um novo.',
  // RN-240: novo valor no meio do serviço.
  'novo_valor_pendente': 'Já tem um novo valor esperando resposta.',
  'novos_valores_recusados':
      'Já foram 2 novos valores recusados neste serviço.',
  'novo_valor_menor': 'O novo valor precisa ser maior que o combinado.',
  // RN-181: novo valor confirmado com o profissional em outro serviço.
  'profissional_ocupado':
      'O profissional está em outro serviço agora. Tente daqui a pouco.',
  // RN-103: cancelar à distância.
  'sinal_mudou': 'O que acontece com o sinal mudou. Confira de novo.',
  // RN-99 a RN-104: prévia, entrega e resposta do cliente.
  'arquivo_invalido': 'O arquivo não chegou inteiro. Escolha de novo.',
  'previa_invalida': 'A prévia precisa ser uma imagem.',
  'sem_entregas': 'As 2 entregas deste valor já foram feitas.',
  'sinal_invalido': 'O sinal pode ser de até 30% do valor.',
  'etapa_invalida': 'Esta etapa do serviço já passou. Atualize a tela.',
  // #335: encerrar sem concluir.
  'espera_nao_acabou': 'A espera na porta ainda não acabou.',
  'longe_do_endereco': 'Volte ao endereço do cliente para encerrar.',
  'sem_visita': 'Este valor não tem visita para cobrar.',
  // RN-144/RN-238: plano fixo.
  'plano_ja_existe': 'Vocês já têm um plano fixo. Abra a conversa para ver.',
  'proposta_recente':
      'Vocês não chegaram a um valor há pouco. Dá para propor de novo 7 dias '
      'depois.',
  // #147: o dia da visita do plano.
  'visita_nao_encontrada': 'Esta visita não está mais disponível.',
  'visita_encerrada': 'Esta visita já passou. Atualize a tela.',
  'visita_outro_dia': 'Esta visita não é hoje.',
  'falta_foto': 'Tire a foto do serviço pronto para concluir.',
  'em_outro_servico': 'Termine o serviço de agora antes de sair para a visita.',
  // Fase 6: avaliações.
  'nota_invalida': 'Escolha de 1 a 5 estrelas.',
  'avaliacao_longa': 'O comentário ficou longo demais.',
  'avaliacao_encerrada': 'Esta avaliação não pode mais ser mudada.',
  'motivo_obrigatorio': 'Escolha um motivo.',
  'ja_contestada': 'Esta avaliação já foi contestada.',
  // Fase 5: fotos.
  'anexos_invalidos': 'Não deu para enviar a foto. Tente de novo.',
  // RN-368: o retorno mudou enquanto a pessoa olhava.
  'retorno_mudou': 'Isso mudou agora há pouco.',
  'retorno_nao_encontrado': 'Isso mudou agora há pouco.',
  'horario_invalido': 'Isso mudou agora há pouco.',
  'tempo_passou': 'Isso mudou agora há pouco.',
  'so_no_local': 'Neste serviço, fale com a gente pela Ajuda.',
  // RN-329/RN-330: contatos de confiança.
  'celular_invalido': 'Confira o número',
  'proprio_numero': 'Use o celular de outra pessoa',
  'contato_repetido': 'Este número já está nos seus contatos',
  'contatos_demais': 'Você já tem 5 contatos.',
  'nome_invalido': 'Escreva o nome.',
  'contato_bloqueado':
      'Este número pediu para sair dos seus contatos. '
      'Dá para adicionar de novo 30 dias depois.',
};

/// Mensagem pronta para mostrar na tela.
class ErroLogin implements Exception {
  const ErroLogin(this.mensagem);
  final String mensagem;
}

/// Não chegou ao servidor (sem internet ou caiu no caminho). Diferente de
/// uma recusa: dá para tentar de novo com a mesma chave (RN-352).
class ErroSemConexao extends ErroLogin {
  const ErroSemConexao() : super('Sem conexão. Tente de novo.');
}

/// O servidor respondeu, mas falhou (5xx). Não é erro da pessoa.
class ErroServidor extends ErroLogin {
  const ErroServidor(super.mensagem);
}

/// O servidor recusou o código digitado. Só este conta para os 5 erros
/// (RN-02, RN-345).
class ErroCodigo extends ErroLogin {
  const ErroCodigo() : super('Código errado ou vencido.');
}

/// RN-344 a RN-353: o servidor recusou por limite de uso (HTTP 429).
/// [liberaEm] é a hora em que dá para tentar de novo (nulo = não libera
/// sozinho). O app nunca tenta antes dela (RN-352).
class ErroLimite extends ErroLogin {
  ErroLimite(this.codigo, this.liberaEm) : super(textoLimite(codigo, liberaEm));
  final String codigo;
  final DateTime? liberaEm;
}

/// Linha de `pessoas` (RN-01). Nome vem do CPF (RN-111): vazio até lá.
class PessoaServidor {
  const PessoaServidor({
    required this.id,
    this.email,
    this.celular,
    this.nome,
    this.cpf,
    this.fotoUrl,
    this.avatar,
  });

  factory PessoaServidor.deJson(Map<String, dynamic> j) => PessoaServidor(
    id: j['id'] as String,
    email: j['email'] as String?,
    celular: j['celular'] as String?,
    nome: j['nome'] as String?,
    cpf: j['cpf'] as String?,
    fotoUrl: j['foto_url'] as String?,
    avatar: j['avatar'] as String?,
  );

  /// RN-05: caminho da foto no Storage (`perfil/...`) ou avatar pronto.
  final String? fotoUrl;
  final String? avatar;

  final String id;
  final String? email;
  final String? celular;
  final String? nome;

  /// RN-01: CPF só existe depois do 1º "Chamar" ou dos dados (C09).
  final String? cpf;
}

/// Onde a sessão fica guardada no aparelho (trocado nos testes).
abstract class GuardaSessao {
  Future<String?> ler();
  Future<void> gravar(String valor);
  Future<void> apagar();
}

class GuardaPreferencias implements GuardaSessao {
  static const _chave = 'tatu.sessao';
  static const _seguro = FlutterSecureStorage();

  /// RN-355 (3): a sessão fica no cofre do celular (Keychain/Keystore).
  /// A guardada antes nas preferências passa para o cofre e sai de lá.
  @override
  Future<String?> ler() async {
    final seguro = await _seguro.read(key: _chave);
    if (seguro != null) return seguro;
    final prefs = await SharedPreferences.getInstance();
    final antiga = prefs.getString(_chave);
    if (antiga != null) {
      await _seguro.write(key: _chave, value: antiga);
      await prefs.remove(_chave);
    }
    return antiga;
  }

  @override
  Future<void> gravar(String valor) => _seguro.write(key: _chave, value: valor);

  @override
  Future<void> apagar() async {
    await _seguro.delete(key: _chave);
    await (await SharedPreferences.getInstance()).remove(_chave);
  }
}

/// Só em memória (testes).
class GuardaMemoria implements GuardaSessao {
  String? valor;

  @override
  Future<String?> ler() async => valor;

  @override
  Future<void> gravar(String v) async => valor = v;

  @override
  Future<void> apagar() async => valor = null;
}

/// Issue #166: cada resposta (ou falha) do servidor diz se há internet.
class _ClienteObservado extends http.BaseClient {
  _ClienteObservado(this._dentro);

  final http.Client _dentro;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final http.StreamedResponse r;
    try {
      r = await _dentro.send(request);
    } catch (_) {
      conexao.falhou();
      rethrow;
    }
    if (const {502, 503, 504}.contains(r.statusCode)) {
      conexao.falhou();
    } else {
      conexao.chegou();
    }
    return r;
  }
}

class LoginEmailSupabase implements Login {
  LoginEmailSupabase({
    http.Client? cliente,
    GuardaSessao? guarda,
    this.ativo = false,
  }) : _cliente = _ClienteObservado(cliente ?? http.Client()),
       _guarda = guarda ?? GuardaMemoria();

  // #106: o servidor vem do build (`--dart-define=SUPABASE_URL=...` e
  // `SUPABASE_CHAVE`). Sem nada, é o servidor de hoje. Este é o único lugar
  // com o endereço escrito (`comum/test/endereco_servidor_test.dart`).
  static const _url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://qtnbnzkitctrywskjlcj.supabase.co',
  );
  // Chave pública: pode ficar no app, quem protege os dados é o RLS. Outro
  // servidor sem a chave dele fica sem chave: nunca usa a do servidor de hoje.
  static const _chave = bool.hasEnvironment('SUPABASE_URL')
      ? String.fromEnvironment('SUPABASE_CHAVE')
      : 'sb_publishable_LdRGHlC3u4rbhHtT9-CCdQ_eOq1tIJA';

  final http.Client _cliente;
  final GuardaSessao _guarda;

  @override
  final bool ativo;

  /// Vale ~1 hora; renovado com [_renovacao].
  String? token;
  String? _renovacao;

  @override
  Future<void> enviarCodigo(String destino) async {
    await _post('otp', {'email': destino, 'create_user': true});
  }

  @override
  Future<void> confirmar(String destino, String codigo) async {
    final resposta = await _post('verify', {
      'type': 'email',
      'email': destino,
      'token': codigo,
    });
    await _guardar(resposta);
    if (token == null) throw const ErroLogin('Não deu para entrar.');
  }

  /// #337 (RN-373): pede para trocar o e-mail da conta. O servidor manda
  /// um código para o e-mail atual e, quando ele é conferido, outro para o
  /// novo; nada muda até os dois passarem ([confirmarTrocaDeEmail]). Chamar
  /// de novo recomeça do atual.
  Future<void> pedirTrocaDeEmail(String novo) async {
    if (token == null) {
      _renovacao ??= await _guarda.ler();
      if (!await _renovar()) {
        throw ErroLogin(mensagensDoServidor['sem_conta']!);
      }
    }
    for (var tentativa = 0; tentativa < 2; tentativa++) {
      final http.Response r;
      try {
        r = await _cliente
            .put(
              Uri.parse('$_url/auth/v1/user'),
              headers: {
                'apikey': _chave,
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/json',
              },
              body: jsonEncode({'email': novo}),
            )
            .timeout(const Duration(seconds: 15));
      } catch (_) {
        throw const ErroSemConexao();
      }
      if (r.statusCode == 401 && tentativa == 0 && await _renovar()) {
        continue;
      }
      if (r.statusCode == 429) throw _muitosCodigos(r.body);
      if (r.statusCode >= 500) {
        throw const ErroServidor('Não deu para enviar o código.');
      }
      if (r.statusCode >= 400) {
        throw ErroLogin(
          r.body.contains('email_exists')
              ? 'Este e-mail já é de outra conta.'
              : 'Não deu para enviar o código.',
        );
      }
      return;
    }
  }

  /// Manda de novo o código do e-mail novo, depois que o atual foi conferido.
  Future<void> reenviarCodigoDaTroca() =>
      chamarFuncao('reenviar_codigo_da_troca');

  /// Confere o código que chegou em [email] (o atual ou o novo).
  /// Verdadeiro = os dois já foram conferidos e o e-mail da conta mudou;
  /// falso = falta o código do outro.
  Future<bool> confirmarTrocaDeEmail(String email, String codigo) async {
    final resposta = await _post('verify', {
      'type': 'email_change',
      'email': email,
      'token': codigo,
    });
    final corpo = jsonDecode(resposta.body);
    if (corpo is! Map || corpo['access_token'] == null) return false;
    // O servidor abre uma sessão nova, já com o e-mail novo; a antiga deste
    // aparelho é encerrada.
    final antiga = token;
    await _guardar(resposta);
    if (antiga != null) _encerrar(antiga).ignore();
    return true;
  }

  /// RN-372: o canal ao vivo (Realtime) usa a mesma chave e a mesma sessão.
  static final enderecoAoVivo =
      '${_url.replaceFirst('http', 'ws')}/realtime/v1';

  /// #106: o servidor deste build.
  static const endereco = _url;
  static const chavePublica = _chave;

  /// A sessão para o canal ao vivo, renovada quando está para vencer. Nulo
  /// sem sessão; sem internet lança [ErroSemConexao].
  Future<String?> tokenAoVivo() async {
    final t = token;
    if (t != null && !_venceLogo(t)) return t;
    _renovacao ??= await _guarda.ler();
    return await _renovar() ? token : null;
  }

  static bool _venceLogo(String t) {
    try {
      final corpo = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(t.split('.')[1]))),
      );
      final vence = DateTime.fromMillisecondsSinceEpoch(
        ((corpo as Map)['exp'] as num).toInt() * 1000,
      );
      return vence.difference(DateTime.now()) < const Duration(minutes: 2);
    } catch (_) {
      return false;
    }
  }

  /// Issue #166: o servidor responde? Qualquer resposta dele vale, menos
  /// fora do ar.
  Future<bool> responde() async {
    try {
      final r = await _cliente
          .get(
            Uri.parse('$_url/auth/v1/health'),
            headers: const {'apikey': _chave},
          )
          .timeout(const Duration(seconds: 6));
      return !const {502, 503, 504}.contains(r.statusCode);
    } catch (_) {
      return false;
    }
  }

  /// Há uma sessão guardada no aparelho (sem ir ao servidor).
  Future<bool> temSessao() async => await _guarda.ler() != null;

  @override
  Future<bool> retomar() async {
    final salvo = await _guarda.ler();
    if (salvo == null) return false;
    _renovacao = salvo;
    return _renovar();
  }

  @override
  Future<PessoaServidor?> minhaPessoa() async {
    final r = await _rest(
      'pessoas?select=id,email,celular,nome,cpf,foto_url,avatar',
    );
    if (r == null) return null;
    final lista = jsonDecode(r.body) as List;
    if (lista.isEmpty) return null;
    return PessoaServidor.deJson(lista.first as Map<String, dynamic>);
  }

  @override
  Future<void> sair() async {
    final t = token;
    token = null;
    _renovacao = null;
    await _guarda.apagar();
    if (t != null) await _encerrar(t);
  }

  Future<void> _encerrar(String t) async {
    try {
      await _cliente
          .post(
            // #351: só este aparelho (o padrão do Supabase é todos).
            Uri.parse('$_url/auth/v1/logout?scope=local'),
            headers: {'apikey': _chave, 'Authorization': 'Bearer $t'},
          )
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      // Sem conexão: a sessão já saiu do aparelho; o token vence sozinho.
    }
  }

  @override
  Future<Object?> chamarFuncao(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async {
    final r = await _rest('rpc/$nome', corpo: dados);
    if (r == null) throw ErroLogin(mensagensDoServidor['sem_conta']!);
    if (r.body.trim().isEmpty) return null;
    return jsonDecode(r.body);
  }

  @override
  Future<Object?> chamarPublica(
    String nome, [
    Map<String, Object?> dados = const {},
  ]) async {
    final http.Response r;
    try {
      r = await _cliente
          .post(
            Uri.parse('$_url/rest/v1/rpc/$nome'),
            headers: {'apikey': _chave, 'Content-Type': 'application/json'},
            body: jsonEncode(dados),
          )
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      throw const ErroLogin('Sem conexão. Tente de novo.');
    }
    if (r.statusCode == 429) {
      final (codigo, libera) = lerLimite(r.body);
      throw ErroLimite(codigo, libera);
    }
    if (r.statusCode >= 400) {
      throw const ErroLogin('Não deu para carregar. Tente de novo.');
    }
    if (r.body.trim().isEmpty) return null;
    return jsonDecode(r.body);
  }

  /// API do banco com a sessão (GET; POST com [corpo]); renova uma vez se
  /// venceu.
  Future<http.Response?> _rest(String caminho, {Object? corpo}) async {
    // O app abriu sem internet: a sessão guardada volta na 1ª chamada que
    // chegar ao servidor (sem conexão, lança [ErroSemConexao]).
    if (token == null) {
      _renovacao ??= await _guarda.ler();
      if (!await _renovar()) return null;
    }
    for (var tentativa = 0; tentativa < 2; tentativa++) {
      final t = token;
      if (t == null) return null;
      final cabecalho = {
        'apikey': _chave,
        'Authorization': 'Bearer $t',
        'Content-Type': 'application/json',
      };
      final uri = Uri.parse('$_url/rest/v1/$caminho');
      final http.Response r;
      try {
        r =
            await (corpo == null
                    ? _cliente.get(uri, headers: cabecalho)
                    : _cliente.post(
                        uri,
                        headers: cabecalho,
                        body: jsonEncode(corpo),
                      ))
                .timeout(const Duration(seconds: 15));
      } catch (_) {
        throw const ErroSemConexao();
      }
      if (r.statusCode == 401 && tentativa == 0 && await _renovar()) {
        continue;
      }
      if (r.statusCode == 429) {
        final (codigo, libera) = lerLimite(r.body);
        throw ErroLimite(codigo, libera);
      }
      // Servidor fora do ar: vale como sem conexão (o app tenta de novo).
      if (const {502, 503, 504}.contains(r.statusCode)) {
        throw const ErroSemConexao();
      }
      if (r.statusCode >= 400) {
        if (corpo == null) {
          throw const ErroLogin('Não deu para carregar sua conta.');
        }
        String? codigo;
        try {
          codigo = (jsonDecode(r.body) as Map)['message'] as String?;
        } catch (_) {}
        throw ErroLogin(
          mensagensDoServidor[codigo] ?? 'Não deu para salvar. Tente de novo.',
        );
      }
      return r;
    }
    return null;
  }

  /// Edge Function do Supabase (`supabase/functions`), com a sessão.
  /// Devolve o código HTTP e o JSON da resposta. Sem internet (ou servidor
  /// fora do ar) lança [ErroSemConexao]; sem sessão, [ErroLogin].
  Future<(int, Map<String, Object?>)> chamarEdge(
    String nome,
    Map<String, Object?> dados,
  ) async {
    if (token == null) {
      _renovacao ??= await _guarda.ler();
      if (!await _renovar()) {
        throw ErroLogin(mensagensDoServidor['sem_conta']!);
      }
    }
    for (var tentativa = 0; tentativa < 2; tentativa++) {
      final http.Response r;
      try {
        r = await _cliente
            .post(
              Uri.parse('$_url/functions/v1/$nome'),
              headers: {
                'apikey': _chave,
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/json',
              },
              body: jsonEncode(dados),
            )
            .timeout(const Duration(seconds: 30));
      } catch (_) {
        throw const ErroSemConexao();
      }
      if (r.statusCode == 401 && tentativa == 0 && await _renovar()) {
        continue;
      }
      if (const {502, 504}.contains(r.statusCode)) {
        throw const ErroSemConexao();
      }
      Map<String, Object?> corpo = const {};
      try {
        corpo = (jsonDecode(r.body) as Map).cast<String, Object?>();
      } catch (_) {}
      return (r.statusCode, corpo);
    }
    throw ErroLogin(mensagensDoServidor['sem_conta']!);
  }

  Future<bool>? _renovando;

  /// Renova a sessão; chamadas ao mesmo tempo esperam a mesma renovação.
  /// Falso = venceu ou saiu. Sem internet (ou servidor fora do ar) lança
  /// [ErroSemConexao] e a sessão continua guardada.
  Future<bool> _renovar() =>
      _renovando ??= _pedirRenovacao().whenComplete(() => _renovando = null);

  Future<bool> _pedirRenovacao() async {
    final r = _renovacao;
    if (r == null) return false;
    final http.Response resposta;
    try {
      resposta = await _cliente
          .post(
            Uri.parse('$_url/auth/v1/token?grant_type=refresh_token'),
            headers: {'apikey': _chave, 'Content-Type': 'application/json'},
            body: jsonEncode({'refresh_token': r}),
          )
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      throw const ErroSemConexao();
    }
    // Só o Supabase encerra a sessão. Servidor cheio ou fora do ar, ou a
    // página de entrada de um Wi-Fi, valem como sem conexão.
    final codigo = resposta.statusCode;
    Object? corpo;
    try {
      corpo = jsonDecode(resposta.body);
    } catch (_) {}
    if (codigo >= 500 || codigo == 408 || codigo == 429 || corpo is! Map) {
      throw const ErroSemConexao();
    }
    if (codigo >= 400) {
      // Sessão vencida ou encerrada em outro lugar: entra de novo.
      token = null;
      _renovacao = null;
      await _guarda.apagar();
      return false;
    }
    await _guardar(resposta);
    return token != null;
  }

  /// Fase 5: envia um arquivo ao Storage (`bucket/caminho`), com a
  /// sessão. Quem pode enviar é decidido no servidor (RLS).
  Future<void> enviarArquivo(
    String bucket,
    String caminho,
    Uint8List bytes, {
    required String tipo,
  }) async {
    await _arquivo(
      (cabecalho) => _cliente.post(
        Uri.parse('$_url/storage/v1/object/$bucket/$caminho'),
        headers: {...cabecalho, 'Content-Type': tipo},
        body: bytes,
      ),
      erro: 'Não deu para enviar a foto. Tente de novo.',
      // Entrega à distância: até 50 MB, também numa internet fraca.
      prazo: Duration(seconds: 60 + bytes.length ~/ 100000),
    );
  }

  /// Fase 5: baixa um arquivo do Storage, com a sessão.
  Future<Uint8List> baixarArquivo(String bucket, String caminho) async {
    final r = await _arquivo(
      (cabecalho) => _cliente.get(
        Uri.parse('$_url/storage/v1/object/authenticated/$bucket/$caminho'),
        headers: cabecalho,
      ),
      erro: 'Não deu para carregar a foto.',
      // RN-271/RN-272: sem conta, a Home baixa a foto dos profissionais
      // como anônimo (o Storage só libera a dos profissionais aprovados).
      semConta: bucket == 'perfil',
    );
    return r.bodyBytes;
  }

  /// #202: link temporário (poucos minutos) de um arquivo do Storage, para
  /// o Painel do time ver as fotos da verificação sem guardá-las. Quem pode
  /// pedir é decidido no servidor (RLS: só o time).
  Future<String> linkTemporario(
    String bucket,
    String caminho, {
    int segundos = 300,
  }) async {
    final r = await _arquivo(
      (cabecalho) => _cliente.post(
        Uri.parse('$_url/storage/v1/object/sign/$bucket/$caminho'),
        headers: {...cabecalho, 'Content-Type': 'application/json'},
        body: jsonEncode({'expiresIn': segundos}),
      ),
      erro: 'Não deu para carregar a foto.',
    );
    final link = (jsonDecode(r.body) as Map)['signedURL'] as String;
    return '$_url/storage/v1$link';
  }

  /// #231: apaga um arquivo do Storage. Quem pode é decidido no servidor
  /// (RLS: no bucket de sugestões, só o time).
  Future<void> apagarArquivo(String bucket, String caminho) async {
    await _arquivo(
      (cabecalho) => _cliente.delete(
        Uri.parse('$_url/storage/v1/object/$bucket/$caminho'),
        headers: cabecalho,
      ),
      erro: 'Não deu para apagar o arquivo.',
    );
  }

  /// Chamada ao Storage com a sessão; renova uma vez se venceu.
  Future<http.Response> _arquivo(
    Future<http.Response> Function(Map<String, String> cabecalho) fazer, {
    required String erro,
    bool semConta = false,
    Duration prazo = const Duration(seconds: 60),
  }) async {
    for (var tentativa = 0; tentativa < 2; tentativa++) {
      final t = token;
      if (t == null && !semConta) {
        throw ErroLogin(mensagensDoServidor['sem_conta']!);
      }
      final http.Response r;
      try {
        r = await fazer({
          'apikey': _chave,
          if (t != null) 'Authorization': 'Bearer $t',
        }).timeout(prazo);
      } catch (_) {
        throw const ErroLogin('Sem conexão. Tente de novo.');
      }
      final venceu =
          r.statusCode == 401 ||
          (r.statusCode == 400 && r.body.contains('exp'));
      if (venceu && tentativa == 0 && await _renovar()) continue;
      if (r.statusCode >= 400) throw ErroLogin(erro);
      return r;
    }
    throw ErroLogin(erro);
  }

  Future<void> _guardar(http.Response resposta) async {
    final corpo = jsonDecode(resposta.body) as Map;
    token = corpo['access_token'] as String?;
    _renovacao = corpo['refresh_token'] as String?;
    if (_renovacao != null) await _guarda.gravar(_renovacao!);
  }

  /// RN-345: o gancho do e-mail manda `muitos_codigos <hora>` ou, na troca
  /// de e-mail, `muitas_trocas_email <dia>` (#368).
  static ErroLimite _muitosCodigos(String corpo) {
    final hora = RegExp(r'\d{4}-\d{2}-\d{2}T[\d:.+\-Z]+')
        .firstMatch(corpo)
        ?.group(0);
    return ErroLimite(
      corpo.contains('muitas_trocas_email')
          ? 'muitas_trocas_email'
          : 'muitos_codigos',
      hora == null ? null : DateTime.tryParse(hora),
    );
  }

  Future<http.Response> _post(String caminho, Map<String, Object> corpo) async {
    final http.Response resposta;
    try {
      resposta = await _cliente
          .post(
            Uri.parse('$_url/auth/v1/$caminho'),
            headers: {'apikey': _chave, 'Content-Type': 'application/json'},
            body: jsonEncode(corpo),
          )
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      throw const ErroSemConexao();
    }
    if (resposta.statusCode == 429) throw _muitosCodigos(resposta.body);
    // Falha do servidor não é código errado (#319).
    if (resposta.statusCode >= 500) {
      throw ErroServidor(
        caminho == 'verify'
            ? 'Não deu para entrar. Tente de novo.'
            : 'Não deu para enviar o código.',
      );
    }
    if (resposta.statusCode >= 400) {
      if (caminho == 'verify') throw const ErroCodigo();
      throw const ErroLogin('Não deu para enviar o código.');
    }
    return resposta;
  }
}

/// Trocado no app de verdade (`comecarSemExemplos`) e nos testes.
Login login = LoginEmailSupabase();
