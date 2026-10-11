// s19: регрессии второго аудита — 5xx при скане, смена профиля в полёте, история чужого профиля.
import 'package:baibek_fighters/data/api_client.dart';
import 'package:baibek_fighters/staff/controllers.dart';
import 'package:baibek_fighters/staff/demo_repository.dart';
import 'package:baibek_fighters/staff/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Сервер отвечает 503 (деплой), а потом приходит в себя.
class _Flaky503Repo extends DemoStaffRepository {
  _Flaky503Repo() : super(latency: Duration.zero);
  final ids = <String>[];
  int fails = 1;

  @override
  Future<ScanResult> scan(String token, {int? sectionId, required String requestId}) async {
    ids.add(requestId);
    if (fails-- > 0) throw const ApiException(503, 'unavailable', 'Сервис недоступен');
    return super.scan(token, sectionId: sectionId, requestId: requestId);
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
  });

  test('s19::скан: 503 от сервера — это «нет связи» с повтором тем же request_id, а не красный отказ', () async {
    final r = _Flaky503Repo();
    await r.login('admin', 'x');
    final c = ScannerController(r, feedback: SilentScanFeedback());
    await c.onCode(r.demoToken(2));
    expect(c.phase, ScanPhase.network);
    await c.retry();
    expect(c.phase, ScanPhase.result);
    expect(c.result!.ok, isTrue);
    expect(r.ids, hasLength(2));
    expect(r.ids[0], r.ids[1]);
    c.dispose();
  });

  test('s19::скан: 403 от сервера остаётся отказом без повтора', () async {
    final r = DemoStaffRepository(latency: Duration.zero);
    await r.login('trainer', 'x');
    final c = ScannerController(r, feedback: SilentScanFeedback());
    await c.onCode(r.demoToken(2)); // клиент другой группы
    expect(c.phase, ScanPhase.result);
    expect(c.result!.ok, isFalse);
    c.dispose();
  });
}
