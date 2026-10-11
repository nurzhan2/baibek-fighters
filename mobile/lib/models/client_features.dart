// Модели этапа s18: промокоды, подарки, день рождения, оценка тренера, соревнования, семья (docs/API.md §14).
import 'models.dart';

int _i(dynamic v, [int d = 0]) => (v as num?)?.toInt() ?? d;
String _s(dynamic v, [String d = '']) => v == null ? d : v.toString();
List<Map<String, dynamic>> _list(dynamic v) => ((v as List?) ?? const []).cast<Map<String, dynamic>>();
DateTime? _dt(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());

/// Праздничная карточка на главной (только поздравление, без скидки). Тексты — из шаблонов админки.
class BirthdayCard {
  final int profileId;
  final String name;
  final bool isChild;
  final int? age;
  final String title;
  final String body;
  const BirthdayCard({required this.profileId, required this.name, this.isChild = false, this.age, required this.title, required this.body});

  factory BirthdayCard.fromJson(Map<String, dynamic> j) => BirthdayCard(
        profileId: _i(j['profile_id']),
        name: _s(j['name']),
        isChild: j['is_child'] == true,
        age: (j['age'] as num?)?.toInt(),
        title: _s(j['title']),
        body: _s(j['body']),
      );
}

/// «Как прошла тренировка?» — через ~1 ч после отметки, один раз за занятие.
class RatePrompt {
  final int attendanceId;
  final String date;
  final SectionRef section;
  final String sectionNameKk;
  final String? trainerName;
  final String? trainerPhoto;
  const RatePrompt({required this.attendanceId, required this.date, required this.section, this.sectionNameKk = '', this.trainerName, this.trainerPhoto});

  factory RatePrompt.fromJson(Map<String, dynamic> j) {
    final sec = (j['section'] as Map<String, dynamic>?) ?? const {};
    final tr = j['trainer'] as Map<String, dynamic>?;
    return RatePrompt(
      attendanceId: _i(j['attendance_id']),
      date: _s(j['date']),
      section: SectionRef.fromJson(sec),
      sectionNameKk: _s(sec['name_kk']),
      trainerName: tr == null ? null : _s(tr['name']),
      trainerPhoto: tr == null ? null : tr['photo_url'] as String?,
    );
  }

  String sectionFor(String lang) => lang == 'kk' && sectionNameKk.isNotEmpty ? sectionNameKk : section.name;
}

/// Итог проверки промокода: сколько платить. applied — что сработало: promo / referral (лучшая скидка) / null.
class PromoQuote {
  final String code;
  final int price;
  final int amount;
  final int discount;
  final String? applied;
  const PromoQuote({required this.code, required this.price, required this.amount, required this.discount, this.applied});

  factory PromoQuote.fromJson(Map<String, dynamic> j) {
    final promo = j['promo'] as Map<String, dynamic>?;
    return PromoQuote(
      code: _s(promo?['code'] ?? j['code']),
      price: _i(j['price']),
      amount: _i(j['amount']),
      discount: _i(j['discount']),
      applied: j.containsKey('applied') ? j['applied'] as String? : 'promo',
    );
  }

  bool get promoApplied => applied == 'promo';
}

/// Подарочный абонемент. Для покупателя есть телефон получателя, сумма и ссылка; для получателя — нет.
class Gift {
  final String code;
  final String planName;
  final int? planId;
  final String recipientName;
  final String recipientPhone;
  final String message;
  final String status; // active | redeemed | expired | cancelled
  final String expiresOn;
  final DateTime? createdAt;
  final String fromName;
  final int? amount;
  final String link;
  final int? visits;
  final int? durationDays;

  const Gift({
    required this.code,
    required this.planName,
    this.planId,
    this.recipientName = '',
    this.recipientPhone = '',
    this.message = '',
    this.status = 'active',
    this.expiresOn = '',
    this.createdAt,
    this.fromName = '',
    this.amount,
    this.link = '',
    this.visits,
    this.durationDays,
  });

  factory Gift.fromJson(Map<String, dynamic> j) {
    final plan = j['plan'] as Map<String, dynamic>?;
    return Gift(
      code: _s(j['code']),
      planName: _s(j['plan_name']),
      planId: (j['plan_id'] as num?)?.toInt(),
      recipientName: _s(j['recipient_name']),
      recipientPhone: _s(j['recipient_phone']),
      message: _s(j['message']),
      status: _s(j['status'], 'active'),
      expiresOn: _s(j['expires_on']),
      createdAt: _dt(j['created_at']),
      fromName: _s(j['from_name']),
      amount: (j['amount'] as num?)?.toInt(),
      link: _s(j['link']),
      visits: (plan?['visits'] as num?)?.toInt(),
      durationDays: (plan?['duration_days'] as num?)?.toInt(),
    );
  }

