import 'package:baibek_fighters/controllers/session_controller.dart';
import 'package:baibek_fighters/data/repositories.dart';

/// Клиент «с нуля» для тестов: профиль заполняется как после онбординга, абонемент куплен («Бокс + ММА»).
/// Демо-хранилище само ничего не выдумывает, поэтому тесты создают данные через те же вызовы, что и приложение.
Future<void> onboardClient(GymRepository repo, {SessionController? session, bool buyPlan = true}) async {
  final data = <String, dynamic>{
    'name': 'Тест Клиентов',
    'birth_date': '1995-05-01',
    'gender': 'm',
    'height_cm': 176,
    'weight_kg': 80.0,
    'experience': '1_3',
    'goal': 'compete',
    'section_ids': [1, 2],
  };
  if (session != null) {
    await session.completeOnboarding(data);
  } else {
    await repo.onboarding(data);
  }
  if (buyPlan) await repo.pay(20, 1);
}
