import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/photo.dart';
import '../../core/widgets/pressable.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';
import '../../core/links.dart';

/// Аргументы маршрута /news (передаются через GoRouter extra).
class NewsViewArgs {
  final List<NewsItem> items;
  final int index;
  const NewsViewArgs(this.items, this.index);
}

/// Фото-имя по умолчанию, пока у новости нет своей картинки: чередуем турнир / сборы.
String newsPhotoName(int i) => i.isEven ? 'news_tournament' : 'news_camp';

/// Фото новости: своя картинка из админки, иначе — фото зала по очереди (турнир / сборы).
class NewsPhoto extends StatelessWidget {
  final NewsItem item;
  final int index;
  final Alignment? alignment;
  const NewsPhoto({super.key, required this.item, required this.index, this.alignment});

  @override
  Widget build(BuildContext context) {
    // своя картинка новости → слот «новость без фото» из админки → встроенное фото
    return AppPhoto(newsPhotoName(index), icon: Iconsax.cup_copy, alignment: alignment, url: item.imageUrl);
  }
}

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
    final lang = Localizations.localeOf(context).languageCode;
    final link = n.linkUrl;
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
          itemBuilder: (_, i) => NewsPhoto(item: items[i], index: i),
        ),
        // STYLE_GUIDE §6: сверху лёгкий #000 40% под статус-бар и полоски, снизу под текстом bg → 85% → 100%
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black.withValues(alpha: 0.4), Colors.transparent, Colors.transparent, AppColors.bg.withValues(alpha: 0.85), AppColors.bg],
                stops: const [0, 0.18, 0.42, 0.68, 1],
              ),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSizes.pad, 8, AppSizes.pad, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                // полоски-сегменты вместо пилюль с заголовками: длинные заголовки в пилюлях резались «…»
                Expanded(
                  child: Row(children: [
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) const SizedBox(width: 6),
                      Expanded(
                        child: Semantics(
                          button: true,
                          label: items[i].title,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _page.animateToPage(i, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic),
                            child: SizedBox(
                              height: 44,
                              child: Center(
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  height: 4,
                                  decoration: BoxDecoration(
                                    gradient: i == _index ? AppColors.limeGrad : null,
                                    color: i == _index ? null : const Color(0x59FFFFFF),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ]),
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
              Text(n.titleFor(lang), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.title(24)),
              if (n.bodyFor(lang).isNotEmpty) ...[
                const SizedBox(height: 8),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: _expanded ? MediaQuery.of(context).size.height * 0.35 : 64),
                    child: SingleChildScrollView(
                      physics: _expanded ? null : const NeverScrollableScrollPhysics(),
                      child: Text(n.bodyFor(lang), style: AppTheme.caption.copyWith(fontSize: 15, height: 1.4)),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              // есть ссылка из админки — кнопка ведёт по ней (текст кнопки тоже из админки);
              // иначе «Подробнее» раскрывает полный текст, а когда он уже раскрыт — закрывает экран
              if (link != null && link.isNotEmpty)
                PrimaryButton(label: n.buttonFor(lang).isNotEmpty ? n.buttonFor(lang) : s.newsMore, icon: Iconsax.export_3_copy, onTap: () => openExternal(context, link))
              else
                PrimaryButton(label: _expanded ? s.close : s.newsMore, onTap: _expanded || n.bodyFor(lang).length < 90 ? _close : () => setState(() => _expanded = true)),
            ]),
          ),
        ),
      ]),
    );
  }
}
