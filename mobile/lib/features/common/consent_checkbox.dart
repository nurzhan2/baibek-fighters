import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../core/links.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';

/// Кусок фразы согласия: обычный текст или ссылка на юридическую страницу сервера (`page` — имя страницы после /legal/).
class ConsentSpan {
  final String text;
  final String? page;
  const ConsentSpan(this.text, [this.page]);
}

/// Чекбокс согласия: лаймовая галка слева, фраза со ссылками справа. Ссылки открываются во внешнем браузере.
/// Нажатие на сам текст (вне ссылок) тоже переключает галочку — зона нажатия большая.
class ConsentCheckbox extends StatefulWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final List<ConsentSpan> spans;
  final String lang;
  const ConsentCheckbox({super.key, required this.value, required this.onChanged, required this.spans, required this.lang});

  @override
  State<ConsentCheckbox> createState() => _ConsentCheckboxState();
}

class _ConsentCheckboxState extends State<ConsentCheckbox> {
  final _recognizers = <TapGestureRecognizer>[];

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final base = AppTheme.title(13, color: AppColors.text2, w: FontWeight.w400).copyWith(height: 1.4);
    final spans = <InlineSpan>[];
    for (final sp in widget.spans) {
      final page = sp.page;
      if (page == null) {
        spans.add(TextSpan(text: sp.text));
        continue;
      }
      final r = TapGestureRecognizer()..onTap = () => openExternal(context, legalUrl(page, widget.lang));
      _recognizers.add(r);
      spans.add(TextSpan(
        text: sp.text,
        style: base.copyWith(color: AppColors.lime, decoration: TextDecoration.underline, decorationColor: AppColors.lime),
        recognizer: r,
      ));
    }
    final checked = widget.value;
    return Semantics(
      checked: checked,
      container: true,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkResponse(
          onTap: () => widget.onChanged(!checked),
          radius: 28,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: checked ? AppColors.lime : AppColors.surface2,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: checked ? AppColors.lime : AppColors.text3, width: 1.5),
                ),
                child: checked ? Icon(Icons.check_rounded, size: 18, color: AppColors.onLime) : null,
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => widget.onChanged(!checked),
            child: Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: Text.rich(TextSpan(style: base, children: spans)),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Фраза согласия при входе: «Я принимаю [Соглашение] и [Политику] и даю [согласие на обработку персональных данных]».
List<ConsentSpan> loginConsentSpans(S s) => [
      ConsentSpan(s.consentPre),
      ConsentSpan(s.consentTerms, 'terms'),
      ConsentSpan(s.consentAnd),
      ConsentSpan(s.consentPrivacy, 'privacy'),
      ConsentSpan(s.consentMid),
      ConsentSpan(s.consentData, 'consent'),
      ConsentSpan(s.consentPost),
    ];
