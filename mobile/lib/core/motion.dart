import 'package:flutter/widgets.dart';

/// «Уменьшить движение» в настройках телефона (Android: «Удалить анимацию», iOS: «Уменьшение движения»).
/// Тогда декоративные анимации (пульс, пружины, заливка кольца) не играем — сразу конечное состояние.
bool reduceMotion(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Длительность с учётом «уменьшить движение»: ноль вместо анимации.
Duration motionDuration(BuildContext context, Duration d) => reduceMotion(context) ? Duration.zero : d;
