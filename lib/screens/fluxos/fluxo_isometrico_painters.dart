import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'fluxo_aresta_geometria.dart';
import 'fluxo_models.dart';

/// Grade isométrica leve (30°) para efeito semelhante a FossFLOW / isoflow.
class GradeIsometricaPainter extends CustomPainter {
  GradeIsometricaPainter({this.corLinha = const Color(0xFFCFD8DC), this.espacamento = 32});

  final Color corLinha;
  final double espacamento;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = corLinha
      ..strokeWidth = 0.6
      ..isAntiAlias = true;

    const double t = 0.577;
    final w = size.width;
    final h = size.height;
    for (var i = -h.toInt() * 2; i < w * 2; i += espacamento.toInt()) {
      final o = i.toDouble();
      canvas.drawLine(Offset(o, 0), Offset(o + t * h, h), p);
    }
    for (var j = 0.0; j < w * 2 + h; j += espacamento) {
      canvas.drawLine(Offset(j, 0), Offset(j - t * h, h), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

void _desenhaSetaNoFim(
  Canvas canvas, {
  required Path traco,
  required Color cor,
}) {
  for (final m in traco.computeMetrics()) {
    if (m.length < 1) return;
    final t = m.getTangentForOffset(math.max(0, m.length - 0.5));
    if (t == null) return;
    var n = t.vector;
    if (n.distance < 0.01) return;
    n = n / n.distance;
    const tamanhoSeta = 12.0;
    const lSeta = 5.0;
    final p = t.position;
    final pPerp = ui.Offset(-n.dy, n.dx) * lSeta;
    final base = p - n * tamanhoSeta;
    final path = Path()
      ..moveTo(p.dx, p.dy)
      ..lineTo(base.dx + pPerp.dx, base.dy + pPerp.dy)
      ..lineTo(base.dx - pPerp.dx, base.dy - pPerp.dy)
      ..close();
    canvas.drawPath(path, Paint()..color = cor);
    return;
  }
}

/// Tracinhos móveis ao longo do tracé (direção do fluxo).
void _desenhaRastroMov(
  Canvas canvas, {
  required Path traco,
  required Color cor,
  required double fase, // 0..1
}) {
  const wDash = 6.0;
  const wSp = 5.0;
  const cicl = wDash + wSp;
  final o = fase * cicl;
  for (final m in traco.computeMetrics()) {
    final len = m.length;
    if (len < 0.1) return;
    for (var n = -1; n * cicl < len + 2 * cicl; n++) {
      final a0 = n * cicl + o;
      final a1 = a0 + wDash;
      if (a1 < 0) continue;
      if (a0 > len) break;
      final t0 = a0 < 0 ? 0.0 : a0;
      final t1 = a1 > len ? len : a1;
      if (t1 - t0 < 0.15) continue;
      canvas.drawPath(
        m.extractPath(t0, t1),
        Paint()
          ..color = cor.withValues(alpha: 0.4)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..strokeCap = StrokeCap.round
          ..isAntiAlias = true,
      );
    }
  }
}

/// Arestas: ancoras no contorno do nó, traço em segmento reto, animação de fluxo.
class ArestasFluxoPainter extends CustomPainter {
  ArestasFluxoPainter({
    required this.nodos,
    required this.arestas,
    this.flowAnimation,
  }) : super(repaint: flowAnimation);

  final List<FluxoNodo> nodos;
  final List<FluxoAresta> arestas;
  final Listenable? flowAnimation;

  double get _fase {
    final a = flowAnimation;
    if (a is Animation<double>) return a.value;
    if (a is AnimationController) return a.value;
    return 0;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final layouts = calcularLayoutArestas(arestas, nodos);
    var k = 0;
    for (final lay in layouts) {
      k++;
      final ar = lay.aresta;
      final path = lay.path;
      final borda = Paint()
        ..color = ar.cor
        ..strokeWidth = 3.2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = ar.tracoCurvado ? StrokeJoin.round : StrokeJoin.miter
        ..strokeMiterLimit = 8
        ..isAntiAlias = true;
      canvas.drawPath(path, borda);
      final pulso = 0.35 + 0.22 * math.sin(2 * math.pi * _fase + k * 0.4);
      canvas.drawPath(
        path,
        Paint()
          ..color = ar.cor.withValues(alpha: pulso * 0.5)
          ..strokeWidth = 1.2
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = ar.tracoCurvado ? StrokeJoin.round : StrokeJoin.miter
          ..strokeMiterLimit = 8
          ..isAntiAlias = true
          ..maskFilter = const ui.MaskFilter.blur(BlurStyle.normal, 0.5),
      );
      _desenhaRastroMov(
        canvas,
        traco: path,
        cor: ar.cor,
        fase: _fase,
      );
      _desenhaSetaNoFim(canvas, traco: path, cor: ar.cor);
    }
  }

  @override
  bool shouldRepaint(covariant ArestasFluxoPainter oldDelegate) {
    return true;
  }
}
