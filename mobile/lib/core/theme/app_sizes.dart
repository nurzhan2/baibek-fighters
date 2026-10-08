/// Радиусы, отступы, высоты (STYLE_GUIDE §4).
class AppSizes {
  AppSizes._();

  static const double pad = 20;
  static const double gap = 12;
  static const double section = 26;

  static const double rPhoto = 22; // карточка-фото 20–24
  static const double rCard = 16; // карточка / строка списка
  static const double rField = 12; // поле / кнопка / чип
  static const double rTile = 20; // плитка-статистика
  static const double rNav = 14; // плитка таб-бара
  static const double rSheet = 28;

  static const double cta = 56;
  static const double chip = 38;
  static const double navHeight = 72;

  // совместимость со старым кодом
  static const double radius = rCard;
  static const double radiusSmall = rField;
  static const double qrButton = 68;
}
