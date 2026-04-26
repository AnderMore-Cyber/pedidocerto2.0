import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'fluxo_models.dart';

const kSeparacaoMesmaSaida = 32.0;

/// Curvatura relativa (corda) no traco de Bézier.
const kArcoArestaRel = 0.2;

String chaveParNodos(String a, String b) => a.compareTo(b) < 0 ? '$a::$b' : '$b::$a';

/// 8 pontos (meios e cantos) no retângulo, sentido horário a partir de cima: T, T-D, D, S-D, S, S-E, E, T-E.
const kAncoraTx = [0.5, 1.0, 1.0, 1.0, 0.5, 0.0, 0.0, 0.0];
const kAncoraTy = [0.0, 0.0, 0.5, 1.0, 1.0, 1.0, 0.5, 0.0];

/// Ponto de âncora [0,7] na barreira.
Offset pontoAncoraIndice(Rect r, int i) {
  final j = i.clamp(0, 7);
  return Offset(
    r.left + kAncoraTx[j] * r.width,
    r.top + kAncoraTy[j] * r.height,
  );
}

int indiceAncoraMaisProxima(Rect r, Offset p) {
  var bestD = 1e18;
  var bestI = 0;
  for (var i = 0; i < 8; i++) {
    final o = pontoAncoraIndice(r, i);
    final d = (o - p).distanceSquared;
    if (d < bestD) {
      bestD = d;
      bestI = i;
    }
  }
  return bestI;
}

int ancoragemSaidaDefeito(FluxoNodo u, FluxoNodo v) {
  return indiceAncoraMaisProxima(
    u.retanguloBarreira,
    pontoLigSaida(u, v),
  );
}

int ancoragemEntradaDefeito(FluxoNodo v, FluxoNodo u) {
  return indiceAncoraMaisProxima(
    v.retanguloBarreira,
    pontoLigEntrada(v, u),
  );
}

ui.Offset _normalPar(Offset a, Offset b) {
  final c = b - a;
  if (c.distance < 0.1) {
    return const ui.Offset(0, -1);
  }
  return ui.Offset(-c.dy, c.dx) / c.distance;
}

/// Ponto de saída no contorno da **forma** (borda do círculo/caixa, centrado), não abaixo da barra
/// de ações — assim a ligação parte alinhada ao nó, não desviada para os ícones.
Offset pontoLigSaida(FluxoNodo u, FluxoNodo v) {
  final c0 = u.centro;
  final c1 = v.centro;
  final d = c1 - c0;
  if (d.dy.abs() >= d.dx.abs()) {
    if (d.dy > 0) {
      return Offset(c0.dx, u.baseY);
    } else {
      return Offset(c0.dx, u.yTopoForma - 4);
    }
  } else {
    if (d.dx > 0) {
      return Offset(u.posicao.dx + u.larguraColunaNodo, c0.dy);
    } else {
      return Offset(u.posicao.dx, c0.dy);
    }
  }
}

Offset pontoLigEntrada(FluxoNodo v, FluxoNodo u) {
  final c0 = u.centro;
  final c1 = v.centro;
  final d = c1 - c0;
  if (d.dy.abs() >= d.dx.abs()) {
    if (d.dy > 0) {
      return Offset(c1.dx, v.yTopoForma - 4);
    } else {
      return Offset(c1.dx, v.baseY - 1);
    }
  } else {
    if (d.dx > 0) {
      return Offset(v.posicao.dx, c1.dy);
    } else {
      return Offset(v.posicao.dx + v.larguraColunaNodo, c1.dy);
    }
  }
}

Path caminhoTracoAresta(
  Offset a,
  Offset b, {
  bool tracoCurvado = true,
  double sinalLateral = 1.0,
}) {
  if (!tracoCurvado) {
    return Path()..moveTo(a.dx, a.dy)..lineTo(b.dx, b.dy);
  }
  final c = b - a;
  final len = c.distance;
  if (len < 0.1) {
    return Path()..moveTo(a.dx, a.dy)..lineTo(b.dx, b.dy);
  }
  final n = ui.Offset(-c.dy, c.dx) / len;
  final m = Offset((a.dx + b.dx) * 0.5, (a.dy + b.dy) * 0.5);
  var s = sinalLateral;
  if (s == 0) s = 1.0;
  final ctrl = m + n * (len * kArcoArestaRel * s);
  return Path()..moveTo(a.dx, a.dy)..quadraticBezierTo(ctrl.dx, ctrl.dy, b.dx, b.dy);
}

