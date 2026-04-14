import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Fotos de perfil no Storage (JPEG comprimido no cliente, path gravado em `usuarios.foto_perfil`).
class PerfilFotoStorageService {
  final _supabase = Supabase.instance.client;
  static const String bucketName = 'fotos-perfil';
  static const String objectName = 'foto.jpg';

  static String pathForUsuario(String usuarioId) => '$usuarioId/$objectName';

  Future<String> uploadJpeg(Uint8List bytes, String usuarioId) async {
    final path = pathForUsuario(usuarioId);
    await _supabase.storage.from(bucketName).uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(
            upsert: true,
            contentType: 'image/jpeg',
          ),
        );
    return path;
  }

  Future<void> deleteByPath(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      await _supabase.storage.from(bucketName).remove([path]);
    } catch (_) {}
  }

  String getPublicUrl(String? path) {
    if (path == null || path.isEmpty) return '';
    return _supabase.storage.from(bucketName).getPublicUrl(path);
  }
}
