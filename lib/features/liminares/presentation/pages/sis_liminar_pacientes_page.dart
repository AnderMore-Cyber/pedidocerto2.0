import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../data/liminares_repository.dart';
import '../../domain/liminar_models.dart';
import '../../domain/liminar_pacientes_kpi.dart';
import '../cadastro_paciente_liminar_dialog.dart';
import '../sis_liminar_theme.dart';

/// Cadastro central de pacientes (`liminar_pacientes`): busca, inclusão e edição.
class SisLiminarPacientesPage extends StatefulWidget {
  const SisLiminarPacientesPage({super.key, required this.repo});

  final LiminaresRepository repo;

  @override
  State<SisLiminarPacientesPage> createState() =>
      _SisLiminarPacientesPageState();
}

class _SisLiminarPacientesPageState extends State<SisLiminarPacientesPage> {
  final _busca = TextEditingController();
  final _buscaNomePartes = TextEditingController();
  List<LiminarPaciente> _universo = [];
  LiminarPacientesKpiResumo? _kpi;
  /// Instantâneo UTC do último carregamento de KPI (estável no JSON até o próximo refresh).
  DateTime? _kpiEnvelopeGeradoEmUtc;
  PacienteFiltroKpiSexo _filtroSexoKpi = PacienteFiltroKpiSexo.todos;
  PacienteFiltroKpiFaixa _filtroFaixaKpi = PacienteFiltroKpiFaixa.todos;
  int _totalFiltrado = 0;
  List<LiminarPaciente> _lista = [];
  /// KPI inicial (leve no Supabase) sem carregar a tabela até «Buscar».
  bool _carregandoKpi = true;
  bool _carregandoLista = false;
  bool _listaAtiva = false;
  String? _erro;
  int _paginaAtual = 0;
  static const int _itensPorPagina = 25;
  LiminarPacientesListagemOrdem _ordem =
      LiminarPacientesListagemOrdem.atualizacaoRecente;
  bool _temMaisPaginas = false;

  static final _df = DateFormat('dd/MM/yyyy', 'pt_BR');

  @override
  void initState() {
    super.initState();
    _carregarKpiInicial();
  }

  @override
  void dispose() {
    _busca.dispose();
    _buscaNomePartes.dispose();
    super.dispose();
  }