  Gift copyWith({String? status}) => Gift(
        code: code, planName: planName, planId: planId, recipientName: recipientName, recipientPhone: recipientPhone,
        message: message, status: status ?? this.status, expiresOn: expiresOn, createdAt: createdAt, fromName: fromName,
        amount: amount, link: link, visits: visits, durationDays: durationDays,
      );
}

class GiftsData {
  final List<Gift> sent;
  final List<Gift> received;
  const GiftsData({this.sent = const [], this.received = const []});

  factory GiftsData.fromJson(Map<String, dynamic> j) =>
      GiftsData(sent: _list(j['sent']).map(Gift.fromJson).toList(), received: _list(j['received']).map(Gift.fromJson).toList());
}

class TournamentEntryRef {
  final int profileId;
  final String status; // applied | going | declined
  final String weightClass;
  const TournamentEntryRef({required this.profileId, required this.status, this.weightClass = ''});

  factory TournamentEntryRef.fromJson(Map<String, dynamic> j) =>
      TournamentEntryRef(profileId: _i(j['profile_id']), status: _s(j['status'], 'applied'), weightClass: _s(j['weight_class']));
}

class TournamentResult {
  final int id;
  final int tournamentId;
  final String tournament;
  final String tournamentKk;
  final String date;
  final String city;
  final String fighter;
  final int? profileId;
  final int place; // 1–3 медаль, 0 — участие
  final String category;
  final String? photoUrl;
  final bool me;

  const TournamentResult({
    required this.id,
    required this.tournamentId,
    required this.tournament,
    this.tournamentKk = '',
    required this.date,
    this.city = '',
    required this.fighter,
    this.profileId,
    this.place = 0,
    this.category = '',
    this.photoUrl,
    this.me = false,
  });

  factory TournamentResult.fromJson(Map<String, dynamic> j) => TournamentResult(
        id: _i(j['id']),
        tournamentId: _i(j['tournament_id']),
        tournament: _s(j['tournament']),
        tournamentKk: _s(j['tournament_kk']),
        date: _s(j['date']),
        city: _s(j['city']),
        fighter: _s(j['fighter']),
        profileId: (j['profile_id'] as num?)?.toInt(),
        place: _i(j['place']),
        category: _s(j['category']),
        photoUrl: j['photo_url'] as String?,
        me: j['me'] == true,
      );

  String tournamentFor(String lang) => lang == 'kk' && tournamentKk.isNotEmpty ? tournamentKk : tournament;
}

class Tournament {
  final int id;
  final String name;
  final String nameKk;
  final String date;
  final String? dateEnd;
  final String city;
  final String discipline;
  final int? sectionId;
  final String? linkUrl;
  final String description;
  final String descriptionKk;
  final String? applyUntil;
  final bool canApply;
  final int goingCount;
  final List<TournamentEntryRef> myEntries;
  final List<String> going;
  final List<TournamentResult> results;

  const Tournament({
    required this.id,
    required this.name,
    this.nameKk = '',
    required this.date,
    this.dateEnd,
    this.city = '',
    this.discipline = '',
    this.sectionId,
    this.linkUrl,
    this.description = '',
    this.descriptionKk = '',
    this.applyUntil,
    this.canApply = false,
    this.goingCount = 0,
    this.myEntries = const [],
    this.going = const [],
    this.results = const [],
  });

  factory Tournament.fromJson(Map<String, dynamic> j) => Tournament(
        id: _i(j['id']),
        name: _s(j['name']),
        nameKk: _s(j['name_kk']),
        date: _s(j['date']),
        dateEnd: j['date_end'] as String?,
        city: _s(j['city']),
        discipline: _s(j['discipline']),
        sectionId: (j['section_id'] as num?)?.toInt(),
        linkUrl: j['link_url'] as String?,
        description: _s(j['description']),
        descriptionKk: _s(j['description_kk']),
        applyUntil: j['apply_until'] as String?,
        canApply: j['can_apply'] == true,
        goingCount: _i(j['going_count']),
        myEntries: _list(j['my_entries']).map(TournamentEntryRef.fromJson).toList(),
        going: ((j['going'] as List?) ?? const []).map((e) => e.toString()).toList(),
        results: _list(j['results']).map(TournamentResult.fromJson).toList(),
      );

