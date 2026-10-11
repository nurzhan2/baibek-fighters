import 'dart:typed_data';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../controllers/session_controller.dart';
import '../../core/app_text.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/photo.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/sport.dart';
import '../../data/repositories.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';

/// Пошаговый онбординг (ТЗ 4.1). Любой шаг можно пропустить — данные заполняются позже в профиле.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _steps = 8;
  final _page = PageController();
  final _name = TextEditingController();
  final _confetti = ConfettiController(duration: const Duration(seconds: 2));
  int _step = 0;
  bool _busy = false;

  DateTime? _birth;
  String? _gender;
  int _height = 175;
  double _weight = 70;
  bool _bodyTouched = false;
  String? _experience;
  String? _goal;
  final _sections = <int>{};
  List<Section> _allSections = [];
  Uint8List? _avatar;
  String _avatarName = 'avatar.jpg';

  @override
  void initState() {
    super.initState();
    context.read<GymRepository>().sections().then((v) {
      if (mounted) setState(() => _allSections = v);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _page.dispose();
    _name.dispose();
    _confetti.dispose();
    super.dispose();
  }

  void _go(int delta) {
    final next = (_step + delta).clamp(0, _steps - 1);
    FocusScope.of(context).unfocus();
    setState(() => _step = next);
    _page.animateToPage(next, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
    if (next == _steps - 1) _confetti.play();
  }

  Future<void> _pickAvatar() async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 80);
      if (x == null) return;
      final bytes = await x.readAsBytes();
      setState(() {
        _avatar = bytes;
        _avatarName = x.name.isEmpty ? 'avatar.jpg' : x.name;
      });
    } catch (_) {
      // выбор фото необязателен
    }
  }

  Map<String, dynamic> _payload() => {
        if (_name.text.trim().isNotEmpty) 'name': _name.text.trim(),
        if (_birth != null) 'birth_date': isoDate(_birth!),
        'gender': ?_gender,
        if (_bodyTouched) 'height_cm': _height,
        if (_bodyTouched) 'weight_kg': _weight,
        'experience': ?_experience,
        'goal': ?_goal,
        if (_sections.isNotEmpty) 'section_ids': _sections.toList(),
      };

  Future<void> _finish({bool skip = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final session = context.read<SessionController>();
    final repo = context.read<GymRepository>();
    try {
      await session.completeOnboarding(skip ? {} : _payload());
      if (!skip && _avatar != null && session.ownProfile != null) {
        try {
          final p = await repo.uploadAvatar(session.ownProfile!.id, _avatar!, _avatarName);
          session.replaceProfile(p);
        } catch (_) {
          // фото можно загрузить позже в профиле
        }
      }
    } catch (e) {
      if (mounted) showError(context, e);
      setState(() => _busy = false);
    }
  }

  /// Фото шага: имя/тело — onb_welcome, опыт/цель — onb_goal, секции и финал — onb_sections.
  String get _photoName => _step <= 3 ? 'onb_welcome' : (_step <= 5 ? 'onb_goal' : 'onb_sections');

  String _title(S s) => switch (_step) {
        0 => tx(context, 'onbWelcomeTitle', s.onbWelcomeTitle),
        1 => s.onbNameTitle,
        2 => s.onbBirthTitle,
        3 => s.onbBodyTitle,
        4 => s.onbExpTitle,
        5 => s.onbGoalTitle,
        6 => s.onbSectionsTitle,
        _ => tx(context, 'onbFinishTitle', s.onbFinishTitle),
      };

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final last = _step == _steps - 1;
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom > 0;
    // с клавиатурой фото-шапку ужимаем, чтобы шит с полем не вылез за экран
    // ~42% экрана, как мячи у Sporty «Choose your teams»: на настоящих фото иначе режутся головы и руки
    final photoH = keyboard ? 190.0 : (media.size.height * 0.42).clamp(260.0, 400.0);
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            child: PhotoHero(_photoName, key: ValueKey(_photoName), height: photoH + 24, icon: Iconsax.gallery_copy, bottomFade: 0.8),
          ),
        ),
        Column(children: [
          // шапка поверх фото: назад / «Пропустить», заголовок шага и индикатор страниц
          SizedBox(
            height: photoH - 24,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSizes.pad, 12, AppSizes.pad, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  Row(children: [
                    if (_step > 0 && !last)
                      RoundButton(icon: Iconsax.arrow_left_2_copy, size: 42, onTap: () => _go(-1), tooltip: MaterialLocalizations.of(context).backButtonTooltip)
                    else
                      const SizedBox(height: 42),
                    const Spacer(),
                    if (!last) SkipPill(label: s.skip, onTap: () => _finish(skip: true)),
                  ]),
                  const Spacer(),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: Text(
                      _title(s).toUpperCase(),
                      key: ValueKey(_step),
                      maxLines: 3,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.display(40, color: last ? AppColors.lime : AppColors.text),
                    ),
                  ),
                  const SizedBox(height: 14),
                  PageDots(count: _steps, index: _step),
                  const SizedBox(height: 4),
                ]),
              ),
            ),
          ),
          // шит surface1 наезжает на фото на 24px (photoH - 24 выше)
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(color: AppColors.surface1, borderRadius: BorderRadius.vertical(top: Radius.circular(AppSizes.rSheet))),
              child: Column(children: [
                Expanded(
                  child: PageView(
                    controller: _page,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [_welcome(s), _nameStep(s), _birthStep(s), _bodyStep(s), _expStep(s), _goalStep(s), _sectionsStep(s), _finishStep(s)],
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(AppSizes.pad, 8, AppSizes.pad, 16),
                    child: PrimaryButton(
                      label: last ? s.letsGo : s.next,
                      loading: _busy,
                      onTap: last ? () => _finish() : () => _go(1),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ]),
        ConfettiBurst(controller: _confetti),
      ]),
    );
  }

  /// Содержимое шита шага: необязательная подпись (Section 18) и тело, прокручиваемое при нехватке места.
  Widget _stepBox({String? sub, required Widget child}) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 24, AppSizes.pad, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (sub != null) Padding(padding: const EdgeInsets.only(bottom: 16), child: Text(sub, style: AppTheme.title(18, w: FontWeight.w500))),
        child,
      ]),
    );
  }

  Widget _welcome(S s) => _stepBox(
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.6, end: 1),
            duration: const Duration(milliseconds: 900),
            curve: Curves.elasticOut,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: IconBadge(Iconsax.weight_1_copy, size: 64, color: AppColors.onLime, bg: AppColors.lime),
          ),
          const SizedBox(width: 16),
          Expanded(child: Text(tx(context, 'onbWelcomeSub', s.onbWelcomeSub), style: AppTheme.title(16, color: AppColors.text2, w: FontWeight.w400).copyWith(height: 1.45))),
        ]),
      );

  Widget _nameStep(S s) => _stepBox(
        child: Column(children: [
          Center(
            child: Semantics(
              button: true,
              label: s.s14ChangePhoto,
              child: Pressable(
              onTap: _pickAvatar,
              scale: 0.93,
              child: Stack(children: [
                Container(
                  width: 104,
                  height: 104,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.surface2, border: Border.all(color: AppColors.stroke), image: _avatar == null ? null : DecorationImage(image: MemoryImage(_avatar!), fit: BoxFit.cover)),
                  child: _avatar == null ? const Icon(Iconsax.user_copy, size: 44, color: AppColors.text3) : null,
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(width: 36, height: 36, decoration: BoxDecoration(shape: BoxShape.circle, gradient: AppColors.limeGrad), child: Icon(Iconsax.camera_copy, size: 18, color: AppColors.onLime)),
                ),
              ]),
            ),
            ),
          ),
          const SizedBox(height: 8),
          Text(s.onbPhoto, style: AppTheme.caption),
          const SizedBox(height: 20),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            style: AppTheme.title(18),
            decoration: InputDecoration(hintText: s.onbNameHint, prefixIcon: const Icon(Iconsax.user_copy, size: 20)),
          ),
        ]),
      );

  Widget _birthStep(S s) {
    final lang = context.read<SessionController>().lang;
    return _stepBox(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        DateField(
          label: s.birthDate,
          value: _birth,
          placeholder: s.pickDate,
          format: (d) => Fmt.full(d, lang),
          first: DateTime(1940),
          last: DateTime.now().subtract(const Duration(days: 365 * 5)),
          onPicked: (d) => setState(() => _birth = d),
        ),
        const SizedBox(height: 24),
        Text(s.onbGender, style: AppTheme.title(18, w: FontWeight.w500)),
        const SizedBox(height: 12),
        ChoiceCard(icon: Iconsax.man_copy, label: s.genderM, selected: _gender == 'm', onTap: () => setState(() => _gender = 'm')),
        const SizedBox(height: 10),
        ChoiceCard(icon: Iconsax.woman_copy, label: s.genderF, selected: _gender == 'f', onTap: () => setState(() => _gender = 'f')),
      ]),
    );
  }

  Widget _bodyStep(S s) => _stepBox(
        child: Column(children: [
          NumberStepper(label: s.height, value: _height, min: 100, max: 230, onChanged: (v) => setState(() {
                _height = v.toInt();
                _bodyTouched = true;
              })),
          const SizedBox(height: 14),
          NumberStepper(label: s.weight, value: _weight, min: 30, max: 250, step: 0.5, decimals: 1, onChanged: (v) => setState(() {
                _weight = v.toDouble();
                _bodyTouched = true;
              })),
        ]),
      );

  Widget _expStep(S s) {
    final opts = [('newbie', s.expNewbie, Iconsax.happyemoji_copy), ('1_3', s.exp1_3, Iconsax.status_up_copy), ('3_plus', s.exp3plus, Iconsax.medal_copy), ('pro', s.expPro, Iconsax.cup_copy)];
    return _stepBox(
      child: Column(children: [
        for (final o in opts) Padding(padding: const EdgeInsets.only(bottom: 10), child: ChoiceCard(icon: o.$3, label: o.$2, selected: _experience == o.$1, onTap: () => setState(() => _experience = o.$1))),
      ]),
    );
  }

  Widget _goalStep(S s) {
    final opts = [('lose_weight', s.goalLose, Iconsax.weight_1_copy), ('get_fit', s.goalFit, Iconsax.weight_1_copy), ('learn', s.goalLearn, Iconsax.award_copy), ('compete', s.goalCompete, Iconsax.cup_copy)];
    return _stepBox(
      child: Column(children: [
        for (final o in opts) Padding(padding: const EdgeInsets.only(bottom: 10), child: ChoiceCard(icon: o.$3, label: o.$2, selected: _goal == o.$1, onTap: () => setState(() => _goal = o.$1))),
      ]),
    );
  }

  Widget _sectionsStep(S s) => _stepBox(
        sub: s.onbSectionsSub,
        child: Column(children: [
          for (final sec in _allSections)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              // цвет секции с сервера не используем — секция обозначается иконкой в круге surface3
              child: ChoiceCard(
                icon: iconByName(sec.icon),
                photo: sectionPhotoName(sec.name, isKids: sec.isKids),
                photoUrl: sec.photoUrl,
                label: sec.nameFor(Localizations.localeOf(context).languageCode),
                selected: _sections.contains(sec.id),
                onTap: () => setState(() => _sections.contains(sec.id) ? _sections.remove(sec.id) : _sections.add(sec.id)),
              ),
            ),
        ]),
      );

  Widget _finishStep(S s) => Padding(
        padding: const EdgeInsets.all(AppSizes.pad),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 800),
            curve: Curves.elasticOut,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: IconBadge(Iconsax.cup_copy, size: 72, color: AppColors.onLime, bg: AppColors.lime),
          ),
          const SizedBox(width: 16),
          Expanded(child: Text(tx(context, 'onbFinishSub', s.onbFinishSub), style: AppTheme.title(16, color: AppColors.text2, w: FontWeight.w400).copyWith(height: 1.45))),
        ]),
      );
}
