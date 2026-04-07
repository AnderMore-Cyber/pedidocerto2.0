import 'package:flutter/material.dart';

import '../../theme/pedido_certo_theme.dart';
import '../../modules/blocos_hospitalares/models/bloco_hospitalar_model.dart';
import '../../modules/blocos_hospitalares/repositories/bloco_hospitalar_repository.dart';
import '../../modules/salas_hospitalares/models/sala_hospitalar_model.dart';
import '../../modules/salas_hospitalares/repositories/sala_hospitalar_repository.dart';
import '../../utils/csv_download.dart';
import 'sala_hospitalar_form_screen.dart';
import 'sala_padrao_equipamentos_screen.dart';

/// Lista o cadastro mestre de blocos hospitalares e salas por bloco (consulta e cadastro de salas).
class BlocosHospitalaresScreen extends StatefulWidget {
  const BlocosHospitalaresScreen({super.key, this.onBack});
  final VoidCallback? onBack;

  @override
  State<BlocosHospitalaresScreen> createState() =>
      _BlocosHospitalaresScreenState();
}

class _BlocosHospitalaresScreenState extends State<BlocosHospitalaresScreen> {
  final _repo = BlocoHospitalarRepository();
  final _repoSalas = SalaHospitalarRepository();
  List<BlocoHospitalarModel> _lista = [];
  Map<String, int> _salasPorBlocoId = {};
  int _totalSalas = 0;
  bool _carregando = true;
  String? _erro;

  /// Filtro rápido por risco (cadastro mestre).
  _FiltroRiscoRapido _filtroRisco = _FiltroRiscoRapido.todos;

  /// `null` = todas as classificações; senão, texto exato da classificação (trim).
  String? _filtroClassificacao;

