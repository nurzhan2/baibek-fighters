// s12: виджет-тесты пейволла и плана по тренажёрам: вёрстка 360×640 / 430×932, ru/kk, шрифт ×1.3; покупка в демо; отметки и замена.
import 'dart:async';

import 'package:baibek_fighters/controllers/ai_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

/// Основной вертикальный список экрана (горизонтальные чипы и табы пропускаем).

/// Докручивает основной список, пока элемент не окажется в видимой части экрана (ensureVisible во вложенных списках не всегда достаёт).

/// Крутит кадры и реальный I/O, пока условие не выполнится (ассеты и prefs читаются в настоящем async).

// Обработчик нужно вернуть до expect(): иначе binding считает, что тест «потерял» ошибки, и прячет настоящую причину.
import 'helpers/paid_harness.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await initializeDateFormatting('kk');
  });

  for (final size in const [Size(360, 640), Size(430, 932)]) {
    for (final lang in const ['ru', 'kk']) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('пейволл ${size.width.toInt()}x${size.height.toInt()} $lang x$scale — без переполнений', (tester) async {
          final (_, problems) = await open(tester, size: size, lang: lang, scale: scale);
          restore();
          expect(problems, isEmpty, reason: problems.toSet().join('\n'));
          // цены из запасного пути (демо-стор цен не знает)
          // карточки тарифов лежат ниже экрана на маленьких телефонах — список строится лениво, поэтому докручиваем
          await tester.drag(find.byType(Scrollable).first, const Offset(0, -700));
          await settle(tester);
          expect(find.textContaining('₸'), findsWidgets);

          await tester.pumpWidget(const SizedBox());
        });
      }
    }
  }

  testWidgets('демо-покупка с пейволла: доступ открывается, экран закрывается', (tester) async {
    final (deps, problems) = await open(tester, size: const Size(390, 844), lang: 'ru', route: '/assistant');
    final ctx = tester.element(find.byType(Scaffold).first);
    final ai = ctx.read<AiController>();
    unawaited(ai.reload()); // реальный async (shared_preferences) внутри fake-async завершается только при pump
    await settle(tester);
    expect(ai.hasAccess, isFalse);
    GoRouter.of(ctx).push('/ai/paywall');
    await settle(tester);
    expect(find.textContaining('осталось 3 анализа'), findsOneWidget); // счётчик пробных на пейволле
    restore();
    // под пейволлом может лежать и плашка на вкладке ИИ с такой же кнопкой — жмём верхнюю
    final before = find.text('Оформить подписку').evaluate().length;
    expect(before, greaterThan(0));
    await tester.tap(find.text('Оформить подписку').last);
    await settle(tester);
    expect(ai.hasAccess, isTrue);
    expect(find.text('Оформить подписку'), findsNothing); // пейволл закрыт после успешной покупки, вкладка открыта
    expect(ai.status.subscription.active, isTrue);
    restore();
    expect(problems, isEmpty, reason: problems.join('\n'));

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('заблокированная вкладка ИИ показывает плашку подписки', (tester) async {
    final (_, problems) = await open(tester, size: const Size(360, 640), lang: 'ru', scale: 1.3, route: '/assistant');
    expect(find.text('Подписка ИИ'), findsOneWidget);
    restore();
    expect(problems, isEmpty, reason: problems.join('\n'));

    await tester.pumpWidget(const SizedBox());
  });
}
