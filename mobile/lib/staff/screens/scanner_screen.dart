import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/pressable.dart';
import '../../l10n/app_localizations.dart';
import '../controllers.dart';
import '../demo_repository.dart';
import '../models.dart';
import '../staff_app.dart';
import '../widgets.dart';
import '../../core/widgets/sport.dart';

/// Сканер QR: камера постоянно активна, результат — на весь экран (зелёный / красный), звук и вибрация,
/// через ~2.6 с снова сканер. Экран не гаснет, пока открыт (ресепшен).
class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  late final ScannerController _c;
  MobileScannerController? _camera;
  late final bool _useCamera;

  @override
  void initState() {
    super.initState();
    final deps = context.read<StaffDeps>();
    _c = ScannerController(deps.repo, feedback: deps.feedback());
    // в вебе (скриншоты демо) и в тестах камеры нет — рамка-заглушка и кнопки демо-скана
    _useCamera = deps.camera && !kIsWeb;
    if (_useCamera) {
      _camera = MobileScannerController(formats: const [BarcodeFormat.qrCode], detectionSpeed: DetectionSpeed.normal, detectionTimeoutMs: 400);
    }
    _wake(true);
  }

  Future<void> _wake(bool on) async {
    try {
      on ? await WakelockPlus.enable() : await WakelockPlus.disable();
    } catch (_) {}
  }

  @override
  void dispose() {
    _wake(false);
    _camera?.dispose();
    _c.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    for (final b in capture.barcodes) {
      final v = b.rawValue;
      if (v != null && v.isNotEmpty) {
        _c.onCode(v);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final deps = context.read<StaffDeps>();
    final demoRepo = deps.repo is DemoStaffRepository ? deps.repo as DemoStaffRepository : null;
    if (!context.select<StaffSession, bool>((c) => c.can(Perm.scan))) return _Forbidden(title: s.stNavScan);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (_camera != null)
              MobileScanner(
                controller: _camera,
                onDetect: _onDetect,
                errorBuilder: (context, error) => _CameraError(denied: error.errorCode == MobileScannerErrorCode.permissionDenied),
              )
            else
              const _CameraPlaceholder(),
            const _Viewfinder(),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSizes.pad, 8, AppSizes.pad, 0),
                    child: Row(
                      children: [
                        RoundButton(icon: Iconsax.arrow_left_2_copy, tooltip: s.back, onTap: () => context.pop(), color: Colors.black.withValues(alpha: 0.5)),
                        Expanded(
                          child: Text(s.stNavScan, textAlign: TextAlign.center, style: AppTheme.title(20)),
                        ),
                        if (_camera != null)
                          ValueListenableBuilder<MobileScannerState>(
                            valueListenable: _camera!,
                            builder: (_, st, _) => RoundButton(
                              icon: st.torchState == TorchState.on ? Iconsax.flash_1 : Iconsax.flash_slash_copy,
                              tooltip: s.stTorch,
                              color: st.torchState == TorchState.on ? AppColors.lime : Colors.black.withValues(alpha: 0.5),
                              iconColor: st.torchState == TorchState.on ? AppColors.onLime : null,
                              onTap: () => _camera!.toggleTorch(),
                            ),
                          )
                        else
                          const SizedBox(width: 44),
                      ],
                    ),
                  ),
                  // низ прижат к краю; на маленьком экране с крупным шрифтом — прокрутка, а не переполнение
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              s.stScanTitle,
                              textAlign: TextAlign.center,
                              style: AppTheme.title(18, w: FontWeight.w500),
                            ),
                            const SizedBox(height: 6),
                            Text(s.stScanHint, textAlign: TextAlign.center, style: AppTheme.caption.copyWith(fontSize: 13)),
                            const SizedBox(height: 16),
                            if (demoRepo != null) ...[
                              Row(
                                children: [
                                  Expanded(
                                    child: PrimaryButton(label: s.stDemoScanOk, height: 46, onTap: () => _c.onCode(demoRepo.demoToken(demoRepo.demoOkClient()))),
                                  ),
                                  const SizedBox(width: AppSizes.gap),
                                  Expanded(
                                    child: SecondaryButton(label: s.stDemoScanFail, height: 46, onTap: () => _c.onCode(demoRepo.demoToken(4))),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                            ],
                            SecondaryButton(
                              label: s.stQuickManual,
                              icon: Iconsax.user_search_copy,
                              height: 46,
                              onTap: () {
                                context.pop();
                                context.go('/clients');
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ListenableBuilder(
              listenable: _c,
              builder: (context, _) => ScanResultLayer(controller: _c),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ручная отметка из карточки клиента: тот же полноэкранный результат, по закрытии — назад.
class ManualCheckinScreen extends StatefulWidget {
  final int profileId;
  const ManualCheckinScreen({super.key, required this.profileId});

  @override
  State<ManualCheckinScreen> createState() => _ManualCheckinScreenState();
}

class _ManualCheckinScreenState extends State<ManualCheckinScreen> {
  late final ScannerController _c;
  bool _started = false;
  bool _allowed = true;

  @override
  void initState() {
    super.initState();
    final deps = context.read<StaffDeps>();
    _c = ScannerController(deps.repo, feedback: deps.feedback())..addListener(_onChange);
    // без права «отметка» запрос не шлём: экран сразу показывает отказ (сервер ответил бы 403)
    if (context.read<StaffSession>().can(Perm.checkin)) {
      _c.manual(widget.profileId).then((_) => _started = true);
    } else {
      _allowed = false;
    }
  }

  void _onChange() {
    // результат закрыт (тап или таймер) — возвращаемся в карточку
    if (_started && _c.phase == ScanPhase.idle && mounted && context.canPop()) context.pop(true);
  }

  @override
  void dispose() {
    _c.removeListener(_onChange);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => !_allowed
      ? _Forbidden(title: S.of(context).stCheckinDo)
      : Scaffold(
    backgroundColor: Colors.black,
    body: ListenableBuilder(
      listenable: _c,
      builder: (context, _) => ScanResultLayer(controller: _c, manual: true),
    ),
  );
}

/// Нет права на экран (прямой переход по адресу) — понятный отказ вместо камеры/запроса, который вернёт 403.
class _Forbidden extends StatelessWidget {
  final String title;
  const _Forbidden({required this.title});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.bg,
    body: SafeArea(
      child: Column(children: [
        AppHeader(title),
        Expanded(child: EmptyState(icon: Iconsax.lock_1_copy, text: S.of(context).stForbidden)),
      ]),
    ),
  );
}

/// Слой поверх камеры: проверка, результат, выбор секции, нет связи.
class ScanResultLayer extends StatelessWidget {
  final ScannerController controller;
  final bool manual;
  const ScanResultLayer({super.key, required this.controller, this.manual = false});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final Widget child = switch (c.phase) {
      ScanPhase.idle => const SizedBox.shrink(key: ValueKey('idle')),
      ScanPhase.checking => const _Checking(key: ValueKey('checking')),
      ScanPhase.result => _ResultView(key: ValueKey('r${identityHashCode(c.result)}'), result: c.result!, onClose: c.dismiss, duration: c.resultDuration),
      ScanPhase.chooseSection => _ChooseSection(key: const ValueKey('choose'), result: c.result!, onPick: c.chooseSection, onCancel: c.dismiss),
      ScanPhase.network => _NetworkError(key: const ValueKey('net'), onRetry: c.retry, onClose: c.dismiss),
    };
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      transitionBuilder: (w, a) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 0.98, end: 1.0).animate(a), child: w),
      ),
      child: child,
    );
  }
}

class _Checking extends StatelessWidget {
  const _Checking({super.key});

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.black.withValues(alpha: 0.72),
    alignment: Alignment.center,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(width: 56, height: 56, child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.lime)),
        const SizedBox(height: 16),
        Text(S.of(context).stScanChecking, style: AppTheme.title(18)),
      ],
    ),
  );
}

