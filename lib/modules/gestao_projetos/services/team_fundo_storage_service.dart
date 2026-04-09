import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

/// Upload da imagem de fundo dos times (SES Projetos) no Storage.
/// Usa o mesmo bucket público `backgrounds` dos planos de fundo globais.
class TeamFundoStorageService {
  TeamFundoStorageService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  static const String bucketName = 'backgrounds';
  static const String _pasta = 'teams/gestao_projetos';

  String _contentType(String ext) {
    switch (ext) {
      case 'webp':
        return 'image/webp';
      case 'png':
        return 'image/png';
      case 'gif':
        return 'image/gif';
      default:
        return 'image/jpeg';
    }
  }

  /// Envia bytes e devolve a URL pública (para gravar em `imagem_fundo_url`).
  Future<String> uploadImagemFundo(Uint8List bytes, String nomeOriginal) async {
    var ext = nomeOriginal.contains('.')
        ? nomeOriginal.split('.').last.toLowerCase()
        : 'jpg';
    if (ext == 'jpeg') ext = 'jpg';
    const ok = {'jpg', 'png', 'webp', 'gif'};
    if (!ok.contains(ext)) ext = 'jpg';

    final nome = '${const Uuid().v4()}.$ext';
    final path = '$_pasta/$nome';

    await _client.storage.from(bucketName).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            contentType: _contentType(ext),
            upsert: true,
          ),
        );
    return _client.storage.from(bucketName).getPublicUrl(path);
  }
}