  /// `null` = indiferente; `true` = só com salas; `false` = só sem salas.
  bool? _filtroSalas;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final list = await _repo.getAll();
      final todasSalas = await _repoSalas.getAll();
      final contagem = <String, int>{};
      for (final s in todasSalas) {
        contagem[s.idBloco] = (contagem[s.idBloco] ?? 0) + 1;
      }
      if (mounted) {
        setState(() {
          _lista = list;
          _salasPorBlocoId = contagem;
          _totalSalas = todasSalas.length;
          _carregando = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = e.toString();
          _carregando = false;
        });
      }
    }
  }

  /// Escapa um campo para CSV (separador ;). Se contiver ; ou " ou quebra de linha, envolve em aspas.
  static String _csvCampo(String? valor) {
    if (valor == null) return '';
    final s = valor.replaceAll('"', '""');
    if (s.contains(';') ||
        s.contains('"') ||
        s.contains('\n') ||
        s.contains('\r')) {
      return '"$s"';
    }
    return s;
  }

  String _gerarCsvBlocos() {
    const sep = ';';
    final header = [
      'id',
      'nome_bloco',
      'classificacao',
      'tipo_risco',
      'complexidade',
      'porte_sugerido',
      'qde_leitos_min',
      'blocos_dependentes',
      'descricao_tecnica',
      'motivo_inclusao',
      'especialidades_indicadas',
      'fonte_normativa',
      'acesso_restrito',
      'climatizacao_especial',
      'gases_medicinais',
    ].join(sep);
    final linhas = <String>[header];
    for (final b in _lista) {
      linhas.add([
        _csvCampo(b.id),
        _csvCampo(b.nomeBloco),
        _csvCampo(b.classificacao),
        _csvCampo(b.tipoRisco),
        _csvCampo(b.complexidade),
        _csvCampo(b.porteSugerido),
        _csvCampo(b.qdeLeitosMin),
        _csvCampo(b.blocosDependentes),
        _csvCampo(b.descricaoTecnica),
        _csvCampo(b.motivoInclusao),
        _csvCampo(b.especialidadesIndicadas),
        _csvCampo(b.fonteNormativa),
        _csvCampo(b.acessoRestrito),
        _csvCampo(b.climatizacaoEspecial),
        _csvCampo(b.gasesMedicinais),
      ].join(sep));
    }
    return linhas.join('\r\n');
  }

  Future<void> _exportarCsvSalas() async {
    List<SalaHospitalarModel> salas;
    try {
      salas = await _repoSalas.getAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro ao carregar salas: $e')));
      }
      return;
    }
    const sep = ';';
    final header = [
      'id',
      'id_bloco',
      'nome_sala',
      'tipo_risco',
      'dependencia_direta',
      'area_min_m2',
      'gases_medicinais',
      'exigencia_sanitaria',
      'fonte_normativa',
    ].join(sep);
    final linhas = <String>[header];
    for (final s in salas) {
      linhas.add([
        _csvCampo(s.id),
        _csvCampo(s.idBloco),
        _csvCampo(s.nomeSala),
        _csvCampo(s.tipoRisco),
        _csvCampo(s.dependenciaDireta),
        _csvCampo(s.areaMinM2),
        _csvCampo(s.gasesMedicinais),
        _csvCampo(s.exigenciaSanitaria),
        _csvCampo(s.fonteNormativa),
      ].join(sep));
    }
    final content = linhas.join('\r\n');
    try {
      downloadCsv('salas_hospitalares.csv', content);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('CSV das salas baixado: salas_hospitalares.csv')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro ao exportar: $e')));
      }
    }
  }

  void _exportarCsvBlocos() {
    final content = _gerarCsvBlocos();
    try {
      downloadCsv('blocos_hospitalares.csv', content);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('CSV dos blocos baixado: blocos_hospitalares.csv')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro ao exportar: $e')));
      }
    }
  }

  static bool _explicitNaoCritico(String? tipoRisco) {
    final l = (tipoRisco ?? '').toLowerCase();
    return l.contains('não crítico') || l.contains('nao critico');
  }

  /// Crítico ou semi-crítico (exclui explícito "não crítico"); ignora tipo vazio.
  static bool _altoRiscoOuSemi(String? tipoRisco) {
    final t = (tipoRisco ?? '').trim();
    if (t.isEmpty) return false;
    if (_explicitNaoCritico(tipoRisco)) return false;
    final l = t.toLowerCase();
    return l.contains('crít') || l.contains('crit') || l.contains('semi');
  }

  List<BlocoHospitalarModel> get _blocosFiltrados {
    return _lista.where((b) {
      switch (_filtroRisco) {
        case _FiltroRiscoRapido.todos:
          break;
        case _FiltroRiscoRapido.criticoOuSemi:
          if (!_altoRiscoOuSemi(b.tipoRisco)) return false;
          break;
        case _FiltroRiscoRapido.naoCritico:
          if (!_explicitNaoCritico(b.tipoRisco)) return false;
          break;
      }
      if (_filtroClassificacao != null) {
        final c = (b.classificacao ?? '').trim();
        if (c != _filtroClassificacao) return false;
      }
      if (_filtroSalas != null) {
        final n = _salasPorBlocoId[b.id] ?? 0;
        if (_filtroSalas! && n == 0) return false;
        if (!_filtroSalas! && n > 0) return false;
      }
      return true;
    }).toList();
  }

  List<String> get _classificacoesDistintas {
    final set = <String>{};
    for (final b in _lista) {
      final c = (b.classificacao ?? '').trim();
      if (c.isNotEmpty) set.add(c);
    }
    final list = set.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return list;
  }

  void _limparFiltrosRapidos() {
    setState(() {
      _filtroRisco = _FiltroRiscoRapido.todos;
      _filtroClassificacao = null;
      _filtroSalas = null;
    });
  }

  void _mostrarDetalhe(BlocoHospitalarModel b) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.3,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) => _DetalheBlocoContent(
          bloco: b,
          listaBlocos: _lista,
          scrollController: scrollController,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: widget.onBack != null
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: widget.onBack,
              )
            : null,
        title: const Text('Blocos Hospitalares'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.download),
            tooltip: 'Exportar CSV',
            onSelected: (value) {
              if (value == 'blocos') _exportarCsvBlocos();
              if (value == 'salas') _exportarCsvSalas();
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                  value: 'blocos', child: Text('Exportar CSV dos blocos')),
              const PopupMenuItem(
                  value: 'salas', child: Text('Exportar CSV das salas')),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _carregando ? null : _carregar,
          ),
        ],
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _erro != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.error_outline,
                            size: 48,
                            color: Theme.of(context).colorScheme.error),
                        const SizedBox(height: 16),
                        Text(_erro!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _carregar,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Tentar novamente'),
                        ),
                      ],
                    ),
                  ),
                )
              : _lista.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.domain,
                              size: 64,
                              color: Theme.of(context)
                                  .colorScheme
                                  .outline
                                  .withValues(alpha: 0.7),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Nenhum bloco carregado',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Execute no Supabase os scripts da pasta docs: criar tabela e inserir blocos.',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 24),
                            FilledButton.icon(
                              onPressed: _carregar,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Recarregar'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      children: [
                        // Resumo em destaque
                        Row(
                          children: [
                            Expanded(
                              child: _CardResumo(
                                icon: Icons.view_module_rounded,
                                label: 'Total de blocos',
                                valor: '${_lista.length}',
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _CardResumo(
                                icon: Icons.meeting_room_rounded,
                                label: 'Salas totais',
                                valor: '$_totalSalas',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _FiltrosRapidosBlocos(
                          filtroRisco: _filtroRisco,
                          filtroClassificacao: _filtroClassificacao,
                          filtroSalas: _filtroSalas,
                          classificacoes: _classificacoesDistintas,
                          onRisco: (v) => setState(() => _filtroRisco = v),
                          onClassificacao: (v) =>
                              setState(() => _filtroClassificacao = v),
                          onSalas: (v) => setState(() => _filtroSalas = v),
                          onLimpar: _limparFiltrosRapidos,
                        ),
                        const SizedBox(height: 12),
                        // Título da lista
                        Padding(
                          padding: const EdgeInsets.only(left: 2, bottom: 6),
                          child: Row(
                            children: [
                              Text(
                                'Blocos',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: PedidoCertoTheme.labelGray,
                                    ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .primaryContainer
                                      .withValues(alpha: 0.6),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  _blocosFiltrados.length == _lista.length
                                      ? '${_lista.length}'
                                      : '${_blocosFiltrados.length}/${_lista.length}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onPrimaryContainer,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Grid de blocos
                        Builder(
                          builder: (context) {
                            final filtrados = _blocosFiltrados;
                            if (filtrados.isEmpty) {
                              return Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 32),
                                child: Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.filter_alt_off_outlined,
                                        size: 40,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .outline,
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        'Nenhum bloco com os filtros atuais',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall,
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 8),
                                      OutlinedButton.icon(
                                        onPressed: _limparFiltrosRapidos,
                                        icon: const Icon(Icons.clear_all, size: 18),
                                        label: const Text('Limpar filtros'),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }
                            return LayoutBuilder(
                              builder: (context, constraints) {
                                final width = constraints.maxWidth;
                                final crossAxisCount = width > 1100
                                    ? 6
                                    : width > 900
                                        ? 5
                                        : width > 640
                                            ? 4
                                            : width > 400
                                                ? 3
                                                : 2;
                                return GridView.count(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  crossAxisCount: crossAxisCount,
                                  mainAxisSpacing: 8,
                                  crossAxisSpacing: 8,
                                  childAspectRatio: 1.78,
                                  padding: EdgeInsets.zero,
                                  children: filtrados.map((b) {
                                    final qtdSalas =
                                        _salasPorBlocoId[b.id] ?? 0;
                                    return _CardBlocoGridItem(
                                      bloco: b,
                                      qtdSalas: qtdSalas,
                                      onTap: () => _mostrarDetalhe(b),
                                    );
                                  }).toList(),
                                );
                              },
                            );
                          },
                        ),
                      ],
                    ),
    );
  }
}

enum _FiltroRiscoRapido { todos, criticoOuSemi, naoCritico }

/// Faixas horizontais com chips entre o resumo e o grid.
class _FiltrosRapidosBlocos extends StatelessWidget {
  const _FiltrosRapidosBlocos({
    required this.filtroRisco,
    required this.filtroClassificacao,
    required this.filtroSalas,
    required this.classificacoes,
    required this.onRisco,
    required this.onClassificacao,
    required this.onSalas,
    required this.onLimpar,
  });

  final _FiltroRiscoRapido filtroRisco;
  final String? filtroClassificacao;
  final bool? filtroSalas;
  final List<String> classificacoes;
  final void Function(_FiltroRiscoRapido) onRisco;
  final void Function(String?) onClassificacao;
  final void Function(bool?) onSalas;
  final VoidCallback onLimpar;

  bool get _algumFiltroAtivo =>
      filtroRisco != _FiltroRiscoRapido.todos ||
      filtroClassificacao != null ||
      filtroSalas != null;

  @override
  Widget build(BuildContext context) {
    final labelStyle = Theme.of(context).textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: PedidoCertoTheme.labelGray,
          letterSpacing: 0.2,
        );

    Widget rowChips(List<Widget> children) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              children[i],
            ],
          ],
        ),
      );
    }

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.tune_rounded,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  'Filtros rápidos',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: PedidoCertoTheme.labelGray,
                      ),
                ),
                const Spacer(),
                if (_algumFiltroAtivo)
                  TextButton(
                    onPressed: onLimpar,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: const Text('Limpar'),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text('Risco', style: labelStyle),
            const SizedBox(height: 6),
            rowChips([
              FilterChip(
                label: const Text('Todos'),
                selected: filtroRisco == _FiltroRiscoRapido.todos,
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                onSelected: (s) {
                  if (s) onRisco(_FiltroRiscoRapido.todos);
                },
              ),
              FilterChip(
                label: const Text('Crítico / semi'),
                selected: filtroRisco == _FiltroRiscoRapido.criticoOuSemi,
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                selectedColor:
                    PedidoCertoTheme.errorRed.withValues(alpha: 0.18),
                onSelected: (s) {
                  if (s) onRisco(_FiltroRiscoRapido.criticoOuSemi);
                },
              ),
              FilterChip(
                label: const Text('Não crítico'),
                selected: filtroRisco == _FiltroRiscoRapido.naoCritico,
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                selectedColor:
                    PedidoCertoTheme.successGreen.withValues(alpha: 0.2),
                onSelected: (s) {
                  if (s) onRisco(_FiltroRiscoRapido.naoCritico);
                },
              ),
            ]),
            const SizedBox(height: 12),
            Text('Salas', style: labelStyle),
            const SizedBox(height: 6),
            rowChips([
              FilterChip(
                label: const Text('Todas'),
                selected: filtroSalas == null,
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                onSelected: (s) {
                  if (s) onSalas(null);
                },
              ),
              FilterChip(
                label: const Text('Com salas'),
                selected: filtroSalas == true,
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                onSelected: (s) {
                  if (s) onSalas(true);
                },
              ),
              FilterChip(
                label: const Text('Sem salas'),
                selected: filtroSalas == false,
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                onSelected: (s) {
                  if (s) onSalas(false);
                },
              ),
            ]),
            if (classificacoes.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Classificação', style: labelStyle),
              const SizedBox(height: 6),
              rowChips([
                FilterChip(
                  label: const Text('Todas'),
                  selected: filtroClassificacao == null,
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  onSelected: (s) {
                    if (s) onClassificacao(null);
                  },
                ),
                ...classificacoes.map(
                  (c) => FilterChip(
                    label: Text(c),
                    selected: filtroClassificacao == c,
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    onSelected: (s) {
                      if (s) onClassificacao(c);
                    },
                  ),
                ),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}

/// Card de resumo (total de blocos / salas totais).
class _CardResumo extends StatelessWidget {
  const _CardResumo({
    required this.icon,
    required this.label,
    required this.valor,
  });

  final IconData icon;
  final String label;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                size: 24,
                color: PedidoCertoTheme.primaryBlue,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: PedidoCertoTheme.labelGray,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    valor,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF1F2937),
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
}

/// Card de bloco no grid: hierarquia clara, criticidade em cor e contagem de salas destacada.
class _CardBlocoGridItem extends StatelessWidget {
  const _CardBlocoGridItem({
    required this.bloco,
    required this.qtdSalas,
    required this.onTap,
  });

  final BlocoHospitalarModel bloco;
  final int qtdSalas;
  final VoidCallback onTap;

  static bool _riscoEhCritico(String? tipoRisco) {
    final t = (tipoRisco ?? '').toLowerCase();
    if (t.contains('não crítico') || t.contains('nao critico')) return false;
    return t.contains('crítico') || t.contains('critico');
  }

  @override
  Widget build(BuildContext context) {
    final isAssistencial =
        (bloco.classificacao ?? '').toLowerCase().contains('assistencial');
    final critico = _riscoEhCritico(bloco.tipoRisco);
    final classif = (bloco.classificacao ?? '').trim();
    final tipoRisco = (bloco.tipoRisco ?? '').trim();

    final accent = critico
        ? PedidoCertoTheme.errorRed
        : (isAssistencial
            ? PedidoCertoTheme.primaryBlue
            : PedidoCertoTheme.brandGreen);
    final surfaceTint = accent.withValues(alpha: critico ? 0.1 : 0.07);

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PedidoCertoTheme.radiusCard),
        side: BorderSide(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.22),
        ),
      ),
      color: Color.alphaBlend(
        surfaceTint,
        Theme.of(context).colorScheme.surface,
      ),
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              child: Container(
                width: 3,
                color: accent.withValues(alpha: 0.85),
              ),
            ),
            Positioned(
              right: -6,
              bottom: -8,
              child: Icon(
                isAssistencial ? Icons.medical_services_outlined : Icons.apartment_outlined,
                size: 54,
                color: accent.withValues(alpha: 0.1),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          bloco.nomeBloco,
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                                height: 1.2,
                                color: const Color(0xFF111827),
                              ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.65),
                      ),
                    ],
                  ),
                  if (classif.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      classif,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: PedidoCertoTheme.labelGray,
                            fontSize: 10.5,
                            height: 1.15,
                          ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const Spacer(),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (tipoRisco.isNotEmpty)
                        _ChipRisco(
                          label: tipoRisco,
                          critico: critico,
                        ),
                      _ChipSalas(qtdSalas: qtdSalas),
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
}

