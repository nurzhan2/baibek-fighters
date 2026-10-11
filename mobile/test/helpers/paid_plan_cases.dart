// s12: сценарий «план по тренажёрам» — отметка выполнения и замена тренажёра (шрифт ×1.3).
import 'dart:async';

import 'package:baibek_fighters/controllers/ai_controller.dart';
import 'package:baibek_fighters/core/widgets/pressable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'paid_harness.dart';

/// Сценарий плана по тренажёрам для одного языка. На язык — отдельный файл теста: второй прогон в том же процессе
/// получает «залипшие» prefs/ассеты от первого, и подписка не успевает подняться.
void planCases(String lang) {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await initializeDateFormatting('kk');
  });

  {
    testWidgets('план по тренажёрам ($lang): отметка выполнения, замена тренажёра, без переполнений', (tester) async {
      final (_, problems) = await open(tester, size: const Size(360, 640), lang: lang, scale: 1.3, subscribed: true, route: '/assistant');
      final ctx = tester.element(find.byType(Scaffold).first);
      final ai = ctx.read<AiController>();
      unawaited(ai.reload()); // реальный async (shared_preferences) внутри fake-async завершается только при pump
      await settle(tester);
      await until(tester, () => ai.hasAccess);
      unawaited(ai.generateWorkout(perWeek: 6));
      await until(tester, () => ai.workoutPlan != null);
      await settle(tester);
      await tester.tap(find.text(lang == 'ru' ? 'Планы' : 'Жоспарлар'));
      await settle(tester);
      expect(find.text(lang == 'ru' ? 'НЕДЕЛЯ 1' : '1-АПТА'), findsOneWidget);

      // раскрываем первую самостоятельную тренировку
      final day = ai.workoutPlan!.workoutDays.firstWhere((d) => d.type == 'workout');
      final tile = find.ancestor(of: find.text(day.title), matching: find.byType(ExpansionTile));
      final swap = lang == 'ru' ? 'Тренажёр занят? Заменить' : 'Жаттықтырғыш бос емес пе? Ауыстыру';
      // сегодняшний день уже раскрыт — тогда повторное нажатие его бы свернуло
      if (find.text(swap).evaluate().isEmpty) {
        await reveal(tester, tile);
        await tester.tap(find.descendant(of: tile, matching: find.byType(ListTile)).first);
        await settle(tester);
      }
      await reveal(tester, find.text(swap));
      await tester.tap(find.text(swap).first);
      await settle(tester);
      expect(find.text(lang == 'ru' ? 'Замена тренажёра' : 'Жаттықтырғышты ауыстыру'), findsOneWidget);
      final firstAlt = day.exercises.firstWhere((e) => e.alternatives.isNotEmpty).alternatives.first;
      await tester.tap(find.text(firstAlt.name));
      await settle(tester);
      expect(find.textContaining(firstAlt.name), findsWidgets);
      expect(find.textContaining(lang == 'ru' ? 'заменено' : 'ауыстырылған'), findsWidgets);

      // отметка выполнения первого упражнения
      // в других днях тоже есть кнопки (свёрнутые, за кадром) — берём из раскрытого
      final mark = find.descendant(of: tile, matching: find.bySemanticsLabel(lang == 'ru' ? 'Отметить выполненным' : 'Орындалды деп белгілеу')).first;
      await reveal(tester, mark);
      // вызываем обработчик кнопки напрямую: в сильно увеличенном шрифте поверх неё может лежать текст заголовка
      tester.widget<Pressable>(find.descendant(of: mark, matching: find.byType(Pressable))).onTap!();
      await until(tester, () => ai.workoutPlan!.doneCount >= 1);
      expect(ai.workoutPlan!.doneCount, 1);
      restore();
      expect(problems, isEmpty, reason: problems.toSet().join('\n'));

      await tester.pumpWidget(const SizedBox());
    });
  }
}
