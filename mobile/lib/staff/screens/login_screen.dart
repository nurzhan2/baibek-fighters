import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/photo.dart';
import '../../core/widgets/pressable.dart';
import '../../l10n/app_localizations.dart';
import '../controllers.dart';
import '../staff_app.dart';
import '../widgets.dart';

/// Вход сотрудника: телефон или логин из админки + пароль. Фото-герой как у клиентского входа.
class StaffLoginScreen extends StatefulWidget {
  const StaffLoginScreen({super.key});

  @override
  State<StaffLoginScreen> createState() => _StaffLoginScreenState();
}

class _StaffLoginScreenState extends State<StaffLoginScreen> {
  final _login = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _hidden = true;

  @override
  void dispose() {
    _login.dispose();
    _password.dispose();
    super.dispose();
  }

  bool get _valid => _login.text.trim().isNotEmpty && _password.text.isNotEmpty;

  Future<void> _submit() async {
    if (_busy || !_valid) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await context.read<StaffSession>().login(_login.text, _password.text);
    } catch (e) {
      if (mounted) showStaffError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final demo = context.read<StaffDeps>().demo;
    final photoH = MediaQuery.of(context).size.height * 0.5;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(children: [
        Positioned(top: 0, left: 0, right: 0, child: PhotoHero('login_hero', height: photoH, icon: Iconsax.user_copy)),
        SafeArea(
          child: LayoutBuilder(
            builder: (context, c) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: c.maxHeight),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const SizedBox(height: 16),
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(gradient: AppColors.limeGrad, borderRadius: BorderRadius.circular(8)),
                      child: Text('STAFF', style: AppTheme.display(14, color: AppColors.onLime, letter: 1.2)),
                    ),
                    const SizedBox(width: 10),
                    if (demo) const Flexible(child: DemoBadge()),
                  ]),
                  SizedBox(height: (photoH * 0.42).clamp(80, 300)),
                  Text('BAIBEK\nSTAFF', style: AppTheme.display(56, height: 0.95)),
                  const SizedBox(height: 10),
                  Text(s.stLoginSub, style: AppTheme.caption.copyWith(fontSize: 15)),
                  const SizedBox(height: 22),
                  LabeledField(
                    label: s.stLoginField,
                    controller: _login,
                    hint: '+7 700 000 00 00',
                    keyboard: TextInputType.text,
                    prefix: const Icon(Iconsax.user_copy, size: 20),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 14),
                  Text(s.stPasswordField, style: AppTheme.title(14)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _password,
                    obscureText: _hidden,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _submit(),
                    style: const TextStyle(fontSize: 16),
                    decoration: InputDecoration(
                      hintText: '••••••',
                      prefixIcon: const Icon(Iconsax.lock_1_copy, size: 20),
                      suffixIcon: IconButton(
                        tooltip: s.stPasswordField,
                        onPressed: () => setState(() => _hidden = !_hidden),
                        icon: Icon(_hidden ? Iconsax.eye_copy : Iconsax.eye_slash_copy, size: 20),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  PrimaryButton(label: s.stLoginButton, loading: _busy, onTap: _valid ? _submit : null),
                  const SizedBox(height: 14),
                  Center(
                    child: Text(
                      demo ? s.stDemoLoginHint : s.stLoginHint,
                      textAlign: TextAlign.center,
                      style: AppTheme.caption.copyWith(fontSize: 13, color: AppColors.text3),
                    ),
                  ),
                  const SizedBox(height: 24),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