class _ChipRisco extends StatelessWidget {
  const _ChipRisco({required this.label, required this.critico});

  final String label;
  final bool critico;

  @override
  Widget build(BuildContext context) {
    final bg = critico
        ? PedidoCertoTheme.errorRed.withValues(alpha: 0.12)
        : PedidoCertoTheme.successGreen.withValues(alpha: 0.12);
    final fg = critico
        ? const Color(0xFFB91C1C)
        : const Color(0xFF166534);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: (critico ? PedidoCertoTheme.errorRed : PedidoCertoTheme.successGreen)
              .withValues(alpha: 0.22),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            critico ? Icons.priority_high_rounded : Icons.shield_outlined,
            size: 12,
            color: fg,
          ),
          const SizedBox(width: 3),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: fg,
                  height: 1,
                ),
          ),
        ],
      ),
    );
  }
}

class _ChipSalas extends StatelessWidget {
  const _ChipSalas({required this.qtdSalas});

  final int qtdSalas;

  @override
  Widget build(BuildContext context) {
    final vazio = qtdSalas == 0;
    final bg = vazio
        ? Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.8)
        : PedidoCertoTheme.primaryBlue.withValues(alpha: 0.12);
    final fg = vazio
        ? PedidoCertoTheme.labelGray
        : PedidoCertoTheme.primaryBlue;
    final texto = vazio
        ? 'Sem salas'
        : '$qtdSalas ${qtdSalas == 1 ? "sala" : "salas"}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: vazio
              ? Theme.of(context).colorScheme.outline.withValues(alpha: 0.35)
              : PedidoCertoTheme.primaryBlue.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            vazio ? Icons.meeting_room_outlined : Icons.meeting_room_rounded,
            size: 12,
            color: fg,
          ),
          const SizedBox(width: 3),
          Text(
            texto,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: fg,
                  height: 1,
                ),
          ),
        ],
      ),
    );
  }
}

