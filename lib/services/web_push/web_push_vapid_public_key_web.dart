import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../config/web_push_config.dart';

String? _cachedKey;

Future<String> resolveWebPushVapidPublicKey() async {
  if (_cachedKey != null && _cachedKey!.trim().isNotEmpty) return _cachedKey!;

  final fromDefine = kWebPushVapidPublicKey.trim();
  if (fromDefine.isNotEmpty) {
    _cachedKey = fromDefine;
    return fromDefine;
  }

  try {
    final uri = Uri.parse('${Uri.base.origin}/api/web-push/vapid-public');
    final resp = await http.get(uri).timeout(const Duration(seconds: 8));
    if (resp.statusCode < 200 || resp.statusCode >= 300) return '';
    final map = jsonDecode(resp.body) as Map<String, dynamic>;
    final key = (map['vapidPublicKey'] ?? '').toString().trim();
    if (key.isNotEmpty) _cachedKey = key;
    return key;
  } catch (_) {
    return '';
  }
}
