// s14: офлайн — кэш GET-ответов, баннер «нет интернета / сервер недоступен», «уменьшить движение».
import 'dart:convert';

import 'package:baibek_fighters/core/widgets/common.dart';
import 'package:baibek_fighters/core/widgets/flame.dart';
import 'package:baibek_fighters/core/widgets/net_banner.dart';
import 'package:baibek_fighters/data/api_client.dart';
import 'package:baibek_fighters/data/net_status.dart';
import 'package:baibek_fighters/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _json(int status, Object body) => http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json; charset=utf-8'});

/// Сервер, которого то нет (сеть), то он отвечает 503, то нормально.
class _Server {
  String mode = 'ok'; // ok | offline | down
  int calls = 0;
  late final client = MockClient((req) async {
    calls++;
    if (mode == 'offline') throw http.ClientException('no route');
    if (mode == 'down') return _json(503, {'error': {'code': 'unavailable', 'message': ''}});
    if (req.url.path.endsWith('/me/qr')) return _json(200, {'token': 'T$calls'});
    return _json(200, {'items': [{'id': 1, 'path': req.url.path}]});
  });
}

ApiClient _api(_Server srv, {NetStatus? net}) {
  final tokens = MemoryTokenStore()..save('a', 'r');
  return ApiClient(tokens, client: srv.client, baseUrl: 'http://x/api/v1', cache: MemoryResponseCache(), net: net ?? NetStatus(internetProbe: () async => false));
}

void main() {
  test('без сети GET отдаёт последний удачный ответ из кэша, статус — offline', () async {
    final srv = _Server();
    final api = _api(srv);
    final fresh = await api.get('/news');
    expect((fresh['items'] as List).first['path'], '/api/v1/news');
    srv.mode = 'offline';
    final cached = await api.get('/news');
    expect(cached, fresh);
    await Future<void>.delayed(Duration.zero);
    expect(api.net.state, NetState.offline);
    srv.mode = 'ok';
    await api.get('/news');
    expect(api.net.state, NetState.online);
    expect(api.net.justRestored, isTrue);
    api.net.dispose();
  });

  test('503 — «сервер недоступен», данные из кэша; без кэша — ошибка', () async {
    final srv = _Server();
    final api = _api(srv);
    await api.get('/schedule', query: {'from': '2026-10-12'});
    srv.mode = 'down';
    final cached = await api.get('/schedule', query: {'from': '2026-10-12'});
    expect(cached['items'], isNotEmpty);
    expect(api.net.state, NetState.serverDown);
    // другой запрос (другие параметры) в кэше не лежит
    await expectLater(api.get('/schedule', query: {'from': '2026-10-19'}), throwsA(isA<ApiException>()));
    api.net.dispose();
  });

  test('QR и запись (POST) из кэша не берутся; выход чистит кэш', () async {
    final srv = _Server();
    final api = _api(srv);
    await api.get('/me/qr');
    await api.get('/memberships');
    srv.mode = 'offline';
    await expectLater(api.get('/me/qr'), throwsA(isA<ApiException>().having((e) => e.isNetwork, 'network', true)));
    await expectLater(api.post('/bookings', body: {'slot_id': 1}), throwsA(isA<ApiException>()));
    expect(await api.get('/memberships'), isNotNull);
    await api.clearCache();
    await expectLater(api.get('/memberships'), throwsA(isA<ApiException>()));
    api.net.dispose();
  });

  test('интернет есть, а сервер не отвечает — serverDown, не offline', () async {
    final srv = _Server()..mode = 'offline';
    final api = _api(srv, net: NetStatus(internetProbe: () async => true));
    await expectLater(api.get('/home'), throwsA(isA<ApiException>()));
    await Future<void>.delayed(Duration.zero);
    expect(api.net.state, NetState.serverDown);
    api.net.dispose();
  });

  Widget host(NetStatus net, {bool reduce = false, Widget? child}) => MaterialApp(
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru'), Locale('kk')],
        localizationsDelegates: const [S.delegate, GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
        builder: (context, c) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
          child: NetBanner(status: net, child: c!),
        ),
        home: Scaffold(body: child ?? const Text('контент')),
      );

  testWidgets('баннер: нет сети → «Повторить» → связь восстановлена → исчезает', (tester) async {
    var up = false;
    final net = NetStatus(ping: () async => up, internetProbe: () async => false);
    await tester.pumpWidget(host(net));
    expect(find.textContaining('Нет интернета'), findsNothing);

    await net.reportNetworkError();
    await tester.pumpAndSettle();
    expect(find.textContaining('Нет интернета'), findsOneWidget);
    expect(find.text('контент'), findsOneWidget); // контент не закрыт, а сдвинут

    up = true;
    await tester.tap(find.textContaining('Нет интернета'));
    await tester.pumpAndSettle();
    expect(find.text('Связь восстановлена'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Связь восстановлена'), findsNothing);
    net.dispose();
  });

  testWidgets('баннер «сервер недоступен» на казахском не переполняется на 360 px с шрифтом ×1.3', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final net = NetStatus()..reportServerDown();
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('kk'),
      supportedLocales: const [Locale('ru'), Locale('kk')],
      localizationsDelegates: const [S.delegate, GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
        child: NetBanner(status: net, child: c!),
      ),
      home: const Scaffold(body: SizedBox()),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('сервері'), findsOneWidget);
    expect(tester.takeException(), isNull);
    net.dispose();
  });

  testWidgets('«уменьшить движение»: скелетон и огонёк стрика не крутят бесконечную анимацию', (tester) async {
    final net = NetStatus();
    await tester.pumpWidget(host(net, reduce: true, child: const Column(children: [Skeleton(height: 40), StreakFlame(value: 5)])));
    // с бесконечной анимацией pumpAndSettle упал бы по таймауту
    await tester.pumpAndSettle();
    expect(find.byType(Skeleton), findsOneWidget);
    net.dispose();
  });
}
