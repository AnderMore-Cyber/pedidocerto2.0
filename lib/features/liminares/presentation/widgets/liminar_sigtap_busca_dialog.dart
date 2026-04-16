import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../modules/sigtap/models/procedimento_model.dart';
import '../../../../modules/sigtap/repositories/procedimento_repository.dart';

/// Busca avançada SIGTAP (grupo → subgrupo → forma + código/nome), alinhada ao cadastro SIGTAP do app.
/// Com [medicamentosApenas], restringe ao **grupo 06 — Medicamentos** (tabela de medicamentos SIGTAP).
Future<ProcedimentoSigtapModel?> showLiminarSigtapBuscaDialog(
  BuildContext context, {
  bool medicamentosApenas = false,
}) {
  return showDialog<ProcedimentoSigtapModel>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      final w = (MediaQuery.sizeOf(ctx).width - 32).clamp(280.0, 560.0);
      final h = (MediaQuery.sizeOf(ctx).height * 0.85).clamp(320.0, 720.0);
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: SizedBox(
          width: w,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: h),
            child: _LiminarSigtapBuscaBody(medicamentosApenas: medicamentosApenas),
          ),
        ),
      );
    },
  );
}

class _LiminarSigtapBuscaBody extends StatefulWidget {
  const _LiminarSigtapBuscaBody({this.medicamentosApenas = false});

  final bool medicamentosApenas;

  @override
  State<_LiminarSigtapBuscaBody> createState() => _LiminarSigtapBuscaBodyState();
}

class _LiminarSigtapBuscaBodyState extends State<_LiminarSigtapBuscaBody> {
  final _repo = ProcedimentoRepository();
  final _supabase = Supabase.instance.client;
  final _searchController = TextEditingController();

  List<Map<String, dynamic>> _grupos = [];
  List<Map<String, dynamic>> _subGrupos = [];
  List<Map<String, dynamic>> _formas = [];

  String? _grupo;
  String? _subGrupo;
  String? _forma;

