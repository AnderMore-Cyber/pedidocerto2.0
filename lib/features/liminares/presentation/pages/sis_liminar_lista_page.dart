import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../data/liminares_repository.dart';
import '../../domain/liminar_models.dart';
import '../../domain/liminar_rules.dart';
import '../sis_liminar_nova_liminar_dialog.dart';
import '../sis_liminar_theme.dart';

class SisLiminarListaPage extends StatefulWidget {
  const SisLiminarListaPage({
    super.key,
    required this.repo,
    this.usuarioLogado,
    required this.onAbrirLiminar,
  });

  final LiminaresRepository repo;
  final UsuarioModel? usuarioLogado;
  final void Function(String liminarId) onAbrirLiminar;

  @override
  State<SisLiminarListaPage> createState() => _SisLiminarListaPageState();
}

class _SisLiminarListaPageState extends State<SisLiminarListaPage> {
  final _busca = TextEditingController();
  final Set<StatusLiminar> _statusSel = {};
  String? _comarca;
  String? _assessor;
  String? _prioridade;
  int _page = 0;
  final _pageSize = 50;

  static final _df = DateFormat('dd/MM/yyyy', 'pt_BR');
  static final _moeda =
      NumberFormat.currency(locale: 'pt_BR', symbol: r'R$ ');

  /// Exclusão de liminar: apenas administrador global do sistema (Macro Sigma-H).
  bool get _podeExcluirLiminar =>
      widget.usuarioLogado?.isAdministrador == true;

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  FiltroLiminaresDto _filtro() {
    return FiltroLiminaresDto(
      status: _statusSel.isEmpty ? [] : _statusSel.toList(),
      comarcas: _comarca != null && _comarca!.isNotEmpty ? [_comarca!] : [],
      assessorId: _assessor,
      prioridades: _prioridade == null
          ? []
          : [
              PrioridadeLiminar.values.firstWhere(
                (e) => e.dbValue == _prioridade,
                orElse: () => PrioridadeLiminar.eletivo,
              ),
            ],
      buscaTexto: _busca.text,
      page: _page,
      pageSize: _pageSize,
      sortColumn: 'prazo',
      sortAsc: true,
    );
  }

  String _cnjExibicao(Liminar l) {
    final t = l.processoJudicial.trim();
    return t.isEmpty ? '—' : t;
  }

  String _fmtPrazo(DateTime? d) =>
      d == null ? '—' : _df.format(d);

  String _fmtValor(Liminar l) => _moeda.format(l.valorCausa ?? 0);

  Color _corStatus(StatusLiminar s) {
    switch (s) {
      case StatusLiminar.cumprida:
        return const Color(0xFF059669);
      case StatusLiminar.atrasada:
        return const Color(0xFFDC2626);
      case StatusLiminar.emCumprimento:
        return const Color(0xFF2563EB);
      case StatusLiminar.aguardandoManifestacao:
        return const Color(0xFF7C3AED);
      case StatusLiminar.aCumprir:
        return const Color(0xFF64748B);
    }
  }

