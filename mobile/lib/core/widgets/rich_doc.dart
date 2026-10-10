import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Тексты зала из админки (о зале, правила, оферта, политика) в простой разметке:
/// `# заголовок`, `- пункт`, `**жирный**`, пустая строка — новый абзац. Ровно то, что показывает
/// предпросмотр в админке — без сторонних markdown-пакетов.
class RichDoc extends StatelessWidget {
  final String text;
  final double fontSize;
  const RichDoc(this.text, {super.key, this.fontSize = 15});

  static List<InlineSpan> _inline(String s, TextStyle base) {
    final spans = <InlineSpan>[];
    final re = RegExp(r'\*\*(.+?)\*\*');
    var pos = 0;
    for (final m in re.allMatches(s)) {
      if (m.start > pos) spans.add(TextSpan(text: s.substring(pos, m.start)));
      spans.add(TextSpan(text: m.group(1), style: base.copyWith(fontWeight: FontWeight.w600, color: AppColors.text)));
      pos = m.end;
    }
    if (pos < s.length) spans.add(TextSpan(text: s.substring(pos)));
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final body = AppTheme.title(fontSize, color: AppColors.text2, w: FontWeight.w400).copyWith(height: 1.45);
    final children = <Widget>[];
    for (final raw in text.replaceAll('\r\n', '\n').split('\n')) {
      final line = raw.trim();
      if (line.isEmpty) {
        if (children.isNotEmpty) children.add(const SizedBox(height: 8));
        continue;
      }
      if (line.startsWith('#')) {
        children.add(Padding(
          padding: EdgeInsets.only(top: children.isEmpty ? 0 : 10, bottom: 6),
          child: Text(line.replaceFirst(RegExp(r'^#+\s*'), ''), style: AppTheme.title(fontSize + 3, w: FontWeight.w500)),
        ));
      } else if (line.startsWith('- ') || line.startsWith('• ')) {
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: EdgeInsets.only(top: fontSize * 0.55, right: 10),
              child: Container(width: 5, height: 5, decoration: BoxDecoration(color: AppColors.lime, shape: BoxShape.circle)),
            ),
            Expanded(child: Text.rich(TextSpan(children: _inline(line.substring(2), body)), style: body)),
          ]),
        ));
      } else {
        children.add(Padding(padding: const EdgeInsets.only(bottom: 2), child: Text.rich(TextSpan(children: _inline(line, body)), style: body)));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }
}
