import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/pressable.dart';
import '../../data/repositories.dart';
import '../../l10n/app_localizations.dart';
import '../../models/client_features.dart';
import '../common/state_views.dart';

/// Промокод при оформлении (s18): свёрнут в ссылку «Есть промокод?», раскрывается в поле + «Применить».
/// Код проверяет сервер (POST /promo/check) — итоговую сумму показываем ту, что он вернул.
class PromoField extends StatefulWidget {
  final int planId;
  final PromoQuote? quote;
  final ValueChanged<PromoQuote?> onChanged;
  const PromoField({super.key, required this.planId, required this.quote, required this.onChanged});

  @override
  State<PromoField> createState() => _PromoFieldState();
}

class _PromoFieldState extends State<PromoField> {
  final _code = TextEditingController();
  bool _open = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    final code = _code.text.trim();
    if (code.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final q = await context.read<GymRepository>().promoCheck(widget.planId, code);
      if (!mounted) return;
      widget.onChanged(q);
      setState(() => _busy = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = errorText(S.of(context), e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final q = widget.quote;
    if (q != null) {
      // применён: зелёная строка с кодом и «убрать»
      return Container(
        padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
        decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(AppSizes.rCard), border: Border.all(color: AppColors.lime, width: 1.5)),
        child: Row(children: [
          Icon(Iconsax.discount_shape_copy, color: AppColors.lime, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.s18PromoApplied(q.code), style: AppTheme.title(16, w: FontWeight.w500)),
              if (!q.promoApplied) Text(s.s18PromoReferralBetter, style: AppTheme.caption.copyWith(fontSize: 13)),
            ]),
          ),
          IconTapTarget(icon: Iconsax.close_circle_copy, label: s.s18PromoRemove, color: Colors.transparent, iconColor: AppColors.text2, onTap: () {
            _code.clear();
            widget.onChanged(null);
          }),
        ]),
      );
    }
    if (!_open) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextTapTarget(
          onTap: () => setState(() => _open = true),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Iconsax.discount_shape_copy, size: 18, color: AppColors.lime),
            const SizedBox(width: 8),
            Flexible(child: Text(s.s18PromoHave, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(15, color: AppColors.lime))),
          ]),
        ),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(
          child: TextField(
            controller: _code,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9_\- ]')), LengthLimitingTextInputFormatter(32)],
            onSubmitted: (_) => _apply(),
            style: const TextStyle(fontSize: 16, letterSpacing: 1),
            decoration: InputDecoration(hintText: s.s18PromoHint, prefixIcon: const Icon(Iconsax.discount_shape_copy, size: 20, color: AppColors.hint)),
          ),
        ),
        const SizedBox(width: 10),
        ConstrainedBox(constraints: const BoxConstraints(minWidth: 110, maxWidth: 150), child: IntrinsicWidth(child: PrimaryButton(label: s.s18PromoApply, loading: _busy, onTap: _apply))),
      ]),
      if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: AppTheme.title(14, color: AppColors.hot))),
    ]);
  }
}
