import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../modules/unidades_lotacao/models/galpao_model.dart';
import '../../modules/unidades_lotacao/models/secretaria_adjunta_model.dart';
import '../../modules/unidades_lotacao/models/secretaria_model.dart';
import '../../modules/unidades_lotacao/models/setor_model.dart';
import '../../modules/unidades_lotacao/models/unidade_hospitalar_model.dart';
import '../../theme/pedido_certo_theme.dart';
import 'organograma_canvas_layout_prefs.dart';
import 'organograma_tree.dart';

/// Identificador estável do nó no canvas (`gov:`, `sec:`, …).
typedef OrganogramaCanvasKey = String;

enum OrganogramaCanvasTipo {
  governo,
  secretaria,
  adjunta,
  unidade,
  setor,
  galpao,
}

class OrganogramaCanvasLigacao {
  const OrganogramaCanvasLigacao({required this.fromId, required this.toId});
  final OrganogramaCanvasKey fromId;
  final OrganogramaCanvasKey toId;
}

class OrganogramaCanvasNo {
  OrganogramaCanvasNo({
    required this.id,
    required this.tipo,
    required this.titulo,
    this.subtitulo,
    this.rotuloContexto,
    required this.posicao,
    required this.largura,
    required this.altura,
    this.onEditar,
    this.onLigar,
    this.onIncluirFilho,
    this.onExcluir,
  });

  final OrganogramaCanvasKey id;
  final OrganogramaCanvasTipo tipo;
  final String titulo;
  final String? subtitulo;

  /// Texto acima do cartão (ex.: tipo institucional), como no fluxograma de referência.
  final String? rotuloContexto;
  Offset posicao;
  final double largura;
  final double altura;
  final VoidCallback? onEditar;

  /// Abre o fluxo de alteração de vínculo (equivalente a «alterar vínculos» na lista).
  final VoidCallback? onLigar;
  final VoidCallback? onIncluirFilho;
  final VoidCallback? onExcluir;

  Rect get rect => Rect.fromLTWH(posicao.dx, posicao.dy, largura, altura);
}

/// Monta nós, ligações hierárquicas e posições iniciais em colunas (esquerda → direita).
class OrganogramaCanvasMontagem {
  OrganogramaCanvasMontagem({
    required this.nos,
    required this.ligacoes,
    required this.tamanhoCanvas,
  });

  final List<OrganogramaCanvasNo> nos;
  final List<OrganogramaCanvasLigacao> ligacoes;
  final Size tamanhoCanvas;
}

