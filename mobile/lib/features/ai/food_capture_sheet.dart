import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../controllers/ai_controller.dart';
import '../../core/config.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../data/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/sport.dart';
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
      if (e is ApiException && e.code == 'ai_subscription_required') {
        // пробные кончились: закрываем шит и ведём на пейволл
        final router = GoRouter.of(context);
        Navigator.pop(context);
        router.push('/ai/paywall');
      } else {
        showError(context, e);
      }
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
      // скролл: длинный список блюд не должен вылезать за шит
      child: SingleChildScrollView(
        child: AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: switch (_step) {
            _Step.pick => _pickView(s),
            _Step.analyzing => _analyzingView(s),
            _Step.result => _resultView(s),
          },
        ),
      ),
    );
  }

  Widget _pickView(S s) {
    final disclaimer = context.read<AiController>().status.disclaimer;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(s.aiCapTitle, style: AppTheme.title(22, w: FontWeight.w500)),
      const SizedBox(height: 6),
      Text(s.aiCapSub, style: AppTheme.caption.copyWith(fontSize: 14, height: 1.35)),
      const SizedBox(height: 18),
      Row(children: [
        Expanded(child: _SourceTile(icon: Iconsax.camera_copy, label: s.aiCamera, onTap: () => _pick(ImageSource.camera))),
        const SizedBox(width: 12),
        Expanded(child: _SourceTile(icon: Iconsax.gallery_copy, label: s.aiGallery, onTap: () => _pick(ImageSource.gallery))),
      ]),
      if (kDemoMode) ...[
        const SizedBox(height: 12),
        SecondaryButton(label: s.aiDemoSample, icon: Iconsax.magicpen_copy, height: 50, onTap: () => _pick(null)),
      ],
      const SizedBox(height: 14),
      AiDisclaimer(text: disclaimer.isEmpty ? s.aiDisclaimerDefault : disclaimer),
    ]);
  }

  Widget _analyzingView(S s) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 34),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (_photo != null)
          ClipRRect(borderRadius: BorderRadius.circular(AppSizes.rCard), child: Image.memory(_photo!, height: 160, width: double.infinity, fit: BoxFit.cover))
        else
          Container(
            height: 120,
            width: double.infinity,
            decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(AppSizes.rCard)),
            child: const Icon(Iconsax.camera_copy, size: 44, color: AppColors.text3),
          ),
        const SizedBox(height: 22),
        SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.lime)),
        const SizedBox(height: 14),
        Text(s.aiAnalyzing, style: AppTheme.title(16, w: FontWeight.w500)),
      ]),
    );
  }

  Widget _resultView(S s) {
    if (_items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const IconBadge(Iconsax.search_status_1_copy, size: 72),
          const SizedBox(height: 14),
          Text(s.aiNothingFound, textAlign: TextAlign.center, style: AppTheme.caption.copyWith(fontSize: 14, height: 1.4)),
          const SizedBox(height: 18),
          PrimaryButton(label: s.retry, onTap: () => setState(() => _step = _Step.pick)),
          const SizedBox(height: 10),
          SecondaryButton(label: s.aiAddManual, onTap: () => Navigator.pop(context, 'manual')),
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
      Text(s.aiResultTitle, style: AppTheme.title(22, w: FontWeight.w500)),
      const SizedBox(height: 6),
      Text(_comment.isNotEmpty ? '$_comment ${s.aiCheckHint}' : s.aiCheckHint, style: AppTheme.caption.copyWith(height: 1.35)),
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
      const SizedBox(height: 16),
      Row(children: [
        Text(s.aiTotal, style: AppTheme.caption.copyWith(fontSize: 14)),
        const Spacer(),
        Text('${formatNum(total.kcal)} ${s.aiKcalUnit}', style: AppTheme.display(26)),
      ]),
      const SizedBox(height: 4),
      Text('${s.aiProteinShort} ${total.protein.round()} · ${s.aiFatShort} ${total.fat.round()} · ${s.aiCarbsShort} ${total.carbs.round()}', style: AppTheme.caption),
      const SizedBox(height: 16),
      PrimaryButton(label: s.aiSaveDiary, icon: Iconsax.tick_circle_copy, loading: _saving, onTap: _items.isEmpty ? null : _save),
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
      child: Column(children: [
        IconBadge(icon, size: 56, bg: AppColors.surface3),
        const SizedBox(height: 10),
        Text(label, style: AppTheme.title(16)),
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
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: AppField(label: s.aiFoodName, controller: _name, capitalization: TextCapitalization.sentences, onChanged: (v) => widget.onChanged(it.copyWith(name: v))),
          ),
          const SizedBox(width: 8),
          RoundButton(icon: Iconsax.close_circle_copy, size: 44, color: AppColors.surface3, tooltip: s.s14RemoveFood, onTap: widget.onRemove),
        ]),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          SizedBox(
            width: 110,
            child: AppField(
              label: s.aiGrams,
              controller: _grams,
              keyboard: TextInputType.number,
              formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
              onChanged: (v) {
                final g = int.tryParse(v);
                if (g != null && g > 0) widget.onChanged(it.withGrams(g));
              },
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${formatNum(it.kcal)} ${s.aiKcalUnit}', style: AppTheme.display(24)),
              const SizedBox(height: 2),
              Text('${s.aiProteinShort} ${it.protein.round()} · ${s.aiFatShort} ${it.fat.round()} · ${s.aiCarbsShort} ${it.carbs.round()}', style: AppTheme.caption.copyWith(fontSize: 12.5)),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Icon(low ? Iconsax.info_circle_copy : Iconsax.verify_copy, size: 14, color: low ? AppColors.warm : AppColors.success),
          const SizedBox(width: 6),
          Text(low ? s.aiLowConfidence : s.aiConfidence((it.confidence * 100).round().toString()), style: AppTheme.caption.copyWith(fontSize: 12, color: low ? AppColors.warm : AppColors.text2)),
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
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.edit == null ? s.aiManualTitle : s.aiEditEntry, style: AppTheme.title(22, w: FontWeight.w500)),
        const SizedBox(height: 16),
        AppField(label: s.aiFoodName, controller: _name, capitalization: TextCapitalization.sentences, onChanged: (_) => setState(() {})),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: AppField(
              label: s.aiFoodKcal,
              controller: _kcal,
              keyboard: TextInputType.number,
              formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: AppField(label: s.aiGrams, controller: _grams, keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)]),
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
