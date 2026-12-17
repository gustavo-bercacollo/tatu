import 'dart:typed_data';
import 'dart:ui';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'aviso_chamado.dart';
import 'firebase_tatu.dart';
import 'login.dart';
import 'notificacoes_profissional.dart';
import 'servico_profissional.dart' show segundosParaAceitar;

/// RN-339 a RN-341 no Android: o tipo de notificação "Chamados" e o aviso
/// do chamado montado pelo próprio app (o servidor manda só os dados).
class AvisoChamadoAndroid implements AvisoChamado {
  final _n = FlutterLocalNotificationsPlugin();
  Future<void>? _ligando;

  /// Liga os avisos do chamado: botões do aviso e a chegada do chamado com
  /// o app aberto, em segundo plano ou fechado.
  Future<void> ligar() => _ligando ??= () async {
    await _iniciar(
      _n,
      aoResponder: (r) {
        // App aberto: "Recusar" responde daqui; "Ver chamado" só traz o
        // app para a frente (ele abre online, RN-337).
        if (r.actionId == _recusar) _recusarAqui(r.payload);
      },
    );
    final aberto = await _n.getNotificationAppLaunchDetails();
    final r = aberto?.notificationResponse;
    if (aberto?.didNotificationLaunchApp == true &&
        r != null &&
        r.actionId != _recusar &&
        r.payload != null &&
        r.payload != _teste) {
      pedidoDoAviso = r.payload;
    }
    if (!firebaseConfigurado) return;
    await firebaseDoTatu();
    FirebaseMessaging.onBackgroundMessage(avisoDoChamadoNoFundo);
    // App na frente: o chamado aparece na tela com o toque do app; só o
    // "não está mais disponível" mexe nos avisos.
    FirebaseMessaging.onMessage.listen((m) {
      if (m.data['tela'] == 'chamado_fim') {
        _tirarChamado(_n, m.data['pedido'] as String?).ignore();
      }
      avisoNaFrente?.call(m.data);
    });
  }();

  @override
  Future<void> prepararCanal(
    SomChamado som, {
    required bool vibrar,
    required TocarChamado tocar,
  }) async {
    await ligar();
    final id = _idCanal(som, vibrar: vibrar, tocar: tocar);
    final a = _android(_n);
    if (a == null) return;
    for (final c in await a.getNotificationChannels() ?? const []) {
      if (c.id.startsWith('chamados_') && c.id != id) {
        await a.deleteNotificationChannel(channelId: c.id);
      }
    }
    await a.createNotificationChannel(_canal(id));
    await (await SharedPreferences.getInstance()).setString(_chaveCanal, id);
  }

  @override
  Future<bool> silenciado() async {
    await ligar();
    final a = _android(_n);
    if (a == null) return false;
    if (await a.areNotificationsEnabled() == false) return true;
    final id = await _canalEscolhido();
    for (final c in await a.getNotificationChannels() ?? const []) {
      if (c.id == id) return c.importance == Importance.none;
    }
    return false;
  }

  @override
  Future<void> testar() async {
    await ligar();
    await _mostrarChamado(
      _n,
      pedido: _teste,
      titulo: 'Novo chamado · Teste do som',
      corpo: 'Assim chega um chamado. Toque para parar o som.',
      segundos: segundosParaAceitar,
    );
  }

  @override
  Future<void> abrirAjustes() => Geolocator.openAppSettings();

  @override
  Future<String?> pedidoQueAbriu() async {
    await ligar();
    return pedidoDoAviso;
  }

  void _recusarAqui(String? pedido) {
    if (pedido == null || pedido == _teste) return;
    login
        .chamarFuncao('recusar_chamado', {'p_pedido': pedido})
        .then((_) {}, onError: (_) {})
        .ignore();
  }
}

// ---------- Compartilhado com o segundo plano ----------

const _chaveCanal = 'tatu.canal_chamados';
const _recusar = 'recusar';
const _ver = 'ver';
const _teste = 'teste';

/// Um tipo "Chamados" por som, vibração e "Quanto tempo tocar" (o Android
/// não deixa trocar o som de um tipo que já existe): ao trocar, o antigo é
/// apagado. Final `_a` = até responder; `_c` = só no começo.
String _idCanal(
  SomChamado som, {
  required bool vibrar,
  required TocarChamado tocar,
}) =>
    'chamados_${som.name}_${vibrar ? 'v' : 's'}'
    '_${tocar == TocarChamado.ateResponder ? 'a' : 'c'}';

final _idPadrao = _idCanal(
  SomChamado.alerta,
  vibrar: true,
  tocar: TocarChamado.ateResponder,
);

/// RN-339: "Até eu responder" repete o som (FLAG_INSISTENT) até a pessoa
/// abrir a barra de notificações, tocar no aviso ou ele sair.
bool _ateResponder(String id) => !id.endsWith('_c');

