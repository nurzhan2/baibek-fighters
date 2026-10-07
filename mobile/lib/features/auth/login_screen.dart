import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../controllers/session_controller.dart';
import '../../core/config.dart';
import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/pressable.dart';
import '../../l10n/app_localizations.dart';

/// Форматирует ввод как «700 123 45 67» (код страны +7 показан отдельно).
class PhoneFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue value) {
    var d = value.text.replaceAll(RegExp(r'\D'), '');
    if (d.startsWith('8') || d.startsWith('7')) d = d.substring(1);
    if (d.length > 10) d = d.substring(0, 10);
    final b = StringBuffer();
    for (var i = 0; i < d.length; i++) {
      if (i == 3 || i == 6 || i == 8) b.write(' ');
      b.write(d[i]);
    }
    final t = b.toString();
    return TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _ref = TextEditingController();
  final _codeFocus = FocusNode();
  bool _codeStep = false;
  bool _busy = false;
  bool _showRef = false;
  int _resend = 0;
  Timer? _timer;

  String get _digits => _phone.text.replaceAll(RegExp(r'\D'), '');
  String get _fullPhone => '+7$_digits';

  @override
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    _code.dispose();
    _ref.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  void _startResend() {
    _timer?.cancel();
    setState(() => _resend = 30);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _resend = _resend - 1);
      if (_resend <= 0) t.cancel();
    });
  }

  Future<void> _requestCode() async {
    setState(() => _busy = true);
    try {
      await context.read<SessionController>().requestOtp(_fullPhone);
      if (!mounted) return;
      setState(() {
        _codeStep = true;
        _code.clear();
      });
      _startResend();
      _codeFocus.requestFocus();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await context.read<SessionController>().verify(_fullPhone, _code.text, referralCode: _ref.text.trim());
      // дальше роутер сам уведёт на онбординг или главную
    } catch (e) {
      if (mounted) {
        showError(context, e);
        _code.clear();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final gym = context.watch<SessionController>().config.gymName;
    return Scaffold(
      body: GlowBackground(
        height: 420,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, c) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: c.maxHeight),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 36),
                    Center(
                      child: Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(colors: [AppColors.primary, AppColors.primaryDark], begin: Alignment.topLeft, end: Alignment.bottomRight),
                          boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.5), blurRadius: 40, spreadRadius: 2)],
                        ),
                        alignment: Alignment.center,
                        child: Text('BF', style: AppTheme.head(34, w: FontWeight.w900)),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Center(child: BrandLogo(gym.toUpperCase(), size: 20)),
                    const SizedBox(height: 44),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 350),
                      transitionBuilder: (child, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0.08, 0), end: Offset.zero).animate(a), child: child)),
                      child: _codeStep ? _codeView(s) : _phoneView(s),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _phoneView(S s) {
    final valid = _digits.length == 10;
    return Column(key: const ValueKey('phone'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(s.loginTitle, style: AppTheme.head(30)),
      const SizedBox(height: 8),
      Text(s.loginSub, style: const TextStyle(color: AppColors.textSecondary, height: 1.4)),
      const SizedBox(height: 26),
      TextField(
        controller: _phone,
        keyboardType: TextInputType.phone,
        inputFormatters: [PhoneFormatter()],
        onChanged: (_) => setState(() {}),
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: 1),
        decoration: InputDecoration(
          hintText: '700 123 45 67',
          labelText: s.phoneLabel,
          prefixIcon: const Padding(padding: EdgeInsets.only(left: 18, right: 8), child: Center(widthFactor: 1, child: Text('+7', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)))),
        ),
      ),
      const SizedBox(height: 14),
      if (_showRef)
        TextField(controller: _ref, textCapitalization: TextCapitalization.characters, decoration: InputDecoration(labelText: s.referralOptional))
      else
        GestureDetector(
          onTap: () => setState(() => _showRef = true),
          child: Text(s.referralOptional, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
        ),
      const SizedBox(height: 24),
      PrimaryButton(label: s.getCode, loading: _busy, onTap: valid ? _requestCode : null),
      const SizedBox(height: 16),
      if (kDemoMode) Center(child: Text(s.demoLoginHint, style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w600))),
      const SizedBox(height: 10),
      Center(child: Text(s.loginAgreement, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12))),
    ]);
  }

  Widget _codeView(S s) {
    return Column(key: const ValueKey('code'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(s.codeTitle, style: AppTheme.head(30)),
      const SizedBox(height: 8),
      Text(s.codeSentTo('+7 ${_phone.text}'), style: const TextStyle(color: AppColors.textSecondary, height: 1.4)),
      const SizedBox(height: 28),
      _CodeBoxes(controller: _code, focus: _codeFocus, onChanged: (v) {
        setState(() {});
        if (v.length == 4) _verify();
      }),
      const SizedBox(height: 28),
      PrimaryButton(label: s.verify, loading: _busy, onTap: _code.text.length == 4 ? _verify : null),
      const SizedBox(height: 18),
      Center(
        child: _resend > 0
            ? Text(s.resendIn(_resend.toString()), style: const TextStyle(color: AppColors.textSecondary))
            : GestureDetector(onTap: _requestCode, child: Text(s.resend, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700))),
      ),
      const SizedBox(height: 10),
      Center(
        child: GestureDetector(
          onTap: () => setState(() => _codeStep = false),
          child: Text(s.changeNumber, style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
        ),
      ),
      if (kDemoMode) ...[const SizedBox(height: 14), Center(child: Text(s.demoLoginHint, style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w600)))],
    ]);
  }
}

/// Четыре ячейки кода поверх невидимого TextField.
class _CodeBoxes extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focus;
  final ValueChanged<String> onChanged;
  const _CodeBoxes({required this.controller, required this.focus, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (_, v, _) => Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < 4; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 70,
                  height: 80,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(AppSizes.radiusSmall + 2),
                    border: Border.all(color: i == v.text.length ? AppColors.primary : AppColors.border, width: i == v.text.length ? 2 : 1),
                  ),
                  child: Text(i < v.text.length ? v.text[i] : '', style: AppTheme.head(34)),
                ),
            ],
          ),
        ),
        Positioned.fill(
          child: Opacity(
            opacity: 0,
            child: TextField(
              controller: controller,
              focusNode: focus,
              autofocus: true,
              keyboardType: TextInputType.number,
              maxLength: 4,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: onChanged,
              showCursor: false,
              enableInteractiveSelection: false,
              decoration: const InputDecoration(counterText: ''),
            ),
          ),
        ),
      ],
    );
  }
}
