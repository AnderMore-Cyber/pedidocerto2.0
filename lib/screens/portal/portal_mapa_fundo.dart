import 'package:flutter/material.dart';

import '../../shared/brazil_figma_map_data.dart';
import '../../theme/pedido_certo_theme.dart';

/// Fundo decorativo do portal: mapa do Brasil (Figma) com Mato Grosso em destaque.
class PortalMapaFundo extends StatelessWidget {
  const PortalMapaFundo({super.key});

  /// ~80% de transparência no mapa (20% de opacidade), para o texto predominar.
  static const double opacidadeMarcaDagua = 0.2;

  @override
  Widget build(BuildContext context) {
    final ordenados = [...kBrazilFigmaStates]..sort((a, b) => b.area.compareTo(a.area));

    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFE8EEF4),
                Color(0xFFE2EBF3),
              ],
            ),
          ),
        ),
        Opacity(
          opacity: opacidadeMarcaDagua,
          child: Center(
            child: FittedBox(
              fit: BoxFit.contain,
              child: SizedBox(
                width: kBrazilFigmaLayoutVw,
                height: kBrazilFigmaLayoutVh,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (final e in ordenados) _EstadoPin(estado: e),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _EstadoPin extends StatelessWidget {
  const _EstadoPin({required this.estado});

  final BrazilFigmaStateEntry estado;

  @override
  Widget build(BuildContext context) {
    final cx = brazilFigmaLonToX(estado.lon);
    final cy = brazilFigmaLatToY(estado.lat);
    final dw = estado.srcW * kBrazilFigmaPieceScale;
    final dh = estado.srcH * kBrazilFigmaPieceScale;

    final filter = ColorFilter.mode(
      estado.isMatoGrosso
          ? PedidoCertoTheme.brandNavy.withValues(alpha: 0.95)
          : const Color(0xFF64748B).withValues(alpha: 0.5),
      BlendMode.srcIn,
    );

    return Positioned(
      left: cx - dw / 2,
      top: cy - dh / 2,
      width: dw,
      height: dh,
      child: ColorFiltered(
        colorFilter: filter,
        child: Image.asset(
          estado.assetPath,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
          errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
        ),
      ),
    );
  }
}
