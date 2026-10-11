import 'dart:async';
import 'dart:math' as math;

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:screen_brightness/screen_brightness.dart';

import '../../controllers/home_controller.dart';
import '../../controllers/qr_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/flame.dart';
import '../../core/widgets/photo.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/ring.dart';
import '../../data/repositories.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';

/// Полноэкранный динамический QR (ТЗ 4.2): яркость на максимум, обновление каждые 30 с,
/// опрос отметки раз в 3 с и анимация «Засчитано».
class QrScreen extends StatefulWidget {
  const QrScreen({super.key});

  @override
  State<QrScreen> createState() => _QrScreenState();
}

class _QrScreenState extends State<QrScreen> {
  final _confetti = ConfettiController(duration: const Duration(seconds: 2));
  late final QrController _qr;
  Timer? _closeTimer;
  bool _celebrated = false;

  @override
  void initState() {
    super.initState();
    _qr = QrController(context.read<SessionController>(), context.read<GymRepository>());
    _qr.addListener(_onQr);
    _qr.start();
    _maxBrightness();
  }

  Future<void> _maxBrightness() async {
    try {
      await ScreenBrightness().setApplicationScreenBrightness(1.0);
    } catch (_) {
      // на вебе и в тестах яркость недоступна
    }
  }

  Future<void> _restoreBrightness() async {
    try {
      await ScreenBrightness().resetApplicationScreenBrightness();
    } catch (_) {}
  }

  void _onQr() {
    if (_qr.checkedIn != null && !_celebrated) {
      _celebrated = true;
      HapticFeedback.heavyImpact();
      _confetti.play();
      context.read<HomeController>().reload(silent: true);
      _closeTimer?.cancel();
      _closeTimer = Timer(const Duration(seconds: 5), _dismissOverlay);
    }
    if (mounted) setState(() {});
  }

  void _dismissOverlay() {
    _closeTimer?.cancel();
    _celebrated = false;
    _qr.acknowledge();
  }

  @override
  void dispose() {
    _closeTimer?.cancel();
    _qr.removeListener(_onQr);
    _qr.dispose();
    _confetti.dispose();
    _restoreBrightness();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final session = context.watch<SessionController>();
    final home = context.watch<HomeController>().data;
    final profile = session.profile;
    final token = _qr.token;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        // Фон — тёмный ринг с зелёным светом сверху (qr_bg сам почти чёрный, поэтому почти без приглушения);
        // к низу уходит в чистый чёрный, чтобы QR и подписи читались.
        Positioned.fill(child: Opacity(opacity: 0.85, child: const AppPhoto('qr_bg', icon: Iconsax.scan_copy))),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withValues(alpha: 0.1), Colors.black.withValues(alpha: 0.6), Colors.black], stops: const [0, 0.45, 0.8]),
            ),
          ),
        ),
        SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSizes.pad, 10, AppSizes.pad, 0),
              child: Row(children: [
                RoundButton(icon: Iconsax.close_circle_copy, tooltip: s.close, onTap: () => context.pop()),
                const Spacer(),
                Avatar(url: profile.avatarUrl, initials: profile.initials, size: 44, ring: true),
              ]),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(s.qrSub.toUpperCase(), textAlign: TextAlign.center, maxLines: 3, style: AppTheme.display(32, height: 1)),
                    const SizedBox(height: 24),
                    _qrBox(s, token),
                    const SizedBox(height: 22),
                    _countdown(s),
                    const SizedBox(height: 18),
                    if (profile.name.isNotEmpty) Text(profile.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(20)),
                    if (home?.membership != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(home!.membership!.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.caption.copyWith(fontSize: 14))),
                    const SizedBox(height: 10),
                    Text(_qr.isDemo ? s.qrDemoHint : s.qrLive, textAlign: TextAlign.center, style: AppTheme.title(13, color: _qr.isDemo ? AppColors.warm : AppColors.text3, w: _qr.isDemo ? FontWeight.w500 : FontWeight.w400)),
                    // Демо: видимая кнопка вместо скрытого долгого нажатия — так тренеру проще показать отметку.
                    if (_qr.isDemo)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: OutlinedButton.icon(
                          onPressed: _simulate,
                          icon: const Icon(Iconsax.scan_copy, size: 18),
                          label: Text(s.qrSimulate),
                        ),
                      ),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 14),
          ]),
        ),
        if (_qr.checkedIn != null) _CheckedInOverlay(attendance: _qr.checkedIn!, after: _qr.afterScan ?? home, onClose: _dismissOverlay),
        ConfettiBurst(controller: _confetti),
      ]),
    );
  }

  Future<void> _simulate() async {
    await _qr.simulateScan();
    if (_qr.error != null && mounted) showError(context, _qr.error!);
  }

  Widget _qrBox(S s, QrToken? token) {
    const size = 260.0;
    return GestureDetector(
      onLongPress: _qr.isDemo ? () => _qr.simulateScan().then((_) {
            if (_qr.error != null && mounted) showError(context, _qr.error!);
          }) : null,
      // Белая плашка r24: QR должен считываться сканером даже при бликах, поэтому без тонировки.
      child: Container(
        width: size + 32,
        height: size + 32,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
        child: token == null
            ? Center(
                child: _qr.error != null
                    ? Column(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Iconsax.scan_copy, size: 56, color: Colors.black26),
                        const SizedBox(height: 6),
                        Text(s.qrUnavailable, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
                        TextButton(onPressed: _qr.refreshToken, child: Text(s.retry, style: const TextStyle(color: Colors.black))),
                      ])
                    : const CircularProgressIndicator(color: Colors.black),
              )
            : AnimatedSwitcher(
                duration: const Duration(milliseconds: 400),
                child: QrImageView(
                  key: ValueKey(token.token),
                  data: token.token,
                  size: size,
                  backgroundColor: Colors.white,
                  errorCorrectionLevel: QrErrorCorrectLevel.M,
                  eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Colors.black),
                  dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Colors.black),
                ),
              ),
      ),
    );
  }

  /// Тонкое лаймовое кольцо под плашкой: сколько осталось до смены кода.
  Widget _countdown(S s) {
    final left = _qr.secondsLeft.clamp(0, 60);
    // токен живёт 60 с, обновляется на 30-й: до обновления остаётся left − 30
    final untilRefresh = (left - 30).clamp(0, 30);
    return Column(children: [
      SizedBox(
        width: 64,
        height: 64,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: untilRefresh / 30),
          duration: const Duration(milliseconds: 900),
          curve: Curves.linear,
          builder: (_, v, child) => CustomPaint(painter: _TimerRingPainter(v), child: child),
          child: Center(child: Text('$untilRefresh', style: AppTheme.display(22))),
        ),
      ),
      const SizedBox(height: 8),
      Text(s.qrExpiresIn(untilRefresh.toString()), style: AppTheme.caption),
    ]);
  }
}

