import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'fluxo_models.dart';

const kSeparacaoMesmaSaida = 32.0;

/// Espaço entre tracés que partem do mesmo lado do nó (ou chegam ao mesmo destino).
const kPassoEspacoArestasCompartilhadas = 14.0;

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

/// Desloca o ponto de ligação ao longo da borda do nó para separar arestas paralelas (mesma origem ou destino).
Offset deltaEspacoArestasCompartilhadas(int indiceAncora, int indiceNaLista, int quantidadeNaLista) {
  if (quantidadeNaLista <= 1 || indiceNaLista < 0) return Offset.zero;
  const step = kPassoEspacoArestasCompartilhadas;
  final off = (indiceNaLista - (quantidadeNaLista - 1) / 2.0) * step;
  switch (indiceAncora.clamp(0, 7)) {
    case 0:
    case 4:
    case 1:
    case 7:
    case 5:
      return Offset(off, 0);
    case 2:
    case 6:
    case 3:
      return Offset(0, off);
    default:
      return Offset.zero;
  }
}

/// Escolhe o L ortogonal (primeiro H ou primeiro V) para alinhar saída/entrada e evitar “volta” desnecessária.
bool ortogonalHorizontalFirstPreferido({
  required int iSaida,
  required int iEntrada,
  required Offset a,
  required Offset b,
  required bool alternarParAleatorio,
}) {
  final dx = b.dx - a.dx;
  final dy = b.dy - a.dy;

  int score(bool hf) {
    var s = 0;
    // Último segmento é vertical sss [hf]; topo/fundo pedem chegada vertical.
    final ultimoVertical = hf;
    if (iEntrada == 0 || iEntrada == 4) {
      if (!ultimoVertical) s += 4;
    } else if (iEntrada == 2 || iEntrada == 6) {
      if (ultimoVertical) s += 4;
    }
    // Primeiro segmento: alinhar com a “saída” do ponto de âncora.
    if (hf) {
      if ((iSaida == 2 || iSaida == 1 || iSaida == 3) && dx < -2) s += 5;
      if ((iSaida == 6 || iSaida == 5 || iSaida == 7) && dx > 2) s += 5;
    } else {
      if ((iSaida == 4 || iSaida == 3 || iSaida == 5) && dy < -2) s += 5;
      if ((iSaida == 0 || iSaida == 1 || iSaida == 7) && dy > 2) s += 5;
    }
    return s;
  }

  final sh = score(true);
  final sv = score(false);
  if (sh < sv) return true;
  if (sv < sh) return false;
  var hFirst = dx.abs() >= dy.abs();
  if (alternarParAleatorio) hFirst = !hFirst;
  return hFirst;
}

/// Traçado só com segmentos horizontais e verticais (canto 90°), ajustado automaticamente.
Path caminhoTracoOrtogonal(Offset a, Offset b, {required bool horizontalFirst}) {
  final dx = b.dx - a.dx;
  final dy = b.dy - a.dy;
  if (dx.abs() < 0.5) {
    return Path()..moveTo(a.dx, a.dy)..lineTo(b.dx, b.dy);
  }
  if (dy.abs() < 0.5) {
    return Path()..moveTo(a.dx, a.dy)..lineTo(b.dx, b.dy);
  }
  if (horizontalFirst) {
    final c = Offset(b.dx, a.dy);
    return Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(c.dx, c.dy)
      ..lineTo(b.dx, b.dy);
  }
  final c = Offset(a.dx, b.dy);
  return Path()
    ..moveTo(a.dx, a.dy)
    ..lineTo(c.dx, c.dy)
    ..lineTo(b.dx, b.dy);
}

/// Centro do rótulo no segmento mais longo do L (ou meio se alinhado).
Offset centroRotuloOrtogonal(Offset a, Offset b, {required bool horizontalFirst}) {
  if ((a - b).distance < 2) {
    return Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
  }
  final dx = b.dx - a.dx;
  final dy = b.dy - a.dy;
  if (dx.abs() < 0.5) {
    return Offset(a.dx, (a.dy + b.dy) / 2);
  }
  if (dy.abs() < 0.5) {
    return Offset((a.dx + b.dx) / 2, a.dy);
  }
  if (horizontalFirst) {
    final c = Offset(b.dx, a.dy);
    final d1 = (c - a).distance;
    final d2 = (b - c).distance;
    if (d1 >= d2) {
      return Offset((a.dx + c.dx) / 2, a.dy);
    }
    return Offset(b.dx, (c.dy + b.dy) / 2);
  }
  final c = Offset(a.dx, b.dy);
  final d1 = (c - a).distance;
  final d2 = (b - c).distance;
  if (d1 >= d2) {
    return Offset(a.dx, (a.dy + c.dy) / 2);
  }
  return Offset((c.dx + b.dx) / 2, b.dy);
}