OrganogramaCanvasMontagem montarOrganogramaCanvas({
  required OrganogramaData data,
  VoidCallback? onGovernoEdit,
  VoidCallback? onAddSecretaria,
  void Function(SecretariaModel)? onAddFilhoSecretaria,
  void Function(SecretariaModel)? onSecretariaEdit,
  void Function(SecretariaAdjuntaModel)? onAdjuntaEdit,
  void Function(UnidadeHospitalarModel)? onUnidadeEdit,
  void Function(String parentId, bool isAdjunta)? onSetorAdd,
  void Function(SetorModel)? onSetorEdit,
  void Function(SecretariaModel)? onAlterarVinculoSecretaria,
  void Function(SecretariaAdjuntaModel)? onAlterarVinculoAdjunta,
  void Function(UnidadeHospitalarModel)? onAlterarVinculoUnidade,
  void Function(SetorModel)? onAlterarVinculoSetor,
  void Function(GalpaoModel)? onGalpaoEdit,
  void Function(GalpaoModel)? onGalpaoDelete,
  required bool somenteLeitura,
}) {
  const nodeW = 176.0;
  const nodeH = 80.0;
  const layerX = 56.0;
  const layerDx = 292.0;
  const rowDy = 96.0;

  final nos = <OrganogramaCanvasNo>[];
  final ligacoes = <OrganogramaCanvasLigacao>[];

  void ligar(String? from, String? to) {
    if (from == null || to == null) return;
    ligacoes.add(OrganogramaCanvasLigacao(fromId: from, toId: to));
  }

  OrganogramaCanvasNo addNo({
    required OrganogramaCanvasKey id,
    required OrganogramaCanvasTipo tipo,
    required String titulo,
    String? subtitulo,
    String? rotuloContexto,
    required Offset pos,
    VoidCallback? onEditar,
    VoidCallback? onLigar,
    VoidCallback? onIncluirFilho,
    VoidCallback? onExcluir,
  }) {
    final n = OrganogramaCanvasNo(
      id: id,
      tipo: tipo,
      titulo: titulo,
      subtitulo: subtitulo,
      rotuloContexto: rotuloContexto,
      posicao: pos,
      largura: nodeW,
      altura: nodeH,
      onEditar: somenteLeitura ? null : onEditar,
      onLigar: somenteLeitura ? null : onLigar,
      onIncluirFilho: somenteLeitura ? null : onIncluirFilho,
      onExcluir: somenteLeitura ? null : onExcluir,
    );
    nos.add(n);
    return n;
  }

  final gov = data.governo;
  final govId = gov.id != null ? 'gov:${gov.id}' : null;
  if (govId != null) {
    addNo(
      id: govId,
      tipo: OrganogramaCanvasTipo.governo,
      titulo: gov.nome,
      subtitulo: gov.sigla,
      rotuloContexto: 'GOVERNO',
      pos: const Offset(layerX, 120),
      onEditar: onGovernoEdit,
      onIncluirFilho: onAddSecretaria,
      onLigar: null,
    );
  }

  var ySecretarias = 48.0;
  final secretarias = [...data.secretarias]
    ..sort((a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));

  for (final sec in secretarias) {
    if (sec.id == null) continue;
    final sid = 'sec:${sec.id}';
    ligar(govId, sid);

    double alturaBloco = rowDy;
    if (sec.isCentroLogisticoOrganograma) {
      final gals = data.galpoesBySecretaria[sec.id!] ?? [];
      alturaBloco = math.max(rowDy, gals.length * rowDy + nodeH);
    } else {
      final adj = data.adjuntasBySecretaria[sec.id!] ?? [];
      final uni = data.unidadesBySecretaria[sec.id!] ?? [];
      var h = 0.0;
      for (final a in adj) {
        final nSet =
            (a.id != null ? data.setoresByAdjunta[a.id!] : null)?.length ?? 0;
        h += math.max(rowDy, nodeH + nSet * 72);
      }
      for (final u in uni) {
        final nSet =
            (u.id != null ? data.setoresByUnidade[u.id!] : null)?.length ?? 0;
        h += math.max(rowDy, nodeH + nSet * 72);
      }
      alturaBloco = math.max(rowDy, h);
    }

    final secY = ySecretarias + alturaBloco / 2 - nodeH / 2;
    addNo(
      id: sid,
      tipo: OrganogramaCanvasTipo.secretaria,
      titulo: sec.nome,
      subtitulo: sec.sigla,
      rotuloContexto:
          sec.isCentroLogisticoOrganograma ? 'CENTRO LOGÍSTICO' : 'SECRETARIA',
      pos: Offset(layerX + layerDx, secY),
      onEditar: onSecretariaEdit != null ? () => onSecretariaEdit(sec) : null,
      onLigar: onAlterarVinculoSecretaria != null
          ? () => onAlterarVinculoSecretaria(sec)
          : null,
      onIncluirFilho:
          onAddFilhoSecretaria != null ? () => onAddFilhoSecretaria(sec) : null,
    );

    var yFilho = ySecretarias;

    if (sec.isCentroLogisticoOrganograma) {
      for (final g in data.galpoesBySecretaria[sec.id!] ?? []) {
        if (g.id == null) continue;
        final gid = 'gal:${g.id}';
        ligar(sid, gid);
        addNo(
          id: gid,
          tipo: OrganogramaCanvasTipo.galpao,
          titulo: 'GALPÃO ${g.numero}',
          subtitulo: g.tipoArmazenamento,
          rotuloContexto: 'GALPÃO',
          pos: Offset(layerX + layerDx * 2, yFilho),
          onEditar: onGalpaoEdit != null ? () => onGalpaoEdit(g) : null,
          onLigar: null,
          onExcluir: onGalpaoDelete != null ? () => onGalpaoDelete(g) : null,
        );
        yFilho += rowDy;
      }
    } else {
      for (final a in data.adjuntasBySecretaria[sec.id!] ?? []) {
        if (a.id == null) continue;
        final aid = 'adj:${a.id}';
        ligar(sid, aid);
        addNo(
          id: aid,
          tipo: OrganogramaCanvasTipo.adjunta,
          titulo: a.nome,
          subtitulo: a.sigla,
          rotuloContexto: 'SECRETARIA ADJUNTA',
          pos: Offset(layerX + layerDx * 2, yFilho),
          onEditar: onAdjuntaEdit != null ? () => onAdjuntaEdit(a) : null,
          onLigar: onAlterarVinculoAdjunta != null
              ? () => onAlterarVinculoAdjunta(a)
              : null,
          onIncluirFilho:
              onSetorAdd != null ? () => onSetorAdd(a.id!, true) : null,
        );
        var ySet = yFilho + nodeH + 8;
        for (final st in data.setoresByAdjunta[a.id!] ?? []) {
          if (st.id == null) continue;
          final stid = 'set:${st.id}';
          ligar(aid, stid);
          addNo(
            id: stid,
            tipo: OrganogramaCanvasTipo.setor,
            titulo: st.nome,
            subtitulo: 'Setor',
            rotuloContexto: 'SETOR',
            pos: Offset(layerX + layerDx * 3, ySet),
            onEditar: onSetorEdit != null ? () => onSetorEdit(st) : null,
            onLigar: onAlterarVinculoSetor != null
                ? () => onAlterarVinculoSetor(st)
                : null,
          );
          ySet += 72;
        }
        yFilho = math.max(yFilho + rowDy, ySet + 8);
      }

      for (final u in data.unidadesBySecretaria[sec.id!] ?? []) {
        if (u.id == null) continue;
        final uid = 'uni:${u.id}';
        ligar(sid, uid);
        addNo(
          id: uid,
          tipo: OrganogramaCanvasTipo.unidade,
          titulo: u.nome,
          subtitulo: u.cnes ?? u.municipio ?? u.sigla,
          rotuloContexto: 'UNIDADE',
          pos: Offset(layerX + layerDx * 2, yFilho),
          onEditar: onUnidadeEdit != null ? () => onUnidadeEdit(u) : null,
          onLigar: onAlterarVinculoUnidade != null
              ? () => onAlterarVinculoUnidade(u)
              : null,
          onIncluirFilho:
              onSetorAdd != null ? () => onSetorAdd(u.id!, false) : null,
        );
        var ySet = yFilho + nodeH + 8;
        for (final st in data.setoresByUnidade[u.id!] ?? []) {
          if (st.id == null) continue;
          final stid = 'set:${st.id}';
          ligar(uid, stid);
          addNo(
            id: stid,
            tipo: OrganogramaCanvasTipo.setor,
            titulo: st.nome,
            subtitulo: 'Setor',
            rotuloContexto: 'SETOR',
            pos: Offset(layerX + layerDx * 3, ySet),
            onEditar: onSetorEdit != null ? () => onSetorEdit(st) : null,
            onLigar: onAlterarVinculoSetor != null
                ? () => onAlterarVinculoSetor(st)
                : null,
          );
          ySet += 72;
        }
        yFilho = math.max(yFilho + rowDy, ySet + 8);
      }
    }

    ySecretarias += alturaBloco + 32;
  }

  double maxX = 900;
  double maxY = 520;
  for (final n in nos) {
    maxX = math.max(maxX, n.rect.right + 80);
    maxY = math.max(maxY, n.rect.bottom + 120);
  }

  return OrganogramaCanvasMontagem(
    nos: nos,
    ligacoes: ligacoes,
    tamanhoCanvas: Size(maxX, maxY),
  );
}

