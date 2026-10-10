/// Радиусы, отступы, высоты (STYLE_GUIDE §4).
class AppSizes {
  AppSizes._();

  static const double pad = 16;
  static const double gap = 10;
  static const double section = 18;

  static const double rPhoto = 18; // карточка-фото 20–24
  static const double rCard = 14; // карточка / строка списка
  static const double rField = 12; // поле / кнопка / чип
  static const double rTile = 18; // плитка-статистика
  static const double rNav = 12; // плитка таб-бара
  static const double rSheet = 28;

  static const double cta = 52;
  static const double chip = 38;
  static const double navHeight = 64;
  static const double navGapBottom = 10; // остров над системной полоской / safe area

  // совместимость со старым кодом
  static const double radius = rCard;
  static const double radiusSmall = rField;
  static const double qrButton = 68;
}
