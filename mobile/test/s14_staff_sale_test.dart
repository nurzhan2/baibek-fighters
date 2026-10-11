// s14 (BUGS Q25): продажа в Baibek Staff при плохой сети — повтор той же продажи идёт с прежним request_id
// (сервер вернёт чек первой попытки, а не спишет второй раз), а смена тарифа — уже другая продажа с новым id.
import 'package:baibek_fighters/data/api_client.dart';
import 'package:baibek_fighters/staff/controllers.dart';
import 'package:baibek_fighters/staff/demo_repository.dart';
import 'package:baibek_fighters/staff/models.dart';
import 'package:baibek_fighters/staff/staff_app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SellFlaky extends DemoStaffRepository {
  _SellFlaky() : super(latency: Duration.zero);
  final calls = <(int, String)>[]; // (тариф, request_id)
  int fails = 2;

  @override
  Future<Receipt> sell({required int profileId, required int planId, required String method, int? amount, String comment = '', required String requestId, String? promoCode}) async {
    calls.add((planId, requestId));
    if (fails-- > 0) throw const ApiException(0, 'network', 'Нет соединения с сервером');
    return super.sell(profileId: profileId, planId: planId, method: method, amount: amount, comment: comment, requestId: requestId, promoCode: promoCode);
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await initializeDateFormatting('kk');
  });

  testWidgets('продажа: повтор после обрыва — тот же request_id, другой тариф — новый', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(390, 844) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final repo = _SellFlaky();
    await t.pumpWidget(StaffApp(deps: StaffDeps(repo: repo, feedback: SilentScanFeedback.new, demo: true, camera: false)));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(0), 'admin');
    await t.enterText(find.byType(TextField).at(1), 'pass');
    await t.pump();
    await t.tap(find.text('Войти'));
    await t.pumpAndSettle();

    await t.tap(find.text('Продать'));
    await t.pumpAndSettle();
    await t.tap(find.text('Выбрать клиента'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, 'Демо-клиент 6');
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    await t.tap(find.text('Демо-клиент 6').last);
    await t.pumpAndSettle();

    Future<void> pay() async {
      // ошибка прошлой попытки показана снекбаром поверх нижней кнопки — ждём, пока он уйдёт
      await t.pump(const Duration(seconds: 6));
      await t.pumpAndSettle();
      final btn = find.textContaining('Принять оплату');
      await t.scrollUntilVisible(btn.first, 200, scrollable: find.byType(Scrollable).first);
      await t.tap(btn.first);
      await t.pumpAndSettle();
      if (find.text('Оплата получена?').evaluate().isNotEmpty) {
        await t.tap(find.textContaining('Принять оплату').last);
        await t.pumpAndSettle();
      }
    }

    await t.tap(find.text('Бокс · 12 занятий'));
    await t.pumpAndSettle();
    await pay(); // обрыв
    await pay(); // повтор той же продажи — обрыв снова
    expect(repo.calls.length, 2);
    expect(repo.calls[1].$2, repo.calls[0].$2, reason: 'повтор той же продажи должен идти с тем же request_id');

    await t.scrollUntilVisible(find.text('ММА · 12 занятий'), -200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('ММА · 12 занятий'));
    await t.pumpAndSettle();
    await pay(); // другой тариф — новая продажа, проходит
    expect(repo.calls.length, 3);
    expect(repo.calls[2].$1, isNot(repo.calls[0].$1));
    expect(repo.calls[2].$2, isNot(repo.calls[0].$2), reason: 'другой тариф — новый request_id, иначе сервер вернёт чек прошлой попытки');
    expect(find.text('АБОНЕМЕНТ ОФОРМЛЕН'), findsOneWidget);
  });
}
