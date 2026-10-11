import 'dart:math' as math;
import 'dart:ui';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../../controllers/home_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/errors.dart';
import '../../core/motion.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';
import '../../models/client_features.dart';
import '../common/state_views.dart';

/// Праздничная карточка (s18): только поздравление, без скидок. Тёплая плитка red→orange как плитки-статистики,
/// крупный размытый силуэт торта вместо фактуры, конфетти-точки и один залп конфетти при первом показе.
class BirthdayCardView extends StatefulWidget {
  final BirthdayCard card;
  const BirthdayCardView({super.key, required this.card});

  @override
  State<BirthdayCardView> createState() => _BirthdayCardViewState();
}

class _BirthdayCardViewState extends State<BirthdayCardView> {
  final _confetti = ConfettiController(duration: const Duration(milliseconds: 900));
  static final _shownFor = <String>{}; // залп — один раз за день на профиль, а не на каждое обновление главной

  @override
  void initState() {
    super.initState();
    final key = '${widget.card.profileId}:${DateTime.now().toIso8601String().substring(0, 10)}';
    if (_shownFor.add(key)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !reduceMotion(context)) _confetti.play();
      });
    }
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.card;
    final s = S.of(context);
    return Semantics(
      container: true,
      label: '${c.title}. ${c.body}',
      excludeSemantics: true,
      child: Stack(clipBehavior: Clip.none, children: [
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [AppColors.tileRed, AppColors.tileOrange]),
          ),
          child: Stack(children: [
            Positioned(
              right: -30,
              bottom: -40,
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
                child: Icon(Iconsax.cake_copy, size: 190, color: Colors.white.withValues(alpha: 0.16)),
              ),
            ),
            const Positioned.fill(child: CustomPaint(painter: _DotsPainter())),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0x40FFFFFF))),
                    child: const Icon(Iconsax.cake_copy, size: 20, color: Colors.white),
                  ),
                  const SizedBox(width: 10),
                  TagPill(s.s18BirthdayTag, icon: Iconsax.gift_copy),
                ]),
                const SizedBox(height: 18),
                // эмодзи из шаблона в узком Display-шрифте выглядят чужеродно — в заголовке их не показываем
                Text(_noEmoji(c.title).toUpperCase(), style: AppTheme.display(30, height: 1.0)),
                const SizedBox(height: 10),
                Text(c.body, style: AppTheme.title(15, color: const Color(0xE6FFFFFF)).copyWith(height: 1.35)),
              ]),
            ),
          ]),
        ),
        Positioned.fill(child: IgnorePointer(child: ConfettiBurst(controller: _confetti))),
      ]),
    );
  }
}

String _noEmoji(String t) => t.replaceAll(RegExp(r'[\u{1F000}-\u{1FFFF}\u{2600}-\u{27BF}\u{FE0F}\u{200D}]', unicode: true), '').trim();

/// Мелкое «конфетти» на плитке: детерминированно (без мерцания при перерисовке), цвета только из палитры.
class _DotsPainter extends CustomPainter {
  const _DotsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(18);
    final colors = [Colors.white.withValues(alpha: 0.55), AppColors.heroPill, AppColors.limeA, Colors.white.withValues(alpha: 0.3)];
    for (var i = 0; i < 26; i++) {
      final p = Paint()..color = colors[i % colors.length];
      final o = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height * 0.55);
      if (i.isEven) {
        canvas.drawCircle(o, 1.6 + rnd.nextDouble() * 1.8, p);
      } else {
        canvas.save();
        canvas.translate(o.dx, o.dy);
        canvas.rotate(rnd.nextDouble() * math.pi);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-4, -1.5, 8, 3), const Radius.circular(1.5)), p);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// «Как прошла тренировка?» (s18) — ненавязчиво, прямо в ленте главной, а не модальной шторкой.
/// Звёзды сразу на карточке; после выбора раскрывается комментарий и «Отправить». Крестик — «не сейчас».
class RateCard extends StatefulWidget {
  final RatePrompt prompt;
  final HomeController controller;
  final String lang;
  const RateCard({super.key, required this.prompt, required this.controller, required this.lang});

  @override
  State<RateCard> createState() => _RateCardState();
}

