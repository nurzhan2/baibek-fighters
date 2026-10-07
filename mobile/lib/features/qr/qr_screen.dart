import 'dart:async';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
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
import '../../core/widgets/pressable.dart';
import '../../core/widgets/ring.dart';
import '../../data/repositories.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';

/// Полноэкранный динамический QR (ТЗ 4.2): яркость на максимум, пульс, обновление каждые 30 с,
/// опрос отметки раз в 3 с и анимация «Засчитано».
class QrScreen extends StatefulWidget {
  const QrScreen({super.key});

  @override
  State<QrScreen> createState() => _QrScreenState();
}

class _QrScreenState extends State<QrScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..repeat();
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
    _pulse.dispose();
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
      body: GlowBackground(
        height: 520,
        child: Stack(children: [
          SafeArea(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSizes.pad, 10, AppSizes.pad, 0),
                child: Row(children: [
                  RoundButton(icon: Icons.close_rounded, onTap: () => context.pop()),
                  const SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.qrTitle, style: AppTheme.head(20)),
                    Text(profile.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.textSecondary)),
                  ])),
                  Avatar(url: profile.avatarUrl, initials: profile.initials, size: 46, ring: true),
                ]),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(s.qrSub, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary, fontSize: 16)),
                      const SizedBox(height: 26),
                      _qrBox(s, token),
                      const SizedBox(height: 22),
                      _countdown(s),
                      const SizedBox(height: 14),
                      Text(_qr.isDemo ? s.qrDemoHint : s.qrLive, textAlign: TextAlign.center, style: TextStyle(color: _qr.isDemo ? AppColors.gold : AppColors.textSecondary, fontSize: 13, fontWeight: _qr.isDemo ? FontWeight.w700 : FontWeight.w500)),
                    ]),
                  ),
                ),
              ),
              if (home?.membership != null) _bottomInfo(s, home!),
              const SizedBox(height: 14),
            ]),
          ),
          if (_qr.checkedIn != null) _CheckedInOverlay(attendance: _qr.checkedIn!, after: _qr.afterScan ?? home, onClose: _dismissOverlay),
          ConfettiBurst(controller: _confetti),
        ]),
      ),
    );
  }

  Widget _qrBox(S s, QrToken? token) {
    const size = 268.0;
    return GestureDetector(
      onLongPress: _qr.isDemo ? () => _qr.simulateScan().then((_) {
            if (_qr.error != null && mounted) showError(context, _qr.error!);
          }) : null,
      child: SizedBox(
        width: size + 90,
        height: size + 90,
        child: Stack(alignment: Alignment.center, children: [
          AnimatedBuilder(
            animation: _pulse,
            builder: (_, _) => CustomPaint(painter: _PulsePainter(_pulse.value), size: const Size(size + 90, size + 90)),
          ),
          Container(
            width: size + 36,
            height: size + 36,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28), boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.35), blurRadius: 40)]),
            child: token == null
                ? Center(
                    child: _qr.error != null
                        ? Column(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.qr_code_2_rounded, size: 60, color: Colors.black26),
                            Text(s.qrUnavailable, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
                            TextButton(onPressed: _qr.refreshToken, child: Text(s.retry)),
                          ])
                        : const CircularProgressIndicator(color: AppColors.primary),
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
        ]),
      ),
    );
  }

  Widget _countdown(S s) {
    final left = _qr.secondsLeft.clamp(0, 60);
    // токен живёт 60 с, обновляется на 30-й: до обновления остаётся left − 30
    final untilRefresh = (left - 30).clamp(0, 30);
    return Column(children: [
      SizedBox(width: 220, child: ThinProgress(value: untilRefresh / 30, color: AppColors.primary, height: 6)),
      const SizedBox(height: 8),
      Text(s.qrExpiresIn(untilRefresh.toString()), style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
    ]);
  }

  Widget _bottomInfo(S s, HomeData d) {
    final m = d.membership!;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(children: [
          MembershipRing(used: m.visitsUsed, total: m.visitsTotal, size: 54, stroke: 6, child: Text(m.unlimited ? '∞' : '${m.visitsUsed}', style: AppTheme.head(15))),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(m.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(m.unlimited ? s.unlimited : s.visitsLeftN(m.visitsLeft ?? 0), style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          ])),
          StreakFlame(value: d.streak.current, size: 30),
        ]),
      ),
    );
  }
}

class _PulsePainter extends CustomPainter {
  final double t;
  _PulsePainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final base = (size.width - 90) / 2 + 10;
    for (var i = 0; i < 2; i++) {
      final v = (t + i * 0.5) % 1.0;
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = AppColors.primary.withValues(alpha: (1 - v) * 0.55);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: (base * 2) + v * 70, height: (base * 2) + v * 70), Radius.circular(30 + v * 30)), p);
    }
  }

  @override
  bool shouldRepaint(_PulsePainter old) => old.t != t;
}

/// Анимация «Засчитано»: зелёная галочка, кольцо абонемента −1, стрик +1.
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
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 350),
        builder: (_, v, child) => Opacity(opacity: v, child: child),
        child: Container(
          color: Colors.black.withValues(alpha: 0.92),
          width: double.infinity,
          height: double.infinity,
          child: SafeArea(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 900),
                curve: Curves.elasticOut,
                builder: (_, v, child) => Transform.scale(scale: v, child: child),
                child: Container(
                  width: 130,
                  height: 130,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.success, boxShadow: [BoxShadow(color: AppColors.success.withValues(alpha: 0.6), blurRadius: 50, spreadRadius: 6)]),
                  child: const Icon(Icons.check_rounded, size: 84, color: Colors.white),
                ),
              ),
              const SizedBox(height: 28),
              Text(s.checkedIn, style: AppTheme.head(34)),
              const SizedBox(height: 6),
              Text(attendance.section?.name ?? s.checkedInSub, style: const TextStyle(color: AppColors.textSecondary, fontSize: 17)),
              const SizedBox(height: 32),
              if (m != null)
                MembershipRing(
                  used: m.visitsUsed,
                  total: m.visitsTotal,
                  size: 150,
                  stroke: 13,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(m.unlimited ? '∞' : '${m.visitsLeft}', style: AppTheme.head(44)),
                    Text(m.unlimited ? s.unlimited : s.visitsOfTotal(m.visitsTotal.toString()), style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                  ]),
                ),
              const SizedBox(height: 22),
              if (m != null && !m.unlimited) Text(s.ringLeft(m.visitsLeft.toString()), style: AppTheme.head(17, w: FontWeight.w700)),
              const SizedBox(height: 18),
              if (after != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(30), color: AppColors.flame.withValues(alpha: 0.15)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    StreakFlame(value: after!.streak.current, size: 34),
                    const SizedBox(width: 10),
                    Text('+1', style: AppTheme.head(22, color: AppColors.flame)),
                  ]),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
