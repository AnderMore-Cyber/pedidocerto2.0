import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Redimensiona (lado máximo [maxSide]) e exporta JPEG para uso como foto de perfil.
Uint8List comprimirFotoPerfil(
  Uint8List bytes, {
  int maxSide = 512,
  int quality = 82,
}) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const FormatException(
        'Não foi possível ler a imagem. Use JPG ou PNG.');
  }
  img.Image work = decoded;
  final w = work.width;
  final h = work.height;
  if (w > maxSide || h > maxSide) {
    if (w >= h) {
      work = img.copyResize(
        work,
        width: maxSide,
        interpolation: img.Interpolation.linear,
      );
    } else {
      work = img.copyResize(
        work,
        height: maxSide,
        interpolation: img.Interpolation.linear,
      );
    }
  }
  return Uint8List.fromList(img.encodeJpg(work, quality: quality));
}
