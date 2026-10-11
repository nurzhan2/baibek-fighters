import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../controllers/home_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/sport.dart';
import '../../data/repositories.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';

/// Правка профиля (свой или ребёнка): данные, фото, секции.
class EditProfileScreen extends StatefulWidget {
  final int profileId;
  const EditProfileScreen({super.key, required this.profileId});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final Profile _p = context.read<SessionController>().profiles.firstWhere(
    (e) => e.id == widget.profileId,
    orElse: () => const Profile(id: 0), // профиль удалён/неверная ссылка — пустая форма вместо падения
  );
  late final _name = TextEditingController(text: _p.name);
  late DateTime? _birth = _p.birthDate == null
      ? null
      : parseDate(_p.birthDate!);
  late String? _gender = _p.gender;
  late int? _height = _p.heightCm;
  late double? _weight = _p.weightKg;
  late String? _experience = _p.experience;
  late String? _goal = _p.goal;
  late final Set<int> _sections = {..._p.sectionIds};
  List<Section> _all = [];
  Uint8List? _avatar;
  String _avatarName = 'avatar.jpg';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    context
        .read<GymRepository>()
        .sections()
        .then((v) {
          if (mounted) setState(() => _all = v);
        })
        .catchError((_) {});
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    try {
      final x = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        imageQuality: 80,
      );
      if (x == null) return;
      final bytes = await x.readAsBytes();
      if (!mounted) return;
      setState(() {
        _avatar = bytes;
        _avatarName = x.name.isEmpty ? 'avatar.jpg' : x.name;
      });
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    if (_name.text.trim().isEmpty || _p.id == 0) {
      showSnack(context, S.of(context).nameRequired, error: true);
      return;
    }
    setState(() => _busy = true);
    final session = context.read<SessionController>();
    final repo = context.read<GymRepository>();
    try {
      var p = await repo.updateProfile(_p, {
        'name': _name.text.trim(),
        if (_birth != null) 'birth_date': isoDate(_birth!),
        'gender': ?_gender,
        'height_cm': ?_height,
        'weight_kg': ?_weight,
        'experience': ?_experience,
        'goal': ?_goal,
        'section_ids': _sections.toList(),
      });
      if (_avatar != null) {
        p = await repo.uploadAvatar(p.id, _avatar!, _avatarName);
      }
      session.replaceProfile(p);
      if (!mounted) return;
      context.read<HomeController>().reload(silent: true);
      showSnack(context, S.of(context).profileSaved);
      context.pop();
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
    final lang = context.read<SessionController>().lang;
    final exp = [
      ('newbie', s.expNewbie),
      ('1_3', s.exp1_3),
      ('3_plus', s.exp3plus),
      ('pro', s.expPro),
    ];
    final goals = [
      ('lose_weight', s.goalLose),
      ('get_fit', s.goalFit),
      ('learn', s.goalLearn),
      ('compete', s.goalCompete),
    ];
    final label = AppTheme.title(14);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppHeader(s.editProfile),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSizes.pad,
                  4,
                  AppSizes.pad,
                  40,
                ),
                children: [
                  Center(
                    child: Semantics(
                      button: true,
                      label: s.s14ChangePhoto,
                      child: Pressable(
                      onTap: _pickAvatar,
                      scale: 0.94,
                      child: Stack(
                        children: [
                          _avatar != null
                              ? ClipOval(
                                  child: Image.memory(
                                    _avatar!,
                                    width: 104,
                                    height: 104,
                                    fit: BoxFit.cover,
                                  ),
                                )
                              : Avatar(
                                  url: _p.avatarUrl,
                                  initials: _p.initials,
                                  size: 104,
                                  ring: true,
                                ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.lime,
                              ),
                              child: Icon(
                                Iconsax.camera_copy,
                                size: 18,
                                color: AppColors.onLime,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  AppField(
                    label: s.onbNameHint,
                    controller: _name,
                    prefix: const Icon(
                      Iconsax.user_copy,
                      size: 20,
                      color: AppColors.text3,
                    ),
                    capitalization: TextCapitalization.words,
                  ),
                  const SizedBox(height: 16),
                  DateField(
                    label: s.birthDate,
                    value: _birth,
                    placeholder: s.pickDate,
                    format: (d) => Fmt.full(d, lang),
                    first: DateTime(1940),
                    last: DateTime.now(),
                    onPicked: (d) => setState(() => _birth = d),
                  ),
                  const SizedBox(height: 16),
                  Text(s.onbGender, style: label),
                  const SizedBox(height: 8),
                  SegmentSwitch<String?>(
                    options: [('m', s.genderM), ('f', s.genderF)],
                    value: _gender,
                    onChanged: (v) => setState(() => _gender = v),
                  ),
                  if (!_p.isChild) ...[
                    const SizedBox(height: 16),
                    NumberStepper(
                      label: s.height,
                      value: _height ?? 175,
                      min: 100,
                      max: 230,
                      onChanged: (v) => setState(() => _height = v.toInt()),
                    ),
                    const SizedBox(height: 12),
                    NumberStepper(
                      label: s.weight,
                      value: _weight ?? 70,
                      min: 30,
                      max: 250,
                      step: 0.5,
                      decimals: 1,
                      onChanged: (v) => setState(() => _weight = v.toDouble()),
                    ),
                    const SizedBox(height: 18),
                    Text(s.experienceLabel, style: label),
                    const SizedBox(height: 8),
                    for (final o in exp)
                      _choice(
                        o.$2,
                        _experience == o.$1,
                        () => setState(() => _experience = o.$1),
                      ),
                    const SizedBox(height: 10),
                    Text(s.goalLabel, style: label),
                    const SizedBox(height: 8),
                    for (final o in goals)
                      _choice(
                        o.$2,
                        _goal == o.$1,
                        () => setState(() => _goal = o.$1),
                      ),
                  ],
                  const SizedBox(height: 10),
                  Text(s.sectionsLabel, style: label),
                  const SizedBox(height: 8),
                  for (final sec in _all)
                    _choice(
                      sec.name,
                      _sections.contains(sec.id),
                      () => setState(
                        () => _sections.contains(sec.id)
                            ? _sections.remove(sec.id)
                            : _sections.add(sec.id),
                      ),
                      icon: iconByName(sec.icon),
                    ),
                  const SizedBox(height: 20),
                  PrimaryButton(label: s.save, loading: _busy, onTap: _save),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _choice(
    String label,
    bool sel,
    VoidCallback onTap, {
    IconData? icon,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: ChoiceCard(icon: icon, label: label, selected: sel, onTap: onTap),
  );
}
