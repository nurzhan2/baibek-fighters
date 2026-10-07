import 'package:baibek_fighters/core/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatMoney', () {
    test('20 000 ₸ с неразрывными пробелами', () {
      expect(formatMoney(20000), '20 000 ₸');
    });

    test('малые и большие суммы', () {
      expect(formatMoney(0), '0 ₸');
      expect(formatMoney(950), '950 ₸');
      expect(formatMoney(1000), '1 000 ₸');
      expect(formatMoney(1234567), '1 234 567 ₸');
    });

    test('отрицательная сумма (скидка)', () {
      expect(formatMoney(-2000), '-2 000 ₸');
    });
  });

  test('mmss', () {
    expect(Fmt.mmss(185), '03:05');
    expect(Fmt.mmss(0), '00:00');
    expect(Fmt.mmss(-4), '00:00');
  });

  test('вес без лишнего нуля', () {
    expect(Fmt.weight(80), '80');
    expect(Fmt.weight(80.5), '80.5');
  });

  test('parseDate / isoDate', () {
    expect(isoDate(parseDate('2026-10-08')), '2026-10-08');
  });
}