/// Conteúdo do bottom sheet: dados do bloco + listagem de salas + botão cadastrar sala.
class _DetalheBlocoContent extends StatefulWidget {
  const _DetalheBlocoContent({
    required this.bloco,
    required this.listaBlocos,
    required this.scrollController,
  });

  final BlocoHospitalarModel bloco;
  final List<BlocoHospitalarModel> listaBlocos;
  final ScrollController scrollController;

  @override
  State<_DetalheBlocoContent> createState() => _DetalheBlocoContentState();
}

class _DetalheBlocoContentState extends State<_DetalheBlocoContent> {
  final _repoSalas = SalaHospitalarRepository();
  List<SalaHospitalarModel> _salas = [];
  bool _carregandoSalas = true;

  @override
  void initState() {
    super.initState();
    _carregarSalas();
  }

  Future<void> _carregarSalas() async {
    setState(() => _carregandoSalas = true);
    try {
      final list = await _repoSalas.getByBlocoId(widget.bloco.id);
      if (mounted) {
        setState(() {
          _salas = list;
          _carregandoSalas = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _carregandoSalas = false);
    }
  }

  Future<void> _abrirFormNovaSala() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => SalaHospitalarFormScreen(
          idBlocoPreSelecionado: widget.bloco.id,
          onSalvo: () => _carregarSalas(),
        ),
      ),
    );
    if (mounted) _carregarSalas();
  }

  Future<void> _abrirFormEditarSala(SalaHospitalarModel s) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => SalaHospitalarFormScreen(
          sala: s,
          onSalvo: () => _carregarSalas(),
        ),
      ),
    );
    if (mounted) _carregarSalas();
  }

  void _abrirPadronizarEquipamentos(SalaHospitalarModel s) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => SalaPadraoEquipamentosScreen(
          sala: s,
          onAlterado: () {},
        ),
      ),
    );
  }

  /// Converte códigos (B-LAB, B-IMG) em "Nome (código), Nome2 (código2)".
  String _blocosDependentesComNomes() {
    final raw = widget.bloco.blocosDependentes?.trim();
    if (raw == null || raw.isEmpty) return '';
    final codigos = raw
        .split(RegExp(r'[,;]'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty);
    final nomes = codigos.map((cod) {
      BlocoHospitalarModel? bloco;
      for (final x in widget.listaBlocos) {
        if (x.id == cod || x.id.toUpperCase() == cod.toUpperCase()) {
          bloco = x;
          break;
        }
      }
      return bloco != null ? '${bloco.nomeBloco} ($cod)' : cod;
    });
    return nomes.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.bloco;
    return SingleChildScrollView(
      controller: widget.scrollController,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .outline
                    .withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            b.nomeBloco,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            b.id,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.outline,
                ),
          ),
          const SizedBox(height: 20),
          _LinhaDetalhe(label: 'Nome do bloco', value: b.nomeBloco),
          _LinhaDetalhe(label: 'Classificação', value: b.classificacao),
          _LinhaDetalhe(label: 'Tipo de risco', value: b.tipoRisco),
          _LinhaDetalhe(label: 'Complexidade', value: b.complexidade),
          _LinhaDetalhe(label: 'Porte sugerido', value: b.porteSugerido),
          _LinhaDetalhe(label: 'Qde. leitos mín.', value: b.qdeLeitosMin),
          _LinhaDetalhe(
              label: 'Blocos dependentes',
              value: _blocosDependentesComNomes().isEmpty
                  ? b.blocosDependentes
                  : _blocosDependentesComNomes()),
          _LinhaDetalhe(label: 'Acesso restrito', value: b.acessoRestrito),
          _LinhaDetalhe(
              label: 'Climatização especial', value: b.climatizacaoEspecial),
          _LinhaDetalhe(label: 'Gases medicinais', value: b.gasesMedicinais),
          _LinhaDetalhe(label: 'Fonte normativa', value: b.fonteNormativa),
          if (b.descricaoTecnica != null && b.descricaoTecnica!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Descrição técnica',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                  ),
            ),
            const SizedBox(height: 4),
            Text(b.descricaoTecnica!),
          ],
          if (b.motivoInclusao != null && b.motivoInclusao!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Motivo de inclusão',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                  ),
            ),
            const SizedBox(height: 4),
            Text(b.motivoInclusao!),
          ],
          if (b.especialidadesIndicadas != null &&
              b.especialidadesIndicadas!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Especialidades indicadas',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                  ),
            ),
            const SizedBox(height: 4),
            Text(b.especialidadesIndicadas!),
          ],
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Salas deste bloco',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              TextButton.icon(
                onPressed: _abrirFormNovaSala,
                icon: const Icon(Icons.add, size: 20),
                label: const Text('Cadastrar nova sala'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_carregandoSalas)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_salas.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Nenhuma sala cadastrada. Use "Cadastrar nova sala" para adicionar.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.outline,
                    ),
              ),
            )
          else
            ..._salas.map((s) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(s.nomeSala,
                        style: const TextStyle(fontWeight: FontWeight.w500)),
                    subtitle: Text(
                      [s.tipoRisco, s.areaMinM2, s.gasesMedicinais]
                          .whereType<String>()
                          .where((e) => e.isNotEmpty)
                          .join(' · '),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.medical_services_outlined),
                          tooltip: 'Padronizar equipamentos',
                          onPressed: () => _abrirPadronizarEquipamentos(s),
                        ),
                        IconButton(
                          icon: const Icon(Icons.chevron_right),
                          onPressed: () => _abrirFormEditarSala(s),
                          tooltip: 'Editar sala',
                        ),
                      ],
                    ),
                    onTap: () => _abrirFormEditarSala(s),
                  ),
                )),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _LinhaDetalhe extends StatelessWidget {
  const _LinhaDetalhe({required this.label, this.value});

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    if (value == null || value!.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              '$label:',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                    fontWeight: FontWeight.w500,
                  ),
            ),
          ),
          Expanded(child: Text(value!)),
        ],
      ),
    );
  }
}