/// Полный экран результата: зелёный «Отмечен» или красный «Не пропускать» с причиной.
class _ResultView extends StatefulWidget {
  final ScanResult result;
  final VoidCallback onClose;
  final Duration duration;
  const _ResultView({super.key, required this.result, required this.onClose, required this.duration});

  @override
  State<_ResultView> createState() => _ResultViewState();
}

class _ResultViewState extends State<_ResultView> with SingleTickerProviderStateMixin {
  late final AnimationController _timer = AnimationController(vsync: this, duration: widget.duration)..forward();

  @override
  void dispose() {
    _timer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final r = widget.result;
    final ok = r.ok;
    final bg = ok ? AppColors.success : AppColors.danger;
    final dark = Color.lerp(bg, Colors.black, 0.35)!;
    final p = r.profile;
    final m = r.membership;
    final session = context.watch<StaffSession>();
    final canSell = !ok && p != null && session.can(Perm.sell) && const {'no_membership', 'expired', 'no_visits'}.contains(r.code);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onClose,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [bg, dark]),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) {
              // низкий экран или крупный шрифт — всё мельче, а если и так не влезло — прокрутка, а не обрезка
              final k = (box.maxHeight / 760).clamp(0.72, 1.0);
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      children: [
                        const SizedBox(height: 12),
                        // полоска обратного отсчёта до возврата к сканеру
                        AnimatedBuilder(
                          animation: _timer,
                          builder: (_, _) => ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(value: 1 - _timer.value, minHeight: 4, color: Colors.white, backgroundColor: Colors.white24),
                          ),
                        ),
                        const Spacer(),
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.4, end: 1),
                          duration: const Duration(milliseconds: 420),
                          curve: Curves.easeOutBack,
                          builder: (_, v, child) => Transform.scale(scale: v, child: child),
                          child: Container(
                            width: 112 * k,
                            height: 112 * k,
                            decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                            child: Icon(ok ? Icons.check_rounded : Icons.close_rounded, size: 76 * k, color: dark),
                          ),
                        ),
                        SizedBox(height: 18 * k),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text((ok ? s.stScanOk : s.stScanDenied).toUpperCase(), textAlign: TextAlign.center, style: AppTheme.display(46 * k)),
                        ),
                        if (!ok) ...[
                          const SizedBox(height: 10),
                          Text(
                            reasonText(s, r),
                            textAlign: TextAlign.center,
                            style: AppTheme.title(20, w: FontWeight.w500),
                          ),
                        ],
                        SizedBox(height: 26 * k),
                        if (p != null) ...[
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                            child: Avatar(url: p.avatarUrl, initials: p.initials, size: 92 * k),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            p.name.isEmpty ? '—' : p.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: AppTheme.title(26, w: FontWeight.w500),
                          ),
                          if (r.section != null) ...[const SizedBox(height: 4), Text(r.section!.name, style: AppTheme.title(17, color: Colors.white.withValues(alpha: 0.85)))],
                          const SizedBox(height: 18),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (m != null)
                                _Metric(
                                  icon: Iconsax.ticket_copy,
                                  label: s.stVisitsLeft,
                                  value: m.unlimited ? s.stUnlimited : '${m.visitsLeft ?? 0}${m.visitsTotal != null ? ' / ${m.visitsTotal}' : ''}',
                                ),
                              if (r.streak != null) _Metric(icon: Iconsax.flash_1_copy, label: s.stStreak, value: '${r.streak!.current}'),
                              if (m?.endsOn != null) _Metric(icon: Iconsax.calendar_1_copy, label: m!.name, value: s.stUntil(Fmt.dayMonthShort(parseDate(m.endsOn!), lang))),
                            ],
                          ),
                          for (final a in r.newAchievements)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: StatusPill(s.stNewAchievement(a), color: Colors.white, icon: Iconsax.cup_copy),
                            ),
                        ],
                        const Spacer(),
                        if (canSell)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _WhiteButton(
                              label: s.stQuickSell,
                              icon: Iconsax.card_add_copy,
                              onTap: () {
                                widget.onClose();
                                context.push('/sell', extra: p);
                              },
                            ),
                          ),
                        Text(
                          s.stScanAgain,
                          textAlign: TextAlign.center,
                          style: AppTheme.title(15, color: Colors.white.withValues(alpha: 0.8)),
                        ),
                        const SizedBox(height: 18),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _Metric({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 96, maxWidth: 220),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.22),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0x33FFFFFF)),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: Colors.white),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.title(12, color: Colors.white.withValues(alpha: 0.85)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value, style: AppTheme.display(26)),
        ),
      ],
    ),
  );
}

