import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tatu/data/ia_servidor.dart';
import 'package:tatu/data/base_tecnica.dart';
import 'package:tatu/data/catalogo_servicos.dart';
import 'package:tatu/data/icones_profissoes.dart';
import 'package:tatu/data/limite_chat.dart';
import 'package:tatu/data/limites.dart';
import 'package:tatu/data/raio_busca.dart';
import 'package:tatu/data/limites_uso.dart';
import 'package:tatu/data/partes.dart';
import 'package:tatu/data/retorno.dart';
import 'package:tatu/features/cliente/plano_fixo/plano_fixo.dart';
import 'package:tatu/features/cliente/oi_na_caixa.dart';
import 'package:tatu/features/entrada/camera_prova_page.dart';
import 'package:tatu/shared/widgets/aviso_topo.dart' show AreaAvisos;
import 'package:tatu/shared/widgets/borda_animada.dart';
import 'package:tatu/shared/widgets/esqueleto.dart' show Brilho;
import 'package:tatu/shared/widgets/ponto_buscando.dart';
import 'package:tatu/features/cliente/pagamento/pagar_pix_sheet.dart';
import 'package:tatu/features/profissional/chamado/chat_profissional_page.dart';
import 'package:tatu/shared/campo_texto.dart';

/// RN-161: o catálogo de serviços vem de docs/ e é carregado antes dos testes.
/// RN-184: sem câmera de verdade nos testes (a foto de prova sai na hora).
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await catalogoServicos.carregar();
  await iconesProfissoes.carregar();
  CameraProvaPage.aoVivo = false;
  CameraProvaPage.semCameraAoVivo = () async =>
      FotoProva(tiradaEm: clock.now());
  respostaValorPlano = null;
  // A borda da Home gira sem parar: nos testes fica parada.
  BordaAnimada.girar = false;
  // RN-370: sem o "Oi, Ana" ao abrir (o teste dele liga).
  OiNaCaixa.animar = false;
  // RN-354: sem corretor do celular nos testes (não há serviço nativo).
  CampoTexto.temCorretor = () => false;
  // RN-311: o ponto da busca pulsa sem parar: nos testes fica parado.
  PontoBuscando.pulsar = false;
  // #235: sem a IA do servidor nos testes (cada teste controla).
  perguntarIaServidor = null;
  // Issue #164: o brilho do esqueleto também não para nunca.
  Brilho.animar = false;
  // RN-374: a pílula do topo aparece e some na hora.
  AreaAvisos.animar = false;
  // RN-222/RN-224: pagamento garantido na hora e sem Pix automático.
  simularPagamentoGarantido = null;
  simularPixPago = null;
  // RN-247/RN-248: números de exemplo e contadores zerados em cada teste.
  setUp(() {
    Limites.restaurar();
    RaioBusca.restaurar();
    // #112: as telas do plano fixo continuam testadas; o teste das partes
    // escondidas desliga.
    Partes.planoFixo = true;
    limiteChat.restaurar();
    limitesUso.restaurar();
    aceitesChamado.restaurar();
    idempotencia.restaurar();
    registroAtendimentos.limparParaTeste();
  });
  await testMain();
}
