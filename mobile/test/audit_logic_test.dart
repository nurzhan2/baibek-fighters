// Регрессии этапа s8 (аудит логики): каждый тест закрывает баг из docs/BUGS.md.
import 'dart:convert';

import 'package:baibek_fighters/controllers/qr_controller.dart';
import 'package:baibek_fighters/controllers/schedule_controller.dart';
import 'package:baibek_fighters/controllers/session_controller.dart';
import 'package:baibek_fighters/data/api_client.dart';
import 'package:baibek_fighters/data/demo_repositories.dart';
import 'package:baibek_fighters/models/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(int status, Object body) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json; charset=utf-8'});

Future<(SessionController, DemoGymRepository)> _session() async {
  SharedPreferences.setMockInitialValues({});
  final store = DemoStore(latency: Duration.zero);
  final repo = DemoGymRepository(store);
  final s = SessionController(DemoAuthRepository(store), repo);
  await s.boot();
  await s.verify('+77011000001', '0000');
  return (s, repo);
}

/// Репозиторий с управляемыми сбоями/задержками поверх демо.
class _SlowRepo extends DemoGymRepository {
  _SlowRepo(super.s);
  bool failAttendances = false;
  Duration attDelay = Duration.zero;
  Duration schedDelay = Duration.zero;
  int qrCalls = 0;
  Duration Function(String? sectionId)? schedDelayFor;

  @override
  Future<AttendancePage> attendances(int profileId, {int limit = 50, int offset = 0}) async {
    if (attDelay > Duration.zero) await Future<void>.delayed(attDelay);
    if (failAttendances) throw const ApiException(0, 'network', 'offline');
    return super.attendances(profileId, limit: limit, offset: offset);
  }

  @override
  Future<QrToken> qr(int profileId) {
    qrCalls++;
    return super.qr(profileId);
  }

  @override
  Future<List<ScheduleItem>> schedule({required String from, required String to, int? sectionId, int? trainerId, int? profileId}) async {
    final d = schedDelayFor?.call(sectionId?.toString()) ?? schedDelay;
    if (d > Duration.zero) await Future<void>.delayed(d);
    return super.schedule(from: from, to: to, sectionId: sectionId, trainerId: trainerId, profileId: profileId);
  }
}

void main() {
  group('автообновление токена', () {
    Future<(ApiClient, MemoryTokenStore, List<int>)> client(int refreshStatus) async {
      final tokens = MemoryTokenStore();
      await tokens.save('old', 'refresh1');
      final calls = <int>[];
      final mock = MockClient((req) async {
        if (req.url.path.endsWith('/auth/refresh')) {
          calls.add(refreshStatus);
          return refreshStatus == 200
              ? _json(200, {'access_token': 'new', 'refresh_token': 'refresh2'})
              : _json(refreshStatus, {'error': {'code': 'x', 'message': 'm'}});
        }
        return req.headers['Authorization'] == 'Bearer new' ? _json(200, {'ok': true}) : _json(401, {'error': {'code': 'token_invalid', 'message': 'm'}});
      });
      final api = ApiClient(tokens, client: mock, baseUrl: 'http://x/api/v1');
      return (api, tokens, calls);
    }

    test('5xx и 429 на refresh не рвут сессию', () async {
      for (final status in [500, 503, 429]) {
        final (api, tokens, _) = await client(status);
        var expired = false;
        api.onSessionExpired = () => expired = true;
        await expectLater(api.get('/home'), throwsA(isA<ApiException>()));
        expect(expired, isFalse, reason: 'статус $status');
        expect(await tokens.refresh, 'refresh1');
      }
    });

    test('401 на refresh — сессия сброшена; 200 — запрос повторён с новым токеном', () async {
      final (api, tokens, _) = await client(401);
      var expired = false;
      api.onSessionExpired = () => expired = true;
      await expectLater(api.get('/home'), throwsA(isA<ApiException>()));
      expect(expired, isTrue);
      expect(await tokens.refresh, isNull);

      final (api2, tokens2, _) = await client(200);
      expect((await api2.get('/home'))['ok'], isTrue);
      expect(await tokens2.refresh, 'refresh2');
    });
  });

  group('QR-контроллер', () {
    test('уход с экрана до ответа запросов — таймеры не создаются', () async {
      final (session, _) = await _session();
      final repo = _SlowRepo(DemoStore(latency: Duration.zero))..attDelay = const Duration(milliseconds: 80);
      final qr = QrController(session, repo, pollEvery: const Duration(milliseconds: 20), refreshEvery: const Duration(milliseconds: 20));
      final started = qr.start();
      qr.dispose(); // экран закрыли, пока шёл _baseline
      await started;
      final calls = repo.qrCalls;
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(repo.qrCalls, calls, reason: 'после dispose токен больше не запрашивается');
    });

    test('сбой базовой точки при старте не превращает старую отметку в «Засчитано!»', () async {
      final (session, _) = await _session();
      final repo = _SlowRepo(DemoStore(latency: Duration.zero))..failAttendances = true;
      final qr = QrController(session, repo, pollEvery: const Duration(hours: 1), refreshEvery: const Duration(hours: 1));
      await qr.start(); // baseline упал
      repo.failAttendances = false;
      await qr.poll();
      expect(qr.checkedIn, isNull);
      qr.dispose();
    });

    test('новая отметка после базовой точки замечается', () async {
      final (session, _) = await _session();
      final repo = _SlowRepo(DemoStore(latency: Duration.zero));
      final qr = QrController(session, repo, pollEvery: const Duration(hours: 1), refreshEvery: const Duration(hours: 1));
      await qr.start();
      await qr.simulateScan();
      expect(qr.checkedIn, isNotNull);
      qr.dispose();
    });
  });

  group('расписание', () {
    test('ответ, обогнанный более новым запросом, не затирает свежий', () async {
      final (session, _) = await _session();
      final repo = _SlowRepo(DemoStore(latency: Duration.zero));
      final c = ScheduleController(session, repo);
      await c.reload();
      final sections = c.sections;
      expect(sections.length, greaterThan(1));
      // секция A отвечает медленно, B — быстро
      repo.schedDelayFor = (id) => id == '${sections[0].id}' ? const Duration(milliseconds: 150) : Duration.zero;
      final slow = c.setSection(sections[0].id);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      final fast = c.setSection(sections[1].id);
      await Future.wait([slow, fast]);
      expect(c.sectionId, sections[1].id);
      expect(c.items.every((i) => i.section.id == sections[1].id), isTrue, reason: 'в списке только занятия выбранной секции');
      c.dispose();
    });

    test('двойное нажатие «Записаться» не шлёт второй запрос', () async {
      final (session, _) = await _session();
      final repo = _SlowRepo(DemoStore(latency: Duration.zero));
      final c = ScheduleController(session, repo);
      await c.reload();
      final item = c.items.firstWhere((i) => i.section.requiresBooking && i.myBooking == null && !i.cancelled);
      final first = c.book(item);
      await expectLater(c.book(item), throwsA(isA<StateError>()));
      await first;
      expect(c.items.firstWhere((i) => i.slotId == item.slotId && i.date == item.date).myBooking, isNotNull);
      c.dispose();
    });
  });
}
