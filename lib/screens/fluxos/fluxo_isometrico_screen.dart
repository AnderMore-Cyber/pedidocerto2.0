import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../modules/sistema/modulo_sistema.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../modules/usuarios/repositories/usuario_repository.dart';
import 'fluxo_aresta_geometria.dart';
import 'fluxo_isometrico_painters.dart';
import 'fluxo_isometrico_repository.dart';
import 'fluxo_models.dart';
import 'fluxo_nodo_edit_dialog.dart';
import 'fluxo_setor_pasta_gerir_sheet.dart';
import 'fluxo_setor_pasta_repository.dart';

const _kCanvasL = 4000.0;
const _kCanvasA = 2800.0;
const _kPassoMalha = 16.0;
const _kNudgeTecla = 16.0;
const _uuid = Uuid();

/// Módulo de fluxos em vista isométrica: nós com **siglas**, ligações **Sim (verde)** / **Não (vermelho)** / **Neutro (azul)**,
/// zoom e pan (responsivo).
class FluxoIsometricoScreen extends StatefulWidget {
  const FluxoIsometricoScreen({
    super.key,
    required this.fluxoId,
    this.usuarioLogado,
    this.isAdministrador = false,
    this.onAbrirMeusDados,
    this.onSair,
  });

  final String fluxoId;
  final UsuarioModel? usuarioLogado;
  final bool isAdministrador;
  final VoidCallback? onAbrirMeusDados;
  final VoidCallback? onSair;

  @override
  State<FluxoIsometricoScreen> createState() => _FluxoIsometricoScreenState();
}