Offset pontoLabelMedioPath(Offset a, Offset b, {bool tracoCurvado = true, double sinalLateral = 1.0}) {
  if ((a - b).distance < 2) {
    return Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
  }
  final path = caminhoTracoAresta(
    a,
    b,
    tracoCurvado: tracoCurvado,
    sinalLateral: sinalLateral,
  );
  for (final m in path.computeMetrics()) {
    final t = m.getTangentForOffset(m.length * 0.5);
    if (t != null) return t.position;
  }
  return Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
}

FluxoNodo? nodoPorId(String id, List<FluxoNodo> nodos) {
  for (final e in nodos) {
    if (e.id == id) return e;
  }
  return null;
}

/// Geometria final de uma aresta (ânforas + tracé + centro do rótulo, com separações).
class ArestaLayoutCalc {
  ArestaLayoutCalc({
    required this.aresta,
    required this.saida,
    required this.entrada,
    required this.path,
    required this.centroRotulo,
  });

  final FluxoAresta aresta;
  final Offset saida;
  final Offset entrada;
  final Path path;
  final Offset centroRotulo;
}

/// Calcula tracés e posições dos rótulos Sim/Não/Neutro sem sobreposição.
List<ArestaLayoutCalc> calcularLayoutArestas(
  List<FluxoAresta> arestas,
  List<FluxoNodo> nodos,
) {
  final grPar = <String, List<FluxoAresta>>{};
  for (final ar in arestas) {
    if (ar.deId == ar.paraId) continue;
    final k0 = chaveParNodos(ar.deId, ar.paraId);
    (grPar[k0] ??= []).add(ar);
  }
  for (final lista in grPar.values) {
    if (lista.length > 1) {
      lista.sort((x, y) => x.id.compareTo(y.id));
    }
  }

  final porDe = <String, List<FluxoAresta>>{};
  for (final ar in arestas) {
    if (ar.deId == ar.paraId) continue;
    (porDe[ar.deId] ??= []).add(ar);
  }
  for (final lista in porDe.values) {
    if (lista.length > 1) {
      lista.sort((a, b) {
        final c = a.logica.index.compareTo(b.logica.index);
        if (c != 0) return c;
        final d = a.paraId.compareTo(b.paraId);
        if (d != 0) return d;
        return a.id.compareTo(b.id);
      });
    }
  }

  final out = <ArestaLayoutCalc>[];
  for (final ar in arestas) {
    final u = nodoPorId(ar.deId, nodos);
    final v = nodoPorId(ar.paraId, nodos);
    if (u == null || v == null) continue;
    final iS = ar.ancoragemSaida ?? ancoragemSaidaDefeito(u, v);
    final iE = ar.ancoragemEntrada ?? ancoragemEntradaDefeito(v, u);
    final a0 = pontoAncoraIndice(u.retanguloBarreira, iS);
    final b0 = pontoAncoraIndice(v.retanguloBarreira, iE);
    Offset a = a0;
    Offset b = b0;
    var sinalLateral = 1.0;
    if (u.id != v.id) {
      final g = grPar[chaveParNodos(u.id, v.id)] ?? const <FluxoAresta>[];
      if (g.length > 1) {
        final i = g.indexWhere((e) => e.id == ar.id);
        if (i >= 0) {
          final s = 2.0 * i / (g.length - 1) - 1.0;
          sinalLateral = s;
          // a e b permanecem em a0, b0 (pontos exatos de âncora na barreira 8) —
          // não deslocar com normal: isso colocava a linha «fora» dos 8 pontos.
        }
      }
    }
    if ((b - a).distance < 2) continue;
    final path = caminhoTracoAresta(
      a,
      b,
      tracoCurvado: ar.tracoCurvado,
      sinalLateral: sinalLateral,
    );
    var centro = pontoLabelMedioPath(
      a,
      b,
      tracoCurvado: ar.tracoCurvado,
      sinalLateral: sinalLateral,
    );
    final gde = porDe[ar.deId] ?? const <FluxoAresta>[];
    if (gde.length > 1) {
      final j = gde.indexWhere((e) => e.id == ar.id);
      if (j >= 0) {
        final s2 = 2.0 * j / (gde.length - 1) - 1.0;
        final n2 = _normalPar(a0, b0);
        centro = Offset(
          centro.dx + n2.dx * s2 * kSeparacaoMesmaSaida,
          centro.dy + n2.dy * s2 * kSeparacaoMesmaSaida,
        );
      }
    }
    out.add(
      ArestaLayoutCalc(
        aresta: ar,
        saida: a,
        entrada: b,
        path: path,
        centroRotulo: centro,
      ),
    );
  }
  return out;
}
