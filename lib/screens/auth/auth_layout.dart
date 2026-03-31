import 'dart:ui';
import 'package:flutter/material.dart';

import '../../theme/pedido_certo_theme.dart';

/// Ícone quadrado da marca (navy + Σ ciano + H verde), alinhado ao mockup do login — não usar o PNG completo no header.
class MacroSigmaSquareMark extends StatelessWidget {
  const MacroSigmaSquareMark({super.key, this.size = 56});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: ColoredBox(
        color: PedidoCertoTheme.brandNavy,
        child: SizedBox(
          width: size,
          height: size,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Σ',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      color: PedidoCertoTheme.brandCyan,
                      height: 1,
                    ),
                  ),
                  Transform.translate(
                    offset: const Offset(-5, 0),
                    child: const Text(
                      'H',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: PedidoCertoTheme.brandGreen,
                        height: 1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fundo navy com malha em losangos (pontos ciano) e card branco central (estilo da tela de login).
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.child,
    this.cardWidth = 420,
    this.cardMaxWidth = 420,
  });

  final Widget child;
  final double cardWidth;
  final double cardMaxWidth;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          _buildBackground(context),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: cardMaxWidth),
                child: _buildCard(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackground(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            PedidoCertoTheme.brandNavy,
            Color(0xFF000000),
          ],
        ),
      ),
      child: CustomPaint(
        painter: _DiamondGridPatternPainter(),
        size: Size.infinite,
      ),
    );
  }

  Widget _buildCard(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 0, sigmaY: 0),
        child: Container(
          width: cardWidth,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Cabeçalho do card: logo à esquerda e padrão geométrico à direita.
class AuthCardHeader extends StatelessWidget {
  const AuthCardHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 80,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
      ),
      child: Row(
        children: [
          const MacroSigmaSquareMark(size: 56),
          const SizedBox(width: 16),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text.rich(
                TextSpan(
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                  ),
                  children: [
                    TextSpan(
                      text: 'Macro ',
                      style: TextStyle(color: Colors.grey.shade900),
                    ),
                    const TextSpan(
                      text: 'Sigma-H',
                      style: TextStyle(color: PedidoCertoTheme.brandGreen),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Malha tipo “blueprint”: pontos nos vértices e linhas diagonais formando losangos (referência do login).
class _DiamondGridPatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const spacing = 36.0;
    const cyan = PedidoCertoTheme.brandCyan;
    final linePaint = Paint()
      ..color = cyan.withValues(alpha: 0.14)
      ..strokeWidth = 0.9
      ..style = PaintingStyle.stroke;
    final dotPaint = Paint()
      ..color = cyan.withValues(alpha: 0.38)
      ..style = PaintingStyle.fill;

    for (var x = 0.0; x <= size.width + spacing; x += spacing) {
      for (var y = 0.0; y <= size.height + spacing; y += spacing) {
        final p = Offset(x, y);
        canvas.drawCircle(p, 1.6, dotPaint);
        canvas.drawLine(p, Offset(x + spacing, y + spacing), linePaint);
        canvas.drawLine(p, Offset(x + spacing, y - spacing), linePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