class _FluxoIsometricoScreenState extends State<FluxoIsometricoScreen>
    with SingleTickerProviderStateMixin {
  final _tc = TransformationController();
  late final AnimationController _linhasFlowAnim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();
  final _repo = FluxoIsometricoRepository();
  final _setorPasta = FluxoSetorPastaRepository();
  final _usuarios = UsuarioRepository();
  var _modoConectar = false;
  String? _idOrigemConexao;
  final List<FluxoNodo> _nodos = [];
  final List<FluxoAresta> _arestas = [];
  /// Rótulo "Setor / Pasta" por `fluxo_pasta.id` (nós forma pasta no diagrama).
  final Map<String, String> _rotuloPastaPorId = {};
  String? _nodoSelecionado;
  int _zCounter = 0;
  bool _carregando = true;
  bool _snapMalha = true;
  Timer? _debounceSave;
  DateTime? _ultimaSync;
  String _nomeFluxo = '';
  String _criadorId = '';
  /// Nome exibido na equipe (resolve Auth id vs `public.usuarios.id`).
  String _nomeCriadorEquipe = 'Criador';
  bool _ehRascunho = true;
  bool _podeEditar = true;
  bool _podeExcluir = false;
  bool _podeGerirEquipe = false;
  final List<String> _undoStack = [];

  @override
  void initState() {
    super.initState();
    unawaited(_bootstrap());
  }

  Future<void> _bootstrap() async {
    setState(() => _carregando = true);
    try {
      final det = await _repo.obter(
        widget.fluxoId,
        isAdministrador: widget.isAdministrador,
        usuarioCadastroId: widget.usuarioLogado?.id,
      );
      if (!mounted) return;
      if (det == null) {
        setState(() => _carregando = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Fluxo nao encontrado ou sem permissao.')),
        );
        return;
      }
      final u = widget.usuarioLogado;
      final podeE = FluxoPermissoes.podeEditar(
        isAdministrador: u?.isAdministrador ?? false,
        meuId: u?.id,
        papel: det.papel,
      );
      final podeExc = FluxoPermissoes.podeExcluir(
        isAdministrador: u?.isAdministrador ?? false,
        meuId: u?.id,
        papel: det.papel,
      );
      final geq = FluxoPermissoes.donoPodeGerirEquipe(
        isAdministrador: u?.isAdministrador ?? false,
        meuId: u?.id,
        papel: det.papel,
      );
      final nomeCriadorEq = await _resolverNomeCriadorParaEquipe(det.criadorId);
      if (!mounted) return;
      setState(() {
        _nomeFluxo = det.nome;
        _criadorId = det.criadorId;
        _nomeCriadorEquipe = nomeCriadorEq;
        _ehRascunho = det.ehRascunho;
        _podeEditar = podeE;
        _podeExcluir = podeExc;
        _podeGerirEquipe = geq;
        final j = det.diagramaJson;
        try {
          _aplicarJsonSemSnack(j);
        } catch (_) {
          _seedInicial();
        }
        _carregando = false;
      });
      if (mounted) unawaited(_sincronizarRotulosPastasNoCanvas());
    } catch (e) {
      if (mounted) {
        setState(() {
          _seedInicial();
          _carregando = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Carga do diagrama: $e')),
        );
      }
    }
  }

  /// [criadorId] vem de `fluxo_isometrico.criador_id` (em geral = `auth.users.id`).
  Future<String> _resolverNomeCriadorParaEquipe(String criadorId) async {
    if (criadorId.isEmpty) return 'Criador';
    final perfil = await _usuarios.getUsuarioById(criadorId);
    if (perfil != null && perfil.nome.trim().isNotEmpty) {
      return perfil.nome.trim();
    }
    final authId = Supabase.instance.client.auth.currentUser?.id;
    final logado = widget.usuarioLogado;
    if (authId != null &&
        authId == criadorId &&
        logado != null &&
        logado.nome.trim().isNotEmpty) {
      return logado.nome.trim();
    }
    return 'Criador';
  }

  Future<void> _sincronizarRotulosPastasNoCanvas() async {
    final ids = <String>{};
    for (final n in _nodos) {
      if (n.forma == FluxoNodoForma.pasta && n.pastaRefId != null) {
        ids.add(n.pastaRefId!);
      }
    }
    if (!mounted) return;
    if (ids.isEmpty) {
      if (_rotuloPastaPorId.isNotEmpty) {
        setState(() => _rotuloPastaPorId.clear());
      }
      return;
    }
    final result = <String, String>{};
    await Future.wait(
      ids.map((id) async {
        final nome = await _setorPasta.nomePastaComposto(id);
        result[id] = (nome != null && nome.trim().isNotEmpty) ? nome.trim() : '—';
      }),
    );
    if (!mounted) return;
    setState(() {
      _rotuloPastaPorId
        ..clear()
        ..addAll(result);
    });
  }

  void _agendarSalvar() {
    if (!_podeEditar) return;
    _debounceSave?.cancel();
    _debounceSave = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      unawaited(_persistirNuvem());
    });
  }

  void _registrarPontoDeDesfazer() {
    if (!_podeEditar) return;
    final j = _exportarJson();
    if (_undoStack.isNotEmpty && _undoStack.last == j) return;
    _undoStack.add(j);
    if (_undoStack.length > 26) {
      _undoStack.removeAt(0);
    }
  }

  void _desfazer() {
    if (!_podeEditar || _undoStack.isEmpty) return;
    final j = _undoStack.removeLast();
    if (!mounted) return;
    setState(() {
      _aplicarJsonSemSnack(j);
    });
    unawaited(_sincronizarRotulosPastasNoCanvas());
    _agendarSalvar();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Alteracao desfeita.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Color _corTextoRamo(FluxoAresta ar) {
    switch (ar.logica) {
      case FluxoArestaLogica.sim:
        return const Color(0xFF1B5E20);
      case FluxoArestaLogica.nao:
        return const Color(0xFFC62828);
      case FluxoArestaLogica.neutro:
        return const Color(0xFF0D47A1);
    }
  }

  Future<void> _editarAnotacaoRamo(FluxoAresta alvo) async {
    if (!_podeEditar) return;
    _registrarPontoDeDesfazer();
    final ctrl = TextEditingController(text: alvo.anotacaoRamo ?? '');
    final cor = _corTextoRamo(alvo);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Texto do ramo (Sim / Nao / Neutro)'),
        content: TextField(
          controller: ctrl,
          maxLines: 8,
          decoration: InputDecoration(
            labelText: 'Texto exibido na ligacao',
            border: OutlineInputBorder(borderSide: BorderSide(color: cor, width: 1.5)),
            focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: cor, width: 2.2)),
            alignLabelWithHint: true,
          ),
          style: TextStyle(
            color: cor,
            fontWeight: FontWeight.w700,
            fontSize: 15,
            height: 1.3,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    final t = ctrl.text;
    ctrl.dispose();
    if (ok != true || !mounted) return;
    for (final a in _arestas) {
      if (a.id == alvo.id) {
        a.anotacaoRamo = t.trim().isEmpty ? null : t.trim();
        break;
      }
    }
    setState(() {});
    _agendarSalvar();
  }

  Future<void> _persistirNuvem() async {
    if (!_podeEditar) return;
    final json = _exportarJson();
    try {
      await _repo.salvarDiagrama(widget.fluxoId, json);
      unawaited(
        _repo.registrarEventoIsometrico(
          fluxoId: widget.fluxoId,
          tipo: 'diagrama_salvo',
        ),
      );
      if (mounted) {
        setState(() => _ultimaSync = DateTime.now());
      }
    } catch (e) {
      debugPrint('Fluxo save: $e');
    }
  }

  Offset _snap(Offset o) {
    if (!_snapMalha) return o;
    return Offset(
      (o.dx / _kPassoMalha).round() * _kPassoMalha,
      (o.dy / _kPassoMalha).round() * _kPassoMalha,
    );
  }

  void _seedInicial() {
    if (_nodos.isNotEmpty) return;
    _nodos.addAll([
      FluxoNodo(
        id: _uuid.v4(),
        posicao: const Offset(420, 380),
        sigla: 'I',
        rotulo: 'Início',
        forma: FluxoNodoForma.inicio,
      ),
      FluxoNodo(
        id: _uuid.v4(),
        posicao: const Offset(600, 420),
        sigla: '?',
        rotulo: 'Condição',
        forma: FluxoNodoForma.decisao,
      ),
      FluxoNodo(
        id: _uuid.v4(),
        posicao: const Offset(636, 600),
        sigla: 'F',
        rotulo: 'Sim',
        forma: FluxoNodoForma.fim,
      ),
      FluxoNodo(
        id: _uuid.v4(),
        posicao: const Offset(380, 600),
        sigla: 'F',
        rotulo: 'Não',
        forma: FluxoNodoForma.fim,
      ),
    ]);
    final a = _nodos[0].id;
    final b = _nodos[1].id;
    final c1 = _nodos[2].id;
    final c0 = _nodos[3].id;
    _arestas.addAll([
      FluxoAresta(id: _uuid.v4(), deId: a, paraId: b, logica: FluxoArestaLogica.neutro),
      FluxoAresta(id: _uuid.v4(), deId: b, paraId: c1, logica: FluxoArestaLogica.sim),
      FluxoAresta(id: _uuid.v4(), deId: b, paraId: c0, logica: FluxoArestaLogica.nao),
    ]);
  }

  @override
  void dispose() {
    _linhasFlowAnim.dispose();
    _debounceSave?.cancel();
    if (_podeEditar) {
      unawaited(_repo.salvarDiagrama(widget.fluxoId, _exportarJson()));
    }
    _tc.dispose();
    super.dispose();
  }

  String _siglaSugeridaForma(FluxoNodoForma f) {
    switch (f) {
      case FluxoNodoForma.retangulo:
        return 'Novo';
      case FluxoNodoForma.inicio:
        return 'I';
      case FluxoNodoForma.fim:
        return 'F';
      case FluxoNodoForma.decisao:
        return '?';
      case FluxoNodoForma.pasta:
        return 'P';
    }
  }

  void _adicionarNodoForma(FluxoNodoForma forma) {
    if (!_podeEditar) return;
    _registrarPontoDeDesfazer();
    final o = Offset(500 + (_zCounter * 20) % 200, 400 + _zCounter * 8.0);
    _zCounter++;
    setState(() {
      _nodos.add(
        FluxoNodo(
          id: _uuid.v4(),
          posicao: _snap(o),
          sigla: _siglaSugeridaForma(forma),
          rotulo: null,
          forma: forma,
        ),
      );
    });
    _agendarSalvar();
  }

  /// Ativa o modo ligação com este nó como origem (um toque; depois toque no destino).
  void _iniciarLigacaoDesteNodo(FluxoNodo n) {
    if (!_podeEditar) return;
    setState(() {
      _modoConectar = true;
      _idOrigemConexao = n.id;
      _nodoSelecionado = n.id;
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Toque no nó de destino; em seguida escolha Neutro, Sim ou Não. Toque de novo neste nó para cancelar só a origem.'),
        duration: Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _onTapNodo(FluxoNodo n) {
    if (_modoConectar) {
      if (!_podeEditar) return;
      if (_idOrigemConexao == null) {
        setState(() => _idOrigemConexao = n.id);
        return;
      }
      if (_idOrigemConexao == n.id) {
        setState(() => _idOrigemConexao = null);
        return;
      }
      _perguntarERCriarAresta(_idOrigemConexao!, n.id);
      setState(() {
        _idOrigemConexao = null;
        _modoConectar = false;
      });
      return;
    }
    setState(() => _nodoSelecionado = n.id);
  }

  Future<void> _perguntarERCriarAresta(String de, String para) async {
    final l = await showDialog<FluxoArestaLogica>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tipo de ligação'),
        content: const Text('Esta ligação representa um ramo condicional?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, FluxoArestaLogica.neutro), child: const Text('Neutro (azul)')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2E7D32)),
            onPressed: () => Navigator.pop(ctx, FluxoArestaLogica.sim),
            child: const Text('Sim (verde)'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFC62828)),
            onPressed: () => Navigator.pop(ctx, FluxoArestaLogica.nao),
            child: const Text('Não (vermelho)'),
          ),
        ],
      ),
    );
    if (!mounted || l == null) return;
    if (_jaExisteAresta(de, para)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Já existe ligação entre estes nós.')),
        );
      }
      return;
    }
    _registrarPontoDeDesfazer();
    setState(() {
      _arestas.add(FluxoAresta(id: _uuid.v4(), deId: de, paraId: para, logica: l));
    });
    _agendarSalvar();
  }

  bool _jaExisteAresta(String de, String para) {
    for (final e in _arestas) {
      if (e.deId == de && e.paraId == para) return true;
    }
    return false;
  }

  Future<void> _editarNodo(FluxoNodo n) async {
    if (_podeEditar) _registrarPontoDeDesfazer();
    final ok = await showFluxoNodoEditDialog(
      context,
      n: n,
      setorPasta: _setorPasta,
      onQuererGerirPastas: () {
        if (!context.mounted) return;
        showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (c) {
            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.6,
              minChildSize: 0.4,
              maxChildSize: 0.9,
              builder: (_, sc) {
                return SingleChildScrollView(
                  controller: sc,
                  child: FluxoSetorPastaGerirSheet(repo: _setorPasta),
                );
              },
            );
          },
        );
      },
    );
    if (ok && mounted) {
      await _sincronizarRotulosPastasNoCanvas();
      if (mounted) {
        setState(() {});
        _agendarSalvar();
      }
    }
  }

  void _mostrarDescricaoNodo(FluxoNodo n) {
    if (!n.temDescricao) return;
    final titulo = n.rotulo != null && n.rotulo!.trim().isNotEmpty
        ? n.rotulo!
        : n.sigla;
    showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(
                n.descricaoModo == FluxoDescricaoModo.checklist
                    ? Icons.checklist
                    : Icons.notes,
                size: 22,
                color: const Color(0xFF5D4037),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text('Descrição · $titulo')),
            ],
          ),
          content: SingleChildScrollView(
            child: n.descricaoModo == FluxoDescricaoModo.textoLivre
                ? SelectableText(
                    (n.descricaoTexto ?? '').trim().isEmpty
                        ? '—'
                        : n.descricaoTexto!.trim(),
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.4,
                    ),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < n.checklist.length; i++) ...[
                        if (i > 0) const SizedBox(height: 10),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 1),
                              child: Icon(
                                n.checklist[i].concluido
                                    ? Icons.check_box
                                    : Icons.check_box_outlined,
                                size: 22,
                                color: n.checklist[i].concluido
                                    ? const Color(0xFF2E7D32)
                                    : const Color(0xFF5D4037),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: SelectableText(
                                n.checklist[i].texto.trim().isEmpty
                                    ? '—'
                                    : n.checklist[i].texto,
                                style: const TextStyle(fontSize: 15, height: 1.35),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Fechar'),
            ),
            if (_podeEditar)
              FilledButton.tonal(
                onPressed: () {
                  Navigator.pop(ctx);
                  unawaited(_editarNodo(n));
                },
                child: const Text('Editar'),
              ),
          ],
        );
      },
    );
  }

  void _removerNodo(FluxoNodo n) {
    if (_podeEditar) _registrarPontoDeDesfazer();
    setState(() {
      _nodos.removeWhere((e) => e.id == n.id);
      _arestas.removeWhere((a) => a.deId == n.id || a.paraId == n.id);
      if (_nodoSelecionado == n.id) _nodoSelecionado = null;
    });
    _agendarSalvar();
  }

  void _aplicarZoom(double fator) {
    setState(() {
      final s = Matrix4.diagonal3Values(fator, fator, 1.0);
      _tc.value = s * _tc.value;
    });
  }

  String _siglaNodo(String id) {
    for (final n in _nodos) {
      if (n.id == id) return n.sigla;
    }
    return '?';
  }

  String _exportarJson() {
    final o = {
      'versao': 2,
      'nodos': _nodos
          .map(
            (e) => {
              'id': e.id,
              'x': e.posicao.dx,
              'y': e.posicao.dy,
              'sigla': e.sigla,
              'rotulo': e.rotulo,
              'forma': e.forma.index,
              'descModo': e.descricaoModo.index,
              'descTexto': e.descricaoTexto,
              'check': e.checklist.map((c) => c.toJson()).toList(),
              'pastaId': e.pastaRefId,
            },
          )
          .toList(),
      'arestas': _arestas
          .map(
            (a) => {
              'id': a.id,
              'de': a.deId,
              'para': a.paraId,
              'logica': a.logica.index,
              'anot': a.anotacaoRamo,
              'tc': a.tracoCurvado,
              if (a.ancoragemSaida != null) 'as': a.ancoragemSaida,
              if (a.ancoragemEntrada != null) 'ae': a.ancoragemEntrada,
            },
          )
          .toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(o);
  }

  void _aplicarJsonSemSnack(String j) {
    final m = jsonDecode(j) as Map<String, dynamic>;
    final rawN = m['nodos'] as List<dynamic>?;
    final rawA = m['arestas'] as List<dynamic>?;
    if (rawN == null || rawA == null) throw const FormatException();
    _nodos
      ..clear()
      ..addAll(
        rawN.map(
          (e) {
            final x = e as Map<String, dynamic>;
            final fi = (x['forma'] as num?)?.toInt();
            FluxoNodoForma forma = FluxoNodoForma.retangulo;
            if (fi != null && fi >= 0 && fi < FluxoNodoForma.values.length) {
              forma = FluxoNodoForma.values[fi];
            }
            final di = (x['descModo'] as num?)?.toInt();
            var descM = FluxoDescricaoModo.nenhum;
            if (di != null && di >= 0 && di < FluxoDescricaoModo.values.length) {
              descM = FluxoDescricaoModo.values[di];
            }
            final ch = x['check'] as List<dynamic>?;
            final itens = <FluxoCheckItem>[];
            if (ch != null) {
              for (final c in ch) {
                if (c is Map<String, dynamic>) {
                  itens.add(FluxoCheckItem.fromJson(c));
                }
              }
            }
            return FluxoNodo(
              id: x['id']?.toString() ?? _uuid.v4(),
              posicao: _snap(
                Offset(
                  (x['x'] as num?)?.toDouble() ?? 0,
                  (x['y'] as num?)?.toDouble() ?? 0,
                ),
              ),
              sigla: x['sigla']?.toString() ?? '—',
              rotulo: x['rotulo']?.toString(),
              forma: forma,
              descricaoModo: descM,
              descricaoTexto: x['descTexto']?.toString(),
              checklist: itens,
              pastaRefId: x['pastaId']?.toString(),
            );
          },
        ),
      );
    _arestas
      ..clear()
      ..addAll(
        rawA.map(
          (e) {
            final x = e as Map<String, dynamic>;
            final i = (x['logica'] as num?)?.toInt() ?? 0;
            final anot = x['anot']?.toString() ?? x['anotacaoRamo']?.toString();
            final aTrim = anot?.trim();
            final tc = x['tc'] as bool? ?? x['tracoCurvado'] as bool? ?? false;
            final asi = (x['as'] as num?)?.toInt() ?? (x['ancSaida'] as num?)?.toInt();
            final aen = (x['ae'] as num?)?.toInt() ?? (x['ancEnt'] as num?)?.toInt();
            return FluxoAresta(
              id: x['id']?.toString() ?? _uuid.v4(),
              deId: x['de']?.toString() ?? '',
              paraId: x['para']?.toString() ?? '',
              logica: FluxoArestaLogica.values[i.clamp(0, 2)],
              anotacaoRamo: (aTrim != null && aTrim.isNotEmpty) ? aTrim : null,
              tracoCurvado: tc,
              ancoragemSaida: (asi != null) ? asi.clamp(0, 7) : null,
              ancoragemEntrada: (aen != null) ? aen.clamp(0, 7) : null,
            );
          },
        ),
      );
  }

  void _importarDeArea(String j) {
    try {
      final m = jsonDecode(j);
      if (m is! Map<String, dynamic> || m['nodos'] is! List || m['arestas'] is! List) {
        throw const FormatException();
      }
      if (_podeEditar) _registrarPontoDeDesfazer();
      setState(() => _aplicarJsonSemSnack(j));
      unawaited(_sincronizarRotulosPastasNoCanvas());
      _agendarSalvar();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('JSON inválido.')),
        );
      }
    }
  }

  FluxoNodo? _nodoPorId(String? id) {
    if (id == null) return null;
    for (final n in _nodos) {
      if (n.id == id) return n;
    }
    return null;
  }

  void _nudgeSelecionado(Offset delta) {
    if (!_podeEditar) return;
    final n = _nodoPorId(_nodoSelecionado);
    if (n == null) return;
    setState(() {
      n.posicao = _snap(n.posicao + delta);
    });
    _agendarSalvar();
  }

  /// Eixos ~30° da malha isométrica (alinhados às diagonais da grade visual).
  void _nudgeEixoIsometrico(int indice) {
    if (!_podeEditar) return;
    const step = _kPassoMalha;
    final v = indice == 0 ? const Offset(1, 0.577) : const Offset(1, -0.577);
    final len = math.sqrt(v.dx * v.dx + v.dy * v.dy);
    _nudgeSelecionado(Offset(v.dx / len * step, v.dy / len * step));
  }

  Future<void> _tornarSalvo() async {
    try {
      await _repo.definirComoSalvo(widget.fluxoId);
      if (mounted) {
        setState(() => _ehRascunho = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Fluxo movido para «Salvos».')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e')),
        );
      }
    }
  }

  Future<void> _confirmarExcluirFluxo() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir este fluxo?'),
        content: const Text('Todo o diagrama e a equipe serao removidos.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Excluir')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    unawaited(
      _repo.registrarEventoIsometrico(
        fluxoId: widget.fluxoId,
        tipo: 'fluxo_excluido',
        detalhe: {'nome': _nomeFluxo},
      ),
    );
    try {
      await _repo.excluir(widget.fluxoId);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Nao foi possivel excluir: $e')),
        );
      }
    }
  }

  Future<void> _mostrarEquipe() async {
    if (_criadorId.isEmpty) return;
    var refresh = 0;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
            child: StatefulBuilder(
              builder: (context, setSt) {
                return FutureBuilder<List<FluxoMembroRow>>(
                  key: ValueKey<int>(refresh),
                  future: _repo.listarMembros(widget.fluxoId),
                  builder: (context, snap) {
                    final membros = snap.data ?? [];
                    return ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        Text(
                          'Equipe do fluxo',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 8),
                        ListTile(
                          leading: const Icon(Icons.star_outline),
                          title: Text(_nomeCriadorEquipe),
                          subtitle: const Text('Criador do fluxo'),
                        ),
                        const Divider(),
                        for (final m in membros)
                          ListTile(
                            leading: Icon(m.podeEditar ? Icons.edit_outlined : Icons.visibility_outlined),
                            title: Text(m.nome ?? m.usuarioId),
                            subtitle: Text(m.podeEditar ? 'Pode editar' : 'Somente leitura'),
                            trailing: _podeGerirEquipe
                                ? IconButton(
                                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                                    onPressed: () async {
                                      try {
                                        await _repo.removerMembro(
                                          fluxoId: widget.fluxoId,
                                          usuarioId: m.usuarioId,
                                        );
                                        setSt(() => refresh++);
                                      } catch (e) {
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text('$e')),
                                          );
                                        }
                                      }
                                    },
                                  )
                                : null,
                          ),
                        if (_podeGerirEquipe) ...[
                          const SizedBox(height: 12),
                          FilledButton.tonalIcon(
                            onPressed: () async {
                              final excluir = <String>{
                                _criadorId,
                                for (final m in membros) m.usuarioId,
                              };
                              final id = await _dialogConvidarUsuario(excluirIds: excluir);
                              if (id == null || !context.mounted) return;
                              try {
                                await _repo.convidar(
                                  fluxoId: widget.fluxoId,
                                  usuarioId: id,
                                  podeEditar: true,
                                );
                                setSt(() => refresh++);
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('$e')),
                                  );
                                }
                              }
                            },
                            icon: const Icon(Icons.person_add_outlined),
                            label: const Text('Convidar para editar'),
                          ),
                        ],
                      ],
                    );
                  },
                );
              },
            ),
          ),
        );
      },
    );
  }

  Future<String?> _dialogConvidarUsuario({required Set<String> excluirIds}) async {
    return showDialog<String>(
      context: context,
      builder: (ctx) => _ConvidarUsuarioFluxoDialog(
        moduloTitulo: ModuloSistema.titulo(ModuloSistema.fluxoIsometrico),
        buscar: (q) => _usuarios.buscarUsuariosParaConviteFluxoIsometrico(
          q,
          limite: 30,
          excluirIds: excluirIds,
        ),
      ),
    );
  }

  /// Rótulos Sim/Não/Neutro alinhados à geometria das linhas; duplo toque: texto longo.
  List<Widget> _buildRotulosArestasOverlay() {
    final layouts = calcularLayoutArestas(_arestas, _nodos);
    return [for (final ly in layouts) _widgetRotuloAresta(ly)];
  }

  static const _kLarguraRotuloAresta = 220.0;

  void _toggleTracoAresta(FluxoAresta a) {
    if (!_podeEditar) return;
    _registrarPontoDeDesfazer();
    setState(() {
      a.tracoCurvado = !a.tracoCurvado;
    });
    _agendarSalvar();
  }

  void _removerAresta(FluxoAresta a) {
    if (!_podeEditar) return;
    _registrarPontoDeDesfazer();
    setState(() {
      _arestas.removeWhere((e) => e.id == a.id);
    });
    _agendarSalvar();
  }

  void _aplicAnc(FluxoAresta a, {required bool inicio, required int i}) {
    if (!_podeEditar) return;
    if (inicio) {
      if (a.ancoragemSaida == i) return;
    } else {
      if (a.ancoragemEntrada == i) return;
    }
    _registrarPontoDeDesfazer();
    setState(() {
      if (inicio) {
        a.ancoragemSaida = i;
      } else {
        a.ancoragemEntrada = i;
      }
    });
    _agendarSalvar();
  }

  /// Ajuste fino 0–7: diálogo (os pontos no canvas não ficam permanentes).
  Future<void> _abrirAjusteAncoras(FluxoAresta a) async {
    if (!_podeEditar) return;
    final u = _nodoPorId(a.deId);
    final v = _nodoPorId(a.paraId);
    if (u == null || v == null) return;
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dCtx) {
        return StatefulBuilder(
          builder: (ctx, setL) {
            return AlertDialog(
              title: const Text('Barreira: 8 pontos por nó'),
              content: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Índices no sentido horário a partir do topo. Escolhe o ponto de saída (azul) e o de entrada (verde) na ligação.',
                      style: TextStyle(fontSize: 12.5, height: 1.3),
                    ),
                    const SizedBox(height: 14),
                    Text('Saída — ${u.sigla}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (var j = 0; j < 8; j++)
                          ChoiceChip(
                            label: Text(
                              '$j',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                            selected: (a.ancoragemSaida ?? ancoragemSaidaDefeito(u, v)) == j,
                            onSelected: (sel) {
                              if (!sel) return;
                              _aplicAnc(a, inicio: true, i: j);
                              setL(() {});
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text('Entrada — ${v.sigla}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (var j = 0; j < 8; j++)
                          ChoiceChip(
                            label: Text(
                              '$j',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                            selected: (a.ancoragemEntrada ?? ancoragemEntradaDefeito(v, u)) == j,
                            onSelected: (sel) {
                              if (!sel) return;
                              _aplicAnc(a, inicio: false, i: j);
                              setL(() {});
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    _registrarPontoDeDesfazer();
                    setState(() {
                      a.ancoragemSaida = null;
                      a.ancoragemEntrada = null;
                    });
                    setL(() {});
                    _agendarSalvar();
                  },
                  child: const Text('Tudo automático'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dCtx),
                  child: const Text('Fechar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// Indicador suave dos 8 pontos só enquanto o utilizador cria ligação (não bloqueia toques no nó).
  List<Widget> _buildPontoAncoragemOverlays() {
    if (!_podeEditar || !_modoConectar) return const [];
    return [
      Positioned.fill(
        child: IgnorePointer(
          child: Semantics(
            label: 'Modo ligação: guia de oito pontos de ancoragem em cada nó (só indicação visual)',
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (final n in _nodos)
                  for (var j = 0; j < 8; j++)
                    Positioned(
                      left: pontoAncoraIndice(n.retanguloBarreira, j).dx - 4,
                      top: pontoAncoraIndice(n.retanguloBarreira, j).dy - 4,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF0D47A1).withValues(alpha: 0.3),
                          border: Border.all(color: const Color(0x4D000000), width: 0.4),
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ),
      ),
    ];
  }

  Widget _widgetRotuloAresta(ArestaLayoutCalc ly) {
    final a = ly.aresta;
    final c = ly.centroRotulo;
    final t = Theme.of(context);
    final cor = _corTextoRamo(a);
    return Positioned(
      left: c.dx - _kLarguraRotuloAresta / 2,
      top: c.dy - 20,
      width: _kLarguraRotuloAresta,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: null,
                onDoubleTap: _podeEditar ? () => unawaited(_editarAnotacaoRamo(a)) : null,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                    color: t.colorScheme.surface.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: t.colorScheme.outline.withValues(alpha: 0.35)),
                    boxShadow: const [
                      BoxShadow(color: Color(0x14000000), blurRadius: 2, offset: Offset(0, 1)),
                    ],
                  ),
                  child: Text(
                    a.textoRotuloExibicao,
                    textAlign: TextAlign.center,
                    maxLines: 5,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: cor,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (_podeEditar)
            Positioned(
              right: 0,
              top: -2,
              child: Material(
                type: MaterialType.transparency,
                child: PopupMenuButton<String>(
                  padding: const EdgeInsets.all(2),
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  icon: Icon(
                    Icons.more_vert,
                    size: 19,
                    color: cor,
                  ),
                  tooltip: 'Opções da ligação',
                  onSelected: (v) {
                    if (v == 'c') {
                      _toggleTracoAresta(a);
                    } else if (v == 'x') {
                      _removerAresta(a);
                    } else if (v == 'e') {
                      unawaited(_editarAnotacaoRamo(a));
                    } else if (v == 'b') {
                      unawaited(_abrirAjusteAncoras(a));
                    } else if (v == 'r') {
                      _registrarPontoDeDesfazer();
                      setState(() {
                        a.ancoragemSaida = null;
                        a.ancoragemEntrada = null;
                      });
                      _agendarSalvar();
                    }
                  },
                  itemBuilder: (ctx) => [
                    const PopupMenuItem(value: 'e', child: Text('Editar texto do ramo')),
                    const PopupMenuItem(
                      value: 'b',
                      child: Text('Ajustar barreira (8 pontos por nó)'),
                    ),
                    const PopupMenuItem(
                      value: 'r',
                      child: Text('Redefinir ancoragem (automática)'),
                    ),
                    PopupMenuItem(
                      value: 'c',
                      child: Text(
                        a.tracoCurvado
                            ? 'Traço: ortogonal automático (padrão)'
                            : 'Traço: curva Bézier',
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'x',
                      child: Text('Remover ligação'),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _canvasInterativo() {
    return LayoutBuilder(
      builder: (context, c) {
        return InteractiveViewer(
          transformationController: _tc,
          minScale: 0.12,
          maxScale: 4.0,
          boundaryMargin: const EdgeInsets.all(2000),
          constrained: false,
          panEnabled: true,
          child: SizedBox(
            width: _kCanvasL,
            height: _kCanvasA,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: GradeIsometricaPainter(),
                    size: const Size(_kCanvasL, _kCanvasA),
                  ),
                ),
                Positioned.fill(
                  child: CustomPaint(
                    painter: ArestasFluxoPainter(
                      nodos: _nodos,
                      arestas: _arestas,
                      flowAnimation: _linhasFlowAnim,
                    ),
                    size: const Size(_kCanvasL, _kCanvasA),
                  ),
                ),
                ..._buildRotulosArestasOverlay(),
                ..._nodos.map((n) => _buildNodo(n)),
                ..._buildPontoAncoragemOverlays(),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.usuarioLogado;
    final nome = u?.nome.trim() ?? '—';
    final mat = u?.matricula?.trim() ?? '';
    return Scaffold(
      appBar: AppBar(
        title: Text(_nomeFluxo.isEmpty ? 'Fluxo isometrico' : _nomeFluxo),
        actions: [
          if (_podeEditar && _undoStack.isNotEmpty)
            IconButton(
              tooltip: 'Desfazer (Ctrl+Z)',
              icon: const Icon(Icons.undo),
              onPressed: _desfazer,
            ),
          if (_podeEditar)
            IconButton(
              tooltip: 'Cadastrar setores e pastas (nós «Pasta»)',
              icon: const Icon(Icons.folder_special_outlined),
              onPressed: () async {
                await showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  builder: (c) {
                    return DraggableScrollableSheet(
                      expand: false,
                      initialChildSize: 0.58,
                      minChildSize: 0.38,
                      maxChildSize: 0.92,
                      builder: (_, sc) {
                        return SingleChildScrollView(
                          controller: sc,
                          child: FluxoSetorPastaGerirSheet(repo: _setorPasta),
                        );
                      },
                    );
                  },
                );
                if (mounted) await _sincronizarRotulosPastasNoCanvas();
              },
            ),
          if (_podeGerirEquipe)
            IconButton(
              tooltip: 'Equipe do fluxo',
              icon: const Icon(Icons.group_outlined),
              onPressed: _mostrarEquipe,
            ),
          if (_ehRascunho && _podeEditar)
            TextButton(
              onPressed: _tornarSalvo,
              child: const Text('Salvar definitivo'),
            ),
          if (_podeExcluir)
            IconButton(
              tooltip: 'Excluir fluxo',
              icon: const Icon(Icons.delete_forever_outlined),
              onPressed: _confirmarExcluirFluxo,
            ),
          if (_podeEditar)
            IconButton(
              tooltip: 'Salvar agora',
              icon: const Icon(Icons.save_outlined),
              onPressed: () async {
                await _persistirNuvem();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Diagrama salvo.')),
                );
              },
            ),
          if (_podeEditar)
            IconButton(
              tooltip: _modoConectar
                  ? 'Cancelar modo conectar'
                  : 'Modo ligação (ou use o ícone de elos em cada nó)',
              icon: Icon(_modoConectar ? Icons.link_off : Icons.add_link),
              onPressed: () {
                setState(() {
                  _modoConectar = !_modoConectar;
                  _idOrigemConexao = null;
                });
              },
            ),
          if (_podeEditar)
            PopupMenuButton<String>(
              tooltip: 'Adicionar nó',
              icon: const Icon(Icons.add_box_outlined),
              onSelected: (v) {
                switch (v) {
                  case 'ret':
                    _adicionarNodoForma(FluxoNodoForma.retangulo);
                    break;
                  case 'ini':
                    _adicionarNodoForma(FluxoNodoForma.inicio);
                    break;
                  case 'fim':
                    _adicionarNodoForma(FluxoNodoForma.fim);
                    break;
                  case 'dec':
                    _adicionarNodoForma(FluxoNodoForma.decisao);
                    break;
                  case 'pas':
                    _adicionarNodoForma(FluxoNodoForma.pasta);
                    break;
                }
              },
              itemBuilder: (ctx) => const [
                PopupMenuItem(value: 'ret', child: Text('Caixa (retângulo)')),
                PopupMenuItem(value: 'ini', child: Text('Início — bola verde')),
                PopupMenuItem(value: 'fim', child: Text('Fim — bola vermelha')),
                PopupMenuItem(value: 'dec', child: Text('Decisão — losango')),
                PopupMenuItem(value: 'pas', child: Text('Pasta (ligar a setor/pasta no diálogo)')),
              ],
            ),
          IconButton(
            tooltip: 'Diminuir zoom',
            icon: const Icon(Icons.remove),
            onPressed: () => _aplicarZoom(0.85),
          ),
          IconButton(
            tooltip: 'Aumentar zoom',
            icon: const Icon(Icons.add),
            onPressed: () => _aplicarZoom(1.15),
          ),
          IconButton(
            tooltip: 'Resetar zoom',
            icon: const Icon(Icons.fit_screen),
            onPressed: () {
              _tc.value = Matrix4.identity();
              setState(() {});
            },
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'exp') {
                final s = _exportarJson();
                Clipboard.setData(ClipboardData(text: s));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Diagrama copiado para a área de transferência (JSON).')),
                );
              } else if (v == 'imp' && _podeEditar) {
                final ctrl = TextEditingController();
                showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Importar JSON'),
                    content: TextField(
                      controller: ctrl,
                      maxLines: 12,
                      decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Cole o JSON...'),
                    ),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
                      FilledButton(
                        onPressed: () {
                          _importarDeArea(ctrl.text);
                          Navigator.pop(ctx);
                        },
                        child: const Text('Importar'),
                      ),
                    ],
                  ),
                );
              } else if (v == 'lis' && _podeEditar) {
                _mostrarListaArestas();
              } else if (v == 'snap' && _podeEditar) {
                setState(() => _snapMalha = !_snapMalha);
              }
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem(value: 'exp', child: Text('Exportar JSON (copiar)')),
              if (_podeEditar) const PopupMenuItem(value: 'imp', child: Text('Importar JSON...')),
              if (_podeEditar) const PopupMenuItem(value: 'lis', child: Text('Ligações (remover...)')),
              if (_podeEditar)
                CheckedPopupMenuItem(
                  value: 'snap',
                  checked: _snapMalha,
                  child: const Text('Snap à malha (16 px)'),
                ),
            ],
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!_podeEditar)
            Material(
              color: Colors.amber.shade100,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    Icon(Icons.visibility_outlined, color: Colors.amber.shade900),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Visualizacao: apenas membros com permissao de edicao podem alterar. Administradores do sistema tem acesso total.',
                        style: TextStyle(fontSize: 12, color: Colors.amber.shade900),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Material(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: LayoutBuilder(
                builder: (context, c) {
                  final narrow = c.maxWidth < 520;
                  if (narrow) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _linhaInfoUsuario(nome, mat),
                        const SizedBox(height: 4),
                        Text(
                          _textoDica,
                          style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                        ),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(flex: 2, child: _linhaInfoUsuario(nome, mat)),
                      Expanded(
                        flex: 3,
                        child: Text(
                          _textoDica,
                          textAlign: TextAlign.end,
                          style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          if (_modoConectar)
            Material(
              color: Colors.amber.shade100,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Text(
                  _idOrigemConexao == null
                      ? 'Toque no nó de ORIGEM.'
                      : 'Origem selecionada. Toque no nó de DESTINO e escolha Sim / Não / Neutro.',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          Expanded(
            child: _carregando
                ? const ColoredBox(
                    color: Color(0x0F000000),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : _podeEditar
                    ? Focus(
                        autofocus: true,
                        canRequestFocus: true,
                        child: CallbackShortcuts(
                          bindings: {
                            const SingleActivator(LogicalKeyboardKey.keyZ, control: true): _desfazer,
                            const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): _desfazer,
                            const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _nudgeSelecionado(
                                  const Offset(-_kNudgeTecla, 0),
                                ),
                            const SingleActivator(LogicalKeyboardKey.arrowRight): () => _nudgeSelecionado(
                                  const Offset(_kNudgeTecla, 0),
                                ),
                            const SingleActivator(LogicalKeyboardKey.arrowUp): () => _nudgeSelecionado(
                                  const Offset(0, -_kNudgeTecla),
                                ),
                            const SingleActivator(LogicalKeyboardKey.arrowDown): () => _nudgeSelecionado(
                                  const Offset(0, _kNudgeTecla),
                                ),
                          },
                          child: _canvasInterativo(),
                        ),
                      )
                    : _canvasInterativo(),
          ),
          _LegendaCores(
            ultimaSync: _ultimaSync,
            snapOn: _snapMalha,
            onEixoA: _podeEditar ? () => _nudgeEixoIsometrico(0) : () {},
            onEixoB: _podeEditar ? () => _nudgeEixoIsometrico(1) : () {},
            mostrarBotoesEixo: _podeEditar,
          ),
        ],
      ),
    );
  }

  String get _textoDica {
    if (!_podeEditar) {
      return 'Somente leitura. Voce pode mover e ampliar o diagrama, mas nao alterar o conteudo.';
    }
    if (_modoConectorTexto) {
      if (_idOrigemConexao != null) {
        return 'Modo ligação: toque no nó de destino. O contorno laranja é a origem. Cancelar: ícone de elos na barra superior.';
      }
      return 'Modo ligação: toque no nó de origem e depois no de destino, ou use o ícone de elos em cada nó. Arraste o fundo com dois dedos para mover a vista.';
    }
    return 'Arraste o fundo. Ligar: toque no ícone de ligação ou na barra; os 8 pontos de encaixe aparecem só nesse modo. Ajuste de barreira: «⋮» no rótulo. Duplo toque no rótulo: editar texto. Selo amarelo: duplo toque = descrição. Zoom: +/−. Setas: 16px.';
  }

  bool get _modoConectorTexto => _modoConectar;

  Widget _linhaInfoUsuario(String nome, String mat) {
    return RichText(
      text: TextSpan(
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurface,
          fontSize: 13,
        ),
        children: [
          const TextSpan(text: 'Operador: ', style: TextStyle(fontWeight: FontWeight.w500)),
          TextSpan(text: nome, style: const TextStyle(fontWeight: FontWeight.w800)),
          if (mat.isNotEmpty) ...[
            const TextSpan(text: '  ·  Matrícula: '),
            TextSpan(text: mat, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ],
      ),
    );
  }

  void _mostrarListaArestas() {
    final h = MediaQuery.sizeOf(context).height;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return SafeArea(
          child: StatefulBuilder(
            builder: (ctx, setSt) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const ListTile(
                    title: Text('Ligações'),
                    subtitle: Text('Deslize a lista, se necessário'),
                  ),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: h * 0.45, minHeight: 80),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: _arestas.length,
                      itemBuilder: (ctx, i) {
                        final a = _arestas[i];
                        return ListTile(
                          title: Text('${_siglaNodo(a.deId)} -> ${_siglaNodo(a.paraId)}'),
                          subtitle: Text(
                            a.textoRotuloExibicao,
                            style: TextStyle(
                              color: _corTextoRamo(a),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () {
                              _registrarPontoDeDesfazer();
                              setState(() => _arestas.remove(a));
                              setSt(() {});
                              _agendarSalvar();
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _corpoNodoForma(FluxoNodo n, bool sel) {
    final w = n.boxLargura;
    final h = n.boxAltura;
    final fontSigla = n.sigla.length > 5 ? 11.0 : 14.0;
    /// Sigla centrada no círculo: largura total + strut evita desvio por métricas da fonte (I, L, etc.).
    Widget conteudoSiglaBola() {
      return FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: w,
          height: h,
          child: Center(
            child: SizedBox(
              width: w,
              child: Text(
                n.sigla,
                textAlign: TextAlign.center,
                textHeightBehavior: const TextHeightBehavior(
                  applyHeightToFirstAscent: false,
                  applyHeightToLastDescent: false,
                ),
                strutStyle: StrutStyle(
                  fontSize: fontSigla,
                  height: 1.0,
                  leading: 0,
                  fontWeight: FontWeight.w800,
                  forceStrutHeight: true,
                ),
                maxLines: 1,
                style: TextStyle(
                  fontSize: fontSigla,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  height: 1.0,
                ),
              ),
            ),
          ),
        ),
      );
    }
    switch (n.forma) {
      case FluxoNodoForma.inicio:
        return Container(
          width: w,
          height: h,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF2E7D32),
            border: Border.all(color: sel ? Colors.lightGreenAccent : const Color(0xFF1B5E20), width: sel ? 3 : 2),
            boxShadow: const [BoxShadow(color: Color(0x44000000), blurRadius: 6, offset: Offset(1, 3))],
          ),
          child: conteudoSiglaBola(),
        );
      case FluxoNodoForma.fim:
        return Container(
          width: w,
          height: h,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFC62828),
            border: Border.all(color: sel ? const Color(0xFFFF8A80) : const Color(0xFFB71C1C), width: sel ? 3 : 2),
            boxShadow: const [BoxShadow(color: Color(0x44000000), blurRadius: 6, offset: Offset(1, 3))],
          ),
          child: conteudoSiglaBola(),
        );
      case FluxoNodoForma.decisao:
        return ClipPath(
          clipper: _LozangoClipper(),
          child: Container(
            width: w,
            height: h,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: sel ? const Color(0xFFFFF9C4) : const Color(0xFFFFEB3B).withValues(alpha: 0.92),
              border: Border.all(color: sel ? Colors.orange : const Color(0xFFF9A825), width: sel ? 2.5 : 1.4),
              boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 4, offset: Offset(0, 2))],
            ),
            child: Text(
              n.sigla,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: Color(0xFF3E2723),
              ),
            ),
          ),
        );
      case FluxoNodoForma.pasta:
        final pid = n.pastaRefId;
        final exib = pid != null
            ? (_rotuloPastaPorId[pid] ?? '…')
            : n.sigla;
        return Container(
          width: w,
          height: h,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.center,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.folder_shared, size: 30, color: Colors.amber.shade800),
              const SizedBox(height: 2),
              Text(
                exib,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF4E342E),
                  height: 1.1,
                ),
              ),
            ],
          ),
        );
      case FluxoNodoForma.retangulo:
        return Container(
          width: w,
          height: h,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                sel ? const Color(0xFFE3F2FD) : const Color(0xFFF5F5F5),
                sel ? const Color(0xFFBBDEFB) : const Color(0xFFE0E0E0),
              ],
            ),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: sel ? Colors.blue : const Color(0xFF90A4AE), width: sel ? 2 : 1),
            boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(2, 4))],
          ),
          child: Text(
            n.sigla,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1A237E),
            ),
          ),
        );
    }
  }

  String _tooltipNodo(FluxoNodo n) {
    if (n.forma == FluxoNodoForma.pasta) {
      final pid = n.pastaRefId;
      if (pid != null) {
        final c = _rotuloPastaPorId[pid];
        if (c != null) return c;
      }
    }
    if (n.temDescricao) {
      if (n.descricaoModo == FluxoDescricaoModo.textoLivre && (n.descricaoTexto != null)) {
        final t = n.descricaoTexto!.trim();
        if (t.length > 220) {
          return '${t.substring(0, 220)}…';
        }
        return t;
      }
      if (n.descricaoModo == FluxoDescricaoModo.checklist) {
        return 'Lista: ${n.checklist.length} itens';
      }
    }
    return n.sigla;
  }

  /// Evita setState durante drag (GestureDetector) — nó atualiza com ValueNotifier in builder.
  Widget _buildNodo(FluxoNodo n) {
    final sel = _nodoSelecionado == n.id;
    final origemLig = _modoConectar && _idOrigemConexao == n.id;
    return Positioned(
      left: n.posicao.dx,
      top: n.posicao.dy,
      child: GestureDetector(
        onTap: () => _onTapNodo(n),
        onLongPress: _podeEditar ? () => _iniciarLigacaoDesteNodo(n) : null,
        onPanUpdate: _podeEditar
            ? (d) {
                setState(() {
                  n.posicao += d.delta;
                });
              }
            : null,
        onPanEnd: _podeEditar
            ? (_) {
                setState(() {
                  n.posicao = _snap(n.posicao);
                });
                _agendarSalvar();
              }
            : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (n.rotulo != null && n.rotulo!.trim().isNotEmpty)
              Container(
                margin: const EdgeInsets.only(bottom: 4),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: sel ? Colors.blue : Colors.black26),
                  boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 4, offset: Offset(0, 2))],
                ),
                child: Text(
                  n.rotulo!,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ),
            Tooltip(
              message: _tooltipNodo(n),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: origemLig ? const EdgeInsets.all(3) : EdgeInsets.zero,
                decoration: BoxDecoration(
                  border: origemLig
                      ? Border.all(color: const Color(0xFFFF6F00), width: 3)
                      : null,
                  borderRadius: BorderRadius.circular(20),
                ),
                    child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    _corpoNodoForma(n, sel),
                    if (n.temDescricao)
                      Positioned(
                        right: 0,
                        top: 0,
                        child: MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: Tooltip(
                            message: n.descricaoModo == FluxoDescricaoModo.checklist
                                ? 'Duplo toque: ver itens da lista'
                                : 'Duplo toque: ver texto completo',
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onDoubleTap: () => _mostrarDescricaoNodo(n),
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: Colors.amber.shade100,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Icon(
                                  n.descricaoModo == FluxoDescricaoModo.checklist
                                      ? Icons.checklist
                                      : Icons.notes,
                                  size: 14,
                                  color: const Color(0xFF5D4037),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Material(
              color: Theme.of(context).colorScheme.surfaceContainerHigh.withValues(alpha: 0.98),
              borderRadius: BorderRadius.circular(6),
              clipBehavior: Clip.antiAlias,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    tooltip: 'Editar nó',
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    onPressed: _podeEditar ? () => unawaited(_editarNodo(n)) : null,
                  ),
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    tooltip: 'Ligar a outro nó: depois toque no destino',
                    icon: Icon(
                      Icons.add_link,
                      size: 18,
                      color: origemLig ? const Color(0xFFFF6F00) : const Color(0xFF0D47A1),
                    ),
                    onPressed: _podeEditar ? () => _iniciarLigacaoDesteNodo(n) : null,
                  ),
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                    onPressed: _podeEditar
                        ? () {
                            showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Remover nó?'),
                                content: const Text('As ligações ligadas a ele serão apagadas.'),
                                actions: [
                                  TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
                                  FilledButton(
                                    onPressed: () {
                                      _removerNodo(n);
                                      Navigator.pop(ctx);
                                    },
                                    child: const Text('Remover'),
                                  ),
                                ],
                              ),
                            );
                          }
                        : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LozangoClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) {
    return Path()
      ..moveTo(s.width / 2, 0)
      ..lineTo(s.width, s.height / 2)
      ..lineTo(s.width / 2, s.height)
      ..lineTo(0, s.height / 2)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _ConvidarUsuarioFluxoDialog extends StatefulWidget {
  const _ConvidarUsuarioFluxoDialog({
    required this.moduloTitulo,
    required this.buscar,
  });

  final String moduloTitulo;
  final Future<List<UsuarioModel>> Function(String filtro) buscar;

  @override
  State<_ConvidarUsuarioFluxoDialog> createState() => _ConvidarUsuarioFluxoDialogState();
}

class _ConvidarUsuarioFluxoDialogState extends State<_ConvidarUsuarioFluxoDialog> {
  final _c = TextEditingController();
  List<UsuarioModel> _lista = [];
  bool _load = false;

  @override
  void initState() {
    super.initState();
    _c.addListener(_onQ);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_onQ());
    });
  }

  Future<void> _onQ() async {
    setState(() => _load = true);
    try {
      final l = await widget.buscar(_c.text);
      if (mounted) {
        setState(() {
          _lista = l;
          _load = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _lista = [];
          _load = false;
        });
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text('Não foi possível carregar a lista: $e')),
        );
      }
    }
  }

  @override
  void dispose() {
    _c.removeListener(_onQ);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Adicionar à equipe'),
      content: SizedBox(
        width: 400,
        height: 320,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Somente quem já tem acesso ao módulo «${widget.moduloTitulo}» (cadastro aprovado e ativo). '
              'Para editar o diagrama, o login da pessoa deve usar o mesmo identificador do cadastro.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _c,
              decoration: const InputDecoration(
                labelText: 'Buscar por nome',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            if (_load) const LinearProgressIndicator(),
            Expanded(
              child: ListView(
                children: [
                  if (!_load && _lista.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        'Nenhuma pessoa disponível. Verifique se o colaborador tem o módulo liberado e cadastro aprovado e ativo.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                      ),
                    ),
                  for (final u in _lista)
                    if (u.id != null)
                      ListTile(
                        title: Text(u.nome),
                        onTap: () => Navigator.pop(context, u.id!),
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar')),
      ],
    );
  }
}

class _LegendaCores extends StatelessWidget {
  const _LegendaCores({
    required this.ultimaSync,
    required this.snapOn,
    required this.onEixoA,
    required this.onEixoB,
    this.mostrarBotoesEixo = true,
  });

  final DateTime? ultimaSync;
  final bool snapOn;
  final VoidCallback onEixoA;
  final VoidCallback onEixoB;
  final bool mostrarBotoesEixo;

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('dd/MM/yy HH:mm');
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Wrap(
          spacing: 16,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _leg(context, 'Neutro', const Color(0xFF1565C0)),
            _leg(context, 'Sim', const Color(0xFF2E7D32)),
            _leg(context, 'Não', const Color(0xFFC62828)),
            Text('Snap: ${snapOn ? '16px' : 'off'}', style: Theme.of(context).textTheme.labelSmall),
            if (mostrarBotoesEixo) ...[
              TextButton(
                onPressed: onEixoA,
                child: const Text('Eixo A (≈30°)'),
              ),
              TextButton(
                onPressed: onEixoB,
                child: const Text('Eixo B (≈30°)'),
              ),
            ],
            Text(
              'Última gravação: ${ultimaSync == null ? '—' : fmt.format(ultimaSync!.toLocal())}',
              style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.outline),
            ),
            Text(
              'Toque duas vezes para editar (tipo, descrição, pasta) · Arraste para posicionar',
              style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.outline),
            ),
          ],
        ),
      ),
    );
  }

  Widget _leg(BuildContext c, String t, Color col) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 18, height: 4, color: col),
        const SizedBox(width: 6),
        Text(t, style: Theme.of(c).textTheme.labelMedium),
      ],
    );
  }
}