class _WhiteButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  const _WhiteButton({required this.label, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    scale: 0.97,
    child: Container(
      height: 52,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(AppSizes.rField)),
      alignment: Alignment.center,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20, color: Colors.black),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.title(17, color: Colors.black, w: FontWeight.w500),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ChooseSection extends StatelessWidget {
  final ScanResult result;
  final ValueChanged<int> onPick;
  final VoidCallback onCancel;
  const _ChooseSection({super.key, required this.result, required this.onPick, required this.onCancel});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = result.profile;
    return Container(
      color: Colors.black.withValues(alpha: 0.8),
      alignment: Alignment.bottomCenter,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(AppSizes.pad, 20, AppSizes.pad, 20 + MediaQuery.paddingOf(context).bottom),
        decoration: const BoxDecoration(
          color: AppColors.surface1,
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppSizes.rSheet)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (p != null)
              Row(
                children: [
                  Avatar(url: p.avatarUrl, initials: p.initials, size: 48),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.title(18, w: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 14),
            Text(s.stChooseSection, style: AppTheme.display(28)),
            const SizedBox(height: 12),
            for (final o in result.options)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Pressable(
                  onTap: () => onPick(o.id),
                  child: Container(
                    height: 60,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: AppColors.surface2,
                      borderRadius: BorderRadius.circular(AppSizes.rCard),
                      border: Border.all(color: o.current ? AppColors.lime : Colors.transparent, width: 1.5),
                    ),
                    child: Row(
                      children: [
                        Expanded(child: Text(o.name, style: AppTheme.title(18))),
                        if (o.current) Text(s.stNowLabel, style: AppTheme.title(13, color: AppColors.lime)),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 4),
            SecondaryButton(label: s.cancel, onTap: onCancel),
          ],
        ),
      ),
    );
  }
}

class _NetworkError extends StatelessWidget {
  final VoidCallback onRetry;
  final VoidCallback onClose;
  const _NetworkError({super.key, required this.onRetry, required this.onClose});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Container(
      color: Colors.black.withValues(alpha: 0.88),
      padding: const EdgeInsets.all(AppSizes.pad),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.surface2),
            child: const Icon(Iconsax.wifi_square_copy, size: 44, color: AppColors.warm),
          ),
          const SizedBox(height: 18),
          Text(s.stScanNetwork, textAlign: TextAlign.center, style: AppTheme.display(30)),
          const SizedBox(height: 10),
          Text(s.stScanNetworkSub, textAlign: TextAlign.center, style: AppTheme.caption.copyWith(fontSize: 15)),
          const SizedBox(height: 24),
          PrimaryButton(label: s.retry, icon: Iconsax.refresh_copy, onTap: onRetry),
          const SizedBox(height: 10),
          SecondaryButton(label: s.stScanAgain, onTap: onClose),
        ],
      ),
    );
  }
}

