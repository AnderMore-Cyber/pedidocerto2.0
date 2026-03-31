import 'package:flutter/material.dart';

import '../theme/pedido_certo_theme.dart';

/// Marca d'água da logo na Visão geral (não intercepta toques).
class MacroSigmaOverviewBackground extends StatelessWidget {
  const MacroSigmaOverviewBackground({
    super.key,
    required this.child,
    this.opacity = 0.085,
    this.logoWidth = 380,
  });

  final Widget child;
  final double opacity;
  final double logoWidth;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    PedidoCertoTheme.scaffoldBackground,
                    PedidoCertoTheme.brandNavy.withValues(alpha: 0.04),
                  ],
                ),
              ),
              child: Center(
                child: Opacity(
                  opacity: opacity,
                  child: Image.asset(
                    PedidoCertoTheme.logoAsset,
                    width: logoWidth,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}
