import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../modules/catmed/models/catmed_model.dart';
import '../../../../modules/catmed/repositories/catmed_repository.dart';
import '../../../../modules/sigtap/models/procedimento_model.dart';
import '../../../../modules/sigtap/repositories/procedimento_repository.dart';
import '../../utils/medicamento_busca_inteligente.dart';

/// Item escolhido na busca unificada: CATMED, SIGTAP ou cadastro manual (não padronizado).
class LiminarMedicamentoBuscaPick {
  LiminarMedicamentoBuscaPick._(this.catmed, this.sigtap, this.nomeCadastroManualNaoPadronizado);

  LiminarMedicamentoBuscaPick.catmed(CatmedModel m) : this._(m, null, null);

  LiminarMedicamentoBuscaPick.sigtap(ProcedimentoSigtapModel p) : this._(null, p, null);

  /// Fora do CATMED/SIGTAP — exige revisão por técnico da área.
  factory LiminarMedicamentoBuscaPick.manualNaoPadronizado(String nome) {
    final t = nome.trim();
    if (t.isEmpty) {
      throw ArgumentError.value(nome, 'nome', 'descrição do medicamento não pode ser vazia');
    }
    return LiminarMedicamentoBuscaPick._(null, null, t);
  }

  final CatmedModel? catmed;
  final ProcedimentoSigtapModel? sigtap;
  final String? nomeCadastroManualNaoPadronizado;
}

/// Busca avançada em paralelo: **CATMED (SIAG)** e **SIGTAP grupo 06 (medicamentos)**.
Future<LiminarMedicamentoBuscaPick?> showLiminarMedicamentoBuscaUnificadaDialog(
  BuildContext context,
) {
  return showDialog<LiminarMedicamentoBuscaPick>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      final w = (MediaQuery.sizeOf(ctx).width - 32).clamp(280.0, 560.0);
      final h = (MediaQuery.sizeOf(ctx).height * 0.88).clamp(360.0, 760.0);
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: SizedBox(
          width: w,
          height: h,
          child: const _LiminarMedicamentoBuscaUnificadaBody(),
        ),
      );
    },
  );
}

class _LiminarMedicamentoBuscaUnificadaBody extends StatefulWidget {
  const _LiminarMedicamentoBuscaUnificadaBody();

  @override
  State<_LiminarMedicamentoBuscaUnificadaBody> createState() =>
      _LiminarMedicamentoBuscaUnificadaBodyState();
}

class _LiminarMedicamentoBuscaUnificadaBodyState extends State<_LiminarMedicamentoBuscaUnificadaBody> {
  static const _coGrupoMedicamentos = '06';

  final _catmedRepo = CatmedRepository();
  final _sigtapRepo = ProcedimentoRepository();
  final _supabase = Supabase.instance.client;
  final _searchController = TextEditingController();

  List<Map<String, dynamic>> _grupos = [];
  List<Map<String, dynamic>> _subGrupos = [];
  List<Map<String, dynamic>> _formas = [];

  String? _subGrupo;
  String? _forma;