class _TimerRingPainter extends CustomPainter {
  final double value; // 1 → код только что обновился, 0 → сейчас обновится
  _TimerRingPainter(this.value);

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 3.0;
    final rect = Offset(stroke, stroke) & Size(size.width - stroke * 2, size.height - stroke * 2);
    canvas.drawArc(rect, 0, math.pi * 2, false, Paint()..style = PaintingStyle.stroke..strokeWidth = stroke..color = AppColors.surface3);
    if (value <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * value,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = AppColors.lime,
    );
  }

  @override
  bool shouldRepaint(_TimerRingPainter old) => old.value != value;
}

/// Анимация «Засчитано»: лаймовая вспышка, Display «ЗАСЧИТАНО», кольцо абонемента −1, стрик +1.
class _CheckedInOverlay extends StatelessWidget {
  final Attendance attendance;
  final HomeData? after;
  final VoidCallback onClose;
  const _CheckedInOverlay({required this.attendance, required this.after, required this.onClose});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final m = after?.membership;
    return GestureDetector(
      onTap: onClose,
      child: Stack(children: [
        Container(color: Colors.black.withValues(alpha: 0.94), width: double.infinity, height: double.infinity),
        // вспышка: лайм на весь экран, быстро гаснет
        Positioned.fill(
          child: IgnorePointer(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 1, end: 0),
              duration: const Duration(milliseconds: 650),
              curve: Curves.easeOut,
              builder: (_, v, _) => ColoredBox(color: AppColors.lime.withValues(alpha: v * 0.9)),
            ),
          ),
        ),
        SafeArea(
          child: SizedBox(
            width: double.infinity,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 900),
                curve: Curves.elasticOut,
                builder: (_, v, child) => Transform.scale(scale: v, child: child),
                child: Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.lime),
                  child: Icon(Iconsax.tick_circle_copy, size: 64, color: AppColors.onLime),
                ),
              ),
              const SizedBox(height: 28),
              Text(s.checkedIn.replaceAll('!', '').toUpperCase(), textAlign: TextAlign.center, style: AppTheme.display(56, color: AppColors.lime)),
              const SizedBox(height: 6),
              Text(attendance.section?.name ?? s.checkedInSub, style: AppTheme.title(17, color: AppColors.text2, w: FontWeight.w400)),
              const SizedBox(height: 28),
              if (m != null)
                MembershipRing(
                  used: m.visitsUsed,
                  total: m.visitsTotal,
                  size: 140,
                  stroke: 10,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(m.unlimited ? '∞' : '${m.visitsUsed}', style: AppTheme.display(44)),
                    Text(m.unlimited ? s.unlimited : s.visitsOfTotal(m.visitsTotal.toString()), style: AppTheme.caption.copyWith(fontSize: 12)),
                  ]),
                ),
              const SizedBox(height: 18),
              if (m != null && !m.unlimited) Text(s.ringLeft(m.visitsLeft.toString()), style: AppTheme.title(17)),
              const SizedBox(height: 16),
              if (after != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(30), color: AppColors.surface2),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    StreakFlame(value: after!.streak.current, size: 34),
                    const SizedBox(width: 10),
                    Text('+1', style: AppTheme.display(28, color: AppColors.lime)),
                  ]),
                ),
            ]),
          ),
        ),
      ]),
    );
  }
}