  List<ProcedimentoSigtapModel> _itens = [];
  bool _loading = true;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    if (widget.medicamentosApenas) {
      _grupo = '06';
      _iniciarModoMedicamentos();
    } else {
      _carregarGrupos();
      _carregar();
    }
  }

  Future<void> _iniciarModoMedicamentos() async {
    await _carregarGrupos();
    if (!mounted) return;
    await _carregarSubGrupos('06');
    if (mounted) _carregar();
  }

  String _rotuloGrupo06() {
    for (final g in _grupos) {
      if ((g['co_grupo']?.toString() ?? '') == '06') {
        return '06 · ${g['no_grupo'] ?? 'Medicamentos'}';
      }
    }
    return '06 · Medicamentos (SIGTAP)';
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) _carregar();
    });
  }

  Future<void> _carregarGrupos() async {
    try {
      final response = await _supabase.from('sigtap_grupo').select('co_grupo, no_grupo').order('co_grupo');
      if (mounted) {
        setState(() => _grupos = List<Map<String, dynamic>>.from(response as List));
      }
    } catch (e) {
      debugPrint('sigtap grupos: $e');
    }
  }

  Future<void> _carregarSubGrupos(String coGrupo) async {
    try {
      final response = await _supabase
          .from('sigtap_sub_grupo')
          .select('co_sub_grupo, no_sub_grupo')
          .eq('co_grupo', coGrupo)
          .order('co_sub_grupo');
      if (mounted) {
        setState(() {
          _subGrupos = List<Map<String, dynamic>>.from(response as List);
          _subGrupo = null;
          _formas = [];
          _forma = null;
        });
        _carregar();
      }
    } catch (e) {
      debugPrint('sigtap subgrupos: $e');
    }
  }

  Future<void> _carregarFormas(String coGrupo, String coSub) async {
    try {
      final response = await _supabase
          .from('sigtap_forma_organizacao')
          .select('co_forma_organizacao, no_forma_organizacao')
          .eq('co_grupo', coGrupo)
          .eq('co_sub_grupo', coSub)
          .order('co_forma_organizacao');
      if (mounted) {
        setState(() {
          _formas = List<Map<String, dynamic>>.from(response as List);
          _forma = null;
        });
        _carregar();
      }
    } catch (e) {
      debugPrint('sigtap formas: $e');
    }
  }

  Future<void> _carregar() async {
    setState(() => _loading = true);
    final termo = _searchController.text.trim();
    try {
      final list = await _repo.getProcedimentos(
        termoBusca: termo.isEmpty ? null : termo,
        grupo: _grupo,
        subGrupo: _subGrupo,
        formaOrganizacao: _forma,
        limite: 80,
      );
      if (mounted) {
        setState(() {
          _itens = list;
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('sigtap procedimentos: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.medicamentosApenas
                      ? 'Medicamento (SIGTAP — grupo 06)'
                      : 'Pesquisar procedimento (SIGTAP)',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            widget.medicamentosApenas
                ? 'Grupo fixo 06 (Medicamentos). Refine por subgrupo, forma e busca por código ou nome.'
                : 'Use a hierarquia (grupo, subgrupo, forma) e/ou código ou nome.',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: widget.medicamentosApenas
              ? InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Grupo',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  child: Text(
                    _rotuloGrupo06(),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                )
              : DropdownButtonFormField<String>(
                  key: ValueKey<String?>(_grupo),
                  initialValue: _grupo,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Grupo',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem<String>(value: null, child: Text('Todos')),
                    ..._grupos.map(
                      (g) => DropdownMenuItem<String>(
                        value: g['co_grupo']?.toString(),
                        child: Text(
                          '${g['co_grupo']} · ${g['no_grupo']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (v) {
                    setState(() {
                      _grupo = v;
                      _subGrupo = null;
                      _forma = null;
                      _subGrupos = [];
                      _formas = [];
                    });
                    if (v != null) {
                      _carregarSubGrupos(v);
                    } else {
                      _carregar();
                    }
                  },
                ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: DropdownButtonFormField<String>(
            key: ValueKey<String?>(_subGrupo),
            initialValue: _subGrupo,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Sub-Grupo',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: [
              const DropdownMenuItem<String>(value: null, child: Text('Todos')),
              ..._subGrupos.map(
                (g) => DropdownMenuItem<String>(
                  value: g['co_sub_grupo']?.toString(),
                  child: Text(
                    '${g['co_sub_grupo']} · ${g['no_sub_grupo']}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
            onChanged: _grupo == null
                ? null
                : (v) {
                    setState(() {
                      _subGrupo = v;
                      _forma = null;
                      _formas = [];
                    });
                    if (v != null && _grupo != null) {
                      _carregarFormas(_grupo!, v);
                    } else {
                      _carregar();
                    }
                  },
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: DropdownButtonFormField<String>(
            key: ValueKey<String?>(_forma),
            initialValue: _forma,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Forma de organização',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: [
              const DropdownMenuItem<String>(value: null, child: Text('Todas')),
              ..._formas.map(
                (g) => DropdownMenuItem<String>(
                  value: g['co_forma_organizacao']?.toString(),
                  child: Text(
                    '${g['co_forma_organizacao']} · ${g['no_forma_organizacao']}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
            onChanged: _subGrupo == null
                ? null
                : (v) {
                    setState(() => _forma = v);
                    _carregar();
                  },
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _searchController,
            decoration: const InputDecoration(
              labelText: 'Código ou nome do procedimento',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
              filled: true,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _itens.isEmpty
                  ? Center(
                      child: Text(
                        'Nenhum procedimento encontrado.',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _itens.length,
                      itemBuilder: (context, i) {
                        final p = _itens[i];
                        return ListTile(
                          title: Text(p.noProcedimento, maxLines: 2, overflow: TextOverflow.ellipsis),
                          subtitle: Text('Código: ${p.coProcedimento}'),
                          onTap: () => Navigator.pop(context, p),
                        );
                      },
                    ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        ),
      ],
    );
  }
}
