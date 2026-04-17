import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'web_mobile_user_agent.dart';

/// Hosts locais: não existe rota `/api` do Flutter; só usar proxy em deploy (ex.: Vercel).
bool get _origemTemProxyDeLogin {
  if (!kIsWeb) return false;
  final h = Uri.base.host;
  return h != 'localhost' &&
      h != '127.0.0.1' &&
      !h.startsWith('192.168.') &&
      !h.endsWith('.local');
}

/// Tenta login pelo endpoint na mesma origem ([`/api/auth/sign-in-with-password`]),
/// aplicando a sessão com [recoverSession]. Retorna `false` se deve usar o fluxo normal.
Future<bool> tryWebMobileLoginViaSameOriginProxy({
  required String email,
  required String password,
}) async {
  if (!isWebMobileUserAgentForLoginProxy || !_origemTemProxyDeLogin) {
    return false;
  }

  final uri = Uri.parse('${Uri.base.origin}/api/auth/sign-in-with-password');
  late http.Response resp;
  try {
    resp = await http
        .post(
          uri,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({'email': email, 'password': password}),
        )
        .timeout(const Duration(seconds: 28));
  } on Exception {
    return false;
  }

  if (resp.statusCode == 404) {
    return false;
  }

  Map<String, dynamic> map;
  try {
    map = jsonDecode(resp.body) as Map<String, dynamic>;
  } on FormatException {
    return false;
  }

  if (resp.statusCode >= 500) {
    return false;
  }

  if (map['access_token'] == null) {
    final msg = (map['msg'] ??
            map['error_description'] ??
            map['message'] ??
            map['error'] ??
            'Falha no login')
        .toString();
    throw AuthException(msg);
  }

  await Supabase.instance.client.auth.recoverSession(jsonEncode(map));
  return true;
}
