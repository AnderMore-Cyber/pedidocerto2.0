import 'package:flutter/material.dart';

/// Exibe o protocolo SES-PRO; com prefixo `#` no banco, mostra `#` e o texto em laranja.
class LiminarProcessoSigadocLabel extends StatelessWidget {
  const LiminarProcessoSigadocLabel(
    this.processoSigadoc, {
    super.key,
    this.style,
    this.fontWeight,
    this.maxLines,
    this.overflow,
  });

  final String processoSigadoc;
  final TextStyle? style;
  final FontWeight? fontWeight;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    final t = processoSigadoc.trim();
    if (t.isEmpty) {
      return Text('—', style: style, maxLines: maxLines, overflow: overflow);
    }
    final base = style ??
        TextStyle(
          fontWeight: fontWeight ?? FontWeight.w700,
          color: Theme.of(context).colorScheme.onSurface,
        );
    if (t.startsWith('#')) {
      final rest = t.substring(1).trim();
      return Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '#',
              style: base.copyWith(
                color: Colors.deepOrange.shade800,
                fontWeight: FontWeight.w900,
              ),
            ),
            TextSpan(
              text: rest,
              style: base.copyWith(
                color: Colors.deepOrange.shade800,
                fontWeight: base.fontWeight ?? FontWeight.w700,
              ),
            ),
          ],
        ),
        maxLines: maxLines,
        overflow: overflow,
      );
    }
    return Text(
      t,
      style: base,
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}