  Widget _chipStatus(StatusLiminar s) {
    final c = _corStatus(s);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.withValues(alpha: 0.35)),
      ),
      child: Text(
        s.labelPt,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: c,
        ),
      ),
    );
  }

  Future<void> _confirmarExcluirLiminar(Liminar l) async {
    if (!_podeExcluirLiminar) return;
    final idProc = _cnjExibicao(l) != '—'
        ? _cnjExibicao(l)
        : l.processoSigadoc;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir liminar'),
        content: Text(
          'Excluir permanentemente o processo $idProc (${l.nomePaciente})?\n\n'
          'Esta ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await widget.repo.excluirLiminar(l.id);
      if (!mounted) return;
      final restante = widget.repo.getLiminares(_filtro());
      if (restante.items.isEmpty && _page > 0) {
        setState(() => _page--);
      } else {
        setState(() {});
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Liminar excluída.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao excluir: $e')),
      );
    }
  }

  Future<void> _abrirNovaLiminar() async {
    await showNovaLiminarDialog(
      context,
      repo: widget.repo,
      usuarioLogado: widget.usuarioLogado,
      onCadastrado: () {
        if (!mounted) return;
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Liminar cadastrada com sucesso.')),
        );
      },
      onAbrirLiminarExistente: widget.onAbrirLiminar,
    );
  }

  Widget _celulaPrioridade(Liminar l) {
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          l.prioridade.labelPt,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        if (l.urgencia ||
            l.prioridade == PrioridadeLiminar.emergencia) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.orange.shade200),
            ),
            child: Text(
              'Urgência',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: Colors.orange.shade900,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _acoesLinha(Liminar l) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.visibility_outlined, size: 20),
          tooltip: 'Abrir',
          onPressed: () => widget.onAbrirLiminar(l.id),
        ),
        IconButton(
          icon: const Icon(Icons.edit_outlined, size: 20),
          tooltip: 'Editar',
          onPressed: () {},
        ),
        if (_podeExcluirLiminar)
          IconButton(
            icon: Icon(Icons.delete_outline, size: 20, color: Colors.red.shade700),
            tooltip: 'Excluir (somente administrador)',
            onPressed: () => _confirmarExcluirLiminar(l),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final agora = DateTime.now();
    final res = widget.repo.getLiminares(_filtro());
    final comarcas = widget.repo.comarcasDistintas;
    final assessores = widget.repo.assessoresDistintos;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Material(
                  color: Colors.white,
                  elevation: 0,
                  shadowColor: Colors.black26,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
                    side: BorderSide(
                      color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                    ),
                  ),
                  child: ExpansionTile(
                    tilePadding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    title: Row(
                      children: [
                        const Icon(
                          Icons.tune_rounded,
                          size: 20,
                          color: SisLiminarTheme.sidebarActive,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Filtros avançados',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final s in StatusLiminar.values)
                                  FilterChip(
                                    label: Text(s.labelPt),
                                    selected: _statusSel.contains(s),
                                    onSelected: (v) => setState(() {
                                      if (v) {
                                        _statusSel.add(s);
                                      } else {
                                        _statusSel.remove(s);
                                      }
                                      _page = 0;
                                    }),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            LayoutBuilder(
                              builder: (context, c) {
                                return Wrap(
                                  spacing: 12,
                                  runSpacing: 8,
                                  children: [
                                    SizedBox(
                                      width: c.maxWidth > 500 ? 200 : double.infinity,
                                      child: DropdownButtonFormField<String?>(
                                        initialValue: _comarca,
                                        decoration: const InputDecoration(
                                          labelText: 'Comarca',
                                          border: OutlineInputBorder(),
                                          isDense: true,
                                        ),
                                        items: [
                                          const DropdownMenuItem<String?>(
                                            value: null,
                                            child: Text('Todas'),
                                          ),
                                          ...comarcas.map(
                                            (e) => DropdownMenuItem<String?>(
                                              value: e,
                                              child: Text(e),
                                            ),
                                          ),
                                        ],
                                        onChanged: (v) => setState(() {
                                          _comarca = v;
                                          _page = 0;
                                        }),
                                      ),
                                    ),
                                    SizedBox(
                                      width: c.maxWidth > 500 ? 220 : double.infinity,
                                      child: DropdownButtonFormField<String?>(
                                        initialValue: _assessor,
                                        decoration: const InputDecoration(
                                          labelText: 'Assessor',
                                          border: OutlineInputBorder(),
                                          isDense: true,
                                        ),
                                        items: [
                                          const DropdownMenuItem<String?>(
                                            value: null,
                                            child: Text('Todos'),
                                          ),
                                          ...assessores.map(
                                            (e) => DropdownMenuItem<String?>(
                                              value: e.$1,
                                              child: Text(e.$2),
                                            ),
                                          ),
                                        ],
                                        onChanged: (v) => setState(() {
                                          _assessor = v;
                                          _page = 0;
                                        }),
                                      ),
                                    ),
                                    SizedBox(
                                      width: c.maxWidth > 500 ? 180 : double.infinity,
                                      child: DropdownButtonFormField<String?>(
                                        initialValue: _prioridade,
                                        decoration: const InputDecoration(
                                          labelText: 'Prioridade',
                                          border: OutlineInputBorder(),
                                          isDense: true,
                                        ),
                                        items: [
                                          const DropdownMenuItem<String?>(
                                            value: null,
                                            child: Text('Todas'),
                                          ),
                                          ...PrioridadeLiminar.values.map(
                                            (p) => DropdownMenuItem<String?>(
                                              value: p.dbValue,
                                              child: Text(p.labelPt),
                                            ),
                                          ),
                                        ],
                                        onChanged: (v) => setState(() {
                                          _prioridade = v;
                                          _page = 0;
                                        }),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Material(
                  color: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
                    side: BorderSide(
                      color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                    ),
                  ),
                  child: TextField(
                    controller: _busca,
                    decoration: InputDecoration(
                      hintText:
                          'Buscar por paciente, protocolo administrativo, CNJ…',
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 14,
                      ),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _busca.clear();
                          setState(() => _page = 0);
                        },
                      ),
                    ),
                    onSubmitted: (_) => setState(() => _page = 0),
                    onChanged: (_) => setState(() => _page = 0),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: res.items.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.inbox_outlined,
                                size: 56,
                                color: Colors.grey.shade400,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Nenhuma liminar encontrada',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: Colors.grey.shade800,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Ajuste a busca ou os filtros, ou cadastre uma nova liminar.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, c) {
                          if (c.maxWidth < 720) {
                            return ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                              itemCount: res.items.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, i) {
                                final l = res.items[i];
                                return Material(
                                  color: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                        SisLiminarTheme.radiusMd),
                                    side: BorderSide(
                                      color: theme.colorScheme.outlineVariant
                                          .withValues(alpha: 0.45),
                                    ),
                                  ),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(
                                        SisLiminarTheme.radiusMd),
                                    onTap: () => widget.onAbrirLiminar(l.id),
                                    child: Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      'Processo judicial (CNJ)',
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: Colors
                                                            .grey.shade600,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    SelectableText(
                                                      _cnjExibicao(l),
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        fontSize: 15,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 6),
                                                    Text(
                                                      'Protocolo: ${l.processoSigadoc}',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: Colors
                                                            .grey.shade700,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              _chipStatus(statusParaExibicao(l, agora)),
                                            ],
                                          ),
                                          const Divider(height: 20),
                                          Text(
                                            l.nomePaciente,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          if (l.sexoPaciente == 'M' ||
                                              l.sexoPaciente == 'F')
                                            Text(
                                              l.sexoPaciente == 'M'
                                                  ? 'Masculino'
                                                  : 'Feminino',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey.shade700,
                                              ),
                                            ),
                                          const SizedBox(height: 8),
                                          Wrap(
                                            spacing: 12,
                                            runSpacing: 6,
                                            children: [
                                              _kvMini('Comarca', l.comarca),
                                              _kvMini(
                                                  'Prazo', _fmtPrazo(l.prazoFinal)),
                                              _kvMini('Valor', _fmtValor(l)),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          _celulaPrioridade(l),
                                          const SizedBox(height: 10),
                                          Row(
                                            children: [
                                              Text(
                                                'Assessor: ',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.grey.shade600,
                                                ),
                                              ),
                                              Expanded(
                                                child: Text(
                                                  l.assessorJuridicoNome
                                                          .trim()
                                                          .isEmpty
                                                      ? '—'
                                                      : l.assessorJuridicoNome,
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ),
                                              _acoesLinha(l),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            );
                          }
                          final tableMinW =
                              math.max(c.maxWidth - 32, 1180).toDouble();
                          final double tableH =
                              c.maxHeight.isFinite && c.maxHeight > 0
                                  ? c.maxHeight
                                  : 400.0;
                          return SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                            scrollDirection: Axis.horizontal,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minWidth: tableMinW,
                                minHeight: tableH,
                              ),
                              child: DataTable(
                                showCheckboxColumn: false,
                                headingRowColor: WidgetStateProperty.all(
                                  SisLiminarTheme.sidebarBg.withValues(alpha: 0.06),
                                ),
                                headingTextStyle: theme.textTheme.labelLarge
                                    ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: theme.colorScheme.onSurface,
                                ),
                                columns: const [
                                  DataColumn(label: Text('Processo judicial (CNJ)')),
                                  DataColumn(label: Text('Protocolo')),
                                  DataColumn(label: Text('Paciente')),
                                  DataColumn(label: Text('Prioridade')),
                                  DataColumn(
                                    label: Text('Valor da causa'),
                                    numeric: true,
                                  ),
                                  DataColumn(label: Text('Comarca')),
                                  DataColumn(label: Text('Prazo')),
                                  DataColumn(label: Text('Status')),
                                  DataColumn(label: Text('Assessor')),
                                  DataColumn(label: Text('Ações')),
                                ],
                                rows: [
                                  for (final l in res.items)
                                    DataRow(
                                      onSelectChanged: (_) =>
                                          widget.onAbrirLiminar(l.id),
                                      cells: [
                                        DataCell(
                                          TextButton(
                                            onPressed: () =>
                                                widget.onAbrirLiminar(l.id),
                                            child: Text(
                                              _cnjExibicao(l),
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                        DataCell(
                                          Text(
                                            l.processoSigadoc,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey.shade800,
                                            ),
                                          ),
                                        ),
                                        DataCell(
                                          Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                l.nomePaciente,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              if (l.sexoPaciente == 'M' ||
                                                  l.sexoPaciente == 'F')
                                                Text(
                                                  l.sexoPaciente == 'M'
                                                      ? 'Masculino'
                                                      : 'Feminino',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color: Colors.grey.shade700,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        DataCell(_celulaPrioridade(l)),
                                        DataCell(
                                          Text(
                                            _fmtValor(l),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        DataCell(Text(l.comarca)),
                                        DataCell(Text(_fmtPrazo(l.prazoFinal))),
                                        DataCell(_chipStatus(statusParaExibicao(l, agora))),
                                        DataCell(
                                          Text(
                                            l.assessorJuridicoNome.trim().isEmpty
                                                ? '—'
                                                : l.assessorJuridicoNome,
                                          ),
                                        ),
                                        DataCell(_acoesLinha(l)),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              Material(
                color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    children: [
                      Text(
                        'Total: ${res.total} · Página ${_page + 1}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed:
                            _page > 0 ? () => setState(() => _page--) : null,
                        child: const Text('Anterior'),
                      ),
                      TextButton(
                        onPressed: (_page + 1) * _pageSize < res.total
                            ? () => setState(() => _page++)
                            : null,
                        child: const Text('Próxima'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          right: 20,
          bottom: 72,
          child: FloatingActionButton.extended(
            onPressed: _abrirNovaLiminar,
            backgroundColor: SisLiminarTheme.sidebarBg,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add),
            label: const Text('Nova liminar'),
          ),
        ),
      ],
    );
  }

  Widget _kvMini(String k, String v) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          k,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade600,
          ),
        ),
        Text(
          v,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
