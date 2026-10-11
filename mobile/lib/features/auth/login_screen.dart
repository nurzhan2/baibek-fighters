import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../controllers/session_controller.dart';
import '../../core/app_text.dart';
import '../../core/config.dart';
import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/photo.dart';
import '../../core/widgets/pressable.dart';
import '../../l10n/app_localizations.dart';
import '../common/consent_checkbox.dart';
import '../common/state_views.dart';
import '../../data/api_client.dart';

/// Форматирует ввод как «700 123 45 67» (код страны +7 показан отдельно).
class PhoneFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue value) {
    var d = value.text.replaceAll(RegExp(r'\D'), '');
    // национальный номер сам начинается с 7 (700…), поэтому код страны срезаем только у вставленных 11 цифр
    if (d.length == 11 && (d.startsWith('8') || d.startsWith('7'))) d = d.substring(1);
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
  // согласие с документами: без галочки код не запросить (152-ФЗ/закон РК о персональных данных)
  bool _agree = false;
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
    if (_busy) return; // двойное нажатие «Отправить снова» → otp_too_often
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
      await context.read<SessionController>().verify(_fullPhone, _code.text, referralCode: _ref.text.trim(), consent: _agree);
      // дальше роутер сам уведёт на онбординг или главную
    } catch (e) {
      if (mounted) {
        showError(context, e);
        _code.clear();
        // сервер не принял согласие — возвращаем на первый шаг с пустой галочкой
        if (e is ApiException && e.code == 'consent_required') {
          setState(() {
            _agree = false;
            _codeStep = false;
          });
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Короткие строки, которых нет в l10n (ru/kk) — чтобы не трогать tool/strings.py.
  String _t(String ru, String kk) => Localizations.localeOf(context).languageCode == 'kk' ? kk : ru;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final config = context.watch<SessionController>().config;
    final photoH = MediaQuery.of(context).size.height * 0.55;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(children: [
        // Фото-герой на верхние ~55% с затемнением к bg (без стекла).
        Positioned(top: 0, left: 0, right: 0, child: PhotoHero('login_hero', height: photoH, icon: Iconsax.user_copy)),
        SafeArea(
          child: LayoutBuilder(
            builder: (context, c) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: c.maxHeight),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 16),
                    BrandLogo(config.gymName, size: 22, logoUrl: config.logoUrl),
                    SizedBox(height: (photoH * 0.45).clamp(100, 320)),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 350),
                      transitionBuilder: (child, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0.08, 0), end: Offset.zero).animate(a), child: child)),
                      child: _codeStep ? _codeView(s) : _phoneView(s),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _heading(String title, String sub) => Column(children: [
        Text(title.toUpperCase(), textAlign: TextAlign.center, style: AppTheme.display(64)),
        const SizedBox(height: 8),
        Text(sub, textAlign: TextAlign.center, style: AppTheme.title(15, color: AppColors.text2, w: FontWeight.w400).copyWith(height: 1.4)),
        const SizedBox(height: 28),
      ]);

  Widget _phoneView(S s) {
    final valid = _digits.length == 10;
    return Column(key: const ValueKey('phone'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _heading(tx(context, 'loginTitle', _t('Вход', 'Кіру')), tx(context, 'loginSub', s.loginSub)),
      Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(s.phoneLabel, style: AppTheme.title(14))),
      TextField(
        controller: _phone,
        keyboardType: TextInputType.phone,
        inputFormatters: [PhoneFormatter()],
        onChanged: (_) => setState(() {}),
        style: AppTheme.title(18),
        decoration: InputDecoration(
          hintText: '700 123 45 67',
          prefixIcon: Padding(
            padding: const EdgeInsets.only(left: 16, right: 10),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Iconsax.call_copy, size: 20, color: AppColors.hint),
              const SizedBox(width: 10),
              Text('+7', style: AppTheme.title(18)),
            ]),
          ),
        ),
      ),
      const SizedBox(height: 14),
      if (_showRef)
        TextField(controller: _ref, textCapitalization: TextCapitalization.characters, decoration: InputDecoration(hintText: s.referralOptional))
      else
        // текст-ссылка: зона нажатия ≥ 44 по высоте, сам текст не меняется
        Align(
          alignment: Alignment.centerLeft,
          child: TextTapTarget(onTap: () => setState(() => _showRef = true), child: Text(s.referralOptional, style: AppTheme.title(14, color: AppColors.lime))),
        ),
      const SizedBox(height: 12),
      ConsentCheckbox(
        value: _agree,
        onChanged: (v) => setState(() => _agree = v),
        spans: loginConsentSpans(s),
        lang: Localizations.localeOf(context).languageCode,
      ),
      const SizedBox(height: 14),
      PrimaryButton(label: s.getCode, loading: _busy, onTap: valid && _agree ? _requestCode : null),
      const SizedBox(height: 22),
      Row(children: [
        const Expanded(child: _Dashes()),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text(_t('или', 'немесе'), style: AppTheme.title(14, color: AppColors.text3, w: FontWeight.w400))),
        const Expanded(child: _Dashes()),
      ]),
      const SizedBox(height: 18),
      // пробное занятие на сервере доступно только после входа, поэтому здесь — подсказка, что аккаунт создастся сам
      Center(
        child: Text(
          _t('Нет аккаунта? Просто введи номер — мы создадим его сами', 'Аккаунт жоқ па? Нөмірді енгізіңіз — өзіміз ашамыз'),
          textAlign: TextAlign.center,
          style: AppTheme.title(14, color: AppColors.text2, w: FontWeight.w400),
        ),
      ),
      const SizedBox(height: 16),
      if (kDemoMode) Center(child: Text(s.demoLoginHint, style: AppTheme.title(14, color: AppColors.warm))),
    ]);
  }

  Widget _codeView(S s) {
    return Column(key: const ValueKey('code'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _heading(s.codeTitle, s.codeSentTo('+7 ${_phone.text}')),
      _CodeBoxes(controller: _code, focus: _codeFocus, onChanged: (v) {
        setState(() {});
        if (v.length == 4) _verify();
      }),
      const SizedBox(height: 28),
      PrimaryButton(label: s.verify, loading: _busy, onTap: _code.text.length == 4 ? _verify : null),
      const SizedBox(height: 18),
      Center(
        child: _resend > 0
            ? Text(s.resendIn(_resend.toString()), style: AppTheme.title(14, color: AppColors.text2, w: FontWeight.w400))
            : TextTapTarget(onTap: _requestCode, child: Text(s.resend, style: AppTheme.title(14, color: AppColors.lime))),
      ),
      const SizedBox(height: 10),
      Center(
        child: TextTapTarget(
          onTap: () => setState(() => _codeStep = false),
          child: Text(s.changeNumber, style: AppTheme.title(14, color: AppColors.text2)),
        ),
      ),
      if (kDemoMode) ...[const SizedBox(height: 14), Center(child: Text(s.demoLoginHint, style: AppTheme.title(14, color: AppColors.warm)))],
    ]);
  }
}