  List<CatmedModel> _catmed = [];
  List<ProcedimentoSigtapModel> _sigtap = [];
  bool _loading = true;
  String? _avisoCatmed;
  String? _avisoSigtap;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _iniciar();
  }

  Future<void> _iniciar() async {
    await _carregarGrupos();
    if (!mounted) return;
    await _carregarSubGrupos(_coGrupoMedicamentos);
    if (mounted) _carregar();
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

  String _rotuloGrupo06() {
    for (final g in _grupos) {
      if ((g['co_grupo']?.toString() ?? '') == _coGrupoMedicamentos) {
        return '$_coGrupoMedicamentos · ${g['no_grupo'] ?? 'Medicamentos'}';
      }
    }
    return '$_coGrupoMedicamentos · Medicamentos (SIGTAP)';
  }

  Future<void> _carregarGrupos() async {
    try {
      final response =
          await _supabase.from('sigtap_grupo').select('co_grupo, no_grupo').order('co_grupo');
      if (mounted) {
        setState(() => _grupos = List<Map<String, dynamic>>.from(response as List));
      }
    } catch (e) {
      debugPrint('sigtap grupos (unificada): $e');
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
      }
    } catch (e) {
      debugPrint('sigtap subgrupos (unificada): $e');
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
      }
    } catch (e) {
      debugPrint('sigtap formas (unificada): $e');
    }
  }

  Future<void> _carregar() async {
    setState(() {
      _loading = true;
      _avisoCatmed = null;
      _avisoSigtap = null;
    });
    final termo = _searchController.text.trim();

    var cm = <CatmedModel>[];
    var sp = <ProcedimentoSigtapModel>[];
    String? errC;
    String? errS;

    try {
      if (termo.isEmpty) {
        cm = await _catmedRepo.getMedicamentos(
          termoBusca: null,
          statusFiltro: 'Ativo',
          limite: 60,
          offset: 0,
        );
      } else {
        final reqs = MedicamentoBuscaInteligente.tokensParaRequisicao(termo);
        final map = <String, CatmedModel>{};
        for (final t in reqs) {
          final part = await _catmedRepo.getMedicamentos(
            termoBusca: t,
            statusFiltro: 'Ativo',
            limite: 150,
            offset: 0,
          );
          for (final m in part) {
            map[m.codigoSiag] = m;
          }
        }
        cm = map.values.where((m) => MedicamentoBuscaInteligente.catmedCombina(m, termo)).toList()
          ..sort(MedicamentoBuscaInteligente.compararCatmed);
        if (cm.length > 120) cm = cm.sublist(0, 120);
      }
    } catch (e, st) {
      debugPrint('catmed (busca unificada): $e\n$st');
      errC = 'Não foi possível consultar o CATMED.';
    }

    try {
      if (termo.isEmpty) {
        sp = await _sigtapRepo.getProcedimentos(
          termoBusca: null,
          grupo: _coGrupoMedicamentos,
          subGrupo: _subGrupo,
          formaOrganizacao: _forma,
          limite: 60,
          offset: 0,
        );
      } else {
        final reqs = MedicamentoBuscaInteligente.tokensParaRequisicao(termo);
        final map = <String, ProcedimentoSigtapModel>{};
        for (final t in reqs) {
          final part = await _sigtapRepo.getProcedimentos(
            termoBusca: t,
            grupo: _coGrupoMedicamentos,
            subGrupo: _subGrupo,
            formaOrganizacao: _forma,
            limite: 150,
            offset: 0,
          );
          for (final p in part) {
            map[p.coProcedimento] = p;
          }
        }
        sp = map.values.where((p) => MedicamentoBuscaInteligente.sigtapCombina(p, termo)).toList()
          ..sort(MedicamentoBuscaInteligente.compararSigtap);
        if (sp.length > 120) sp = sp.sublist(0, 120);
      }
    } catch (e, st) {
      debugPrint('sigtap (busca unificada): $e\n$st');
      errS = 'Não foi possível consultar o SIGTAP.';
    }

    if (!mounted) return;
    setState(() {
      _catmed = cm;
      _sigtap = sp;
      _avisoCatmed = errC;
      _avisoSigtap = errS;
      _loading = false;
    });
  }

  bool get _semResultadosBusca =>
      !_loading &&
      _catmed.isEmpty &&
      _sigtap.isEmpty &&
      _avisoCatmed == null &&
      _avisoSigtap == null;

  Future<void> _abrirCadastroManualNaoPadronizado() async {
    final ctrl = TextEditingController(text: _searchController.text.trim());
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cadastro manual de medicamento'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.warning_amber_rounded, color: Colors.orange.shade800, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Este item não consta no CATMED nem no SIGTAP. Será marcado como '
                        'não padronizado e merece atenção de um técnico da área para homologação.',
                        style: TextStyle(fontSize: 13, height: 1.35, color: Colors.grey.shade900),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: ctrl,
                autofocus: true,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Nome ou descrição do medicamento',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              if (ctrl.text.trim().isEmpty) return;
              Navigator.pop(ctx, true);
            },
            child: const Text('Incluir'),
          ),
        ],
      ),
    );
    final nome = ctrl.text.trim();
    ctrl.dispose();
    if (!mounted || ok != true || nome.isEmpty) return;
    Navigator.pop(context, LiminarMedicamentoBuscaPick.manualNaoPadronizado(nome));
  }

  Widget _secaoTitulo(String texto, {required Color cor}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: cor.withValues(alpha: 0.12),
      child: Text(
        texto,
        style: TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 13,
          color: cor.withValues(alpha: 0.95),
        ),
      ),
    );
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
                  'Medicamentos — busca unificada',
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
            'CATMED (SIAG) e SIGTAP grupo 06. Vários termos funcionam em conjunto (ex.: dipirona 500). '
            'A busca ignora maiúsculas, acentuação e diferenças como 500 mg / 500mg. '
            'Refine o SIGTAP por subgrupo e forma.',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade700, height: 1.35),
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Grupo SIGTAP',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            child: Text(
              _rotuloGrupo06(),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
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
              labelText: 'Sub-Grupo (SIGTAP)',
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
            onChanged: (v) {
              setState(() {
                _subGrupo = v;
                _forma = null;
                _formas = [];
              });
              if (v != null) {
                _carregarFormas(_coGrupoMedicamentos, v).then((_) {
                  if (mounted) _carregar();
                });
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
              labelText: 'Forma de organização (SIGTAP)',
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
              labelText: 'Código ou nome — vários termos (CATMED e SIGTAP)',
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
              : ListView(
                  padding: const EdgeInsets.only(bottom: 8),
                  children: [
                    if (_semResultadosBusca) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        child: Card(
                          elevation: 0,
                          color: Colors.orange.shade50,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: BorderSide(color: Colors.orange.shade200),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.info_outline, color: Colors.orange.shade900, size: 22),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Nenhum resultado nas bases oficiais',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: Colors.orange.shade900,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Se o medicamento for indispensável à solicitação, você pode cadastrar '
                                  'uma descrição manual. O sistema marcará como não padronizado para revisão técnica.',
                                  style: TextStyle(fontSize: 12, height: 1.35, color: Colors.grey.shade800),
                                ),
                                const SizedBox(height: 10),
                                OutlinedButton.icon(
                                  onPressed: _abrirCadastroManualNaoPadronizado,
                                  icon: const Icon(Icons.edit_note_outlined, size: 20),
                                  label: const Text('Cadastrar descrição manual (não padronizado)'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                    _secaoTitulo('CATMED (SIAG)', cor: Colors.teal.shade700),
                    if (_avisoCatmed != null)
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(_avisoCatmed!, style: TextStyle(color: Colors.red.shade800)),
                      )
                    else if (_catmed.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          'Nenhum item no CATMED com os filtros atuais.',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      )
                    else
                      ..._catmed.map(
                        (m) => ListTile(
                          leading: Icon(Icons.local_pharmacy_outlined, color: Colors.teal.shade700),
                          title: Text(
                            (m.descritivoTecnico ?? '').trim().isEmpty
                                ? m.codigoSiag
                                : m.descritivoTecnico!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text('SIAG ${m.codigoSiag} · CATMED'),
                          onTap: () => Navigator.pop(context, LiminarMedicamentoBuscaPick.catmed(m)),
                        ),
                      ),
                    _secaoTitulo('SIGTAP — grupo 06 (Medicamentos)', cor: Colors.blue.shade800),
                    if (_avisoSigtap != null)
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(_avisoSigtap!, style: TextStyle(color: Colors.red.shade800)),
                      )
                    else if (_sigtap.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          'Nenhum procedimento SIGTAP com os filtros atuais.',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      )
                    else
                      ..._sigtap.map(
                        (p) => ListTile(
                          leading: Icon(Icons.medication_outlined, color: Colors.blue.shade800),
                          title: Text(
                            p.noProcedimento,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text('Código ${p.coProcedimento} · SIGTAP'),
                          onTap: () => Navigator.pop(context, LiminarMedicamentoBuscaPick.sigtap(p)),
                        ),
                      ),
                  ],
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!_loading)
                TextButton.icon(
                  onPressed: _abrirCadastroManualNaoPadronizado,
                  icon: Icon(Icons.warning_amber_outlined, size: 20, color: Colors.orange.shade800),
                  label: Text(
                    'Cadastro manual (não padronizado — revisão técnica)',
                    style: TextStyle(color: Colors.orange.shade900),
                  ),
                ),
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
            ],
          ),
        ),
      ],
    );
  }
}
