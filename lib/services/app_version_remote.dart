import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

/// Lê `version.json` na raiz do deploy (mesmo diretório dos assets web).
Future<String?> fetchRemoteAppBuildId() async {
  if (!kIsWeb) return null;
  try {
    final base = Uri.base;
    final bust = DateTime.now().millisecondsSinceEpoch.toString();
    final uri = base.replace(
      queryParameters: <String, String>{
        ...base.queryParameters,
        'cb': bust,
      },
    ).resolve('version.json');
    final res = await http.get(uri).timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) return null;
    final map = jsonDecode(res.body);
    if (map is! Map<String, dynamic>) return null;
    final id = map['buildId'];
    if (id is! String) return null;
    final t = id.trim();
    return t.isEmpty ? null : t;
  } catch (_) {
    return null;
  }
}
