import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Lógica de ramificação condicional.
enum FluxoArestaLogica {
  /// Fluxo geral, sem pergunta Sim/Não.
  neutro,
  sim,
  nao,
}

/// Forma visual do nó no canvas isométrico.
enum FluxoNodoForma {
  /// Caixa (padrão legado).
  retangulo,
  /// Bola verde — início do fluxo.
  inicio,
  /// Bola vermelha — fim do fluxo.
  fim,
  /// Losango — decisão Sim / Não nas arestas.
  decisao,
  /// Ícone de pasta; pode referenciar [pastaRefId] no banco.
  pasta,
}

/// Conteúdo longo no nó: texto livre ou itens de enumeração com checkbox.
enum FluxoDescricaoModo {
  nenhum,
  textoLivre,
  checklist,
}

class FluxoCheckItem {
  FluxoCheckItem({this.texto = '', this.concluido = false});

  String texto;
  bool concluido;

  Map<String, dynamic> toJson() => {'t': texto, 'c': concluido};

  static FluxoCheckItem fromJson(Map<String, dynamic> m) {
    return FluxoCheckItem(
      texto: m['t']?.toString() ?? '',
      concluido: m['c'] as bool? ?? false,
    );
  }
}

/// Nó do diagrama: caixa, círculos início/fim, losango de decisão ou pasta.
class FluxoNodo {
  FluxoNodo({
    required this.id,
    required this.posicao,
    this.sigla = 'NOVO',
    this.rotulo,
    this.forma = FluxoNodoForma.retangulo,
    this.descricaoModo = FluxoDescricaoModo.nenhum,
    this.descricaoTexto,
    List<FluxoCheckItem>? checklist,
    this.pastaRefId,
  }) : checklist = checklist ?? [];

  final String id;
  /// Canto superior esquerdo do nó no plano lógico do canvas.
  Offset posicao;
  String sigla;
  String? rotulo;
  FluxoNodoForma forma;
  FluxoDescricaoModo descricaoModo;
  String? descricaoTexto;
  final List<FluxoCheckItem> checklist;
  /// `fluxo_pasta.id` quando [forma] == [FluxoNodoForma.pasta].
  String? pastaRefId;

  static const double alturaRotulo = 22;
  /// Largura mín. da coluna: barra (editar + elos + apagar) costuma ser mais larga que a forma.
  static const double kLarguraMinColunaAcoes = 108;
  static const double kGapFormaAcoes = 2;
  static const double kAlturaBarraAcoes = 32;

  /// Largura visual aprox. da [Column] do nó (rosto + ações) para alinhar o centro com o eixo da ligação.
  double get larguraColunaNodo {
    var w = math.max(boxLargura, kLarguraMinColunaAcoes);
    if (rotulo != null && rotulo!.trim().isNotEmpty) {
      final t = rotulo!.trim();
      w = math.max(w, 16 + 5.3 * t.length);
    }
    return w;
  }

  /// Y do topo do bloco de forma (alinhado a [_offsetRotulo] e [baseY]).
  double get yTopoForma => posicao.dy + _offsetRotulo;

  /// Y de um ponto de ancoragem abaixo da barra (editar, ligar, excluir), fora do retângulo de ícones.
  double get yAbaixoBarraAcoes => baseY + kGapFormaAcoes + kAlturaBarraAcoes;

  /// Retângulo que contém o rótulo, a forma e a barra de ações (8 âncoras de ligação nos cantos e meios de lado).
  Rect get retanguloBarreira {
    final h = (yAbaixoBarraAcoes - posicao.dy).clamp(1.0, 1e6);
    return Rect.fromLTWH(posicao.dx, posicao.dy, larguraColunaNodo, h);
  }

  double get boxLargura {
    switch (forma) {
      case FluxoNodoForma.retangulo:
        return 96;
      case FluxoNodoForma.inicio:
      case FluxoNodoForma.fim:
        return 56;
      case FluxoNodoForma.decisao:
        return 88;
      case FluxoNodoForma.pasta:
        return 104;
    }
  }

  double get boxAltura {
    switch (forma) {
      case FluxoNodoForma.retangulo:
        return 52;
      case FluxoNodoForma.inicio:
      case FluxoNodoForma.fim:
        return 56;
      case FluxoNodoForma.decisao:
        return 88;
      case FluxoNodoForma.pasta:
        return 72;
    }
  }

  /// Raio aproximado usado para desenhar arestas a partir do centro.
  double get raioConexaoAresta {
    switch (forma) {
      case FluxoNodoForma.inicio:
      case FluxoNodoForma.fim:
        return 30;
      case FluxoNodoForma.decisao:
        return 38;
      case FluxoNodoForma.pasta:
        return 44;
      case FluxoNodoForma.retangulo:
        return 50;
    }
  }

  double get _offsetRotulo {
    if (rotulo == null || rotulo!.trim().isEmpty) return 0;
    return alturaRotulo + 4;
  }

  double get baseY => posicao.dy + _offsetRotulo + boxAltura;

  Offset get centro {
    return Offset(
      posicao.dx + larguraColunaNodo / 2,
      posicao.dy + _offsetRotulo + boxAltura / 2,
    );
  }

  bool get temDescricao {
    switch (descricaoModo) {
      case FluxoDescricaoModo.nenhum:
        return false;
      case FluxoDescricaoModo.textoLivre:
        return (descricaoTexto != null && descricaoTexto!.trim().isNotEmpty);
      case FluxoDescricaoModo.checklist:
        return checklist.isNotEmpty;
    }
  }

  // Compat: layout antigo (retângulo).
  @Deprecated('Usar boxLargura / boxAltura')
  static const double largura = 96;
  @Deprecated('Usar boxLargura / boxAltura')
  static const double altura = 52;
}

class FluxoAresta {
  FluxoAresta({
    required this.id,
    required this.deId,
    required this.paraId,
    this.logica = FluxoArestaLogica.neutro,
    this.anotacaoRamo,
    this.tracoCurvado = false,
    this.ancoragemSaida,
    this.ancoragemEntrada,
  });

  final String id;
  final String deId;
  final String paraId;
  FluxoArestaLogica logica;
  /// Texto longo do ramo (Sim/Não/Neutro); se vazio, mostra [rotuloLogica].
  String? anotacaoRamo;
  /// [false] = traçado ortogonal automático (só horiz./vert., 90°). [true] = arco Bézier (menu).
  bool tracoCurvado;
  /// Índice 0-7 do [retanguloBarreira] do nó de origem; [null] = posição sugerida automaticamente.
  int? ancoragemSaida;
  /// Índice 0-7 do [retanguloBarreira] do nó de destino; [null] = posição sugerida automaticamente.
  int? ancoragemEntrada;

  /// Rótulo no diagrama: anotação ou padrão Sim/Não/—.
  String get textoRotuloExibicao {
    final t = anotacaoRamo?.trim();
    if (t != null && t.isNotEmpty) return t;
    return rotuloLogica;
  }

  Color get cor {
    switch (logica) {
      case FluxoArestaLogica.sim:
        return const Color(0xFF2E7D32);
      case FluxoArestaLogica.nao:
        return const Color(0xFFC62828);
      case FluxoArestaLogica.neutro:
        return const Color(0xFF1565C0);
    }
  }

  String get rotuloLogica {
    switch (logica) {
      case FluxoArestaLogica.sim:
        return 'Sim';
      case FluxoArestaLogica.nao:
        return 'Não';
      case FluxoArestaLogica.neutro:
        return '—';
    }
  }
}
