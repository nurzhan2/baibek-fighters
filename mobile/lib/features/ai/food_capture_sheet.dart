
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../controllers/ai_controller.dart';
import '../../core/config.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/pressable.dart';
import '../../l10n/app_localizations.dart';
import '../../models/ai_models.dart';
import 'ai_widgets.dart';

/// Фото → распознавание → правка → сохранение в дневник (ТЗ 4.10).
/// Возвращает `'manual'`, если вместо фото выбрали ручной ввод — открыть форму должен вызывающий экран.
Future<String?> showFoodCapture(BuildContext context) {
  final c = context.read<AiController>();
  return showAppSheet<String>(context, builder: (_) => ChangeNotifierProvider.value(value: c, child: const _CaptureFlow()));
}

/// Ручное добавление записи (без ИИ и без списания лимита).
Future<void> showManualFood(BuildContext context, {FoodEntry? edit}) {
  final c = context.read<AiController>();
  return showAppSheet<void>(context, builder: (_) => ChangeNotifierProvider.value(value: c, child: _ManualForm(edit: edit)));
}

enum _Step { pick, analyzing, result }

class _CaptureFlow extends StatefulWidget {
  const _CaptureFlow();

  @override
  State<_CaptureFlow> createState() => _CaptureFlowState();
}

class _CaptureFlowState extends State<_CaptureFlow> {
  _Step _step = _Step.pick;
  Uint8List? _photo;
  List<RecognizedFood> _items = [];
  String _comment = '';
  late String _meal = mealByHour(almatyNow().hour);
  bool _saving = false;