  void _aplicarPartesNomeAoCampoBusca() {
    final parts = <String>[];
    for (final line in _buscaNomePartes.text.split(RegExp(r'[\r\n,;]+'))) {
      final t = line.trim();
      if (t.isNotEmpty) parts.add(t);
    }
    if (parts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Informe ao menos uma palavra ou trecho do nome.'),
        ),
      );
      return;
    }
    setState(() {
      _busca.text = parts.join(' ');
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Busca definida: ${parts.length} ${parts.length == 1 ? 'termo' : 'termos'} (todos devem aparecer no nome).',
        ),
      ),
    );
  }

  static String _rotuloOrdem(LiminarPacientesListagemOrdem o) {
    switch (o) {
      case LiminarPacientesListagemOrdem.nomeAZ:
        return 'Nome (A–Z)';
      case LiminarPacientesListagemOrdem.nomeZA:
        return 'Nome (Z–A)';
      case LiminarPacientesListagemOrdem.atualizacaoRecente:
        return 'Mais recentes';
    }
  }

  Future<void> _carregarKpiInicial() async {
    setState(() {
      _carregandoKpi = true;
      _erro = null;
    });
    try {
      final k = await widget.repo.carregarResumoKpiPacientesLiminar(null);
      if (!mounted) return;
      setState(() {
        _kpi = k;
        _kpiEnvelopeGeradoEmUtc = DateTime.now().toUtc();
        _carregandoKpi = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erro = '$e';
        _carregandoKpi = false;
        _kpi = null;
        _kpiEnvelopeGeradoEmUtc = null;
      });
    }
  }

  Future<void> _recarregarLista({bool zerarPagina = false}) async {
    if (zerarPagina) {
      setState(() {
        _paginaAtual = 0;
        _filtroSexoKpi = PacienteFiltroKpiSexo.todos;
        _filtroFaixaKpi = PacienteFiltroKpiFaixa.todos;
        _listaAtiva = true;
        _carregandoLista = true;
        _erro = null;
      });
    } else {
      setState(() {
        _carregandoLista = true;
        _erro = null;
      });
    }
    try {
      final u = await widget.repo.carregarUniversoPacientesLiminar(
        _busca.text.trim().isEmpty ? null : _busca.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _universo = u;
        _kpi = LiminarPacientesKpiResumo.calcular(u);
        _kpiEnvelopeGeradoEmUtc = DateTime.now().toUtc();
        _carregandoLista = false;
        _aplicarRecorteInterno();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erro = '$e';
        _carregandoLista = false;
        _universo = [];
        _kpi = null;
        _kpiEnvelopeGeradoEmUtc = null;
        _lista = [];
        _totalFiltrado = 0;
        _temMaisPaginas = false;
      });
    }
  }

  void _aplicarRecorteInterno() {
    if (_universo.isEmpty) {
      _lista = [];
      _totalFiltrado = 0;
      _temMaisPaginas = false;
      return;
    }
    final filtrados = _universo
        .where((p) => liminarPacientePassaFiltrosKpi(
              p,
              sexo: _filtroSexoKpi,
              faixa: _filtroFaixaKpi,
            ))
        .toList();
    ordenarLiminarPacientesInPlace(filtrados, _ordem);
    _totalFiltrado = filtrados.length;
    if (_totalFiltrado == 0) {
      _lista = [];
      _temMaisPaginas = false;
      return;
    }
    final maxPage = (_totalFiltrado - 1) ~/ _itensPorPagina;
    if (_paginaAtual > maxPage) _paginaAtual = maxPage;
    final start = _paginaAtual * _itensPorPagina;
    final end = math.min(start + _itensPorPagina, filtrados.length);
    _lista = filtrados.sublist(start, end);
    _temMaisPaginas = end < filtrados.length;
  }

  Map<String, dynamic> _kpiEnvelopeJson(LiminarPacientesKpiResumo k) {
    final gerado = _kpiEnvelopeGeradoEmUtc ?? DateTime.now().toUtc();
    return <String, dynamic>{
      'schema_version': 1,
      'gerado_em': gerado.toIso8601String(),
      'contexto': !_listaAtiva
          ? 'total_geral_antes_da_tabela'
          : (_busca.text.trim().isEmpty
              ? 'universo_completo_apos_buscar'
              : 'recorte_texto_busca'),
      if (_busca.text.trim().isNotEmpty) 'texto_busca': _busca.text.trim(),
      'contagens': k.toJson(),
    };
  }

  Widget _painelKpi(ThemeData theme) {
    final k = _kpi;
    if (k == null) return const SizedBox.shrink();
    final filtroBusca = _busca.text.trim().isNotEmpty;
    final chipsHabilitados = _listaAtiva && !_carregandoLista;
    final jsonKpi = const JsonEncoder.withIndent('  ')
        .convert(_kpiEnvelopeJson(k));
    final monoJson = TextStyle(
      fontFamily: 'uiMonospace',
      fontFeatures: const [FontFeature.tabularFigures()],
      fontSize: 12,
      height: 1.45,
      color: theme.colorScheme.onSurface.withValues(alpha: 0.88),
    );

    Widget linhaSexo() => Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: Text('Todos (${k.total})'),
              selected: _filtroSexoKpi == PacienteFiltroKpiSexo.todos,
              onSelected: chipsHabilitados
                  ? (_) => setState(() {
                        _filtroSexoKpi = PacienteFiltroKpiSexo.todos;
                        _paginaAtual = 0;
                        _aplicarRecorteInterno();
                      })
                  : null,
            ),
            ChoiceChip(
              label: Text('Masculino (${k.masculino})'),
              selected: _filtroSexoKpi == PacienteFiltroKpiSexo.masculino,
              onSelected: chipsHabilitados
                  ? (_) => setState(() {
                        _filtroSexoKpi = PacienteFiltroKpiSexo.masculino;
                        _paginaAtual = 0;
                        _aplicarRecorteInterno();
                      })
                  : null,
            ),
            ChoiceChip(
              label: Text('Feminino (${k.feminino})'),
              selected: _filtroSexoKpi == PacienteFiltroKpiSexo.feminino,
              onSelected: chipsHabilitados
                  ? (_) => setState(() {
                        _filtroSexoKpi = PacienteFiltroKpiSexo.feminino;
                        _paginaAtual = 0;
                        _aplicarRecorteInterno();
                      })
                  : null,
            ),
            ChoiceChip(
              label: Text('Sexo não informado (${k.sexoNaoInformado})'),
              selected: _filtroSexoKpi == PacienteFiltroKpiSexo.naoInformado,
              onSelected: chipsHabilitados
                  ? (_) => setState(() {
                        _filtroSexoKpi = PacienteFiltroKpiSexo.naoInformado;
                        _paginaAtual = 0;
                        _aplicarRecorteInterno();
                      })
                  : null,
            ),
          ],
        );
    Widget linhaFaixa() => Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: Text('Todas (${k.total})'),
              selected: _filtroFaixaKpi == PacienteFiltroKpiFaixa.todos,
              onSelected: chipsHabilitados
                  ? (_) => setState(() {
                        _filtroFaixaKpi = PacienteFiltroKpiFaixa.todos;
                        _paginaAtual = 0;
                        _aplicarRecorteInterno();
                      })
                  : null,
            ),
            ChoiceChip(
              label: Text('Criança (${k.crianca})'),
              selected: _filtroFaixaKpi == PacienteFiltroKpiFaixa.crianca,
              onSelected: chipsHabilitados
                  ? (_) => setState(() {
                        _filtroFaixaKpi = PacienteFiltroKpiFaixa.crianca;
                        _paginaAtual = 0;
                        _aplicarRecorteInterno();
                      })
                  : null,
            ),
            ChoiceChip(
              label: Text('Adolescente (${k.adolescente})'),
              selected: _filtroFaixaKpi == PacienteFiltroKpiFaixa.adolescente,
              onSelected: chipsHabilitados
                  ? (_) => setState(() {
                        _filtroFaixaKpi = PacienteFiltroKpiFaixa.adolescente;
                        _paginaAtual = 0;
                        _aplicarRecorteInterno();
                      })
                  : null,
            ),
            ChoiceChip(
              label: Text('Adulto (${k.adulto})'),
              selected: _filtroFaixaKpi == PacienteFiltroKpiFaixa.adulto,
              onSelected: chipsHabilitados
                  ? (_) => setState(() {
                        _filtroFaixaKpi = PacienteFiltroKpiFaixa.adulto;
                        _paginaAtual = 0;
                        _aplicarRecorteInterno();
                      })
                  : null,
            ),
            ChoiceChip(
              label: Text('Idoso (${k.idoso})'),
              selected: _filtroFaixaKpi == PacienteFiltroKpiFaixa.idoso,
              onSelected: chipsHabilitados
                  ? (_) => setState(() {
                        _filtroFaixaKpi = PacienteFiltroKpiFaixa.idoso;
                        _paginaAtual = 0;
                        _aplicarRecorteInterno();
                      })
                  : null,
            ),
            ChoiceChip(
              label: Text('Sem DN/faixa (${k.cadastroIncompleto})'),
              selected:
                  _filtroFaixaKpi == PacienteFiltroKpiFaixa.cadastroIncompleto,
              onSelected: chipsHabilitados
                  ? (_) => setState(() {
                        _filtroFaixaKpi = PacienteFiltroKpiFaixa.cadastroIncompleto;
                        _paginaAtual = 0;
                        _aplicarRecorteInterno();
                      })
                  : null,
            ),
          ],
        );
    return Material(
      color: SisLiminarTheme.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: SisLiminarTheme.primaryBlue.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.insights_rounded,
                    size: 22,
                    color: SisLiminarTheme.primaryBlue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Indicadores do recorte',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.2),
                  ),
                ),
                IconButton(
                  tooltip: 'Copiar JSON (auditoria)',
                  icon: const Icon(Icons.copy_all_outlined, size: 22),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: jsonKpi));
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('JSON copiado.')),
                    );
                  },
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            if (!_listaAtiva)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Carregue a tabela com «Buscar». Os filtros abaixo refinam a lista após o carregamento.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ),
            if (filtroBusca && _listaAtiva)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Números abaixo refletem a busca atual. Limpe o campo e busque de novo para o total geral.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ),
            const SizedBox(height: 14),
            _PacienteKpiHeroCard(total: k.total, theme: theme),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, bc) {
                final n = bc.maxWidth >= 900 ? 4 : bc.maxWidth >= 520 ? 2 : 1;
                return GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: n,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: n == 1 ? 2.5 : 1.85,
                  children: [
                    _PacienteKpiMiniCard(
                      theme: theme,
                      titulo: 'Masculino',
                      valor: k.masculino,
                      icon: Icons.male_rounded,
                      cor: const Color(0xFF1D4ED8),
                    ),
                    _PacienteKpiMiniCard(
                      theme: theme,
                      titulo: 'Feminino',
                      valor: k.feminino,
                      icon: Icons.female_rounded,
                      cor: const Color(0xFFBE185D),
                    ),
                    _PacienteKpiMiniCard(
                      theme: theme,
                      titulo: 'Sexo não inf.',
                      valor: k.sexoNaoInformado,
                      icon: Icons.person_off_outlined,
                      cor: theme.colorScheme.onSurfaceVariant,
                    ),
                    _PacienteKpiMiniCard(
                      theme: theme,
                      titulo: 'Criança',
                      valor: k.crianca,
                      icon: Icons.child_care_rounded,
                      cor: const Color(0xFF047857),
                    ),
                    _PacienteKpiMiniCard(
                      theme: theme,
                      titulo: 'Adolescente',
                      valor: k.adolescente,
                      icon: Icons.school_outlined,
                      cor: const Color(0xFF0D9488),
                    ),
                    _PacienteKpiMiniCard(
                      theme: theme,
                      titulo: 'Adulto',
                      valor: k.adulto,
                      icon: Icons.work_outline_rounded,
                      cor: const Color(0xFF7C3AED),
                    ),
                    _PacienteKpiMiniCard(
                      theme: theme,
                      titulo: 'Idoso',
                      valor: k.idoso,
                      icon: Icons.elderly_rounded,
                      cor: const Color(0xFFB45309),
                    ),
                    _PacienteKpiMiniCard(
                      theme: theme,
                      titulo: 'Sem DN/faixa',
                      valor: k.cadastroIncompleto,
                      icon: Icons.help_outline_rounded,
                      cor: theme.colorScheme.outline,
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color:
                      theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Refinar lista',
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    chipsHabilitados
                        ? 'Combine sexo e faixa etária sobre os pacientes já carregados.'
                        : 'Disponível após «Buscar».',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Sexo',
                    style: theme.textTheme.labelLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  linhaSexo(),
                  const SizedBox(height: 12),
                  Text(
                    'Faixa etária',
                    style: theme.textTheme.labelLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Por data de nascimento ou faixa cadastrada. «Sem DN/faixa» = sem DN e sem faixa no cadastro.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontSize: 11.5,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 6),
                  linhaFaixa(),
                ],
              ),
            ),
            Theme(
              data: theme.copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                initiallyExpanded: false,
                title: Text(
                  'JSON para auditoria / integração',
                  style: theme.textTheme.labelLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  'Estrutura técnica com schema_version e contagens.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
                children: [
                  Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(maxHeight: 200),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant
                            .withValues(alpha: 0.55),
                      ),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(jsonKpi, style: monoJson),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _abrirCadastroOuEdicao({LiminarPaciente? paciente}) async {
    final r = await showCadastroPacienteLiminarDialog(
      context,
      repo: widget.repo,
      pacienteParaEditar: paciente,
    );
    if (r != null && mounted) {
      if (_listaAtiva) {
        await _recarregarLista(zerarPagina: true);
      } else {
        await _carregarKpiInicial();
      }
    }
  }

  Future<void> _paginaAnterior() async {
    if (_paginaAtual <= 0 || _carregandoLista) return;
    setState(() {
      _paginaAtual--;
      _aplicarRecorteInterno();
    });
  }

  Future<void> _paginaSeguinte() async {
    if (!_temMaisPaginas || _carregandoLista) return;
    setState(() {
      _paginaAtual++;
      _aplicarRecorteInterno();
    });
  }

  static String? _formatarCpfExibicao(String? digitos) {
    final d = digitos?.replaceAll(RegExp(r'\D'), '') ?? '';
    if (d.length != 11) return null;
    return '${d.substring(0, 3)}.${d.substring(3, 6)}.${d.substring(6, 9)}-${d.substring(9)}';
  }

  static String _iniciaisNome(String nome) {
    final p = nome
        .trim()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .take(2)
        .toList();
    if (p.isEmpty) return '?';
    return p.map((e) => e[0].toUpperCase()).join();
  }

  Widget _painelBuscaAvancadaNome(ThemeData theme) {
    return Theme(
      data: theme.copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        initiallyExpanded: false,
        tilePadding: const EdgeInsets.only(top: 2),
        childrenPadding: const EdgeInsets.only(bottom: 8),
        title: Text(
          'Busca avançada por nome',
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          'Cada linha ou trecho separado por vírgula vira um critério (todos devem aparecer no nome, em qualquer ordem).',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            height: 1.35,
          ),
        ),
        children: [
          TextField(
            controller: _buscaNomePartes,
            maxLines: 4,
            decoration: InputDecoration(
              alignLabelWithHint: true,
              filled: true,
              fillColor: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.4),
              hintText:
                  'Ex. (um termo por linha):\nMaria\nSouza',
              hintStyle: TextStyle(
                color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.75),
                height: 1.35,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: theme.colorScheme.outline.withValues(alpha: 0.28),
                ),
              ),
              contentPadding: const EdgeInsets.all(12),
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.tonalIcon(
              onPressed: _aplicarPartesNomeAoCampoBusca,
              icon: const Icon(Icons.join_inner_rounded, size: 20),
              label: const Text('Montar no campo de busca'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _corpoListaInferior(ThemeData theme, bool larguraUso) {
    if (_carregandoKpi) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!_listaAtiva) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.table_rows_outlined,
                size: 52,
                color: Colors.grey.shade400,
              ),
              const SizedBox(height: 14),
              Text(
                'Tabela ainda não carregada',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: Colors.grey.shade800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Use «Buscar» (com ou sem texto) para listar pacientes. Os indicadores acima mostram o panorama geral; depois, refine com os filtros.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.grey.shade600,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (_carregandoLista) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_universo.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.person_search_rounded,
                size: 52, color: Colors.grey.shade400),
            const SizedBox(height: 14),
            Text(
              _busca.text.trim().isEmpty
                  ? 'Nenhum paciente cadastrado.'
                  : 'Nenhum resultado para esta busca.',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium
                  ?.copyWith(color: Colors.grey.shade700),
            ),
          ],
        ),
      );
    }
    if (_totalFiltrado == 0) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.filter_alt_off_outlined,
                size: 52, color: Colors.grey.shade400),
            const SizedBox(height: 14),
            Text(
              'Nenhum paciente corresponde aos indicadores selecionados.',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium
                  ?.copyWith(color: Colors.grey.shade700),
            ),
            const SizedBox(height: 8),
            Text(
              'Toque em «Todos» / «Todas» nos chips de sexo e faixa etária.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: Colors.grey.shade600),
            ),
          ],
        ),
      );
    }
    return Material(
      color: SisLiminarTheme.surface,
      elevation: 0,
      shadowColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.45),
                border: Border(
                  bottom: BorderSide(
                    color: theme.colorScheme.outlineVariant
                        .withValues(alpha: 0.5),
                  ),
                ),
              ),
              child: Row(
                children: [
                  Text(
                    () {
                      final tp = _totalFiltrado <= 0
                          ? 1
                          : ((_totalFiltrado + _itensPorPagina - 1) ~/
                              _itensPorPagina);
                      return 'Página ${_paginaAtual + 1} de $tp · '
                          '$_totalFiltrado no filtro · exibindo ${_lista.length}';
                    }(),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Toque na linha ou em editar para alterar dados',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            if (!larguraUso)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.25),
                  border: Border(
                    bottom: BorderSide(
                      color: theme.colorScheme.outlineVariant
                          .withValues(alpha: 0.4),
                    ),
                  ),
                ),
                child: DefaultTextStyle(
                  style: theme.textTheme.labelSmall!.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurfaceVariant,
                    letterSpacing: 0.3,
                  ),
                  child: const Row(
                    children: [
                      SizedBox(width: 44),
                      Expanded(flex: 3, child: Text('PACIENTE')),
                      Expanded(
                          flex: 4, child: Text('DOCUMENTOS & DADOS')),
                      SizedBox(width: 48),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: 4),
                itemCount: _lista.length,
                separatorBuilder: (_, __) => Divider(
                  height: 1,
                  thickness: 1,
                  color:
                      theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
                ),
                itemBuilder: (context, i) {
                  final p = _lista[i];
                  return _LinhaPaciente(
                    paciente: p,
                    compacto: larguraUso,
                    formatData: _df.format,
                    formatCpf: _formatarCpfExibicao,
                    iniciais: _iniciaisNome(p.nomeCompleto),
                    onOpen: () => _abrirCadastroOuEdicao(paciente: p),
                  );
                },
              ),
            ),
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.35),
                border: Border(
                  top: BorderSide(
                    color: theme.colorScheme.outlineVariant
                        .withValues(alpha: 0.5),
                  ),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    _temMaisPaginas
                        ? 'Há mais resultados na próxima página'
                        : 'Fim da lista nesta busca',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton(
                        onPressed: (_carregandoKpi ||
                                _carregandoLista ||
                                _paginaAtual <= 0)
                            ? null
                            : _paginaAnterior,
                        child: const Text('Anterior'),
                      ),
                      TextButton(
                        onPressed: (_carregandoKpi ||
                                _carregandoLista ||
                                !_temMaisPaginas)
                            ? null
                            : _paginaSeguinte,
                        child: const Text('Próxima'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final larguraJanela = MediaQuery.sizeOf(context).width;
    final larguraUso = larguraJanela < 720;

    return ColoredBox(
      color: SisLiminarTheme.pageBg,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final mw = constraints.maxWidth;
          final mh = constraints.maxHeight;
          final margemH = mw < 600 ? 10.0 : mw < 1100 ? 16.0 : 24.0;
          final larguraConteudo =
              math.min(1720.0, math.max(0.0, mw - margemH * 2));
          return Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: larguraConteudo,
              height: mh.isFinite ? mh : null,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 12, 0, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          SliverToBoxAdapter(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: SisLiminarTheme.sidebarActive
                            .withValues(alpha: 0.12),
                        borderRadius:
                            BorderRadius.circular(SisLiminarTheme.radiusSm),
                      ),
                      child: const Icon(
                        Icons.groups_2_outlined,
                        color: SisLiminarTheme.sidebarActive,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Banco de pacientes',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Cadastro único por CPF/CNS. Alterações aqui atualizam o espelho nas liminares vinculadas (nome, sexo, documento).',
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.4,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Material(
                  color: SisLiminarTheme.surface,
                  elevation: 0,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(SisLiminarTheme.radiusMd),
                    side: BorderSide(
                        color: theme.colorScheme.outlineVariant
                            .withValues(alpha: 0.5)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (larguraUso)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextField(
                                controller: _busca,
                                decoration: InputDecoration(
                                  filled: true,
                                  fillColor: theme
                                      .colorScheme.surfaceContainerHighest
                                      .withValues(alpha: 0.35),
                                  hintText:
                                      'Nome (várias palavras), CPF ou CNS…',
                                  prefixIcon:
                                      const Icon(Icons.search_rounded),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide.none,
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide(
                                      color: theme.colorScheme.outline
                                          .withValues(alpha: 0.28),
                                    ),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 16,
                                  ),
                                ),
                                onSubmitted: (_) =>
                                    _recarregarLista(zerarPagina: true),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Para nome, separe por espaços — a ordem não importa (ex.: «Silva Maria»). '
                                'CPF/CNS: use os dígitos.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  height: 1.35,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: FilledButton.icon(
                                      onPressed: _carregandoKpi ||
                                              _carregandoLista
                                          ? null
                                          : () => _recarregarLista(
                                              zerarPagina: true),
                                      style: FilledButton.styleFrom(
                                        backgroundColor:
                                            SisLiminarTheme.sidebarBg,
                                        minimumSize: const Size(0, 48),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 14,
                                        ),
                                      ),
                                      icon: const Icon(Icons.refresh_rounded,
                                          size: 20),
                                      label: const Text('Buscar'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: FilledButton.icon(
                                      onPressed: _carregandoLista
                                          ? null
                                          : () => _abrirCadastroOuEdicao(),
                                      style: FilledButton.styleFrom(
                                        backgroundColor:
                                            SisLiminarTheme.primaryBlue,
                                        minimumSize: const Size(0, 48),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 14,
                                        ),
                                      ),
                                      icon: const Icon(
                                          Icons.person_add_alt_1_rounded,
                                          size: 20),
                                      label: const Text('Novo paciente'),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Text(
                                    'Ordenar',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: DropdownButton<
                                        LiminarPacientesListagemOrdem>(
                                      isExpanded: true,
                                      value: _ordem,
                                      items: [
                                        for (final o in LiminarPacientesListagemOrdem
                                            .values)
                                          DropdownMenuItem(
                                            value: o,
                                            child: Text(_rotuloOrdem(o)),
                                          ),
                                      ],
                                      onChanged: (_carregandoKpi ||
                                              !_listaAtiva ||
                                              _carregandoLista)
                                          ? null
                                          : (v) {
                                              if (v == null || v == _ordem) {
                                                return;
                                              }
                                              setState(() {
                                                _ordem = v;
                                                _paginaAtual = 0;
                                                _aplicarRecorteInterno();
                                              });
                                            },
                                    ),
                                  ),
                                ],
                              ),
                              _painelBuscaAvancadaNome(theme),
                            ],
                          )
                        else
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Expanded(
                                    flex: 5,
                                    child: TextField(
                                      controller: _busca,
                                      decoration: InputDecoration(
                                        filled: true,
                                        fillColor: theme
                                            .colorScheme.surfaceContainerHighest
                                            .withValues(alpha: 0.35),
                                        hintText:
                                            'Nome (várias palavras), CPF ou CNS…',
                                        prefixIcon: const Icon(
                                            Icons.search_rounded),
                                        border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          borderSide: BorderSide.none,
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          borderSide: BorderSide(
                                            color: theme.colorScheme.outline
                                                .withValues(alpha: 0.28),
                                          ),
                                        ),
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 16,
                                        ),
                                      ),
                                      onSubmitted: (_) =>
                                          _recarregarLista(zerarPagina: true),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  FilledButton.icon(
                                    onPressed: _carregandoKpi || _carregandoLista
                                        ? null
                                        : () => _recarregarLista(
                                            zerarPagina: true),
                                    style: FilledButton.styleFrom(
                                      backgroundColor:
                                          SisLiminarTheme.sidebarBg,
                                      minimumSize: const Size(0, 48),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 20,
                                        vertical: 14,
                                      ),
                                    ),
                                    icon: const Icon(Icons.refresh_rounded,
                                        size: 20),
                                    label: const Text('Buscar'),
                                  ),
                                  const SizedBox(width: 10),
                                  FilledButton.icon(
                                    onPressed: _carregandoLista
                                        ? null
                                        : () => _abrirCadastroOuEdicao(),
                                    style: FilledButton.styleFrom(
                                      backgroundColor:
                                          SisLiminarTheme.primaryBlue,
                                      minimumSize: const Size(0, 48),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 20,
                                        vertical: 14,
                                      ),
                                    ),
                                    icon: const Icon(
                                        Icons.person_add_alt_1_rounded,
                                        size: 20),
                                    label: const Text('Novo paciente'),
                                  ),
                                ],
                              ),
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  'Nome: palavras separadas por espaço, em qualquer ordem. CPF/CNS: dígitos.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                    height: 1.35,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Text(
                                      'Ordenar',
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: theme
                                            .colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    SizedBox(
                                      width: 240,
                                      child: DropdownButton<
                                          LiminarPacientesListagemOrdem>(
                                        isExpanded: true,
                                        value: _ordem,
                                        items: [
                                          for (final o
                                              in LiminarPacientesListagemOrdem
                                                  .values)
                                            DropdownMenuItem(
                                              value: o,
                                              child: Text(_rotuloOrdem(o)),
                                            ),
                                        ],
                                        onChanged: (_carregandoKpi ||
                                                !_listaAtiva ||
                                                _carregandoLista)
                                            ? null
                                            : (v) {
                                                if (v == null || v == _ordem) {
                                                  return;
                                                }
                                                setState(() {
                                                  _ordem = v;
                                                  _paginaAtual = 0;
                                                  _aplicarRecorteInterno();
                                                });
                                              },
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _painelBuscaAvancadaNome(theme),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (!_carregandoKpi && _erro == null) ...[
                  _painelKpi(theme),
                  const SizedBox(height: 14),
                ],
                if (_erro != null) ...[
                  Material(
                    color: Colors.red.shade50,
                    borderRadius:
                        BorderRadius.circular(SisLiminarTheme.radiusSm),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Icon(Icons.error_outline_rounded,
                              color: Colors.red.shade800),
                          const SizedBox(width: 10),
                          Expanded(
                              child: Text(_erro!,
                                  style:
                                      TextStyle(color: Colors.red.shade900))),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                              ],
                            ),
                          ),
                          SliverFillRemaining(
                            hasScrollBody: _listaAtiva &&
                                !_carregandoLista &&
                                _universo.isNotEmpty &&
                                _totalFiltrado > 0,
                            child: _corpoListaInferior(theme, larguraUso),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Card hero com total de pacientes no recorte.
class _PacienteKpiHeroCard extends StatelessWidget {
  const _PacienteKpiHeroCard({
    required this.total,
    required this.theme,
  });

  final int total;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            SisLiminarTheme.primaryBlue.withValues(alpha: 0.14),
            SisLiminarTheme.sidebarActive.withValues(alpha: 0.08),
          ],
        ),
        border: Border.all(
          color: SisLiminarTheme.primaryBlue.withValues(alpha: 0.22),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.groups_2_rounded,
            size: 36,
            color: SisLiminarTheme.primaryBlue.withValues(alpha: 0.9),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total no recorte',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  NumberFormat.decimalPattern('pt_BR').format(total),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1,
                    color: const Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PacienteKpiMiniCard extends StatelessWidget {
  const _PacienteKpiMiniCard({
    required this.theme,
    required this.titulo,
    required this.valor,
    required this.icon,
    required this.cor,
  });

  final ThemeData theme;
  final String titulo;
  final int valor;
  final IconData icon;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.55),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: cor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: cor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  titulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  valor.toString(),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LinhaPaciente extends StatefulWidget {
  const _LinhaPaciente({
    required this.paciente,
    required this.compacto,
    required this.formatData,
    required this.formatCpf,
    required this.iniciais,
    required this.onOpen,
  });

  final LiminarPaciente paciente;
  final bool compacto;
  final String Function(DateTime) formatData;
  final String? Function(String? digitos) formatCpf;
  final String iniciais;
  final VoidCallback onOpen;

  @override
  State<_LinhaPaciente> createState() => _LinhaPacienteState();
}

class _LinhaPacienteState extends State<_LinhaPaciente> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = widget.paciente;
    final cpfTxt = widget.formatCpf(p.cpfDigitos);
    final cnsTxt =
        (p.cnsDigitos?.trim().isNotEmpty == true) ? p.cnsDigitos : null;
    final sexoUpper = p.sexo.trim().toUpperCase();
    final sexoTxt = sexoUpper == 'M'
        ? 'Masculino'
        : sexoUpper == 'F'
            ? 'Feminino'
            : 'Sexo não informado';
    final dnTxt = p.dataNascimento != null
        ? widget.formatData(p.dataNascimento!)
        : 'DN não informada';

    final chipsDoc = <Widget>[
      if (cpfTxt != null)
        _InfoChip(
          icon: Icons.badge_outlined,
          label: 'CPF $cpfTxt',
        )
      else if (p.cpfCns?.trim().isNotEmpty == true)
        _InfoChip(
          icon: Icons.badge_outlined,
          label: p.cpfCns!.length > 24
              ? '${p.cpfCns!.substring(0, 24)}…'
              : p.cpfCns!,
        )
      else
        const _InfoChip(
          icon: Icons.no_accounts_outlined,
          label: 'Sem CPF/CNS',
          warning: true,
        ),
      if (cnsTxt != null)
        _InfoChip(
          icon: Icons.health_and_safety_outlined,
          label: 'CNS $cnsTxt',
        ),
      _InfoChip(
        icon: p.sexo == 'M' ? Icons.male_rounded : Icons.female_rounded,
        label: sexoTxt,
      ),
      _InfoChip(
        icon: Icons.cake_outlined,
        label: dnTxt,
      ),
    ];

    final bg = _hover
        ? SisLiminarTheme.sidebarActive.withValues(alpha: 0.06)
        : Colors.transparent;

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Material(
        color: bg,
        child: InkWell(
          onTap: widget.onOpen,
          hoverColor: SisLiminarTheme.sidebarActive.withValues(alpha: 0.08),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 16,
              vertical: widget.compacto ? 10 : 8,
            ),
            child: widget.compacto
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _AvatarPaciente(iniciais: widget.iniciais),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              p.nomeCompleto,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.edit_outlined),
                            tooltip: 'Editar',
                            onPressed: widget.onOpen,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: chipsDoc,
                      ),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _AvatarPaciente(iniciais: widget.iniciais),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 3,
                        child: Text(
                          p.nomeCompleto,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 4,
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          alignment: WrapAlignment.start,
                          children: chipsDoc,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        tooltip: 'Editar',
                        onPressed: widget.onOpen,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _AvatarPaciente extends StatelessWidget {
  const _AvatarPaciente({required this.iniciais});

  final String iniciais;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: 22,
      backgroundColor: SisLiminarTheme.sidebarActive.withValues(alpha: 0.18),
      child: Text(
        iniciais,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: SisLiminarTheme.sidebarActive,
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({
    required this.icon,
    required this.label,
    this.warning = false,
  });

  final IconData icon;
  final String label;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base =
        warning ? Colors.orange.shade800 : theme.colorScheme.onSurfaceVariant;
    final bg = warning
        ? Colors.orange.shade50
        : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.65);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: theme.colorScheme.outline
                .withValues(alpha: warning ? 0.35 : 0.2),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: base),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  color: warning ? Colors.orange.shade900 : base,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