Path caminhoTracoAresta(
  Offset a,
  Offset b, {
  bool tracoCurvado = true,
  double sinalLateral = 1.0,
  bool horizontalFirst = true,
}) {
  if (!tracoCurvado) {
    return caminhoTracoOrtogonal(a, b, horizontalFirst: horizontalFirst);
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

Offset pontoLabelMedioPath(
  Offset a,
  Offset b, {
  bool tracoCurvado = true,
  double sinalLateral = 1.0,
  bool horizontalFirst = true,
}) {
  if ((a - b).distance < 2) {
    return Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
  }
  if (!tracoCurvado) {
    return centroRotuloOrtogonal(a, b, horizontalFirst: horizontalFirst);
  }
  final path = caminhoTracoAresta(
    a,
    b,
    tracoCurvado: true,
    sinalLateral: sinalLateral,
    horizontalFirst: horizontalFirst,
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
    required this.hitRect,
  });

  final FluxoAresta aresta;
  final Offset saida;
  final Offset entrada;
  final Path path;
  final Offset centroRotulo;
  /// Área para gesto de arraste no traçado (coordenadas do canvas).
  final Rect hitRect;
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

  final porPara = <String, List<FluxoAresta>>{};
  for (final ar in arestas) {
    if (ar.deId == ar.paraId) continue;
    (porPara[ar.paraId] ??= []).add(ar);
  }
  for (final lista in porPara.values) {
    if (lista.length > 1) {
      lista.sort((a, b) {
        final c = a.logica.index.compareTo(b.logica.index);
        if (c != 0) return c;
        final d = a.deId.compareTo(b.deId);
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
    final gDe = porDe[ar.deId] ?? const <FluxoAresta>[];
    final jDe = gDe.indexWhere((e) => e.id == ar.id);
    final gPara = porPara[ar.paraId] ?? const <FluxoAresta>[];
    final jPara = gPara.indexWhere((e) => e.id == ar.id);
    Offset a = a0 + deltaEspacoArestasCompartilhadas(iS, jDe, gDe.length);
    Offset b = b0 + deltaEspacoArestasCompartilhadas(iE, jPara, gPara.length);
    var sinalLateral = 1.0;
    if (u.id != v.id) {
      final g = grPar[chaveParNodos(u.id, v.id)] ?? const <FluxoAresta>[];
      if (g.length > 1) {
        final i = g.indexWhere((e) => e.id == ar.id);
        if (i >= 0) {
          final s = 2.0 * i / (g.length - 1) - 1.0;
          sinalLateral = s;
        }
      }
    }
    if ((b - a).distance < 2) continue;

    final dx = b.dx - a.dx;
    final dy = b.dy - a.dy;
    final gPar = u.id != v.id
        ? (grPar[chaveParNodos(u.id, v.id)] ?? const <FluxoAresta>[])
        : const <FluxoAresta>[];
    final idxPar = gPar.indexWhere((e) => e.id == ar.id);
    final bool alternarPar = gPar.length > 1 && idxPar >= 0 && idxPar.isOdd;

    final bool horizontalFirst = ar.tracoCurvado
        ? dx.abs() >= dy.abs()
        : ortogonalHorizontalFirstPreferido(
            iSaida: iS,
            iEntrada: iE,
            a: a,
            b: b,
            alternarParAleatorio: alternarPar,
          );

    final path = caminhoTracoAresta(
      a,
      b,
      tracoCurvado: ar.tracoCurvado,
      sinalLateral: sinalLateral,
      horizontalFirst: horizontalFirst,
    );
    var centro = pontoLabelMedioPath(
      a,
      b,
      tracoCurvado: ar.tracoCurvado,
      sinalLateral: sinalLateral,
      horizontalFirst: horizontalFirst,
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
    var hb = path.getBounds().inflate(18);
    if (hb.width < 28) {
      hb = Rect.fromCenter(center: hb.center, width: 28, height: math.max(hb.height, 28));
    }
    if (hb.height < 28) {
      hb = Rect.fromCenter(center: hb.center, width: math.max(hb.width, 28), height: 28);
    }
    out.add(
      ArestaLayoutCalc(
        aresta: ar,
        saida: a,
        entrada: b,
        path: path,
        centroRotulo: centro,
        hitRect: hb,
      ),
    );
  }
  return out;
}