  Future<void> _pick(ImageSource? source) async {
    final ai = context.read<AiController>();
    Uint8List bytes;
    var name = 'meal.jpg';
    try {
      if (source == null) {
        bytes = Uint8List(0); // демо: пример без файла
      } else {
        final x = await ImagePicker().pickImage(source: source, maxWidth: 1280, imageQuality: 75);
        if (x == null) return;
        bytes = await x.readAsBytes();
        name = x.name.isEmpty ? name : x.name;
      }
    } catch (e) {
      if (mounted) showError(context, e);
      return;
    }
    setState(() {
      _photo = bytes.isEmpty ? null : bytes;
      _step = _Step.analyzing;
    });
    try {
      final r = await ai.recognize(bytes, name);
      if (!mounted) return;
      setState(() {
        _items = r.items;
        _comment = r.comment;
        _step = _Step.result;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _step = _Step.pick);
      showError(context, e);
    }
  }

  Future<void> _save() async {
    final s = S.of(context);
    final c = context.read<AiController>();
    setState(() => _saving = true);
    try {
      await c.saveFood(_items, _meal);
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, s.aiSaved);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 24),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        alignment: Alignment.topCenter,
        child: switch (_step) {
          _Step.pick => _pickView(s),
          _Step.analyzing => _analyzingView(s),
          _Step.result => _resultView(s),
        },
      ),
    );
  }

  Widget _pickView(S s) {
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(s.aiCapTitle, style: AppTheme.head(22)),
      const SizedBox(height: 6),
      Text(s.aiCapSub, style: const TextStyle(color: AppColors.textSecondary, height: 1.35)),
      const SizedBox(height: 18),
      Row(children: [
        Expanded(child: _SourceTile(icon: Icons.photo_camera_rounded, label: s.aiCamera, onTap: () => _pick(ImageSource.camera))),
        const SizedBox(width: 12),
        Expanded(child: _SourceTile(icon: Icons.photo_library_rounded, label: s.aiGallery, onTap: () => _pick(ImageSource.gallery))),
      ]),
      if (kDemoMode) ...[
        const SizedBox(height: 12),
        PrimaryButton(label: s.aiDemoSample, icon: Icons.auto_awesome_rounded, outlined: true, height: 50, onTap: () => _pick(null)),
      ],
      const SizedBox(height: 14),
      AiDisclaimer(text: context.read<AiController>().status.disclaimer.isEmpty ? s.aiDisclaimerDefault : context.read<AiController>().status.disclaimer),
    ]);
  }

  Widget _analyzingView(S s) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 34),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (_photo != null)
          ClipRRect(borderRadius: BorderRadius.circular(AppSizes.radius), child: Image.memory(_photo!, height: 160, width: double.infinity, fit: BoxFit.cover))
        else
          Container(
            height: 120,
            width: double.infinity,
            decoration: BoxDecoration(color: AppColors.cardHigh, borderRadius: BorderRadius.circular(AppSizes.radius)),
            child: const Icon(Icons.restaurant_rounded, size: 48, color: AppColors.textSecondary),
          ),
        const SizedBox(height: 22),
        const SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.primary)),
        const SizedBox(height: 14),
        Text(s.aiAnalyzing, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
      ]),
    );
  }

  Widget _resultView(S s) {
    if (_items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.no_food_rounded, size: 46, color: AppColors.textSecondary),
          const SizedBox(height: 12),
          Text(s.aiNothingFound, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary, height: 1.4)),
          const SizedBox(height: 18),
          PrimaryButton(label: s.retry, onTap: () => setState(() => _step = _Step.pick)),
          const SizedBox(height: 10),
          PrimaryButton(
            label: s.aiAddManual,
            outlined: true,
            onTap: () => Navigator.pop(context, 'manual'),
          ),
        ]),
      );
    }
    final total = MacroTotals(
      kcal: _items.fold(0, (a, b) => a + b.kcal),
      protein: _items.fold(0.0, (a, b) => a + b.protein),
      fat: _items.fold(0.0, (a, b) => a + b.fat),
      carbs: _items.fold(0.0, (a, b) => a + b.carbs),
    );
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(s.aiResultTitle, style: AppTheme.head(22)),
      const SizedBox(height: 6),
      Text(_comment.isNotEmpty ? '$_comment ${s.aiCheckHint}' : s.aiCheckHint, style: const TextStyle(color: AppColors.textSecondary, height: 1.35, fontSize: 13)),
      const SizedBox(height: 14),
      for (var i = 0; i < _items.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _ItemEditor(
            key: ValueKey('item$i-${_items.length}'),
            item: _items[i],
            onChanged: (v) => setState(() => _items[i] = v),
            onRemove: () => setState(() => _items = List.of(_items)..removeAt(i)),
          ),
        ),
      const SizedBox(height: 4),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final m in kMeals) PickChip(label: mealLabel(s, m), icon: mealIcon(m), selected: _meal == m, onTap: () => setState(() => _meal = m)),
      ]),
      const SizedBox(height: 14),
      Row(children: [
        Text(s.aiTotal, style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
        const Spacer(),
        Text('${formatNum(total.kcal)} ${s.aiKcalUnit}', style: AppTheme.head(18)),
      ]),
      const SizedBox(height: 4),
      Text('${s.aiProteinShort} ${total.protein.round()} · ${s.aiFatShort} ${total.fat.round()} · ${s.aiCarbsShort} ${total.carbs.round()}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
      const SizedBox(height: 16),
      PrimaryButton(label: s.aiSaveDiary, icon: Icons.check_rounded, loading: _saving, onTap: _items.isEmpty ? null : _save),
    ]);
  }
}