class _RateCardState extends State<RateCard> {
  int _stars = 0;
  bool _busy = false;
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _busy = true);
    try {
      await widget.controller.rate(_stars, _comment.text.trim());
      if (mounted) showSnack(context, S.of(context).rateThanks);
    } catch (e) {
      if (mounted) {
        showError(context, e);
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = widget.prompt;
    final sub = [p.sectionFor(widget.lang), ?p.trainerName].join(' · ');
    final initials = (p.trainerName ?? p.section.name).split(' ').where((w) => w.isNotEmpty).take(2).map((w) => w[0]).join();
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 16),
      decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Avatar(url: p.trainerPhoto, initials: initials, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.s18RateTitle, maxLines: 2, style: AppTheme.title(18)),
              const SizedBox(height: 2),
              Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.caption),
            ]),
          ),
          IconTapTarget(icon: Iconsax.close_circle_copy, label: s.s18RateClose, color: Colors.transparent, iconColor: AppColors.text2, onTap: widget.controller.dismissRating),
        ]),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (var i = 1; i <= 5; i++)
              Semantics(
                button: true,
                selected: i <= _stars,
                label: s.s14StarsN(i.toString()),
                excludeSemantics: true,
                child: Pressable(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _stars = i);
                  },
                  scale: 0.8,
                  child: SizedBox(
                    width: 52,
                    height: 52,
                    child: AnimatedScale(
                      scale: i <= _stars ? 1.12 : 1,
                      duration: motionDuration(context, const Duration(milliseconds: 220)),
                      curve: Curves.easeOutBack,
                      child: Icon(i <= _stars ? Icons.star_rounded : Icons.star_outline_rounded, size: 40, color: i <= _stars ? AppColors.lime : AppColors.text3),
                    ),
                  ),
                ),
              ),
          ]),
        ),
        AnimatedSize(
          duration: motionDuration(context, const Duration(milliseconds: 240)),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _stars == 0
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 12, right: 8),
                  child: Column(children: [
                    TextField(controller: _comment, maxLines: 2, maxLength: 500, decoration: InputDecoration(hintText: s.commentHint, counterText: '')),
                    const SizedBox(height: 12),
                    PrimaryButton(label: s.send, loading: _busy, onTap: _send),
                  ]),
                ),
        ),
        const SizedBox(height: 10),
        Row(children: [
          const Icon(Iconsax.shield_tick_copy, size: 16, color: AppColors.text3),
          const SizedBox(width: 6),
          Expanded(child: Text(s.s18RateAnon, style: AppTheme.caption.copyWith(fontSize: 12, color: AppColors.text3))),
        ]),
      ]),
    );
  }
}

/// Плашка «Вам подарили абонемент!» — пока есть неактивированные подарки на номер клиента.
class GiftWaitingRow extends StatelessWidget {
  final int count;
  final VoidCallback onTap;
  const GiftWaitingRow({super.key, required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return ListRow(
      leading: Container(decoration: BoxDecoration(gradient: AppColors.limeGrad), child: Icon(Iconsax.gift_copy, color: AppColors.onLime, size: 24)),
      title: s.s18GiftWaitingTitle,
      subtitle: s.s18GiftWaitingSub,
      pill: count > 1 ? '×$count' : null,
      trailing: count > 1 ? null : const Icon(Iconsax.arrow_right_3_copy, size: 20, color: AppColors.text2),
      onTap: onTap,
    );
  }
}

/// Переключатель профиля на главной (s18, семейный аккаунт): чипы «Вы / Алихан / Айым» — сразу видно, чей кабинет открыт.
class ProfileSwitcher extends StatelessWidget {
  final SessionController session;
  const ProfileSwitcher({super.key, required this.session});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Semantics(
      label: s.s18WhoseProfile,
      child: FilterChips<int>(
        items: [for (final p in session.profiles) (p.id, p.isChild ? (p.firstName.isEmpty ? '—' : p.firstName) : s.s18Me)],
        selected: session.profileId,
        onChanged: (id) {
          HapticFeedback.selectionClick();
          session.selectProfile(id);
        },
      ),
    );
  }
}

/// Отступ блока главной (общий для новых карточек).
const kHomeBlockPad = EdgeInsets.fromLTRB(AppSizes.pad, 16, AppSizes.pad, 0);
