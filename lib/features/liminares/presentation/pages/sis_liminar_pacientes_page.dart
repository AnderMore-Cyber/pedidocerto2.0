import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'dart:math' as math;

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
  List<LiminarPaciente> _universo = [];
  LiminarPacientesKpiResumo? _kpi;
  PacienteFiltroKpiSexo _filtroSexoKpi = PacienteFiltroKpiSexo.todos;
  PacienteFiltroKpiFaixa _filtroFaixaKpi = PacienteFiltroKpiFaixa.todos;
  int _totalFiltrado = 0;
  List<LiminarPaciente> _lista = [];
  bool _carregando = true;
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
    _recarregarLista(zerarPagina: true);
  }

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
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

  Future<void> _recarregarLista({bool zerarPagina = false}) async {
    if (zerarPagina) {
      setState(() {
        _paginaAtual = 0;
        _filtroSexoKpi = PacienteFiltroKpiSexo.todos;
        _filtroFaixaKpi = PacienteFiltroKpiFaixa.todos;
        _carregando = true;
        _erro = null;
      });
    } else {
      setState(() {
        _carregando = true;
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
        _carregando = false;
        _aplicarRecorteInterno();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erro = '$e';
        _carregando = false;
        _universo = [];
        _kpi = null;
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

  Widget _painelKpi(ThemeData theme) {
    final k = _kpi;
    if (k == null) return const SizedBox.shrink();
    final filtroBusca = _busca.text.trim().isNotEmpty;
    Widget linhaSexo() => Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: Text('Todos (${k.total})'),
              selected: _filtroSexoKpi == PacienteFiltroKpiSexo.todos,
              onSelected: (_) => setState(() {
                _filtroSexoKpi = PacienteFiltroKpiSexo.todos;
                _paginaAtual = 0;
                _aplicarRecorteInterno();
              }),
            ),
            ChoiceChip(
              label: Text('Masculino (${k.masculino})'),
              selected: _filtroSexoKpi == PacienteFiltroKpiSexo.masculino,
              onSelected: (_) => setState(() {
                _filtroSexoKpi = PacienteFiltroKpiSexo.masculino;
                _paginaAtual = 0;
                _aplicarRecorteInterno();
              }),
            ),
            ChoiceChip(
              label: Text('Feminino (${k.feminino})'),
              selected: _filtroSexoKpi == PacienteFiltroKpiSexo.feminino,
              onSelected: (_) => setState(() {
                _filtroSexoKpi = PacienteFiltroKpiSexo.feminino;
                _paginaAtual = 0;
                _aplicarRecorteInterno();
              }),
            ),
            ChoiceChip(
              label: Text('Sexo não informado (${k.sexoNaoInformado})'),
              selected: _filtroSexoKpi == PacienteFiltroKpiSexo.naoInformado,
              onSelected: (_) => setState(() {
                _filtroSexoKpi = PacienteFiltroKpiSexo.naoInformado;
                _paginaAtual = 0;
                _aplicarRecorteInterno();
              }),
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
              onSelected: (_) => setState(() {
                _filtroFaixaKpi = PacienteFiltroKpiFaixa.todos;
                _paginaAtual = 0;
                _aplicarRecorteInterno();
              }),
            ),
            ChoiceChip(
              label: Text('Criança (${k.crianca})'),
              selected: _filtroFaixaKpi == PacienteFiltroKpiFaixa.crianca,
              onSelected: (_) => setState(() {
                _filtroFaixaKpi = PacienteFiltroKpiFaixa.crianca;
                _paginaAtual = 0;
                _aplicarRecorteInterno();
              }),
            ),
            ChoiceChip(
              label: Text('Adolescente (${k.adolescente})'),
              selected: _filtroFaixaKpi == PacienteFiltroKpiFaixa.adolescente,
              onSelected: (_) => setState(() {
                _filtroFaixaKpi = PacienteFiltroKpiFaixa.adolescente;
                _paginaAtual = 0;
                _aplicarRecorteInterno();
              }),
            ),
            ChoiceChip(
              label: Text('Adulto (${k.adulto})'),
              selected: _filtroFaixaKpi == PacienteFiltroKpiFaixa.adulto,
              onSelected: (_) => setState(() {
                _filtroFaixaKpi = PacienteFiltroKpiFaixa.adulto;
                _paginaAtual = 0;
                _aplicarRecorteInterno();
              }),
            ),
            ChoiceChip(
              label: Text('Idoso (${k.idoso})'),
              selected: _filtroFaixaKpi == PacienteFiltroKpiFaixa.idoso,
              onSelected: (_) => setState(() {
                _filtroFaixaKpi = PacienteFiltroKpiFaixa.idoso;
                _paginaAtual = 0;
                _aplicarRecorteInterno();
              }),
            ),
            ChoiceChip(
              label: Text('Sem DN/faixa (${k.cadastroIncompleto})'),
              selected:
                  _filtroFaixaKpi == PacienteFiltroKpiFaixa.cadastroIncompleto,
              onSelected: (_) => setState(() {
                _filtroFaixaKpi = PacienteFiltroKpiFaixa.cadastroIncompleto;
                _paginaAtual = 0;
                _aplicarRecorteInterno();
              }),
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
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.insights_outlined,
                    size: 22, color: SisLiminarTheme.primaryBlue),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Indicadores do recorte',
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                Text(
                  '${k.total}',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFF0F172A),
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
            if (filtroBusca)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Contagens limitadas aos resultados da busca atual. Limpe o campo e busque de novo para ver o total geral.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.35,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                'Sexo — combine com a faixa abaixo',
                style: theme.textTheme.labelLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 8),
            linhaSexo(),
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                'Faixa etária — pela data de nascimento ou faixa cadastrada sem DN',
                style: theme.textTheme.labelLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '«Sem DN/faixa» = sem data de nascimento e sem faixa informada no cadastro.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontSize: 11.5,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 8),
            linhaFaixa(),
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
    if (r != null && mounted) await _recarregarLista(zerarPagina: true);
  }

  Future<void> _paginaAnterior() async {
    if (_paginaAtual <= 0 || _carregando) return;
    setState(() {
      _paginaAtual--;
      _aplicarRecorteInterno();
    });
  }

  Future<void> _paginaSeguinte() async {
    if (!_temMaisPaginas || _carregando) return;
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final padH = w < 600 ? 12.0 : 20.0;
    final larguraUso = w < 720;

    return ColoredBox(
      color: SisLiminarTheme.pageBg,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1280),
          child: Padding(
            padding: EdgeInsets.fromLTRB(padH, 16, padH, 28),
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
                const SizedBox(height: 20),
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
                    child: larguraUso
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextField(
                                controller: _busca,
                                decoration: InputDecoration(
                                  filled: true,
                                  fillColor: theme
                                      .colorScheme.surfaceContainerHighest
                                      .withValues(alpha: 0.35),
                                  hintText: 'Buscar por nome, CPF ou CNS…',
                                  prefixIcon: const Icon(Icons.search_rounded),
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
                                      horizontal: 14, vertical: 14),
                                ),
                                onSubmitted: (_) =>
                                    _recarregarLista(zerarPagina: true),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: FilledButton.icon(
                                      onPressed: _carregando
                                          ? null
                                          : () => _recarregarLista(
                                              zerarPagina: true),
                                      style: FilledButton.styleFrom(
                                        backgroundColor:
                                            SisLiminarTheme.sidebarBg,
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 14),
                                      ),
                                      icon: const Icon(Icons.refresh_rounded,
                                          size: 20),
                                      label: const Text('Buscar'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: FilledButton.icon(
                                      onPressed: _carregando
                                          ? null
                                          : () => _abrirCadastroOuEdicao(),
                                      style: FilledButton.styleFrom(
                                        backgroundColor:
                                            SisLiminarTheme.primaryBlue,
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 14),
                                      ),
                                      icon: const Icon(
                                          Icons.person_add_alt_1_rounded,
                                          size: 20),
                                      label: const Text('Novo paciente'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          )
                        : Row(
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
                                    hintText: 'Buscar por nome, CPF ou CNS…',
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
                                      vertical: 14,
                                    ),
                                  ),
                                  onSubmitted: (_) =>
                                      _recarregarLista(zerarPagina: true),
                                ),
                              ),
                              const SizedBox(width: 10),
                              FilledButton.icon(
                                onPressed: _carregando
                                    ? null
                                    : () => _recarregarLista(zerarPagina: true),
                                style: FilledButton.styleFrom(
                                  backgroundColor: SisLiminarTheme.sidebarBg,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 20, vertical: 16),
                                ),
                                icon:
                                    const Icon(Icons.refresh_rounded, size: 20),
                                label: const Text('Buscar'),
                              ),
                              const SizedBox(width: 10),
                              FilledButton.icon(
                                onPressed: _carregando
                                    ? null
                                    : () => _abrirCadastroOuEdicao(),
                                style: FilledButton.styleFrom(
                                  backgroundColor: SisLiminarTheme.primaryBlue,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 20, vertical: 16),
                                ),
                                icon: const Icon(Icons.person_add_alt_1_rounded,
                                    size: 20),
                                label: const Text('Novo paciente'),
                              ),
                            ],
                          ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(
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
                        child: DropdownButton<LiminarPacientesListagemOrdem>(
                          isExpanded: true,
                          value: _ordem,
                          items: [
                            for (final o
                                in LiminarPacientesListagemOrdem.values)
                              DropdownMenuItem(
                                value: o,
                                child: Text(_rotuloOrdem(o)),
                              ),
                          ],
                          onChanged: _carregando
                              ? null
                              : (v) {
                                  if (v == null || v == _ordem) return;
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
                const SizedBox(height: 16),
                if (!_carregando && _erro == null) ...[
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
                if (_carregando)
                  const Expanded(
                      child: Center(child: CircularProgressIndicator()))
                else if (_universo.isEmpty)
                  Expanded(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.person_search_rounded,
                              size: 56, color: Colors.grey.shade400),
                          const SizedBox(height: 16),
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
                    ),
                  )
                else if (_totalFiltrado == 0)
                  Expanded(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.filter_alt_off_outlined,
                              size: 56, color: Colors.grey.shade400),
                          const SizedBox(height: 16),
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
                    ),
                  )
                else
                  Expanded(
                    child: Material(
                      color: SisLiminarTheme.surface,
                      elevation: 0,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(SisLiminarTheme.radiusMd),
                        side: BorderSide(
                            color: theme.colorScheme.outlineVariant
                                .withValues(alpha: 0.55)),
                      ),
                      child: ClipRRect(
                        borderRadius:
                            BorderRadius.circular(SisLiminarTheme.radiusMd),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 12),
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
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color:
                                            theme.colorScheme.onSurfaceVariant,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!larguraUso)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 8),
                                decoration: BoxDecoration(
                                  color: theme
                                      .colorScheme.surfaceContainerHighest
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
                                      Expanded(
                                          flex: 3, child: Text('PACIENTE')),
                                      Expanded(
                                          flex: 4,
                                          child: Text('DOCUMENTOS & DADOS')),
                                      SizedBox(width: 48),
                                    ],
                                  ),
                                ),
                              ),
                            Expanded(
                              child: ListView.separated(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4),
                                itemCount: _lista.length,
                                separatorBuilder: (_, __) => Divider(
                                  height: 1,
                                  thickness: 1,
                                  color: theme.colorScheme.outlineVariant
                                      .withValues(alpha: 0.45),
                                ),
                                itemBuilder: (context, i) {
                                  final p = _lista[i];
                                  return _LinhaPaciente(
                                    paciente: p,
                                    compacto: larguraUso,
                                    formatData: _df.format,
                                    formatCpf: _formatarCpfExibicao,
                                    iniciais: _iniciaisNome(p.nomeCompleto),
                                    onOpen: () =>
                                        _abrirCadastroOuEdicao(paciente: p),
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
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 6),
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
                                        onPressed:
                                            (_carregando || _paginaAtual <= 0)
                                                ? null
                                                : _paginaAnterior,
                                        child: const Text('Anterior'),
                                      ),
                                      TextButton(
                                        onPressed:
                                            (_carregando || !_temMaisPaginas)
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
                    ),
                  ),
              ],
            ),
          ),
        ),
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
