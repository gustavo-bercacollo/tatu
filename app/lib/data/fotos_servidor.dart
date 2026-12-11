import 'dart:typed_data';

import 'arquivos_servidor.dart';
import 'conta.dart';
import 'guardado/guardados.dart';
import 'login.dart';
import 'perfil.dart';
import 'profissional.dart';

/// Fase 5: a foto do perfil e as fotos da verificação no servidor.

/// RN-05: a foto (ou o avatar) que a pessoa escolheu vai para o servidor,
/// para voltar em outro aparelho. Sem internet, fica só no aparelho até a
/// próxima troca.
Future<void> salvarPerfilNoServidor() async {
  final a = arquivos;
  final eu = conta.pessoaId;
  if (a == null || eu == null) return;
  final foto = perfil.foto;
  try {
    String? caminho;
    if (foto != null) {
      caminho = '$eu/${nomeNovo(foto)}';
      await a.enviar('perfil', caminho, foto, tipo: tipoDaImagem(foto));
    }
    await login.chamarFuncao('salvar_foto', {
      'p_caminho': caminho,
      'p_avatar': perfil.avatar,
    });
  } on ErroLogin {
    // segue
  }
}

/// Ao entrar ou abrir o app: a foto ou o avatar guardados. Sem nada no
/// servidor, fica o que o aparelho já mostra.
Future<void> carregarFotoDoPerfil(PessoaServidor p) async {
  final a = arquivos;
  if (a == null) return;
  final caminho = p.fotoUrl;
  if (caminho != null) {
    // RN-355: a mesma foto já está no aparelho: não baixa de novo.
    if (caminho == guardados.fotoUrl && perfil.foto != null) return;
    try {
      final foto = await a.baixar('perfil', caminho);
      guardados.fotoUrl = caminho;
      perfil.doServidor(foto: foto);
    } on ErroLogin {
      // Sem internet: tenta na próxima vez.
    }
  } else if (p.avatar != null) {
    guardados.fotoUrl = null;
    perfil.doServidor(avatar: p.avatar);
  }
}

/// RN-06: documento e selfie vão para a análise, antes do cadastro.
/// Falhou? Lança [ErroLogin] e o cadastro não vai (a pessoa tenta de
/// novo). Devolve os caminhos para `registrar_verificacao`.
Future<Map<String, String?>?> enviarFotosDaVerificacao() async {
  final a = arquivos;
  final eu = conta.pessoaId;
  if (a == null || eu == null) return null;
  Future<String?> enviar(Uint8List? b, String nome) async {
    if (b == null) return null;
    final caminho = '$eu/$nome-${nomeNovo(b)}';
    await a.enviar('verificacao', caminho, b, tipo: tipoDaImagem(b));
    return caminho;
  }

  final p = profissional;
  final caminhos = {
    'p_frente': await enviar(p.fotoFrente, 'frente'),
    'p_verso': await enviar(p.fotoVerso, 'verso'),
    'p_selfie': await enviar(p.selfie, 'selfie'),
  };
  return caminhos.values.every((c) => c == null) ? null : caminhos;
}