class _GradeDiagramaPainter extends CustomPainter {
  _GradeDiagramaPainter({
    required this.nos,
    required this.ligacoes,
    required this.corPrimaria,
  });

  final List<OrganogramaCanvasNo> nos;
  final List<OrganogramaCanvasLigacao> ligacoes;
  final Color corPrimaria;

  Color _corLigacao(int indice) {
    const cores = [
      Color(0xFF1565C0),
      Color(0xFF2E7D32),
      Color(0xFFC62828),
      Color(0xFF6A1B9A),
    ];
    return cores[indice % cores.length];
  }

  static Offset _saidaDireita(Rect r) => Offset(r.right, r.center.dy);
  static Offset _entradaEsquerda(Rect r) => Offset(r.left, r.center.dy);

  void _desenharOrthogonal(Canvas canvas, Rect a, Rect b, Paint paint) {
    final p0 = _saidaDireita(a);
    final p3 = _entradaEsquerda(b);
    final midX = p0.dx + (p3.dx - p0.dx) / 2;
    final p1 = Offset(midX, p0.dy);
    final p2 = Offset(midX, p3.dy);
    final path = Path()
      ..moveTo(p0.dx, p0.dy)
      ..lineTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p3.dx, p3.dy);
    canvas.drawPath(path, paint);

