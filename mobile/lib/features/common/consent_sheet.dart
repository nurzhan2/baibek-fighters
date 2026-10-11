import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../controllers/session_controller.dart';
import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/pressable.dart';
import '../../l10n/app_localizations.dart';
import 'consent_checkbox.dart';

/// Оборачивает основной экран: если сервер сообщил `consent_ok=false` (версия документов выросла),
/// один раз за запуск показывает шит «Обновились документы» с обязательным подтверждением.
class ConsentGate extends StatefulWidget {
  final Widget child;
  const ConsentGate({super.key, required this.child});

  @override
  State<ConsentGate> createState() => _ConsentGateState();
}

class _ConsentGateState extends State<ConsentGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShow());
  }

  void _maybeShow() {
    if (!mounted) return;
    final session = context.read<SessionController>();
    if (!session.needsConsent || session.consentPrompted) return;
    session.consentPrompted = true;
    showAppSheet<void>(context, dismissible: false, builder: (_) => const ConsentUpdateSheet());
  }

  @override
  Widget build(BuildContext context) {
    // пользователь мог загрузиться уже после первого кадра (/me по сети)
    final need = context.select<SessionController, bool>((c) => c.needsConsent && !c.consentPrompted);
    if (need) WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShow());
    return widget.child;
  }
}

/// Шит «Обновились документы»: галочка + «Принять» → POST /me/consent. Закрыть без согласия нельзя, но можно выйти.
class ConsentUpdateSheet extends StatefulWidget {
  const ConsentUpdateSheet({super.key});

  @override
  State<ConsentUpdateSheet> createState() => _ConsentUpdateSheetState();
}

class _ConsentUpdateSheetState extends State<ConsentUpdateSheet> {
  bool _ok = false;
  bool _busy = false;

  Future<void> _accept() async {
    setState(() => _busy = true);
    try {
      await context.read<SessionController>().acceptConsent();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        showError(context, e);
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _logout() async {
    final session = context.read<SessionController>();
    Navigator.pop(context);
    await session.logout();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return PopScope(
      canPop: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSizes.pad, 24, AppSizes.pad, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(s.consentUpdTitle, style: AppTheme.title(22, w: FontWeight.w500)),
          const SizedBox(height: 10),
          Text(s.consentUpdBody, style: AppTheme.title(14, color: AppColors.text2, w: FontWeight.w400).copyWith(height: 1.45)),
          const SizedBox(height: 14),
          ConsentCheckbox(
            value: _ok,
            onChanged: (v) => setState(() => _ok = v),
            lang: lang,
            spans: [
              ConsentSpan(s.consentPre),
              ConsentSpan(s.consentTerms, 'terms'),
              ConsentSpan(s.consentAnd),
              ConsentSpan(s.consentPrivacy, 'privacy'),
              ConsentSpan(s.consentUpdPost),
            ],
          ),
          const SizedBox(height: 14),
          PrimaryButton(label: s.consentAccept, loading: _busy, onTap: _ok ? _accept : null),
          const SizedBox(height: 6),
          TextButton(onPressed: _busy ? null : _logout, child: Text(s.logout, style: AppTheme.title(14, color: AppColors.danger))),
        ]),
      ),
    );
  }
}