  String nameFor(String lang) => lang == 'kk' && nameKk.isNotEmpty ? nameKk : name;
  String descriptionFor(String lang) => lang == 'kk' && descriptionKk.isNotEmpty ? descriptionKk : description;
  TournamentEntryRef? entryFor(int profileId) => myEntries.where((e) => e.profileId == profileId).firstOrNull;

  Tournament copyWith({List<TournamentEntryRef>? myEntries, int? goingCount, List<String>? going}) => Tournament(
        id: id, name: name, nameKk: nameKk, date: date, dateEnd: dateEnd, city: city, discipline: discipline,
        sectionId: sectionId, linkUrl: linkUrl, description: description, descriptionKk: descriptionKk,
        applyUntil: applyUntil, canApply: canApply, goingCount: goingCount ?? this.goingCount,
        myEntries: myEntries ?? this.myEntries, going: going ?? this.going, results: results,
      );
}

class TournamentList {
  final List<Tournament> upcoming;
  final List<Tournament> past;
  const TournamentList({this.upcoming = const [], this.past = const []});

  factory TournamentList.fromJson(Map<String, dynamic> j) => TournamentList(
      upcoming: _list(j['upcoming']).map(Tournament.fromJson).toList(), past: _list(j['past']).map(Tournament.fromJson).toList());
}

class MedalRow {
  final String fighter;
  final int gold, silver, bronze;
  final bool me;
  const MedalRow({required this.fighter, this.gold = 0, this.silver = 0, this.bronze = 0, this.me = false});

  factory MedalRow.fromJson(Map<String, dynamic> j) =>
      MedalRow(fighter: _s(j['fighter']), gold: _i(j['gold']), silver: _i(j['silver']), bronze: _i(j['bronze']), me: j['me'] == true);
}

class ResultsBoard {
  final List<TournamentResult> items;
  final List<MedalRow> medalTable;
  const ResultsBoard({this.items = const [], this.medalTable = const []});

  factory ResultsBoard.fromJson(Map<String, dynamic> j) => ResultsBoard(
      items: _list(j['items']).map(TournamentResult.fromJson).toList(), medalTable: _list(j['medal_table']).map(MedalRow.fromJson).toList());
}

class Medals {
  final int gold, silver, bronze, tournaments;
  final List<TournamentResult> items;
  const Medals({this.gold = 0, this.silver = 0, this.bronze = 0, this.tournaments = 0, this.items = const []});

  factory Medals.fromJson(Map<String, dynamic> j) => Medals(
        gold: _i(j['gold']),
        silver: _i(j['silver']),
        bronze: _i(j['bronze']),
        tournaments: _i(j['tournaments']),
        items: _list(j['items']).map(TournamentResult.fromJson).toList(),
      );

  int get total => gold + silver + bronze;
}

/// Профиль в семейном экране: абонемент, стрик, ближайшее занятие, посещения.
class FamilyMember {
  final Profile profile;
  final Membership? membership;
  final int membershipsCount;
  final Streak streak;
  final ScheduleItem? nextClass;
  final int visitsMonth;
  final String? lastVisitDate;
  final DateTime? lastVisitAt;
  final String? lastVisitSection;
  final bool checkedInToday;

  const FamilyMember({
    required this.profile,
    this.membership,
    this.membershipsCount = 0,
    this.streak = const Streak(),
    this.nextClass,
    this.visitsMonth = 0,
    this.lastVisitDate,
    this.lastVisitAt,
    this.lastVisitSection,
    this.checkedInToday = false,
  });

  factory FamilyMember.fromJson(Map<String, dynamic> j) {
    final last = j['last_visit'] as Map<String, dynamic>?;
    return FamilyMember(
      profile: Profile.fromJson(j['profile'] as Map<String, dynamic>),
      membership: j['membership'] == null ? null : Membership.fromJson(j['membership'] as Map<String, dynamic>),
      membershipsCount: _i(j['memberships_count']),
      streak: Streak.fromJson((j['streak'] as Map<String, dynamic>?) ?? const {}),
      nextClass: j['next_class'] == null ? null : ScheduleItem.fromJson(j['next_class'] as Map<String, dynamic>),
      visitsMonth: _i(j['visits_month']),
      lastVisitDate: last == null ? null : _s(last['date']),
      lastVisitAt: last == null ? null : _dt(last['checked_at']),
      lastVisitSection: last == null ? null : _s((last['section'] as Map<String, dynamic>?)?['name']),
      checkedInToday: j['checked_in_today'] == true,
    );
  }
}
