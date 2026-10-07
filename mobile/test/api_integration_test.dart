// Интеграционный прогон Api*-репозиториев против запущенного бэкенда (docs/API.md).
// Обычный `flutter test` его пропускает. Запуск:
//   flutter test test/api_integration_test.dart --dart-define=API_IT=true --dart-define=API_URL=http://127.0.0.1:8010
// Бэкенд — с сидом (`python -m app.seed`), dev-код 0000.
import 'package:baibek_fighters/core/format.dart';
import 'package:baibek_fighters/data/api_client.dart';
import 'package:baibek_fighters/data/api_repositories.dart';
import 'package:flutter_test/flutter_test.dart';

const runIt = bool.fromEnvironment('API_IT');

void main() {
  group('API (боевой режим)', () {
    late MemoryTokenStore tokens;
    late ApiClient api;
    late ApiAuthRepository auth;
    late ApiGymRepository repo;

    setUp(() {
      tokens = MemoryTokenStore();
      api = ApiClient(tokens);
      auth = ApiAuthRepository(api);
      repo = ApiGymRepository(api);
    });

    test('витринный клиент: вход, профиль, главная, QR, каталоги, ачивки, лидерборд', () async {
      final cfg = await repo.config();
      expect(cfg.gymName, isNotEmpty);
      expect(cfg.belts, isNotEmpty);

      await auth.requestOtp('+77011000001');
      final s = await auth.verifyOtp('+77011000001', '0000');
      expect(s.user.phone, '+77011000001');
      expect(await auth.restoreSession(), isTrue);

      final me = await repo.me();
      expect(me.profiles, isNotEmpty);
      final pid = me.profiles.first.id;

      final home = await repo.home(pid);
      expect(home.week.length, 7);
      expect(home.streak.current, greaterThan(0));
      expect(home.membership, isNotNull);

      final qr = await repo.qr(pid);
      expect(qr.token, startsWith('bf1.'));
      expect(qr.refreshInSeconds, 30);

      final sections = await repo.sections();
      expect(sections.length, greaterThanOrEqualTo(6));
      expect((await repo.trainers()), isNotEmpty);

      final today = almatyToday();
      final sched = await repo.schedule(from: isoDate(today), to: isoDate(today.add(const Duration(days: 6))), profileId: pid);
      expect(sched, isNotEmpty);

      final plans = await repo.plans();
      expect(plans.any((p) => p.price == 20000 && p.visits == 12), isTrue);

      expect((await repo.memberships(pid)), isNotEmpty);
      final att = await repo.attendances(pid, limit: 5);
      expect(att.total, greaterThan(0));
      expect(att.items.length, lessThanOrEqualTo(5));

      expect((await repo.achievements(pid)).any((a) => a.earned), isTrue);
      expect((await repo.level(pid)).code, isNotEmpty);
      final board = await repo.leaderboard(profileId: pid);
      expect(board.items, isNotEmpty);

      final n = await repo.notifications();
      expect(n.items, isNotNull);
      expect((await repo.news()), isNotNull);
      expect((await repo.referral()).code, isNotEmpty);
      final w = await repo.weight(pid);
      expect(w.items, isNotNull);
      expect((await repo.payments(pid)), isNotNull);
      expect((await repo.bookings(pid)), isNotNull);
    });

    test('автообновление токена: протухший access → refresh → запрос проходит', () async {
      await auth.requestOtp('+77011000002');
      await auth.verifyOtp('+77011000002', '0000');
      final refresh = await tokens.refresh;
      await tokens.save('expired.token', refresh!);
      final me = await repo.me();
      expect(me.user.phone, '+77011000002');
      expect(await tokens.access, isNot('expired.token'));
    });

    test('сессия протухла совсем → onSessionExpired и ошибка 401', () async {
      await auth.requestOtp('+77011000003');
      await auth.verifyOtp('+77011000003', '0000');
      await tokens.save('broken', 'also.broken');
      var expired = false;
      api.onSessionExpired = () => expired = true;
      await expectLater(repo.me(), throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)));
      expect(expired, isTrue);
      expect(await tokens.refresh, isNull);
    });

    test('ошибки API: неверный код → otp_invalid, чужой профиль → profile_not_found', () async {
      await auth.requestOtp('+77011000004');
      await expectLater(auth.verifyOtp('+77011000004', '9999'), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'otp_invalid')));
      await auth.verifyOtp('+77011000004', '0000');
      await expectLater(repo.home(999999), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'profile_not_found')));
    });

    test('новый клиент: онбординг, ребёнок, вес и цель, пробное, покупка, заморозка, запись', () async {
      final phone = '+7702${(DateTime.now().millisecondsSinceEpoch % 10000000).toString().padLeft(7, '0')}';
      await auth.requestOtp(phone);
      final s = await auth.verifyOtp(phone, '0000');
      expect(s.isNew, isTrue);
      expect(s.user.onboarded, isFalse);

      // онбординг
      final p = await repo.onboarding({'name': 'Тест Клиент', 'birth_date': '1998-02-03', 'gender': 'm', 'height_cm': 178, 'weight_kg': 80.5, 'experience': 'newbie', 'goal': 'learn'});
      expect(p.name, 'Тест Клиент');
      expect(p.weightKg, 80.5);
      expect((await repo.me()).user.onboarded, isTrue);

      // правка профиля и язык
      final p2 = await repo.updateProfile(p, {'height_cm': 180});
      expect(p2.heightCm, 180);
      expect((await repo.patchMe(lang: 'kk')).lang, 'kk');

      // ребёнок
      final child = await repo.addChild({'name': 'Алихан', 'birth_date': '2016-03-01', 'gender': 'm'});
      expect(child.isChild, isTrue);
      expect((await repo.me()).profiles.length, 2);
      final qrChild = await repo.qr(child.id);
      expect(qrChild.token, startsWith('bf1.${child.id}.'));

      // вес, замеры, цель
      await repo.addWeight(p.id, weightKg: 79.8, measurements: {'chest': 100, 'waist': 85}, note: 'тест');
      final w = await repo.weight(p.id);
      expect(w.items.last.weightKg, 79.8);
      expect(w.items.last.measurements['waist'], 85);
      final t = await repo.setTarget(p.id, targetWeightKg: 70, targetDate: isoDate(almatyToday().add(const Duration(days: 14))), weightClass: 'до 70 кг');
      expect(t.targetWeightKg, 70);
      expect(t.warning, isNotNull); // слишком быстрый темп
      await repo.deleteWeight(w.items.last.id);

      // пробное занятие
      await repo.trialRequest(name: 'Друг', phone: '+77010000000', comment: 'тест');

      // покупка 20 000 ₸
      final plans = await repo.plans();
      final plan = plans.firstWhere((x) => x.price == 20000 && x.sectionIds.length == 1);
      final res = await repo.pay(plan.id, p.id);
      expect(res.payment.status, 'paid');
      expect(res.membership, isNotNull);
      expect(res.membership!.visitsTotal, plan.visits);
      expect(res.membership!.status, 'active');

      final home = await repo.home(p.id);
      expect(home.membership!.id, res.membership!.id);
      expect(home.totalVisits, 0);

      // заморозка: запрос → отзыв
      final f = await repo.requestFreeze(res.membership!.id, days: 5, reason: 'тест');
      expect(f.status, 'pending');
      // второй запрос при уже поданном — 409 (freeze_pending или freeze_limit, если лимит тарифа = 1)
      await expectLater(repo.requestFreeze(res.membership!.id, days: 3), throwsA(isA<ApiException>().having((e) => e.status, 'status', 409)));
      await repo.cancelFreeze(f.id);
      final detail = await repo.membership(res.membership!.id);
      expect(detail.freezes.where((x) => x.status == 'pending'), isEmpty);

      // запись на занятие секции абонемента (если для неё нужна запись)
      final today = almatyToday();
      final sched = await repo.schedule(from: isoDate(today), to: isoDate(today.add(const Duration(days: 7))), profileId: p.id);
      final bookable = sched.where((i) => plan.sectionIds.contains(i.section.id) && i.section.requiresBooking && !i.cancelled && i.startsAt.isAfter(DateTime.now().add(const Duration(hours: 3)))).toList();
      if (bookable.isNotEmpty) {
        final slot = bookable.first;
        final b = await repo.book(slot.slotId, slot.date, p.id);
        expect(['booked', 'waitlist'], contains(b.status));
        expect((await repo.bookings(p.id)).any((x) => x.id == b.id), isTrue);
        await expectLater(repo.book(slot.slotId, slot.date, p.id), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'already_booked')));
        await repo.cancelBooking(b.id);
      }

      // уведомления: прочитать все
      await repo.readAll();
      expect((await repo.notifications()).unread, 0);

      // удаление ребёнка и аккаунта
      await repo.deleteChild(child.id);
      expect((await repo.me()).profiles.length, 1);
      await auth.deleteAccount();
      expect(await auth.restoreSession(), isFalse);
    });
  }, skip: runIt ? false : 'нужен бэкенд: --dart-define=API_IT=true');
}
