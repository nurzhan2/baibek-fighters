import 'dart:typed_data';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../controllers/session_controller.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/pressable.dart';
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

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final last = _step == _steps - 1;
    return Scaffold(
      body: GlowBackground(
        child: Stack(children: [
          SafeArea(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSizes.pad, 12, AppSizes.pad, 0),
                child: Row(children: [
                  if (_step > 0 && !last)
                    RoundButton(icon: Icons.arrow_back_rounded, size: 42, onTap: () => _go(-1))
                  else
                    const SizedBox(width: 42),
                  const SizedBox(width: 14),
                  Expanded(child: _Progress(step: _step, total: _steps)),
                  const SizedBox(width: 14),
                  if (!last)
                    GestureDetector(
                      onTap: () => _finish(skip: true),
                      child: Padding(padding: const EdgeInsets.all(8), child: Text(s.skip, style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w700))),
                    )
                  else
                    const SizedBox(width: 42),
                ]),
              ),
              Expanded(
                child: PageView(
                  controller: _page,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [_welcome(s), _nameStep(s), _birthStep(s), _bodyStep(s), _expStep(s), _goalStep(s), _sectionsStep(s), _finishStep(s)],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSizes.pad, 8, AppSizes.pad, 20),
                child: PrimaryButton(
                  label: last ? s.letsGo : s.next,
                  loading: _busy,
                  onTap: last ? () => _finish() : () => _go(1),
                ),
              ),
            ]),
          ),
          ConfettiBurst(controller: _confetti),
        ]),
      ),
    );
  }

  Widget _stepBox(String title, {String? sub, required Widget child, bool scroll = true}) {
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 28, AppSizes.pad, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: AppTheme.head(28)),
        if (sub != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(sub, style: const TextStyle(color: AppColors.textSecondary, height: 1.4))),
        const SizedBox(height: 24),
        child,
      ]),
    );
    return scroll ? SingleChildScrollView(child: content) : content;
  }

  Widget _welcome(S s) => Padding(
        padding: const EdgeInsets.all(AppSizes.pad),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.6, end: 1),
            duration: const Duration(milliseconds: 900),
            curve: Curves.elasticOut,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(colors: [AppColors.primary, AppColors.primaryDark], begin: Alignment.topLeft, end: Alignment.bottomRight),
                boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.5), blurRadius: 50, spreadRadius: 4)],
              ),
              child: const Icon(Icons.sports_mma, size: 74, color: Colors.white),
            ),
          ),
          const SizedBox(height: 40),
          Text(s.onbWelcomeTitle, textAlign: TextAlign.center, style: AppTheme.head(30)),
          const SizedBox(height: 14),
          Text(s.onbWelcomeSub, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary, height: 1.45, fontSize: 16)),
        ]),
      );

  Widget _nameStep(S s) => _stepBox(
        s.onbNameTitle,
        child: Column(children: [
          Center(
            child: Pressable(
              onTap: _pickAvatar,
              scale: 0.93,
              child: Stack(children: [
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.card, border: Border.all(color: AppColors.border, width: 2), image: _avatar == null ? null : DecorationImage(image: MemoryImage(_avatar!), fit: BoxFit.cover)),
                  child: _avatar == null ? const Icon(Icons.person_rounded, size: 56, color: AppColors.textSecondary) : null,
                ),
                Positioned(right: 0, bottom: 0, child: Container(width: 38, height: 38, decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.primary), child: const Icon(Icons.camera_alt_rounded, size: 20))),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          Text(s.onbPhoto, style: const TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 24),
          TextField(controller: _name, textCapitalization: TextCapitalization.words, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700), decoration: InputDecoration(hintText: s.onbNameHint)),
        ]),
      );

  Widget _birthStep(S s) {
    final lang = context.read<SessionController>().lang;
    return _stepBox(
      s.onbBirthTitle,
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
        Text(s.onbGender, style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: ChoiceCard(icon: Icons.male_rounded, label: s.genderM, selected: _gender == 'm', onTap: () => setState(() => _gender = 'm'))),
          const SizedBox(width: 12),
          Expanded(child: ChoiceCard(icon: Icons.female_rounded, label: s.genderF, selected: _gender == 'f', onTap: () => setState(() => _gender = 'f'))),
        ]),
      ]),
    );
  }

  Widget _bodyStep(S s) => _stepBox(
        s.onbBodyTitle,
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
    final opts = [('newbie', s.expNewbie, Icons.emoji_nature_rounded), ('1_3', s.exp1_3, Icons.trending_up_rounded), ('3_plus', s.exp3plus, Icons.military_tech_rounded), ('pro', s.expPro, Icons.emoji_events_rounded)];
    return _stepBox(
      s.onbExpTitle,
      child: Column(children: [
        for (final o in opts) Padding(padding: const EdgeInsets.only(bottom: 12), child: ChoiceCard(icon: o.$3, label: o.$2, selected: _experience == o.$1, onTap: () => setState(() => _experience = o.$1))),
      ]),
    );
  }

  Widget _goalStep(S s) {
    final opts = [('lose_weight', s.goalLose, Icons.monitor_weight_rounded), ('get_fit', s.goalFit, Icons.fitness_center_rounded), ('learn', s.goalLearn, Icons.sports_mma), ('compete', s.goalCompete, Icons.emoji_events_rounded)];
    return _stepBox(
      s.onbGoalTitle,
      child: Column(children: [
        for (final o in opts) Padding(padding: const EdgeInsets.only(bottom: 12), child: ChoiceCard(icon: o.$3, label: o.$2, selected: _goal == o.$1, onTap: () => setState(() => _goal = o.$1))),
      ]),
    );
  }

  Widget _sectionsStep(S s) => _stepBox(
        s.onbSectionsTitle,
        sub: s.onbSectionsSub,
        child: Column(children: [
          for (final sec in _allSections)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ChoiceCard(
                icon: iconByName(sec.icon),
                label: sec.name,
                accent: AppColors.parse(sec.color),
                selected: _sections.contains(sec.id),
                onTap: () => setState(() => _sections.contains(sec.id) ? _sections.remove(sec.id) : _sections.add(sec.id)),
              ),
            ),
        ]),
      );

  Widget _finishStep(S s) => Padding(
        padding: const EdgeInsets.all(AppSizes.pad),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 800),
            curve: Curves.elasticOut,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.gold.withValues(alpha: 0.18), border: Border.all(color: AppColors.gold, width: 3)),
              child: const Icon(Icons.emoji_events_rounded, size: 66, color: AppColors.gold),
            ),
          ),
          const SizedBox(height: 36),
          Text(s.onbFinishTitle, style: AppTheme.head(30)),
          const SizedBox(height: 12),
          Text(s.onbFinishSub, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary, height: 1.45, fontSize: 16)),
        ]),
      );
}

class _Progress extends StatelessWidget {
  final int step;
  final int total;
  const _Progress({required this.step, required this.total});

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      for (var i = 0; i < total; i++)
        Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            height: 5,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(5), color: i <= step ? AppColors.primary : AppColors.border),
          ),
        ),
    ]);
  }
}