/// Os sons ficam em android/app/src/main/res/raw (cópia de assets/sons).
/// "Só no começo" usa a versão de 30 s (o som repetido), tocada uma vez.
String? _somDoCanal(String id) {
  final base = switch (id.split('_')[1]) {
    'alerta' => 'chamado_alerta',
    'sino' => 'chamado_sino',
    'buzina' => 'chamado_buzina',
    _ => null, // padrão do celular
  };
  if (base == null) return null;
  return _ateResponder(id) ? base : '${base}_30';
}

/// RN-339: vibração longa.
final _vibracao = Int64List.fromList([0, 900, 400, 900, 400, 900]);

AndroidNotificationChannel _canal(String id) {
  final som = _somDoCanal(id);
  final vibra = id.split('_')[2] == 'v';
  return AndroidNotificationChannel(
    id,
    'Chamados',
    description: 'Novos chamados perto de você. O som repete até você tocar.',
    importance: Importance.max,
    sound: som == null ? null : RawResourceAndroidNotificationSound(som),
    enableVibration: vibra,
    vibrationPattern: vibra ? _vibracao : null,
  );
}

Future<String> _canalEscolhido() async {
  try {
    final id = (await SharedPreferences.getInstance()).getString(_chaveCanal);
    // Tipos antigos (sem "Quanto tempo tocar") viram o padrão.
    return id != null && id.split('_').length == 4 ? id : _idPadrao;
  } catch (_) {
    return _idPadrao;
  }
}

AndroidFlutterLocalNotificationsPlugin? _android(
  FlutterLocalNotificationsPlugin n,
) => n
    .resolvePlatformSpecificImplementation<
      AndroidFlutterLocalNotificationsPlugin
    >();

Future<void> _iniciar(
  FlutterLocalNotificationsPlugin n, {
  DidReceiveNotificationResponseCallback? aoResponder,
}) async {
  await n.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ),
    onDidReceiveNotificationResponse: aoResponder,
    onDidReceiveBackgroundNotificationResponse: respostaDoChamadoNoFundo,
  );
}

int _idAviso(String pedido) => pedido.hashCode & 0x7fffffff;

/// RN-336/RN-339/RN-340: "Novo chamado · Encanador · 1,2 km", no tipo
/// "Chamados", som repetindo até tocar, botões, some com o chamado.
Future<void> _mostrarChamado(
  FlutterLocalNotificationsPlugin n, {
  required String pedido,
  required String titulo,
  required String corpo,
  required int segundos,
}) async {
  final id = await _canalEscolhido();
  await _android(n)?.createNotificationChannel(_canal(id));
  final vibra = id.split('_')[2] == 'v';
  await n.show(
    id: _idAviso(pedido),
    title: titulo,
    body: corpo,
    payload: pedido,
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        id,
        'Chamados',
        importance: Importance.max,
        priority: Priority.max,
        tag: 'chamado-$pedido',
        visibility: NotificationVisibility.public,
        timeoutAfter: segundos * 1000,
        // FLAG_INSISTENT: o som repete até tocar no aviso ou abrir a barra
        // de notificações ("Até eu responder", RN-339).
        additionalFlags: _ateResponder(id) ? Int32List.fromList([4]) : null,
        enableVibration: vibra,
        vibrationPattern: vibra ? _vibracao : null,
        actions: const [
          AndroidNotificationAction(
            _ver,
            'Ver chamado',
            showsUserInterface: true,
          ),
          AndroidNotificationAction(_recusar, 'Recusar'),
        ],
      ),
    ),
  );
}

Future<void> _tirarChamado(
  FlutterLocalNotificationsPlugin n,
  String? pedido,
) async {
  if (pedido == null) return;
  await n.cancel(id: _idAviso(pedido), tag: 'chamado-$pedido');
}

/// Chegou um aviso com o app em segundo plano ou fechado (isolado próprio).
@pragma('vm:entry-point')
Future<void> avisoDoChamadoNoFundo(RemoteMessage m) async {
  final d = m.data;
  final pedido = d['pedido'] as String?;
  if (pedido == null) return;
  final n = FlutterLocalNotificationsPlugin();
  await _iniciar(n);
  switch (d['tela']) {
    case 'chamado':
      await _mostrarChamado(
        n,
        pedido: pedido,
        titulo: (d['titulo'] as String?) ?? 'Novo chamado',
        corpo: (d['corpo'] as String?) ?? 'Toque para ver o chamado.',
        segundos: int.tryParse('${d['vale_segundos']}') ?? segundosParaAceitar,
      );
    case 'chamado_fim':
      await _tirarChamado(n, pedido);
  }
}

/// "Recusar" com o app fechado: recusa com a sessão guardada no aparelho
/// (RN-340: vale o mesmo que recusar dentro do app).
@pragma('vm:entry-point')
Future<void> respostaDoChamadoNoFundo(NotificationResponse r) async {
  final pedido = r.payload;
  if (r.actionId != _recusar || pedido == null || pedido == _teste) return;
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  final l = LoginEmailSupabase(guarda: GuardaPreferencias(), ativo: true);
  try {
    if (await l.retomar()) {
      await l.chamarFuncao('recusar_chamado', {'p_pedido': pedido});
    }
  } catch (_) {
    // Sem internet: o chamado vence sozinho em 45 s (RN-18).
  }
}
