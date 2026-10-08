import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../../core/config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/photo.dart';
import '../../core/widgets/pressable.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';

/// Аргументы маршрута /news (передаются через GoRouter extra).
class NewsViewArgs {
  final List<NewsItem> items;
  final int index;
  const NewsViewArgs(this.items, this.index);
}

/// Фото-имя по умолчанию, пока у новости нет своей картинки: чередуем турнир / сборы.
String newsPhotoName(int i) => i.isEven ? 'news_tournament' : 'news_camp';

/// Полноэкранный фото-экран новостей (STYLE_GUIDE §5, Dunkra #3): фото на весь экран, сверху пилюли-вкладки,
/// снизу заголовок, текст и лаймовая CTA.
class NewsScreen extends StatefulWidget {
  final NewsViewArgs args;
  const NewsScreen({super.key, required this.args});

  @override
  State<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends State<NewsScreen> {
  late final PageController _page = PageController(initialPage: widget.args.index);
  late int _index = widget.args.index;
  bool _expanded = false;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final items = widget.args.items;
    final n = items[_index];
    final kk = Localizations.localeOf(context).languageCode == 'kk';
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(fit: StackFit.expand, children: [
        PageView.builder(
          controller: _page,
          itemCount: items.length,
          onPageChanged: (i) => setState(() {
            _index = i;
            _expanded = false;
          }),
          itemBuilder: (_, i) {
            final img = absoluteUrl(items[i].imageUrl);
            return img == null
                ? AppPhoto(newsPhotoName(i), icon: Iconsax.cup_copy)
                : Image.network(img, fit: BoxFit.cover, errorBuilder: (_, _, _) => AppPhoto(newsPhotoName(i), icon: Iconsax.cup_copy));
          },
        ),
        // затемнение снизу под текстом: bg 0% → 90%
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, AppColors.bg.withValues(alpha: 0.9)], stops: const [0.4, 1]),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSizes.pad, 8, AppSizes.pad, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final on = i == _index;
                        return Pressable(
                          onTap: () => _page.animateToPage(i, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic),
                          scale: 0.95,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            constraints: const BoxConstraints(maxWidth: 150),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: on ? AppColors.lime : Colors.black.withValues(alpha: 0.45), borderRadius: BorderRadius.circular(20)),
                            child: Text(items[i].title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(14, color: on ? AppColors.onLime : AppColors.text)),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Pressable(
                  onTap: _close,
                  scale: 0.9,
                  child: Tooltip(
                    message: s.close,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.black.withValues(alpha: 0.45)),
                      child: const Icon(Iconsax.close_circle_copy, size: 22, color: AppColors.text),
                    ),
                  ),
                ),
              ]),
              const Spacer(),
              Text(n.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.title(24)),
              if (n.body.isNotEmpty) ...[
                const SizedBox(height: 8),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: _expanded ? MediaQuery.of(context).size.height * 0.35 : 64),
                    child: SingleChildScrollView(
                      physics: _expanded ? null : const NeverScrollableScrollPhysics(),
                      child: Text(n.body, style: AppTheme.caption.copyWith(fontSize: 15, height: 1.4)),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              // «Подробнее» раскрывает полный текст; когда он уже раскрыт — закрывает экран
              PrimaryButton(label: _expanded ? s.close : (kk ? 'Толығырақ' : 'Подробнее'), onTap: _expanded || n.body.length < 90 ? _close : () => setState(() => _expanded = true)),
            ]),
          ),
        ),
      ]),
    );
  }
}
