import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/config.dart';
import '../../core/errors.dart';
import '../../data/repositories.dart';
import '../../l10n/app_localizations.dart';

/// «Скачать мои данные»: GET /me/export → временный файл → системное «Поделиться».
/// В вебе и в демо (данных на сервере нет) показываем снекбар вместо выгрузки.
Future<void> exportMyData(BuildContext context) async {
  final s = S.of(context);
  final repo = context.read<GymRepository>();
  if (kIsWeb || kDemoMode || repo.isDemo) {
    showSnack(context, s.exportDemoNA);
    return;
  }
  try {
    final json = await repo.exportMyData();
    if (json == null) {
      if (context.mounted) showSnack(context, s.exportDemoNA);
      return;
    }
    final dir = await getTemporaryDirectory();
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    final file = File('${dir.path}/baibek_my_data_$stamp.json');
    await file.writeAsString(json, flush: true);
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'application/json')], subject: s.exportData));
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}