class _SourceTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _SourceTile({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 22),
      color: AppColors.cardHigh,
      child: Column(children: [
        Container(width: 52, height: 52, decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.primary.withValues(alpha: 0.16)), child: Icon(icon, color: AppColors.primary)),
        const SizedBox(height: 10),
        Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

/// Одно распознанное блюдо: название, граммы (с пересчётом ккал/БЖУ), уверенность.
class _ItemEditor extends StatefulWidget {
  final RecognizedFood item;
  final ValueChanged<RecognizedFood> onChanged;
  final VoidCallback onRemove;
  const _ItemEditor({super.key, required this.item, required this.onChanged, required this.onRemove});

  @override
  State<_ItemEditor> createState() => _ItemEditorState();
}

class _ItemEditorState extends State<_ItemEditor> {
  late final TextEditingController _name = TextEditingController(text: widget.item.name);
  late final TextEditingController _grams = TextEditingController(text: widget.item.grams.toString());

  @override
  void dispose() {
    _name.dispose();
    _grams.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final it = widget.item;
    final low = it.confidence < 0.6;
    return AppCard(
      color: AppColors.cardHigh,
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: TextField(
              controller: _name,
              onChanged: (v) => widget.onChanged(it.copyWith(name: v)),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              decoration: const InputDecoration(isDense: true, border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, filled: false, contentPadding: EdgeInsets.zero),
            ),
          ),
          IconButton(onPressed: widget.onRemove, icon: const Icon(Icons.close_rounded, size: 20, color: AppColors.textSecondary)),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          SizedBox(
            width: 92,
            child: TextField(
              controller: _grams,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
              onChanged: (v) {
                final g = int.tryParse(v);
                if (g != null && g > 0) widget.onChanged(it.withGrams(g));
              },
              decoration: InputDecoration(isDense: true, labelText: s.aiGrams, suffixText: s.gramsShort, contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${formatNum(it.kcal)} ${s.aiKcalUnit}', style: AppTheme.head(17)),
              Text('${s.aiProteinShort} ${it.protein.round()} · ${s.aiFatShort} ${it.fat.round()} · ${s.aiCarbsShort} ${it.carbs.round()}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Icon(low ? Icons.help_outline_rounded : Icons.verified_rounded, size: 14, color: low ? AppColors.warning : AppColors.success),
          const SizedBox(width: 6),
          Text(low ? s.aiLowConfidence : s.aiConfidence((it.confidence * 100).round().toString()), style: TextStyle(fontSize: 12, color: low ? AppColors.warning : AppColors.textSecondary)),
        ]),
      ]),
    );
  }
}

/// Добавление / правка записи вручную.
class _ManualForm extends StatefulWidget {
  final FoodEntry? edit;
  const _ManualForm({this.edit});

  @override
  State<_ManualForm> createState() => _ManualFormState();
}

class _ManualFormState extends State<_ManualForm> {
  late final TextEditingController _name = TextEditingController(text: widget.edit?.name ?? '');
  late final TextEditingController _kcal = TextEditingController(text: widget.edit == null ? '' : widget.edit!.kcal.toString());
  late final TextEditingController _grams = TextEditingController(text: widget.edit == null || widget.edit!.grams == 0 ? '' : widget.edit!.grams.toString());
  late String _meal = widget.edit?.meal ?? mealByHour(almatyNow().hour);
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _kcal.dispose();
    _grams.dispose();
    super.dispose();
  }

  bool get _valid => _name.text.trim().isNotEmpty && int.tryParse(_kcal.text) != null;

  Future<void> _save() async {
    final c = context.read<AiController>();
    final s = S.of(context);
    setState(() => _saving = true);
    try {
      final kcal = int.parse(_kcal.text);
      final grams = int.tryParse(_grams.text) ?? 0;
      if (widget.edit == null) {
        await c.saveFood([RecognizedFood(name: _name.text.trim(), grams: grams, kcal: kcal)], _meal, source: 'manual');
      } else {
        await c.editFood(widget.edit!, meal: _meal, name: _name.text.trim(), grams: grams, kcal: kcal);
      }
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, s.aiSaved);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.edit == null ? s.aiManualTitle : s.aiEditEntry, style: AppTheme.head(22)),
        const SizedBox(height: 16),
        LabeledField(label: s.aiFoodName, controller: _name, capitalization: TextCapitalization.sentences, onChanged: (_) => setState(() {})),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: LabeledField(
              label: s.aiFoodKcal,
              controller: _kcal,
              keyboard: TextInputType.number,
              formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: LabeledField(label: s.aiGrams, controller: _grams, keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)]),
          ),
        ]),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final m in kMeals) PickChip(label: mealLabel(s, m), selected: _meal == m, onTap: () => setState(() => _meal = m)),
        ]),
        const SizedBox(height: 18),
        PrimaryButton(label: s.save, loading: _saving, onTap: _valid ? _save : null),
      ]),
    );
  }
}
