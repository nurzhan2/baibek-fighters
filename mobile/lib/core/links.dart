import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'config.dart';
import 'errors.dart';
import '../l10n/app_localizations.dart';

/// Внешние ссылки из админки: карта 2GIS, звонок, WhatsApp/Instagram/Telegram, кнопки новостей.
/// Открываем во внешнем приложении; не открылось — тост, а не тишина.
Future<void> openExternal(BuildContext context, String url) async {
  final uri = Uri.tryParse(url.trim());
  var ok = false;
  if (uri != null && uri.hasScheme) {
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      ok = false;
    }
  }
  if (!ok && context.mounted) showSnack(context, S.of(context).errorGeneric, error: true);
}

String _digits(String s) => s.replaceAll(RegExp(r'[^\d+]'), '');

String telUrl(String phone) => 'tel:${_digits(phone)}';

/// wa.me принимает номер без «+» и пробелов: +7 700 … → 7700…
String whatsappUrl(String phone) => 'https://wa.me/${_digits(phone).replaceAll('+', '')}';

/// «@handle», «handle» или готовая ссылка — всё приводим к https-ссылке.
String instagramUrl(String v) => v.startsWith('http') ? v : 'https://instagram.com/${v.replaceAll('@', '').trim()}';
String telegramUrl(String v) => v.startsWith('http') ? v : 'https://t.me/${v.replaceAll('@', '').trim()}';

/// Ссылка на карту: из админки, иначе — точка по координатам в 2GIS.
String? mapUrl(String url, String lat, String lng) {
  if (url.isNotEmpty) return url;
  if (lat.isNotEmpty && lng.isNotEmpty) return 'https://2gis.kz/geo/$lng,$lat';
  return null;
}

/// Публичные юридические страницы сервера: privacy, terms, offer, consent, parent-consent. Для казахского — `?lang=kk`.
String legalUrl(String page, String lang) =>
    '${kApiUrl.replaceAll(RegExp(r'/+$'), '')}/legal/$page${lang == 'kk' ? '?lang=kk' : ''}';