/// Рамка видоискателя: лаймовые уголки, затемнение вокруг.
class _Viewfinder extends StatelessWidget {
  const _Viewfinder();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, c) {
          final side = (c.maxWidth * 0.68).clamp(200.0, 320.0);
          return CustomPaint(
            size: Size(c.maxWidth, c.maxHeight),
            painter: _FramePainter(side: side, color: AppColors.lime),
          );
        },
      ),
    );
  }
}

class _FramePainter extends CustomPainter {
  final double side;
  final Color color;
  _FramePainter({required this.side, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCenter(center: Offset(size.width / 2, size.height * 0.44), width: side, height: side);
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(28));
    final dim = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(rr);
    canvas.drawPath(dim, Paint()..color = Colors.black.withValues(alpha: 0.55));
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    const l = 38.0;
    const r = 28.0;
    void corner(Offset o, double dx, double dy) {
      final path = Path()
        ..moveTo(o.dx, o.dy + dy * l)
        ..lineTo(o.dx, o.dy + dy * r)
        ..arcToPoint(Offset(o.dx + dx * r, o.dy), radius: const Radius.circular(r), clockwise: dx * dy > 0)
        ..lineTo(o.dx + dx * l, o.dy);
      canvas.drawPath(path, p);
    }

    corner(rect.topLeft, 1, 1);
    corner(rect.topRight, -1, 1);
    corner(rect.bottomLeft, 1, -1);
    corner(rect.bottomRight, -1, -1);
  }

  @override
  bool shouldRepaint(covariant _FramePainter old) => old.side != side || old.color != color;
}

class _CameraPlaceholder extends StatelessWidget {
  const _CameraPlaceholder();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A1A1A), Colors.black]),
    ),
  );
}

class _CameraError extends StatelessWidget {
  final bool denied;
  const _CameraError({required this.denied});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Container(
      color: Colors.black,
      padding: const EdgeInsets.all(32),
      alignment: const Alignment(0, -0.1),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Iconsax.camera_slash_copy, size: 44, color: AppColors.text2),
          const SizedBox(height: 14),
          Text(
            denied ? s.stCameraDenied : s.stCameraUnavailable,
            textAlign: TextAlign.center,
            style: AppTheme.title(18, w: FontWeight.w500),
          ),
          if (denied) ...[const SizedBox(height: 8), Text(s.stCameraDeniedSub, textAlign: TextAlign.center, style: AppTheme.caption)],
        ],
      ),
    );
  }
}
