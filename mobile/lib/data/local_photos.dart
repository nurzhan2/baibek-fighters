import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

/// Фото «до/после» (ТЗ 4.7): хранятся только на устройстве, на сервер не уходят.
class ProgressPhoto {
  final String id;
  final String date;
  final String kind; // before|after
  final Uint8List bytes;
  const ProgressPhoto({required this.id, required this.date, required this.kind, required this.bytes});
}

class LocalPhotoStore {
  static const _max = 16;

  String _key(int profileId) => 'progress_photos_$profileId';

  Future<List<ProgressPhoto>> load(int profileId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(profileId));
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) => ProgressPhoto(id: e['id'] as String, date: e['date'] as String, kind: e['kind'] as String, bytes: base64Decode(e['b64'] as String)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _save(int profileId, List<ProgressPhoto> photos) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key(profileId),
      jsonEncode([for (final p in photos) {'id': p.id, 'date': p.date, 'kind': p.kind, 'b64': base64Encode(p.bytes)}]),
    );
  }

  Future<List<ProgressPhoto>> add(int profileId, ProgressPhoto photo) async {
    final list = await load(profileId);
    list.add(photo);
    while (list.length > _max) {
      list.removeAt(0);
    }
    await _save(profileId, list);
    return list;
  }

  Future<List<ProgressPhoto>> remove(int profileId, String id) async {
    final list = (await load(profileId))..removeWhere((p) => p.id == id);
    await _save(profileId, list);
    return list;
  }
}
