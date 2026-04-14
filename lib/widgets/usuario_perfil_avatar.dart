import 'package:flutter/material.dart';

/// Avatar circular: foto via URL pública ou iniciais do nome.
class UsuarioPerfilAvatar extends StatelessWidget {
  const UsuarioPerfilAvatar({
    super.key,
    required this.nome,
    this.fotoPublicUrl,
    this.radius = 18,
    this.backgroundColor,
    this.initialsColor,
  });

  final String nome;
  final String? fotoPublicUrl;
  final double radius;
  final Color? backgroundColor;
  final Color? initialsColor;

  static String iniciais(String nome) {
    final partes = nome
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .take(2)
        .toList();
    if (partes.isEmpty) return '?';
    if (partes.length == 1) {
      final s = partes[0];
      return s.isNotEmpty ? s[0].toUpperCase() : '?';
    }
    final a = partes[0].isNotEmpty ? partes[0][0] : '';
    final b = partes[1].isNotEmpty ? partes[1][0] : '';
    return ('$a$b').toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final url = fotoPublicUrl?.trim();
    final bg = backgroundColor ?? Theme.of(context).colorScheme.primaryContainer;
    final fg = initialsColor ?? Theme.of(context).colorScheme.onPrimaryContainer;

    if (url != null && url.isNotEmpty) {
      final size = radius * 2;
      return ClipOval(
        child: Image.network(
          url,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => CircleAvatar(
            radius: radius,
            backgroundColor: bg,
            child: Text(
              iniciais(nome),
              style: TextStyle(
                fontSize: radius * 0.65,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
          ),
        ),
      );
    }

    return CircleAvatar(
      radius: radius,
      backgroundColor: bg,
      child: Text(
        iniciais(nome),
        style: TextStyle(
          fontSize: radius * 0.65,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }
}
