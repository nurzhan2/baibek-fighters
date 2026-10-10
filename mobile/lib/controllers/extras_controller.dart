import 'package:flutter/foundation.dart';

import '../data/repositories.dart';
import '../models/models.dart';
import 'base.dart';
import 'session_controller.dart';

/// Тренеры, рефералы, пробное занятие — небольшие экраны без привязки к профилю.
class ExtrasController extends ChangeNotifier with Loadable {
  final SessionController session;
  final GymRepository repo;
  ExtrasController(this.session, this.repo) {
    session.addListener(_onSession);
  }

  // реферальный код принадлежит пользователю — после выхода стираем
  void _onSession() {
    if (session.status == SessionStatus.loggedOut && referral != null) {
      referral = null;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    session.removeListener(_onSession);
    super.dispose();
  }

  List<Trainer> trainers = [];
  List<Section> sections = [];
  ReferralInfo? referral;

  Future<void> loadTrainers() => guard(() async {
        trainers = await repo.trainers();
        sections = await repo.sections();
      }, silent: trainers.isNotEmpty);

  Future<void> loadReferral() => guard(() async {
        referral = await repo.referral();
      }, silent: referral != null);

  Future<void> loadSections() => guard(() async {
        sections = await repo.sections();
      }, silent: sections.isNotEmpty);

  Future<int> applyReferral(String code) async {
    final percent = await repo.applyReferral(code.trim());
    referral = await repo.referral();
    await session.refreshMe();
    notifyListeners();
    return percent;
  }

  Future<void> sendTrial({required String name, String? phone, int? sectionId, String? comment}) =>
      repo.trialRequest(name: name, phone: phone, sectionId: sectionId, comment: comment);

  String sectionName(int id) {
    for (final s in sections) {
      if (s.id == id) return s.name;
    }
    return '';
  }
}
