import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../theme/app_colors.dart';

/// Фото из `assets/photos/<имя>.(png|jpg|jpeg|webp)` — имена в docs/PHOTO_PROMPTS.md.
/// Файла нет → тёмная заглушка с крупной иконкой; как только заказчик положит файл, он подхватится сам.
class PhotoLibrary {
  PhotoLibrary._();

  static Future<Map<String, String>>? _index;

  static Future<Map<String, String>> index() => _index ??= _load();

  static Future<Map<String, String>> _load() async {
    try {
      final m = await AssetManifest.loadFromAssetBundle(rootBundle);
      final out = <String, String>{};
      for (final k in m.listAssets()) {
        if (!k.startsWith('assets/photos/')) continue;
        final file = k.substring('assets/photos/'.length);
        final dot = file.lastIndexOf('.');
        if (dot > 0) out[file.substring(0, dot)] = k;
      }
      return out;
    } catch (_) {
      return {};
    }
  }

  @visibleForTesting
  static void reset() => _index = null;
}

/// Имя фото секции по названию (на сервере у секции нет кода).
String sectionPhotoName(String name, {bool isKids = false}) {
  final n = name.toLowerCase();
  if (isKids || n.contains('дет') || n.contains('бала')) return 'sec_kids';
  if (n.contains('кик')) return 'sec_kickboxing';
  if (n.contains('грэп') || n.contains('грепл') || n.contains('grappl')) return 'sec_grappling';
  if (n.contains('борьб') || n.contains('күрес') || n.contains('wrest')) return 'sec_wrestling';
  if (n.contains('бокс') || n.contains('box')) return 'sec_boxing';
  return 'sec_mma';
}

class AppPhoto extends StatelessWidget {
  final String name;
  final BoxFit fit;
  final Alignment alignment;
  final IconData icon;
  final double? width;
  final double? height;
  /// false — пока файла нет, ничего не рисуем (для вставки-пилюли в заголовке: под ней свой фон)
  final bool placeholder;

  const AppPhoto(this.name, {super.key, this.fit = BoxFit.cover, this.alignment = Alignment.center, this.icon = Iconsax.gallery, this.width, this.height, this.placeholder = true});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: FutureBuilder<Map<String, String>>(
        future: PhotoLibrary.index(),
        builder: (context, snap) {
          final path = snap.data?[name];
          final empty = placeholder ? PhotoPlaceholder(icon: icon) : Icon(icon, size: (height ?? 24) * 0.6, color: Colors.white.withValues(alpha: 0.85));
          if (path == null) return empty;
          return Image.asset(path, fit: fit, alignment: alignment, width: width, height: height, errorBuilder: (_, _, _) => empty);
        },
      ),
    );
  }
}

/// Заглушка: тёмный градиент surface2 → bg и крупная иконка.
class PhotoPlaceholder extends StatelessWidget {
  final IconData icon;
  const PhotoPlaceholder({super.key, this.icon = Iconsax.gallery});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: LinearGradient(colors: [AppColors.surface2, AppColors.bg], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
      child: LayoutBuilder(
        builder: (_, c) {
          final s = (c.biggest.shortestSide.isFinite ? c.biggest.shortestSide : 120) * 0.38;
          return Center(child: Icon(icon, size: s.clamp(18, 96), color: AppColors.text3.withValues(alpha: 0.55)));
        },
      ),
    );
  }
}

/// Фото на всю ширину с градиентом к чёрному снизу (bg 0% → 90%) — под заголовки и формы.
class PhotoHero extends StatelessWidget {
  final String photo;
  final double height;
  final IconData icon;
  final Widget? child;
  final Alignment alignment;
  final double bottomFade;

  const PhotoHero(this.photo, {super.key, this.height = 460, this.icon = Iconsax.gallery, this.child, this.alignment = Alignment.topCenter, this.bottomFade = 0.9});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(fit: StackFit.expand, children: [
        AppPhoto(photo, icon: icon, alignment: alignment),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.black.withValues(alpha: 0.35), Colors.transparent, AppColors.bg.withValues(alpha: bottomFade), AppColors.bg],
              stops: const [0, 0.35, 0.85, 1],
            ),
          ),
        ),
        ?child,
      ]),
    );
  }
}