    final seta = Paint()
      ..color = paint.color
      ..style = PaintingStyle.fill;
    const tam = 7.0;
    final dir = p3.dx >= p2.dx ? 1.0 : -1.0;
    final ponta = Path()
      ..moveTo(p3.dx, p3.dy)
      ..lineTo(p3.dx - dir * tam, p3.dy - tam * 0.55)
      ..lineTo(p3.dx - dir * tam, p3.dy + tam * 0.55)
      ..close();
    canvas.drawPath(ponta, seta);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final grade = Paint()
      ..color = corPrimaria.withValues(alpha: 0.06)
      ..strokeWidth = 1;

    const step = 28.0;
    for (double x = 0; x < size.width + step; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grade);
    }
    for (double y = 0; y < size.height + step; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grade);
    }

    final mapa = {for (final n in nos) n.id: n.rect};
    var i = 0;
    for (final l in ligacoes) {
      final a = mapa[l.fromId];
      final b = mapa[l.toId];
      if (a == null || b == null) continue;
      final paint = Paint()
        ..color = _corLigacao(i++)
        ..strokeWidth = 2.4
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round;
      _desenharOrthogonal(canvas, a, b, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

/// Diagrama interativo: pan/zoom, arrastar nós, toolbar flutuante (editar / ligar / incluir / excluir).
class OrganogramaCanvasView extends StatefulWidget {
  const OrganogramaCanvasView({
    super.key,
    required this.data,
    this.somenteLeitura = false,
    this.onGovernoEdit,
    this.onAddSecretaria,
    this.onAddFilhoSecretaria,
    this.onSecretariaEdit,
    this.onAdjuntaEdit,
    this.onUnidadeEdit,
    this.onSetorAdd,
    this.onSetorEdit,
    this.onAlterarVinculoSecretaria,
    this.onAlterarVinculoAdjunta,
    this.onAlterarVinculoUnidade,
    this.onAlterarVinculoSetor,
    this.onGalpaoEdit,
    this.onGalpaoDelete,
  });

  final OrganogramaData data;
  final bool somenteLeitura;
  final VoidCallback? onGovernoEdit;
  final VoidCallback? onAddSecretaria;
  final void Function(SecretariaModel)? onAddFilhoSecretaria;
  final void Function(SecretariaModel)? onSecretariaEdit;
  final void Function(SecretariaAdjuntaModel)? onAdjuntaEdit;
  final void Function(UnidadeHospitalarModel)? onUnidadeEdit;
  final void Function(String parentId, bool isAdjunta)? onSetorAdd;
  final void Function(SetorModel)? onSetorEdit;
  final void Function(SecretariaModel)? onAlterarVinculoSecretaria;
  final void Function(SecretariaAdjuntaModel)? onAlterarVinculoAdjunta;
  final void Function(UnidadeHospitalarModel)? onAlterarVinculoUnidade;
  final void Function(SetorModel)? onAlterarVinculoSetor;
  final void Function(GalpaoModel)? onGalpaoEdit;
  final void Function(GalpaoModel)? onGalpaoDelete;

  @override
  State<OrganogramaCanvasView> createState() => _OrganogramaCanvasViewState();
}

class _OrganogramaCanvasViewState extends State<OrganogramaCanvasView> {
  OrganogramaCanvasMontagem? _montagem;
  final Map<OrganogramaCanvasKey, Offset> _offsetUsuario = {};
  String? _selecionadoId;
  late TransformationController _transform;

  String get _prefsId =>
      widget.data.governo.id ?? widget.data.governo.nome.hashCode.toString();

  @override
  void initState() {
    super.initState();
    _transform = TransformationController();
    _recarregarMontagem();
    _carregarPrefs();
  }

  @override
  void didUpdateWidget(covariant OrganogramaCanvasView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data != widget.data) {
      _recarregarMontagem();
      _carregarPrefs();
    }
  }

  void _recarregarMontagem() {
    _montagem = montarOrganogramaCanvas(
      data: widget.data,
      somenteLeitura: widget.somenteLeitura,
      onGovernoEdit: widget.onGovernoEdit,
      onAddSecretaria: widget.onAddSecretaria,
      onAddFilhoSecretaria: widget.onAddFilhoSecretaria,
      onSecretariaEdit: widget.onSecretariaEdit,
      onAdjuntaEdit: widget.onAdjuntaEdit,
      onUnidadeEdit: widget.onUnidadeEdit,
      onSetorAdd: widget.onSetorAdd,
      onSetorEdit: widget.onSetorEdit,
      onAlterarVinculoSecretaria: widget.onAlterarVinculoSecretaria,
      onAlterarVinculoAdjunta: widget.onAlterarVinculoAdjunta,
      onAlterarVinculoUnidade: widget.onAlterarVinculoUnidade,
      onAlterarVinculoSetor: widget.onAlterarVinculoSetor,
      onGalpaoEdit: widget.onGalpaoEdit,
      onGalpaoDelete: widget.onGalpaoDelete,
    );
  }

  Future<void> _carregarPrefs() async {
    final salvo = await OrganogramaCanvasLayoutPrefs.carregar(_prefsId);
    if (!mounted) return;
    setState(() {
      _offsetUsuario
        ..clear()
        ..addAll(salvo);
      _aplicarOffsets();
    });
  }

  void _aplicarOffsets() {
    final m = _montagem;
    if (m == null) return;
    for (final n in m.nos) {
      final d = _offsetUsuario[n.id];
      if (d != null) {
        n.posicao = d;
      }
    }
  }

  Future<void> _persistirPosicoes() async {
    final map = {
      for (final n in _montagem?.nos ?? const <OrganogramaCanvasNo>[])
        n.id: n.posicao,
    };
    await OrganogramaCanvasLayoutPrefs.salvar(_prefsId, map);
  }

  Color _corCartao(OrganogramaCanvasTipo t) {
    switch (t) {
      case OrganogramaCanvasTipo.governo:
        return const Color(0xFF1B4965);
      case OrganogramaCanvasTipo.secretaria:
        return const Color(0xFF1565C0);
      case OrganogramaCanvasTipo.adjunta:
        return const Color(0xFF00695C);
      case OrganogramaCanvasTipo.unidade:
        return const Color(0xFF2E7D32);
      case OrganogramaCanvasTipo.setor:
        return const Color(0xFF558B2F);
      case OrganogramaCanvasTipo.galpao:
        return const Color(0xFF6D4C41);
    }
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = _montagem;
    if (m == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.polyline_outlined,
                  color: PedidoCertoTheme.primaryBlue, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Diagrama do organograma',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Arraste os cartões para organizar. Pinça ou Ctrl+scroll para zoom. '
                      'Toque num cartão para editar, ligar (alterar vínculo), incluir ou excluir.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Reposicionar layout automático e limpar arrastos',
                icon: const Icon(Icons.restore_page_outlined),
                onPressed: () async {
                  setState(() {
                    _offsetUsuario.clear();
                    _recarregarMontagem();
                  });
                  await OrganogramaCanvasLayoutPrefs.salvar(_prefsId, {});
                  if (mounted) setState(() {});
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              color: const Color(0xFFECEFF1),
              child: InteractiveViewer(
                transformationController: _transform,
                constrained: false,
                boundaryMargin: const EdgeInsets.all(double.infinity),
                minScale: 0.28,
                maxScale: 2.8,
                child: SizedBox(
                  width: m.tamanhoCanvas.width,
                  height: m.tamanhoCanvas.height,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _GradeDiagramaPainter(
                            nos: m.nos,
                            ligacoes: m.ligacoes,
                            corPrimaria: PedidoCertoTheme.primaryBlue,
                          ),
                        ),
                      ),
                      ...m.nos.map((n) => _cartaoPosicionado(context, n)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _cartaoPosicionado(BuildContext context, OrganogramaCanvasNo n) {
    final theme = Theme.of(context);
    final sel = _selecionadoId == n.id;
    final fundo = _corCartao(n.tipo);

    return Positioned(
      left: n.posicao.dx,
      top: n.posicao.dy,
      width: n.largura,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (n.rotuloContexto != null && n.rotuloContexto!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                n.rotuloContexto!,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          Material(
            elevation: sel ? 8 : 3,
            shadowColor: Colors.black38,
            borderRadius: BorderRadius.circular(12),
            color: Colors.grey.shade100,
            child: GestureDetector(
              onTap: () => setState(() => _selecionadoId = n.id),
              onPanUpdate: widget.somenteLeitura
                  ? null
                  : (d) {
                      setState(() {
                        n.posicao += d.delta;
                        _offsetUsuario[n.id] = n.posicao;
                      });
                    },
              onPanEnd:
                  widget.somenteLeitura ? null : (_) => _persistirPosicoes(),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: sel
                        ? PedidoCertoTheme.primaryBlue
                        : Colors.grey.shade400,
                    width: sel ? 2.2 : 1.2,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: Container(
                    height: n.altura,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          fundo.withValues(alpha: 0.92),
                          fundo.withValues(alpha: 0.78),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        n.titulo.toUpperCase(),
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          height: 1.15,
                          fontSize: 12.5,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (sel) _toolbarAcoes(theme, n),
        ],
      ),
    );
  }

  Widget _toolbarAcoes(ThemeData theme, OrganogramaCanvasNo n) {
    final acoes = <Widget>[
      if (n.onEditar != null)
        IconButton(
          tooltip: 'Editar',
          icon: const Icon(Icons.edit_outlined, size: 20),
          onPressed: n.onEditar,
        ),
      if (n.onLigar != null)
        IconButton(
          tooltip: 'Alterar vínculo',
          icon: const Icon(Icons.link, size: 20),
          onPressed: n.onLigar,
        ),
      if (n.onIncluirFilho != null)
        IconButton(
          tooltip: 'Incluir',
          icon: const Icon(Icons.add_circle_outline, size: 20),
          onPressed: n.onIncluirFilho,
        ),
      if (n.onExcluir != null)
        IconButton(
          tooltip: 'Excluir',
          icon:
              Icon(Icons.delete_outline, size: 20, color: Colors.red.shade700),
          onPressed: n.onExcluir,
        ),
    ];
    if (acoes.isEmpty) return const SizedBox(height: 4);

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Material(
        elevation: 6,
        borderRadius: BorderRadius.circular(10),
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: acoes,
          ),
        ),
      ),
    );
  }
}
