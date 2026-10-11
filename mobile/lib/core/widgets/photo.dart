import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../config.dart';
import '../theme/app_colors.dart';
import '../motion.dart';

/// Фото-слоты из админки (s9 CMS): имя слота = имя встроенного файла. Есть загруженное — показываем его
/// (с кэшем на диске), нет или не загрузилось — встроенное. Обновляется из конфига зала.
class PhotoSlots {
  PhotoSlots._();

  static final ValueNotifier<Map<String, String>> urls = ValueNotifier(const {});

  static void update(Map<String, String> slots) {
    if (!mapEquals(urls.value, slots)) urls.value = Map.unmodifiable(slots);
  }

  static String? urlFor(String name) => absoluteUrl(urls.value[name]);
}

/// Картинка с сервера: SVG (лого) — векторно, остальное — с кэшем на устройстве (офлайн тоже покажется).
class NetImage extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final Alignment alignment;
  final double? width;
  final double? height;
  final Widget Function() fallback;

  const NetImage(this.url, {super.key, required this.fallback, this.fit = BoxFit.cover, this.alignment = Alignment.center, this.width, this.height});

  @override
  Widget build(BuildContext context) {
    if (url.toLowerCase().split('?').first.endsWith('.svg')) {
      return SvgPicture.network(url, fit: fit, alignment: alignment, width: width, height: height, placeholderBuilder: (_) => fallback());
    }
    // декодируем под размер на экране (×плотность), а не оригинал 1280 px: меньше памяти и рывков при прокрутке
    return LayoutBuilder(builder: (context, c) {
      final w = width ?? (c.hasBoundedWidth ? c.maxWidth : null);
      final dpr = MediaQuery.devicePixelRatioOf(context);
      return CachedNetworkImage(
        imageUrl: url,
        fit: fit,
        alignment: alignment,
        width: width,
        height: height,
        memCacheWidth: w == null || w <= 0 ? null : (w * dpr).round(),
        fadeInDuration: motionDuration(context, const Duration(milliseconds: 200)),
        placeholder: (_, _) => fallback(),
        errorWidget: (_, _, _) => fallback(),
      );
    });
  }
}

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

/// Фокус каждого фото (куда смотрит `cover`, когда кадр обрезается): лица и действие не должны уходить за край.
/// Подобрано по скринам всех мест использования (docs/REFMATCH.md, s7). Секции 3:2 — ещё и в круге 52,
/// поэтому по X сдвигаем к лицу; по Y — чуть вверх, к головам (в широкой featured-карточке режется верх/низ).
const Map<String, Alignment> kPhotoFocus = {
  'login_hero': Alignment.topCenter,
  'onb_welcome': Alignment(0, -0.75),
  'onb_goal': Alignment.topCenter,
  'onb_sections': Alignment(0, -0.85),
  'news_tournament': Alignment(-0.1, 0),
  'news_camp': Alignment(0, 0),
  'qr_bg': Alignment.topCenter,
  'sec_boxing': Alignment(-0.7, -0.5),
  'sec_mma': Alignment(0, -0.5),
  'sec_wrestling': Alignment(0, -0.4),
  'sec_kickboxing': Alignment(-0.75, -0.4),
  'sec_grappling': Alignment(-0.2, 0),
  'sec_kids': Alignment(-0.35, -0.3),
};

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
  /// null → фокус из [kPhotoFocus]
  final Alignment? alignment;
  final IconData icon;
  final double? width;
  final double? height;
  /// false — пока файла нет, ничего не рисуем (для вставки-пилюли в заголовке: под ней свой фон)
  final bool placeholder;
  /// своё фото объекта (секции, новости) — главнее слота и встроенного
  final String? url;

  const AppPhoto(this.name, {super.key, this.fit = BoxFit.cover, this.alignment, this.icon = Iconsax.gallery_copy, this.width, this.height, this.placeholder = true, this.url});

  Widget _asset() => FutureBuilder<Map<String, String>>(
        future: PhotoLibrary.index(),
        builder: (context, snap) {
          final path = snap.data?[name];
          final empty = placeholder ? PhotoPlaceholder(icon: icon) : const SizedBox.shrink();
          if (path == null) return empty;
          return Image.asset(path, fit: fit, alignment: alignment ?? kPhotoFocus[name] ?? Alignment.center, width: width, height: height, errorBuilder: (_, _, _) => empty);
        },
      );

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: ValueListenableBuilder<Map<String, String>>(
        valueListenable: PhotoSlots.urls,
        builder: (context, _, _) {
          final remote = absoluteUrl(url) ?? PhotoSlots.urlFor(name);
          if (remote == null) return _asset();
          // загруженное фото кадрирует сам зал — фокус по центру, а не по встроенному кадру
          return NetImage(remote, fit: fit, alignment: alignment ?? Alignment.center, width: width, height: height, fallback: _asset);
        },
      ),
    );
  }
}

/// Заглушка без серых силуэтов: мягкий градиент #1A1A1A → #000 (STYLE_GUIDE §6).
class PhotoPlaceholder extends StatelessWidget {
  final IconData icon;
  const PhotoPlaceholder({super.key, this.icon = Iconsax.gallery_copy});

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF1A1A1A), Color(0xFF000000)], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
      child: SizedBox.expand(),
    );
  }
}

/// Фото на всю ширину с градиентом к чёрному снизу (bg 0% → 90%) — под заголовки и формы.
class PhotoHero extends StatelessWidget {
  final String photo;
  final String? url;
  final double height;
  final IconData icon;
  final Widget? child;
  final Alignment? alignment;
  final double bottomFade;

  const PhotoHero(this.photo, {super.key, this.height = 460, this.icon = Iconsax.gallery_copy, this.child, this.alignment, this.bottomFade = 0.9, this.url});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(fit: StackFit.expand, children: [
        AppPhoto(photo, icon: icon, alignment: alignment, url: url),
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