/// Пунктирная линия разделителя «или».
class _Dashes extends StatelessWidget {
  const _Dashes();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (_, c) {
          final n = (c.maxWidth / 8).floor();
          return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (var i = 0; i < n; i++) Container(width: 4, height: 1, color: AppColors.text3.withValues(alpha: 0.6)),
          ]);
        },
      );
}

/// Поле кода: 4 квадратные ячейки r12 surface2 (активная — лаймовая обводка 1.5), а ввод идёт в прозрачное
/// настоящее поле поверх них — так надёжно работает и на мобильных, и в вебе.
class _CodeBoxes extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focus;
  final ValueChanged<String> onChanged;
  const _CodeBoxes({required this.controller, required this.focus, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([controller, focus]),
      builder: (context, _) {
        final text = controller.text;
        final active = focus.hasFocus ? text.length.clamp(0, 3) : -1;
        return SizedBox(
          height: 68,
          child: Stack(children: [
            Row(children: [
              for (var i = 0; i < 4; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.surface2,
                      borderRadius: BorderRadius.circular(AppSizes.rField),
                      border: Border.all(color: i == active ? AppColors.lime : AppColors.stroke, width: i == active ? 1.5 : 1),
                    ),
                    child: Text(i < text.length ? text[i] : '', style: AppTheme.display(34)),
                  ),
                ),
              ],
            ]),
            Positioned.fill(
              child: TextField(
                controller: controller,
                focusNode: focus,
                autofocus: true,
                showCursor: false,
                enableInteractiveSelection: false,
                keyboardType: TextInputType.number,
                maxLength: 4,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: onChanged,
                style: const TextStyle(color: Colors.transparent, fontSize: 40),
                decoration: const InputDecoration(counterText: '', filled: false, border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none),
              ),
            ),
          ]),
        );
      },
    );
  }
}
