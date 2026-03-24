import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../modules/cnes/repositories/cnes_leitos_repository.dart';
import '../modules/cnes/repositories/cnes_servicoclassificacao_repository.dart';
import '../modules/unidades_lotacao/models/unidade_hospitalar_model.dart';
import '../modules/unidades_lotacao/repositories/unidade_hospitalar_repository.dart';
import '../theme/pedido_certo_theme.dart';

const _mesesNomes = {
  '01': 'Jan',
  '02': 'Fev',
  '03': 'Mar',
  '04': 'Abr',
  '05': 'Mai',
  '06': 'Jun',
  '07': 'Jul',
  '08': 'Ago',
  '09': 'Set',
  '10': 'Out',
  '11': 'Nov',
  '12': 'Dez',
};

/// Arredondamento ao inteiro mais próximo com indicação se foi p/ cima ou p/ baixo.
class _Arred {
  _Arred._(this.bruto, this.inteiro, this.direcao);
  final double bruto;
  final int inteiro;

  /// 0 exato, 1 p/ cima, -1 p/ baixo
  final int direcao;

  factory _Arred.de(double x) {
    if (x.isNaN || x.isInfinite) return _Arred._(x, 0, 0);
    final a = x.round();
    if ((x - a).abs() < 1e-6) return _Arred._(x, a, 0);
    if (a > x) return _Arred._(x, a, 1);
    return _Arred._(x, a, -1);
  }

  String get seta => direcao == 0 ? '=' : (direcao > 0 ? '↑' : '↓');
  String get textoArred => direcao == 0
      ? 'inteiro exato'
      : (direcao > 0 ? 'arredondado p/ cima' : 'arredondado p/ baixo');
}

class _MediasConsolidado {
  _MediasConsolidado(
      {required this.mediaLeitos,
      required this.mediaSus,
      required this.nMeses});
  final double mediaLeitos;
  final double mediaSus;
  final int nMeses;
}

_MediasConsolidado _mediasDoConsolidado(CnesLeitosConsolidado c) {
  final tl = c.timelineMeses;
  if (tl == null || tl.isEmpty) {
    return _MediasConsolidado(
      mediaLeitos: c.totalLeitos.toDouble(),
      mediaSus: c.totalLeitosSus.toDouble(),
      nMeses: 1,
    );
  }
  if (c.mes == '*') {
    final n = tl.length;
    if (n <= 0) {
      return _MediasConsolidado(mediaLeitos: 0, mediaSus: 0, nMeses: 0);
    }
    var sL = 0, sS = 0;
    for (final t in tl) {
      sL += t.totalLeitos;
      sS += t.totalLeitosSus;
    }
    return _MediasConsolidado(mediaLeitos: sL / n, mediaSus: sS / n, nMeses: n);
  }
  return _MediasConsolidado(
    mediaLeitos: c.totalLeitos.toDouble(),
    mediaSus: c.totalLeitosSus.toDouble(),
    nMeses: 1,
  );
}

/// Painel consolidado CNES (leitos + serviços/classificações) para a Visão geral.
/// Usa todas as unidades com CNES cadastrado; filtros por unidade, ano, mês, tipo de leito e especialidade.
class PainelConsolidadoCnes extends StatefulWidget {
  const PainelConsolidadoCnes({super.key});

  @override
  State<PainelConsolidadoCnes> createState() => _PainelConsolidadoCnesState();
}

class _PainelConsolidadoCnesState extends State<PainelConsolidadoCnes> {
  final _unidadeRepo = UnidadeHospitalarRepository();
  final _cnesLeitosRepo = CnesLeitosRepository();
  final _cnesServicoRepo = CnesServicoClassificacaoRepository();

  List<UnidadeHospitalarModel> _unidadesComCnes = [];
  bool _inicialCarregando = true;

  String _ano = '2026';
  String? _anoComparacao;
  String? _mesFiltro;

  /// Vazio = todas as unidades com CNES.
  final Set<String> _unidadeFiltroIds = {};

  /// Filtros adicionais (aplicados sobre os leitos já carregados do ano). Vazio = todos.
  final Set<String> _tiposLeitoFiltro = {};
  final Set<String> _especialidadesFiltro = {};

  /// Cache após filtro de unidade (sem tipo/especialidade) para recalcular sem novo fetch.
  List<CnesLeitoRow> _cacheRowsAnoPrincipal = [];
  List<CnesLeitoRow> _cacheRowsAnoComparacao = [];

  /// Base histórica completa (todos os anos) para opções dos filtros de tipo/especialidade.
  List<CnesLeitoRow> _cacheRowsTodosAnos = [];

  CnesLeitosConsolidado? _consolidado;
  CnesLeitosConsolidado? _consolidadoComparacao;
  CnesServicoClassificacaoResumo? _resumoServicos;
  bool _dadosCarregando = false;
  final ScrollController _timelineScrollController = ScrollController();

  static const _anosDisponiveis = [
    '2026',
    '2025',
    '2024',
    '2023',
    '2022',
    '2021'
  ];

  @override
  void dispose() {
    _timelineScrollController.dispose();
    super.dispose();
  }

  List<String> get _cnesLista {
    if (_unidadeFiltroIds.isEmpty) {
      return _unidadesComCnes
          .map((u) => (u.cnes ?? '').trim())
          .where((c) => c.isNotEmpty)
          .toSet()
          .toList();
    }
    final codes = <String>[];
    for (final id in _unidadeFiltroIds) {
      final u = _unidadesComCnes.cast<UnidadeHospitalarModel?>().firstWhere(
            (x) => x?.id == id,
            orElse: () => null,
          );
      final c = (u?.cnes ?? '').trim();
      if (c.isNotEmpty) codes.add(c);
    }
    return codes.toSet().toList();
  }

  static String _tipoLabel(CnesLeitoRow r) {
    final t = (r.tipoLeito ?? '').trim();
    return t.isEmpty ? 'Outros' : t;
  }

  static String _espLabel(CnesLeitoRow r) {
    final e = (r.especialidade ?? '').trim();
    return e.isEmpty ? 'Outros' : e;
  }

  List<CnesLeitoRow> _aplicarFiltroTipoEsp(List<CnesLeitoRow> rows) {
    var out = rows;
    if (_tiposLeitoFiltro.isNotEmpty) {
      out =
          out.where((r) => _tiposLeitoFiltro.contains(_tipoLabel(r))).toList();
    }
    if (_especialidadesFiltro.isNotEmpty) {
      out = out
          .where((r) => _especialidadesFiltro.contains(_espLabel(r)))
          .toList();
    }
    return out;
  }

  void _recomputarConsolidadoLeitos() {
    final CnesLeitosModoMes modoMes;
    final String? mesPass;
    if (_mesFiltro == 'todos') {
      modoMes = CnesLeitosModoMes.somaAnoTodosMeses;
      mesPass = null;
    } else if (_mesFiltro == null) {
      modoMes = CnesLeitosModoMes.ultimoMesComDado;
      mesPass = null;
    } else {
      modoMes = CnesLeitosModoMes.mesFixo;
      mesPass = _mesFiltro;
    }

    final r = _aplicarFiltroTipoEsp(_cacheRowsAnoPrincipal);
    final cons = CnesLeitosRepository.consolidadoParaMes(
      r,
      _ano,
      mesFiltro: mesPass,
      modoMes: modoMes,
      incluirTimeline: true,
    );
    CnesLeitosConsolidado? consComp;
    if (_anoComparacao != null &&
        _anoComparacao!.isNotEmpty &&
        _cacheRowsAnoComparacao.isNotEmpty) {
      final rC = _aplicarFiltroTipoEsp(_cacheRowsAnoComparacao);
      consComp = CnesLeitosRepository.consolidadoParaMes(
        rC,
        _anoComparacao!,
        mesFiltro: mesPass,
        modoMes: modoMes,
        incluirTimeline: true,
      );
    }
    setState(() {
      _consolidado = cons;
      _consolidadoComparacao = consComp;
    });
  }

  List<String> get _tiposDisponiveis {
    final set = <String>{};
    for (final row in _cacheRowsTodosAnos) {
      set.add(_tipoLabel(row));
    }
    final list = set.toList()..sort();
    return list;
  }

  List<String> get _especialidadesDisponiveis {
    final set = <String>{};
    for (final row in _cacheRowsTodosAnos) {
      if (_tiposLeitoFiltro.isNotEmpty &&
          !_tiposLeitoFiltro.contains(_tipoLabel(row))) {
        continue;
      }
      set.add(_espLabel(row));
    }
    final list = set.toList()..sort();
    return list;
  }

  /// Texto do escopo usado na Análise (unidade + tipo + especialidade).
  String _rotuloEscopoAnalise() {
    final unidade = _unidadeFiltroIds.isEmpty
        ? 'Todas as unidades (${_cnesLista.length} CNES)'
        : _unidadeFiltroIds.length == 1
            ? () {
                final id = _unidadeFiltroIds.first;
                final u =
                    _unidadesComCnes.cast<UnidadeHospitalarModel?>().firstWhere(
                          (x) => x?.id == id,
                          orElse: () => null,
                        );
                if (u == null) return 'Unidade selecionada';
                final nome =
                    u.sigla != null && u.sigla!.isNotEmpty ? u.sigla! : u.nome;
                return 'Unidade: $nome (CNES ${u.cnes ?? '—'})';
              }()
            : '${_unidadeFiltroIds.length} unidades selecionadas (${_cnesLista.length} CNES)';
    final tipo = _tiposLeitoFiltro.isEmpty
        ? 'Todos os tipos de leito'
        : _tiposLeitoFiltro.length == 1
            ? 'Tipo: ${_tiposLeitoFiltro.first}'
            : '${_tiposLeitoFiltro.length} tipos de leito';
    final esp = _especialidadesFiltro.isEmpty
        ? 'Todas as especialidades'
        : _especialidadesFiltro.length == 1
            ? 'Especialidade: ${_especialidadesFiltro.first}'
            : '${_especialidadesFiltro.length} especialidades';
    return 'Escopo da análise: $unidade · $tipo · $esp.';
  }

  String _rotuloBotaoUnidades() {
    if (_unidadeFiltroIds.isEmpty) return 'Todas';
    if (_unidadeFiltroIds.length == 1) {
      final id = _unidadeFiltroIds.first;
      final u = _unidadesComCnes.cast<UnidadeHospitalarModel?>().firstWhere(
            (x) => x?.id == id,
            orElse: () => null,
          );
      if (u == null) return '1 unidade';
      return u.sigla != null && u.sigla!.isNotEmpty ? u.sigla! : u.nome;
    }
    return '${_unidadeFiltroIds.length} unidades';
  }

  String _rotuloBotaoTipos() {
    if (_tiposLeitoFiltro.isEmpty) return 'Todos';
    if (_tiposLeitoFiltro.length == 1) return _tiposLeitoFiltro.first;
    return '${_tiposLeitoFiltro.length} tipos';
  }

  String _rotuloBotaoEspecialidades() {
    if (_especialidadesFiltro.isEmpty) return 'Todas';
    if (_especialidadesFiltro.length == 1) return _especialidadesFiltro.first;
    return '${_especialidadesFiltro.length} especialidades';
  }

  /// Rótulo do filtro de mês (mesmo significado do dropdown).
  String _rotuloMesFiltroDropdown() {
    if (_mesFiltro == null) return 'Último mês';
    if (_mesFiltro == 'todos') return 'Todos os meses';
    final m = CnesLeitosRepository.normalizarMes(_mesFiltro) ?? _mesFiltro!;
    return '$m — ${_mesesNomes[m] ?? m}';
  }

  /// Referência exibida no canto do cartão (média conforme filtro de mês).
  String _referenciaKpiMedia(CnesLeitosConsolidado c, int nMeses) {
    if (c.mes == '*') return nMeses > 0 ? 'Média · $nMeses meses' : 'Média';
    final m = CnesLeitosRepository.normalizarMes(c.mes) ?? c.mes;
    final abbr = _mesesNomes[m] ?? m;
    return '$abbr/${c.ano}';
  }

  String _tooltipMediaLeitos(CnesLeitosConsolidado c, int nMeses) {
    if (c.mes == '*') {
      return 'Média mensal = soma dos leitos nos $nMeses meses com registro ÷ $nMeses. Setas ↑↓ indicam se o inteiro exibido foi arredondado para cima ou para baixo em relação ao valor bruto.';
    }
    if (_mesFiltro != null && _mesFiltro != 'todos') {
      return 'Média no mês selecionado (equivale ao total daquele mês). Se não houver dado, mostra 0.';
    }
    return 'Média no último mês com registro no ano (equivale ao total desse mês).';
  }

  String _legendaRodapeMedias() {
    if (_mesFiltro == 'todos') {
      return '“Todos os meses”: média = média aritmética entre os meses que têm dado no ano. Mês fixo ou último mês: média = valor daquele mês. Compare com o gráfico abaixo.';
    }
    if (_mesFiltro != null && _mesFiltro != 'todos') {
      return 'Mês fixo: KPIs e gráfico refletem só o mês escolhido (0 se não houver registro).';
    }
    return 'Último mês: KPIs no último mês com dado; gráfico com todos os meses com dado no ano.';
  }

  List<String> _listaMesesUniaoTimelines() {
    final meses = _consolidado?.timelineMeses ?? [];
    final mesesComp = _consolidadoComparacao?.timelineMeses ?? [];
    final todos = <String>{};
    for (final m in meses) {
      todos.add(m.mes);
    }
    for (final m in mesesComp) {
      todos.add(m.mes);
    }
    final lista = todos.toList()
      ..sort((a, b) => (int.tryParse(a) ?? 0).compareTo(int.tryParse(b) ?? 0));
    return lista;
  }

  Widget _buildDiagnosticoLeitos() {
    final theme = Theme.of(context);
    final tipoLivre = _tiposLeitoFiltro.isEmpty;
    final espLivre = _especialidadesFiltro.isEmpty;
    late final String titulo;
    late final String corpo;
    if (tipoLivre && espLivre) {
      titulo = 'Diagnóstico · visão ampla';
      corpo =
          'Nenhum filtro em tipo de leito ou especialidade: os números agregam todas as linhas CNES do escopo (unidades/ano/mês). Use os filtros para isolar perfis clínicos ou leitos específicos.';
    } else if (!tipoLivre && espLivre) {
      titulo = 'Diagnóstico · por tipo de leito';
      corpo =
          '${_tiposLeitoFiltro.length} tipo(s) selecionado(s); todas as especialidades dentro desses tipos entram nos totais. Compare com a visão ampla para medir o peso de cada tipo.';
    } else if (tipoLivre && !espLivre) {
      titulo = 'Diagnóstico · por especialidade';
      corpo =
          '${_especialidadesFiltro.length} especialidade(s) selecionada(s), sem restringir o tipo de leito. Verifique se o recorte reflete a prática assistencial desejada.';
    } else {
      titulo = 'Diagnóstico · tipo + especialidade';
      corpo =
          'Filtro cruzado: ${_tiposLeitoFiltro.length} tipo(s) e ${_especialidadesFiltro.length} especialidade(s). Os indicadores mostram apenas linhas que atendem aos dois critérios.';
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.medical_information_outlined,
              color: PedidoCertoTheme.primaryBlue, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF111827),
                  ),
                ),
                const SizedBox(height: 4),
                Text(corpo,
                    style: theme.textTheme.bodySmall?.copyWith(
                        height: 1.35,
                        color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _limparFiltros() async {
    setState(() {
      _unidadeFiltroIds.clear();
      _anoComparacao = null;
      _mesFiltro = null;
      _tiposLeitoFiltro.clear();
      _especialidadesFiltro.clear();
    });
    await _carregarDados();
  }

  Widget _buildResumoFiltrosAplicados() {
    final theme = Theme.of(context);
    Widget chip(String texto) {
      return Chip(
        label: Text(texto, style: const TextStyle(fontSize: 12)),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        labelPadding: const EdgeInsets.symmetric(horizontal: 2),
        side: const BorderSide(color: PedidoCertoTheme.borderGray),
        backgroundColor:
            theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Filtros aplicados',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              chip('Unidade: ${_rotuloBotaoUnidades()}'),
              chip('Ano: $_ano'),
              chip(
                  'Comparar: ${(_anoComparacao == null || _anoComparacao!.isEmpty) ? '—' : _anoComparacao!}'),
              chip('Mês: ${_rotuloMesFiltroDropdown()}'),
              chip('Tipo de leito: ${_rotuloBotaoTipos()}'),
              chip('Especialidade: ${_rotuloBotaoEspecialidades()}'),
            ],
          ),
        ],
      ),
    );
  }

  static const _dialogMultiselectMaxWidth = 360.0;
  static const _dialogMultiselectMaxHeight = 260.0;

  /// Botões compactos: marcar todos e limpar (nenhum marcado = ao aplicar vira “todos/todas”).
  Widget _barraAcoesMultiselect({
    required BuildContext ctx,
    required VoidCallback onSelecionarTodas,
    required VoidCallback onLimpar,
    required String labelSelecionarTodas,
  }) {
    final style = TextButton.styleFrom(
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      minimumSize: Size.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Wrap(
        spacing: 4,
        runSpacing: 0,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          TextButton.icon(
            style: style,
            icon: Icon(Icons.select_all,
                size: 16, color: Theme.of(ctx).colorScheme.primary),
            label: Text(labelSelecionarTodas,
                style: const TextStyle(fontSize: 13)),
            onPressed: onSelecionarTodas,
          ),
          TextButton.icon(
            style: style,
            icon: Icon(Icons.layers_clear,
                size: 16, color: Theme.of(ctx).colorScheme.onSurfaceVariant),
            label:
                const Text('Limpar seleções', style: TextStyle(fontSize: 13)),
            onPressed: onLimpar,
          ),
        ],
      ),
    );
  }

  Future<void> _abrirDialogoUnidades() async {
    final sel = _unidadesComCnes.where((u) => (u.id ?? '').isNotEmpty).toList();
    final allIds = sel.map((u) => u.id!).toSet();
    if (allIds.isEmpty) return;
    final box = <Set<String>>[
      _unidadeFiltroIds.isEmpty
          ? Set<String>.from(allIds)
          : Set<String>.from(_unidadeFiltroIds),
    ];
    final applied = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          Set<String> t() => box[0];
          return AlertDialog(
            constraints:
                const BoxConstraints(maxWidth: _dialogMultiselectMaxWidth + 56),
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            titlePadding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            contentPadding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
            actionsPadding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            title: const Text('Unidades',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            content: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: _dialogMultiselectMaxWidth,
                maxHeight: _dialogMultiselectMaxHeight,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _barraAcoesMultiselect(
                      ctx: ctx,
                      labelSelecionarTodas: 'Selecionar todas',
                      onSelecionarTodas: () {
                        box[0] = Set<String>.from(allIds);
                        setLocal(() {});
                      },
                      onLimpar: () {
                        box[0] = <String>{};
                        setLocal(() {});
                      },
                    ),
                    ...sel.map((u) {
                      final id = u.id!;
                      return CheckboxListTile(
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 0),
                        controlAffinity: ListTileControlAffinity.leading,
                        value: t().contains(id),
                        onChanged: (checked) {
                          if (checked == true) {
                            t().add(id);
                          } else {
                            t().remove(id);
                          }
                          setLocal(() {});
                        },
                        title: Text(
                          u.sigla != null && u.sigla!.isNotEmpty
                              ? u.sigla!
                              : u.nome,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),
                        subtitle: Text(
                          'CNES ${u.cnes ?? '—'}',
                          style: Theme.of(ctx)
                              .textTheme
                              .bodySmall
                              ?.copyWith(fontSize: 11),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                style:
                    TextButton.styleFrom(visualDensity: VisualDensity.compact),
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Aplicar'),
              ),
            ],
          );
        },
      ),
    );
    if (applied != true || !mounted) return;
    setState(() {
      final chosen = box[0];
      if (chosen.isEmpty || chosen.length >= allIds.length) {
        _unidadeFiltroIds.clear();
      } else {
        _unidadeFiltroIds
          ..clear()
          ..addAll(chosen);
      }
    });
    await _carregarDados();
  }

  Future<void> _abrirDialogoTiposLeito() async {
    final tipos = _tiposDisponiveis;
    if (tipos.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'Nenhum tipo de leito disponível no histórico para os filtros atuais.')),
        );
      }
      return;
    }
    final all = tipos.toSet();
    final box = <Set<String>>[
      _tiposLeitoFiltro.isEmpty
          ? Set<String>.from(all)
          : Set<String>.from(_tiposLeitoFiltro),
    ];
    final applied = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          Set<String> t() => box[0];
          return AlertDialog(
            constraints:
                const BoxConstraints(maxWidth: _dialogMultiselectMaxWidth + 56),
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            titlePadding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            contentPadding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
            actionsPadding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            title: const Text('Tipo de leito',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            content: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: _dialogMultiselectMaxWidth,
                maxHeight: _dialogMultiselectMaxHeight,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _barraAcoesMultiselect(
                      ctx: ctx,
                      labelSelecionarTodas: 'Selecionar todos',
                      onSelecionarTodas: () {
                        box[0] = Set<String>.from(all);
                        setLocal(() {});
                      },
                      onLimpar: () {
                        box[0] = <String>{};
                        setLocal(() {});
                      },
                    ),
                    ...tipos.map(
                      (tipo) => CheckboxListTile(
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 0),
                        controlAffinity: ListTileControlAffinity.leading,
                        value: t().contains(tipo),
                        onChanged: (checked) {
                          if (checked == true) {
                            t().add(tipo);
                          } else {
                            t().remove(tipo);
                          }
                          setLocal(() {});
                        },
                        title: Text(tipo,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                style:
                    TextButton.styleFrom(visualDensity: VisualDensity.compact),
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Aplicar'),
              ),
            ],
          );
        },
      ),
    );
    if (applied != true || !mounted) return;
    setState(() {
      final chosen = box[0];
      if (chosen.isEmpty || chosen.length >= all.length) {
        _tiposLeitoFiltro.clear();
      } else {
        _tiposLeitoFiltro
          ..clear()
          ..addAll(chosen);
      }
      final ok = _especialidadesDisponiveis.toSet();
      _especialidadesFiltro.removeWhere((e) => !ok.contains(e));
    });
    _recomputarConsolidadoLeitos();
  }

  Future<void> _abrirDialogoEspecialidades() async {
    final esps = _especialidadesDisponiveis;
    if (esps.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'Nenhuma especialidade disponível no histórico para os filtros atuais.')),
        );
      }
      return;
    }
    final all = esps.toSet();
    final box = <Set<String>>[
      _especialidadesFiltro.isEmpty
          ? Set<String>.from(all)
          : Set<String>.from(_especialidadesFiltro),
    ];
    final applied = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          Set<String> t() => box[0];
          return AlertDialog(
            constraints:
                const BoxConstraints(maxWidth: _dialogMultiselectMaxWidth + 56),
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            titlePadding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            contentPadding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
            actionsPadding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            title: const Text('Especialidade',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            content: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: _dialogMultiselectMaxWidth,
                maxHeight: _dialogMultiselectMaxHeight,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _barraAcoesMultiselect(
                      ctx: ctx,
                      labelSelecionarTodas: 'Selecionar todas',
                      onSelecionarTodas: () {
                        box[0] = Set<String>.from(all);
                        setLocal(() {});
                      },
                      onLimpar: () {
                        box[0] = <String>{};
                        setLocal(() {});
                      },
                    ),
                    ...esps.map(
                      (e) => CheckboxListTile(
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 0),
                        controlAffinity: ListTileControlAffinity.leading,
                        value: t().contains(e),
                        onChanged: (checked) {
                          if (checked == true) {
                            t().add(e);
                          } else {
                            t().remove(e);
                          }
                          setLocal(() {});
                        },
                        title: Text(e,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                style:
                    TextButton.styleFrom(visualDensity: VisualDensity.compact),
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Aplicar'),
              ),
            ],
          );
        },
      ),
    );
    if (applied != true || !mounted) return;
    setState(() {
      final chosen = box[0];
      if (chosen.isEmpty || chosen.length >= all.length) {
        _especialidadesFiltro.clear();
      } else {
        _especialidadesFiltro
          ..clear()
          ..addAll(chosen);
      }
    });
    _recomputarConsolidadoLeitos();
  }

  Widget _campoFiltroToque({
    required String label,
    required String textoExibido,
    required VoidCallback onTap,
    bool enabled = true,
  }) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(4),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          suffixIcon: Icon(
            Icons.arrow_drop_down,
            color: enabled ? null : Theme.of(context).disabledColor,
          ),
        ),
        child: Text(
          textoExibido,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: enabled ? null : Theme.of(context).disabledColor,
              ),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _carregarUnidades();
  }

  Future<void> _carregarUnidades() async {
    setState(() => _inicialCarregando = true);
    try {
      final todas = await _unidadeRepo.getAll();
      final comCnes =
          todas.where((u) => (u.cnes ?? '').trim().isNotEmpty).toList();
      if (mounted) {
        setState(() {
          _unidadesComCnes = comCnes;
          _inicialCarregando = false;
        });
        _carregarDados();
      }
    } catch (_) {
      if (mounted) setState(() => _inicialCarregando = false);
    }
  }

  Future<void> _carregarDados() async {
    final cnesLista = _cnesLista;
    if (cnesLista.isEmpty) {
      setState(() {
        _consolidado = null;
        _consolidadoComparacao = null;
        _resumoServicos = null;
        _cacheRowsAnoPrincipal = [];
        _cacheRowsAnoComparacao = [];
        _cacheRowsTodosAnos = [];
        _dadosCarregando = false;
      });
      return;
    }
    setState(() => _dadosCarregando = true);
    try {
      final rowsLeitos =
          await _cnesLeitosRepo.getPorCnesListaAno(cnesLista, _ano);
      final rowsTodosAnos =
          await _cnesLeitosRepo.getPorCnesListaTodosAnos(cnesLista);
      final allowedCnes =
          cnesLista.map((c) => c.trim()).where((c) => c.isNotEmpty).toSet();
      List<CnesLeitoRow> rowsFiltradas = _unidadeFiltroIds.isEmpty
          ? rowsLeitos
          : rowsLeitos
              .where((r) => allowedCnes.contains((r.codigoCnes ?? '').trim()))
              .toList();
      List<CnesLeitoRow> rowsHistFiltradas = _unidadeFiltroIds.isEmpty
          ? rowsTodosAnos
          : rowsTodosAnos
              .where((r) => allowedCnes.contains((r.codigoCnes ?? '').trim()))
              .toList();
      List<CnesLeitoRow> rowsCompF = [];
      if (_anoComparacao != null && _anoComparacao!.isNotEmpty) {
        final rowsComp = await _cnesLeitosRepo.getPorCnesListaAno(
            cnesLista, _anoComparacao!);
        rowsCompF = _unidadeFiltroIds.isEmpty
            ? rowsComp
            : rowsComp
                .where((r) => allowedCnes.contains((r.codigoCnes ?? '').trim()))
                .toList();
      }
      // Serviços: respeita o filtro de ano; se não houver dados no ano selecionado, usa o ano mais recente com dados
      List<CnesServicoClassificacaoRow> rowsServicos =
          await _cnesServicoRepo.getPorCnesListaAno(cnesLista, _ano);
      String anoServicos = _ano;
      if (rowsServicos.isEmpty) {
        final resultRecente =
            await _cnesServicoRepo.getPorCnesListaAnoMaisRecente(cnesLista);
        rowsServicos = resultRecente.rows;
        anoServicos = resultRecente.ano;
      }
      final resumoServ = rowsServicos.isEmpty
          ? null
          : CnesServicoClassificacaoRepository.resumo(
              rowsServicos, anoServicos);
      if (mounted) {
        setState(() {
          _cacheRowsAnoPrincipal = rowsFiltradas;
          _cacheRowsAnoComparacao = rowsCompF;
          _cacheRowsTodosAnos = rowsHistFiltradas;
          _resumoServicos = resumoServ;
          _dadosCarregando = false;
        });
        _recomputarConsolidadoLeitos();
      }
    } catch (_) {
      if (mounted) setState(() => _dadosCarregando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_inicialCarregando) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_unidadesComCnes.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            'Nenhuma unidade com CNES cadastrado. Cadastre o código CNES nas unidades para ver o painel consolidado.',
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: PedidoCertoTheme.labelGray),
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final twoCols = w >= 900;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Painel consolidado CNES',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF111827),
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              'Leitos e serviços/classificações das unidades (dados CNES). Filtre por unidade, ano, mês, tipo de leito e especialidade.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 6),
            Text(
              'Vinculo: CodigoCNES (tabelas CNES) = CNES da unidade. Apenas unidades com CNES cadastrado entram no consolidado.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontStyle: FontStyle.italic,
                  ),
            ),
            const SizedBox(height: 16),
            _buildFiltros(),
            if (!_dadosCarregando) ...[
              const SizedBox(height: 10),
              _buildResumoFiltrosAplicados(),
            ],
            const SizedBox(height: 16),
            if (_dadosCarregando)
              const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()))
            else if (twoCols)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 1,
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildSecaoIndicadoresLeitos(),
                          if (_consolidado?.timelineMeses != null &&
                              _consolidado!.timelineMeses!.isNotEmpty) ...[
                            const SizedBox(height: 20),
                            _buildTimeline(),
                          ],
                          if (_consolidado != null &&
                              _consolidado!.porTipoLeito != null &&
                              _consolidado!.porTipoLeito!.isNotEmpty) ...[
                            const SizedBox(height: 20),
                            _buildPorTipoLeito(),
                          ],
                          if (_consolidadoComparacao != null) ...[
                            const SizedBox(height: 16),
                            _buildComparacao(),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    flex: 1,
                    child: _buildCardServicos(),
                  ),
                ],
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSecaoIndicadoresLeitos(),
                  if (_consolidado?.timelineMeses != null &&
                      _consolidado!.timelineMeses!.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _buildTimeline(),
                  ],
                  if (_consolidado != null &&
                      _consolidado!.porTipoLeito != null &&
                      _consolidado!.porTipoLeito!.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _buildPorTipoLeito(),
                  ],
                  if (_consolidadoComparacao != null) ...[
                    const SizedBox(height: 16),
                    _buildComparacao(),
                  ],
                  const SizedBox(height: 20),
                  _buildCardServicos(),
                ],
              ),
          ],
        );
      },
    );
  }

  Widget _buildFiltros() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: PedidoCertoTheme.borderGray),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Filtros',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: PedidoCertoTheme.primaryBlue,
                        ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _unidadesComCnes.isEmpty ? null : _limparFiltros,
                  icon: const Icon(Icons.filter_alt_off,
                      size: 18, color: PedidoCertoTheme.primaryBlue),
                  label: const Text('Limpar filtros'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, c) {
                final narrow = c.maxWidth < 600;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: narrow ? c.maxWidth : 220,
                      child: _campoFiltroToque(
                        label: 'Unidade',
                        textoExibido: _rotuloBotaoUnidades(),
                        onTap: _abrirDialogoUnidades,
                      ),
                    ),
                    SizedBox(
                      width: narrow ? c.maxWidth * 0.45 : 100,
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _ano,
                        decoration: const InputDecoration(
                          labelText: 'Ano',
                          border: OutlineInputBorder(),
                          contentPadding: EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                        ),
                        items: _anosDisponiveis
                            .map((a) =>
                                DropdownMenuItem(value: a, child: Text(a)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setState(() {
                              _ano = v;
                              if (_anoComparacao == v) _anoComparacao = null;
                              _carregarDados();
                            });
                          }
                        },
                      ),
                    ),
                    SizedBox(
                      width: narrow ? c.maxWidth * 0.45 : 140,
                      child: DropdownButtonFormField<String?>(
                        isExpanded: true,
                        initialValue:
                            _anoComparacao == _ano ? null : _anoComparacao,
                        decoration: const InputDecoration(
                          labelText: 'Comparar com ano',
                          border: OutlineInputBorder(),
                          contentPadding: EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                        ),
                        items: [
                          const DropdownMenuItem(value: null, child: Text('—')),
                          ..._anosDisponiveis.where((a) => a != _ano).map((a) =>
                              DropdownMenuItem(value: a, child: Text(a))),
                        ],
                        onChanged: (v) {
                          setState(() {
                            _anoComparacao = v;
                            // Ao comparar anos, forçamos visão anual completa.
                            if (v != null && v.isNotEmpty) {
                              _mesFiltro = 'todos';
                            }
                          });
                          _carregarDados();
                        },
                      ),
                    ),
                    SizedBox(
                      width: narrow ? c.maxWidth : 180,
                      child: DropdownButtonFormField<String?>(
                        key: ValueKey<String>(
                            'mes_${_ano}_${_cacheRowsAnoPrincipal.length}'),
                        isExpanded: true,
                        initialValue: _mesFiltro,
                        decoration: const InputDecoration(
                          labelText: 'Mês',
                          border: OutlineInputBorder(),
                          contentPadding: EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                        ),
                        items: [
                          const DropdownMenuItem(
                              value: null, child: Text('Último mês')),
                          const DropdownMenuItem(
                              value: 'todos', child: Text('Todos os meses')),
                          ...List.generate(12, (i) {
                            final mes = (i + 1).toString().padLeft(2, '0');
                            return DropdownMenuItem(
                                value: mes,
                                child:
                                    Text('$mes - ${_mesesNomes[mes] ?? mes}'));
                          }),
                        ],
                        onChanged: (v) {
                          setState(() {
                            _mesFiltro = v;
                          });
                          _recomputarConsolidadoLeitos();
                        },
                      ),
                    ),
                    SizedBox(
                      width: narrow ? c.maxWidth : 200,
                      child: _campoFiltroToque(
                        label: 'Tipo de leito',
                        textoExibido: _rotuloBotaoTipos(),
                        onTap: _abrirDialogoTiposLeito,
                        enabled: _cacheRowsAnoPrincipal.isNotEmpty,
                      ),
                    ),
                    SizedBox(
                      width: narrow ? c.maxWidth : 280,
                      child: _campoFiltroToque(
                        label: 'Especialidade',
                        textoExibido: _rotuloBotaoEspecialidades(),
                        onTap: _abrirDialogoEspecialidades,
                        enabled: _cacheRowsAnoPrincipal.isNotEmpty,
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSecaoIndicadoresLeitos() {
    final c = _consolidado;
    if (c == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: Text(
              'Nenhum dado de leitos CNES para o período.',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: PedidoCertoTheme.labelGray),
            ),
          ),
        ),
      );
    }
    final comp = _consolidadoComparacao;
    final med = _mediasDoConsolidado(c);
    final arL = _Arred.de(med.mediaLeitos);
    final arS = _Arred.de(med.mediaSus);
    final pctRaw =
        med.mediaLeitos > 0 ? (med.mediaSus / med.mediaLeitos * 100) : 0.0;
    final arPct = _Arred.de(pctRaw);
    final unidades = _cnesLista.length;
    final tip = _tooltipMediaLeitos(c, med.nMeses);
    final tituloLeitos = c.mes == '*'
        ? 'Média de leitos no ano (entre meses com dado)'
        : 'Média de leitos no período filtrado';

    return LayoutBuilder(
      builder: (context, ctx) {
        final w = ctx.maxWidth;
        final count = w > 700 ? 4 : (w > 460 ? 3 : 2);
        final theme = Theme.of(context);

        final gridPrincipal = GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: count,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          // Largura/altura: valor < 1 = célula mais alta (evita overflow no _KpiCard).
          childAspectRatio: count >= 4 ? 0.86 : 0.80,
          children: [
            _KpiCard(
              titulo: tituloLeitos,
              valor: '${arL.inteiro}',
              subtitulo: _referenciaKpiMedia(c, med.nMeses),
              icon: Icons.bed,
              cor: PedidoCertoTheme.primaryBlue,
              tooltipMessage: tip,
              linhaBruto: med.nMeses > 0
                  ? 'Bruto: ${med.mediaLeitos.toStringAsFixed(2)} leitos/mês'
                  : null,
              arred: arL,
            ),
            _KpiCard(
              titulo: 'Média Leitos SUS',
              valor: '${arS.inteiro}',
              subtitulo: _referenciaKpiMedia(c, med.nMeses),
              icon: Icons.medical_services,
              cor: PedidoCertoTheme.tealAccent,
              tooltipMessage: tip,
              linhaBruto: med.nMeses > 0
                  ? 'Bruto: ${med.mediaSus.toStringAsFixed(2)} leitos/mês'
                  : null,
              arred: arS,
            ),
            _KpiCard(
              titulo: '% SUS (sobre média de leitos)',
              valor: '${arPct.inteiro}%',
              subtitulo: 'Proporção média',
              icon: Icons.percent,
              cor: PedidoCertoTheme.successGreen,
              linhaBruto: 'Bruto: ${pctRaw.toStringAsFixed(2)}%',
              arred: arPct,
            ),
            _cardUnidadesNoEscopo(c, unidades, _cacheRowsAnoPrincipal),
          ],
        );

        Widget? blocoComparacao;
        if (comp != null) {
          final mc = _mediasDoConsolidado(comp);
          final arLC = _Arred.de(mc.mediaLeitos);
          final arSC = _Arred.de(mc.mediaSus);
          final pctCRaw =
              mc.mediaLeitos > 0 ? (mc.mediaSus / mc.mediaLeitos * 100) : 0.0;
          final arPctC = _Arred.de(pctCRaw);
          final countC = count;
          final gridC = GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: countC,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: countC >= 3 ? 1.02 : 0.92,
            children: [
              _KpiCard(
                titulo: 'Média leitos (${comp.ano})',
                valor: '${arLC.inteiro}',
                subtitulo: _referenciaKpiMedia(comp, mc.nMeses),
                icon: Icons.bed,
                cor: PedidoCertoTheme.tealAccent,
                tooltipMessage: _tooltipMediaLeitos(comp, mc.nMeses),
                linhaBruto:
                    'Bruto: ${mc.mediaLeitos.toStringAsFixed(2)} leitos/mês',
                arred: arLC,
              ),
              _KpiCard(
                titulo: 'Média SUS (${comp.ano})',
                valor: '${arSC.inteiro}',
                subtitulo: _referenciaKpiMedia(comp, mc.nMeses),
                icon: Icons.medical_services,
                cor: PedidoCertoTheme.tealAccent,
                tooltipMessage: _tooltipMediaLeitos(comp, mc.nMeses),
                linhaBruto:
                    'Bruto: ${mc.mediaSus.toStringAsFixed(2)} leitos/mês',
                arred: arSC,
              ),
              _KpiCard(
                titulo: '% SUS (${comp.ano})',
                valor: '${arPctC.inteiro}%',
                subtitulo: 'Proporção média',
                icon: Icons.percent,
                cor: PedidoCertoTheme.tealAccent,
                linhaBruto: 'Bruto: ${pctCRaw.toStringAsFixed(2)}%',
                arred: arPctC,
              ),
              _cardUnidadesNoEscopo(comp, unidades, _cacheRowsAnoComparacao),
            ],
          );

          Widget? faixaAnalise;
          final lista = _listaMesesUniaoTimelines();
          final anoP = int.tryParse(c.ano);
          final anoC = int.tryParse(comp.ano);
          if (lista.isNotEmpty && anoP != null && anoC != null) {
            final mesesTl = c.timelineMeses ?? [];
            final mesesCompTl = comp.timelineMeses ?? [];
            final menorPrimeiro = anoC < anoP;
            final tlEsq = menorPrimeiro ? mesesCompTl : mesesTl;
            final tlDir = menorPrimeiro ? mesesTl : mesesCompTl;
            final anoEsq = menorPrimeiro ? comp.ano : c.ano;
            final anoDir = menorPrimeiro ? c.ano : comp.ano;
            // Média dos meses que realmente têm dado em cada ano (não usa união dos meses).
            final nE = tlEsq.length;
            final nD = tlDir.length;
            final sumE = tlEsq.fold<int>(0, (s, e) => s + e.totalLeitos);
            final sumD = tlDir.fold<int>(0, (s, e) => s + e.totalLeitos);
            final mediaE = nE > 0 ? sumE / nE : 0.0;
            final mediaD = nD > 0 ? sumD / nD : 0.0;
            final n = math.max(nE, nD);
            final arME = _Arred.de(mediaE);
            final arMD = _Arred.de(mediaD);
            final diff = mediaD - mediaE;
            final pctVar =
                mediaE > 0 ? (diff / mediaE * 100) : (mediaD > 0 ? 100.0 : 0.0);
            final arDiff = _Arred.de(diff);
            final arPctV = _Arred.de(pctVar);
            final corVar = diff >= 0
                ? PedidoCertoTheme.successGreen
                : PedidoCertoTheme.errorRed;
            faixaAnalise = Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              margin: const EdgeInsets.only(top: 12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: PedidoCertoTheme.borderGray),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Análise comparativa (mesmos meses do gráfico · n = $n)',
                    style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF111827)),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _rotuloEscopoAnalise(),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 14,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _miniAnaliseMedia('Média $anoEsq', arME, mediaE),
                      _miniAnaliseMedia('Média $anoDir', arMD, mediaD),
                      Tooltip(
                        message:
                            'Variação das médias: bruto Δ = ${diff.toStringAsFixed(2)} leitos/mês · bruto % = ${pctVar.toStringAsFixed(2)}%',
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: corVar.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: corVar.withValues(alpha: 0.35)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Variação (média $anoEsq → $anoDir)',
                                style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${diff >= 0 ? '+' : ''}${arDiff.inteiro} leitos/mês',
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            color: corVar),
                                  ),
                                  if (arDiff.direcao != 0) ...[
                                    const SizedBox(width: 6),
                                    Text(arDiff.seta,
                                        style: TextStyle(
                                            fontWeight: FontWeight.w900,
                                            color: corVar,
                                            fontSize: 18)),
                                  ],
                                ],
                              ),
                              Text(
                                '${pctVar >= 0 ? '+' : ''}${arPctV.inteiro}% ${arPctV.direcao != 0 ? arPctV.seta : ''}  ·  bruto ${pctVar.toStringAsFixed(2)}%',
                                style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w600, color: corVar),
                              ),
                              Text(
                                arDiff.textoArred,
                                style: theme.textTheme.labelSmall?.copyWith(
                                    fontSize: 9, fontStyle: FontStyle.italic),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }

          blocoComparacao = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 18),
              Text(
                'Indicadores — ano de comparação (${comp.ano})',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: PedidoCertoTheme.tealAccent,
                ),
              ),
              const SizedBox(height: 10),
              gridC,
              if (faixaAnalise != null) faixaAnalise,
            ],
          );
        }

        return Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
                color: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.22)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.analytics_outlined,
                        color: PedidoCertoTheme.primaryBlue, size: 26),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Indicadores de leitos (médias)',
                            style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF111827)),
                          ),
                          Text(
                            'Ano principal $_ano · valores inteiros arredondados com indicação ↑↓',
                            style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _buildDiagnosticoLeitos(),
                Text(
                  _rotuloEscopoAnalise(),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontStyle: FontStyle.italic,
                  ),
                ),
                const SizedBox(height: 12),
                gridPrincipal,
                if (blocoComparacao != null) blocoComparacao,
                const SizedBox(height: 10),
                Text(
                  _legendaRodapeMedias(),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontStyle: FontStyle.italic,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _miniAnaliseMedia(String titulo, _Arred ar, double bruto) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: PedidoCertoTheme.borderGray),
        color: theme.colorScheme.surface,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(titulo,
              style: theme.textTheme.labelSmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${ar.inteiro} leitos/mês',
                style: theme.textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              if (ar.direcao != 0) ...[
                const SizedBox(width: 6),
                Text(ar.seta,
                    style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: PedidoCertoTheme.primaryBlue)),
              ],
            ],
          ),
          Text('Bruto ${bruto.toStringAsFixed(2)}',
              style: theme.textTheme.labelSmall?.copyWith(fontSize: 10)),
          Text(ar.textoArred,
              style: theme.textTheme.labelSmall
                  ?.copyWith(fontSize: 9, fontStyle: FontStyle.italic)),
        ],
      ),
    );
  }

  Widget _cardUnidadesNoEscopo(
    CnesLeitosConsolidado c,
    int unidades,
    List<CnesLeitoRow> rowsAno,
  ) {
    final rowsBase = _aplicarFiltroTipoEsp(rowsAno);
    final mesAlvo =
        c.mes == '*' ? null : CnesLeitosRepository.normalizarMes(c.mes);
    final rowsPeriodo = mesAlvo == null
        ? rowsBase
        : rowsBase
            .where((r) =>
                (CnesLeitosRepository.normalizarMes(r.mes) ?? '') == mesAlvo)
            .toList();

    /// Por unidade: soma leitos em cada mês; a exibição usa média entre meses com dado (não soma no ano).
    final leitosPorCnesMes = <String, Map<String, int>>{};
    for (final r in rowsPeriodo) {
      final cnes = (r.codigoCnes ?? '').trim();
      if (cnes.isEmpty) continue;
      final mes = CnesLeitosRepository.normalizarMes(r.mes) ?? '';
      if (mes.isEmpty) continue;
      leitosPorCnesMes.putIfAbsent(cnes, () => {});
      final porMes = leitosPorCnesMes[cnes]!;
      porMes[mes] = (porMes[mes] ?? 0) + r.qtdExistenteInt;
    }

    final nomes = <String, String>{};
    for (final u in _unidadesComCnes) {
      final cnes = (u.cnes ?? '').trim();
      if (cnes.isEmpty) continue;
      final nome = (u.sigla != null && u.sigla!.trim().isNotEmpty)
          ? u.sigla!.trim()
          : u.nome;
      nomes[cnes] = nome;
    }

    final linhas = leitosPorCnesMes.entries.map((e) {
      final porMes = e.value;
      final somaMeses = porMes.values.fold<int>(0, (a, b) => a + b);
      final media = porMes.isEmpty ? 0.0 : somaMeses / porMes.length;
      return (cnes: e.key, nome: nomes[e.key] ?? e.key, media: media);
    }).toList()
      ..sort((a, b) => b.media.compareTo(a.media));

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: PedidoCertoTheme.warningOrange.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.business,
                    color: PedidoCertoTheme.warningOrange, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Unidades no escopo',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF111827),
                        ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  '$unidades',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF111827),
                      ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: linhas.isEmpty
                  ? Text(
                      'Sem dados por unidade no período.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    )
                  : ListView.separated(
                      itemCount: linhas.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 4),
                      itemBuilder: (context, i) {
                        final l = linhas[i];
                        return Row(
                          children: [
                            Expanded(
                              child: Text(
                                l.nome,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF374151),
                                    ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${l.media.toStringAsFixed(1)} leitos',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ],
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeline() {
    final meses = _consolidado?.timelineMeses ?? [];
    if (meses.isEmpty) return const SizedBox.shrink();

    final comp = _consolidadoComparacao;
    final mesesComp = comp?.timelineMeses ?? [];
    final todosMeses = <String>{
      ...meses.map((e) => e.mes),
      ...mesesComp.map((e) => e.mes)
    };
    final listaMeses = todosMeses.toList()..sort();
    if (listaMeses.isEmpty) return const SizedBox.shrink();

    int valorMes(String mes, List<CnesLeitosMesTimeline>? list) {
      if (list == null) return 0;
      for (final e in list) {
        if (e.mes == mes) return e.totalLeitos;
      }
      return 0;
    }

    final int? anoPrincipal = int.tryParse(_consolidado?.ano ?? '');
    final int? anoCompInt = comp != null ? int.tryParse(comp.ano) : null;
    final bool temComp =
        comp != null && anoCompInt != null && anoPrincipal != null;
    final bool menorAnoEhComparacao = temComp && anoCompInt < anoPrincipal;

    final List<CnesLeitosMesTimeline> tlEsquerda =
        temComp ? (menorAnoEhComparacao ? mesesComp : meses) : meses;
    final List<CnesLeitosMesTimeline> tlDireita = temComp
        ? (menorAnoEhComparacao ? meses : mesesComp)
        : const <CnesLeitosMesTimeline>[];

    final String anoEsquerda = temComp
        ? (menorAnoEhComparacao ? comp.ano : _consolidado!.ano)
        : (_consolidado?.ano ?? '');
    final String anoDireita =
        temComp ? (menorAnoEhComparacao ? _consolidado!.ano : comp.ano) : '';
    final String anoRotuloAbaixo =
        temComp ? '$anoEsquerda/$anoDireita' : anoEsquerda;

    const corAnoMenor = PedidoCertoTheme.tealAccent;
    const corAnoMaior = PedidoCertoTheme.primaryBlue;

    final maxVal = listaMeses.fold<int>(0, (acc, mes) {
      final vE = valorMes(mes, tlEsquerda);
      final vD = temComp ? valorMes(mes, tlDireita) : 0;
      return math.max(acc, math.max(vE, vD));
    });
    final maxY = (maxVal * 1.15).clamp(1.0, double.infinity);

    const barHeight = 140.0;
    const barWidth = 28.0;
    const gap = 6.0;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: PedidoCertoTheme.borderGray),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.timeline,
                    color: PedidoCertoTheme.primaryBlue, size: 22),
                const SizedBox(width: 8),
                Text(
                  temComp
                      ? 'Linha do tempo - Leitos por mês ($anoEsquerda vs $anoDireita)'
                      : 'Linha do tempo - Leitos por mês (${_consolidado?.ano ?? ''})',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF111827),
                      ),
                ),
              ],
            ),
            if (temComp) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 16,
                runSpacing: 4,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: corAnoMenor.withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        anoEsquerda,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: corAnoMaior.withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        anoDireita,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            ScrollConfiguration(
              behavior: const _DesktopDragScrollBehavior(),
              child: GestureDetector(
                onHorizontalDragUpdate: (details) {
                  if (!_timelineScrollController.hasClients) return;
                  final next =
                      _timelineScrollController.offset - details.delta.dx;
                  final min =
                      _timelineScrollController.position.minScrollExtent;
                  final max =
                      _timelineScrollController.position.maxScrollExtent;
                  _timelineScrollController.jumpTo(next.clamp(min, max));
                },
                child: Scrollbar(
                  controller: _timelineScrollController,
                  thumbVisibility: true,
                  trackVisibility: true,
                  interactive: true,
                  child: SingleChildScrollView(
                    controller: _timelineScrollController,
                    scrollDirection: Axis.horizontal,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minWidth: math.max(
                          (listaMeses.length *
                                  ((barWidth * (temComp ? 2 : 1)) +
                                      (temComp ? gap : 0) +
                                      12.0)) +
                              24,
                          900,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: listaMeses.map((mes) {
                          final vEsq = valorMes(mes, tlEsquerda);
                          final vDir = temComp ? valorMes(mes, tlDireita) : 0;
                          final altEsq =
                              maxY > 0 ? (vEsq / maxY) * barHeight : 0.0;
                          final altDir =
                              maxY > 0 ? (vDir / maxY) * barHeight : 0.0;

                          final variacaoTxt = vEsq == 0
                              ? (vDir > 0 ? '?' : '')
                              : (vDir >= vEsq
                                  ? '+${((vDir - vEsq) / vEsq * 100).toStringAsFixed(1)}%'
                                  : '${((vDir - vEsq) / vEsq * 100).toStringAsFixed(1)}%');
                          final variacaoCor = vEsq == 0
                              ? Theme.of(context).colorScheme.onSurfaceVariant
                              : (vDir >= vEsq
                                  ? PedidoCertoTheme.successGreen
                                  : PedidoCertoTheme.errorRed);

                          return Tooltip(
                            message: temComp
                                ? '${_mesesNomes[mes] ?? mes}: $anoEsquerda = $vEsq leitos | $anoDireita = $vDir leitos'
                                : '${_mesesNomes[mes] ?? mes}: $anoEsquerda = $vEsq leitos',
                            child: Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    height: 22,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: temComp
                                          ? [
                                              SizedBox(
                                                width: barWidth,
                                                child: Text(
                                                  vEsq > 0 ? '$vEsq' : '',
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .labelSmall
                                                      ?.copyWith(
                                                        color: corAnoMenor,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        fontSize: 10,
                                                      ),
                                                ),
                                              ),
                                              const SizedBox(width: gap),
                                              SizedBox(
                                                width: barWidth,
                                                child: Text(
                                                  vDir > 0 ? '$vDir' : '',
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .labelSmall
                                                      ?.copyWith(
                                                        color: corAnoMaior,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        fontSize: 10,
                                                      ),
                                                ),
                                              ),
                                            ]
                                          : [
                                              Text(
                                                vEsq > 0 ? '$vEsq' : '',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .labelSmall
                                                    ?.copyWith(
                                                      color: corAnoMaior,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      fontSize: 11,
                                                    ),
                                              ),
                                            ],
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Container(
                                        width: barWidth,
                                        height: altEsq.clamp(6.0, barHeight),
                                        decoration: BoxDecoration(
                                          color: (temComp
                                                  ? corAnoMenor
                                                  : corAnoMaior)
                                              .withValues(alpha: 0.8),
                                          borderRadius:
                                              BorderRadius.circular(4),
                                        ),
                                      ),
                                      if (temComp) ...[
                                        const SizedBox(width: gap),
                                        Container(
                                          width: barWidth,
                                          height: altDir.clamp(6.0, barHeight),
                                          decoration: BoxDecoration(
                                            color: corAnoMaior.withValues(
                                                alpha: 0.8),
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _mesesNomes[mes] ?? mes,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant,
                                          fontSize: 10,
                                        ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    anoRotuloAbaixo,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant
                                              .withValues(alpha: 0.9),
                                          fontSize: 9,
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                  if (temComp && (vEsq > 0 || vDir > 0)) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      variacaoTxt,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            fontSize: 9,
                                            fontWeight: FontWeight.w600,
                                            color: variacaoCor,
                                          ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                          }).toList(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (temComp) ...[
              const SizedBox(height: 20),
              const Divider(height: 1),
              const SizedBox(height: 14),
              Text(
                'Demonstrativo - variação % ($anoEsquerda -> $anoDireita)',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF111827),
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                'Linha = variação percentual mês a mês (base ano $anoEsquerda). Veja a tabela para totais e arredondamentos.',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 200,
                child: _graficoLinhaVariacao(
                  listaMeses: listaMeses,
                  valorMes: valorMes,
                  tlEsq: tlEsquerda,
                  tlDir: tlDireita,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Detalhamento mes a mes',
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, tb) => SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: tb.maxWidth),
                    child: _tabelaVariacaoMensal(
                      listaMeses: listaMeses,
                      valorMes: valorMes,
                      tlEsq: tlEsquerda,
                      tlDir: tlDireita,
                      anoEsq: anoEsquerda,
                      anoDir: anoDireita,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _graficoLinhaVariacao({
    required List<String> listaMeses,
    required int Function(String mes, List<CnesLeitosMesTimeline>? list)
        valorMes,
    required List<CnesLeitosMesTimeline> tlEsq,
    required List<CnesLeitosMesTimeline> tlDir,
  }) {
    final spots = <FlSpot>[];
    for (var i = 0; i < listaMeses.length; i++) {
      final mes = listaMeses[i];
      final ve = valorMes(mes, tlEsq);
      final vd = valorMes(mes, tlDir);
      double y;
      if (ve <= 0) {
        y = vd > 0 ? 100.0 : 0.0;
      } else {
        y = (vd - ve) / ve * 100.0;
      }
      y = y.clamp(-200.0, 200.0);
      spots.add(FlSpot(i.toDouble(), y));
    }
    if (spots.isEmpty) {
      return const Center(child: Text('Sem pontos para o gráfico.'));
    }
    var minY = spots.map((s) => s.y).reduce(math.min);
    var maxY = spots.map((s) => s.y).reduce(math.max);
    if (minY == maxY) {
      minY -= 5;
      maxY += 5;
    } else {
      final pad = (maxY - minY) * 0.12;
      minY -= pad;
      maxY += pad;
    }
    final theme = Theme.of(context);
    Color corVar(double y) {
      if (y > 0.001) return PedidoCertoTheme.successGreen;
      if (y < -0.001) return PedidoCertoTheme.errorRed;
      return theme.colorScheme.onSurfaceVariant;
    }

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: (listaMeses.length - 1).toDouble().clamp(0, double.infinity),
        minY: minY,
        maxY: maxY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: (maxY - minY) > 40 ? 20 : 10,
          getDrawingHorizontalLine: (v) => FlLine(
              color: theme.dividerColor.withValues(alpha: 0.4), strokeWidth: 1),
        ),
        extraLinesData: ExtraLinesData(
          horizontalLines: [
            HorizontalLine(
              y: 0,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.55),
              strokeWidth: 1.2,
              dashArray: const [4, 3],
            ),
          ],
        ),
        borderData: FlBorderData(
            show: true, border: Border.all(color: PedidoCertoTheme.borderGray)),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (v, m) => Text(
                '${v.toInt()}%',
                style: theme.textTheme.labelSmall?.copyWith(fontSize: 9),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              interval: 1,
              getTitlesWidget: (v, m) {
                final i = v.round();
                if (i < 0 || i >= listaMeses.length) {
                  return const SizedBox.shrink();
                }
                final mes = listaMeses[i];
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _mesesNomes[mes] ?? mes,
                    style: theme.textTheme.labelSmall?.copyWith(fontSize: 9),
                  ),
                );
              },
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            curveSmoothness: 0.22,
            color: PedidoCertoTheme.primaryBlue,
            barWidth: 3,
            dotData: FlDotData(
              show: true,
              getDotPainter: (s, p, b, i) => FlDotCirclePainter(
                radius: 4,
                color: corVar(s.y),
                strokeWidth: 1,
                strokeColor: Colors.white,
              ),
            ),
            belowBarData: BarAreaData(
              show: true,
              color: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.08),
            ),
          ),
        ],
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (touched) {
              return touched.map((t) {
                final i = t.x.round().clamp(0, listaMeses.length - 1);
                final mes = listaMeses[i];
                return LineTooltipItem(
                  '${_mesesNomes[mes] ?? mes}\n${t.y.toStringAsFixed(1)}%',
                  TextStyle(
                    color: corVar(t.y),
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                );
              }).toList();
            },
          ),
        ),
      ),
    );
  }

  Widget _tabelaVariacaoMensal({
    required List<String> listaMeses,
    required int Function(String mes, List<CnesLeitosMesTimeline>? list)
        valorMes,
    required List<CnesLeitosMesTimeline> tlEsq,
    required List<CnesLeitosMesTimeline> tlDir,
    required String anoEsq,
    required String anoDir,
  }) {
    final theme = Theme.of(context);
    return DataTable(
      headingRowHeight: 40,
      dataRowMinHeight: 36,
      dataRowMaxHeight: 48,
      columnSpacing: 16,
      headingTextStyle:
          theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w800),
      columns: [
        DataColumn(
            label: Text('Mês',
                style: theme.textTheme.labelSmall
                    ?.copyWith(fontWeight: FontWeight.w800))),
        DataColumn(
            label: Text('Leitos $anoEsq',
                style: theme.textTheme.labelSmall
                    ?.copyWith(fontWeight: FontWeight.w800))),
        DataColumn(
            label: Text('Leitos $anoDir',
                style: theme.textTheme.labelSmall
                    ?.copyWith(fontWeight: FontWeight.w800))),
        DataColumn(
            label: Text('Var. %',
                style: theme.textTheme.labelSmall
                    ?.copyWith(fontWeight: FontWeight.w800))),
        DataColumn(
            label: Text('Δ leitos',
                style: theme.textTheme.labelSmall
                    ?.copyWith(fontWeight: FontWeight.w800))),
      ],
      rows: listaMeses.map((mes) {
        final ve = valorMes(mes, tlEsq);
        final vd = valorMes(mes, tlDir);
        final delta = vd - ve;
        final arD = _Arred.de(delta.toDouble());
        double? pct;
        if (ve > 0) {
          pct = (vd - ve) / ve * 100;
        }
        final arPct = pct != null ? _Arred.de(pct) : null;
        final pctStr = pct == null
            ? '—'
            : '${pct >= 0 ? '+' : ''}${arPct!.inteiro}% ${arPct.direcao != 0 ? arPct.seta : ''}';
        final cor = delta >= 0
            ? PedidoCertoTheme.successGreen
            : PedidoCertoTheme.errorRed;
        return DataRow(
          cells: [
            DataCell(Text('${_mesesNomes[mes] ?? mes} ($mes)',
                style: theme.textTheme.bodySmall)),
            DataCell(Text('$ve')),
            DataCell(Text('$vd')),
            DataCell(
              Text(
                pctStr,
                style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: pct == null ? null : cor),
              ),
            ),
            DataCell(
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${delta >= 0 ? '+' : ''}${arD.inteiro} ${arD.direcao != 0 ? arD.seta : ''}',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(fontWeight: FontWeight.w600, color: cor),
                  ),
                  Text('bruto $delta',
                      style: theme.textTheme.labelSmall?.copyWith(fontSize: 9)),
                ],
              ),
            ),
          ],
        );
      }).toList(),
    );
  }

  Widget _buildPorTipoLeito() {
    final c = _consolidado;
    final comp = _consolidadoComparacao;
    final porTipo = c?.porTipoLeito;
    if (porTipo == null || porTipo.isEmpty || c == null) {
      return const SizedBox.shrink();
    }
    final total = c.totalLeitos;
    if (total == 0) return const SizedBox.shrink();
    final detalhe = c.detalhePorTipoLeito;
    final porTipoComp = comp?.porTipoLeito ?? const <String, int>{};
    final detalheComp =
        comp?.detalhePorTipoLeito ?? const <String, List<EspecialidadeQtd>>{};
    final anoPrincipalInt = int.tryParse(c.ano) ?? 0;
    final anoCompInt = int.tryParse(comp?.ano ?? '') ?? 0;
    final menorPrimeiro = comp != null && anoCompInt < anoPrincipalInt;
    final anoMenor = menorPrimeiro ? comp.ano : c.ano;
    final anoMaior = menorPrimeiro ? c.ano : (comp?.ano ?? c.ano);
    final rowsAnoMenor =
        menorPrimeiro ? _cacheRowsAnoComparacao : _cacheRowsAnoPrincipal;
    final rowsAnoMaior =
        menorPrimeiro ? _cacheRowsAnoPrincipal : _cacheRowsAnoComparacao;

    final nomePorCnes = <String, String>{
      for (final u in _unidadesComCnes)
        if ((u.cnes ?? '').trim().isNotEmpty)
          (u.cnes ?? '').trim():
              ((u.sigla != null && u.sigla!.trim().isNotEmpty)
                  ? u.sigla!.trim()
                  : u.nome),
    };

    List<CnesLeitoRow> filtrarModoMes(List<CnesLeitoRow> rows) {
      if (_mesFiltro == 'todos') return rows;
      if (_mesFiltro != null && _mesFiltro!.isNotEmpty) {
        final m = CnesLeitosRepository.normalizarMes(_mesFiltro) ?? _mesFiltro!;
        return rows
            .where(
                (r) => (CnesLeitosRepository.normalizarMes(r.mes) ?? '') == m)
            .toList();
      }
      final meses = rows
          .map((r) => CnesLeitosRepository.normalizarMes(r.mes))
          .whereType<String>()
          .toSet()
          .toList()
        ..sort(
            (a, b) => (int.tryParse(a) ?? 0).compareTo(int.tryParse(b) ?? 0));
      if (meses.isEmpty) return rows;
      final ultimo = meses.last;
      return rows
          .where((r) =>
              (CnesLeitosRepository.normalizarMes(r.mes) ?? '') == ultimo)
          .toList();
    }

    String resumoUnidadesComparativo(String tipo, [String? especialidade]) {
      Map<String, int> agrega(List<CnesLeitoRow> rowsBase) {
        final rows = filtrarModoMes(rowsBase.where((r) {
          final okTipo = _tipoLabel(r) == tipo;
          if (!okTipo) return false;
          if (especialidade == null) return true;
          return _espLabel(r) == especialidade;
        }).toList());
        final out = <String, int>{};
        for (final r in rows) {
          final cnes = (r.codigoCnes ?? '').trim();
          if (cnes.isEmpty) continue;
          out[cnes] = (out[cnes] ?? 0) + r.qtdExistenteInt;
        }
        return out;
      }

      String linhaAno(String anoLabel, Map<String, int> m) {
        if (m.isEmpty) return '[$anoLabel] sem unidades com dado';
        final top = m.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        final total = m.values.fold<int>(0, (s, v) => s + v);
        final topTxt = top.take(5).map((e) {
          final nome = nomePorCnes[e.key] ?? e.key;
          return '• $nome: ${e.value}';
        }).join('\n');
        return '[$anoLabel] ${m.length} unidade(s), total $total leitos\n$topTxt';
      }

      final mMenor = agrega(rowsAnoMenor);
      final mMaior = comp != null ? agrega(rowsAnoMaior) : <String, int>{};
      if (comp == null) return linhaAno(anoMenor, mMenor);
      return '${linhaAno(anoMenor, mMenor)}\n${linhaAno(anoMaior, mMaior)}';
    }

    String varTexto(int anoMaisNovo, int anoMaisAntigo) {
      if (anoMaisAntigo == 0) return anoMaisNovo == 0 ? '0%' : '—';
      final pct = ((anoMaisNovo - anoMaisAntigo) / anoMaisAntigo) * 100;
      final sinal = pct >= 0 ? '+' : '';
      return '$sinal${pct.toStringAsFixed(1)}%';
    }

    Color varCor(int anoMaisNovo, int anoMaisAntigo) {
      final d = anoMaisNovo - anoMaisAntigo;
      if (d > 0) return PedidoCertoTheme.successGreen;
      if (d < 0) return PedidoCertoTheme.errorRed;
      return Theme.of(context).colorScheme.onSurfaceVariant;
    }

    final tiposOrdenados = porTipo.keys.toList()
      ..sort((a, b) => (porTipo[b] ?? 0).compareTo(porTipo[a] ?? 0));
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
            color: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.bed,
                    size: 20, color: PedidoCertoTheme.primaryBlue),
                const SizedBox(width: 8),
                Text(
                  'Por tipo e especialidade',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
                if (comp != null) ...[
                  const Spacer(),
                  Text(
                    '$anoMenor x $anoMaior',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            ...tiposOrdenados.map((tipo) {
              final qtd = porTipo[tipo] ?? 0;
              final qtdComp = porTipoComp[tipo] ?? 0;
              final qtdMenor = menorPrimeiro ? qtdComp : qtd;
              final qtdMaior = menorPrimeiro ? qtd : qtdComp;
              final pct = total > 0 ? (qtd / total * 100) : 0.0;
              final itens = detalhe?[tipo];
              final itensComp = detalheComp[tipo] ?? const <EspecialidadeQtd>[];
              final temExplosao = itens != null && itens.isNotEmpty;
              if (temExplosao) {
                final mapCompEsp = <String, int>{
                  for (final e in itensComp) e.especialidade: e.qtd,
                };
                return Theme(
                  data: Theme.of(context).copyWith(
                    dividerColor: Colors.transparent,
                    expansionTileTheme: ExpansionTileThemeData(
                      iconColor: Theme.of(context).colorScheme.onSurfaceVariant,
                      collapsedIconColor:
                          Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  child: Tooltip(
                    message: resumoUnidadesComparativo(tipo),
                    waitDuration: const Duration(milliseconds: 350),
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(
                          horizontal: 0, vertical: 6),
                      childrenPadding:
                          const EdgeInsets.only(left: 32, bottom: 10, top: 4),
                      leading: Icon(Icons.bed,
                          size: 18,
                          color: PedidoCertoTheme.primaryBlue
                              .withValues(alpha: 0.8)),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              tipo,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF111827),
                                  ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (comp == null)
                            Text(
                              '$qtd leitos (${pct.toStringAsFixed(1)}%)',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                    fontWeight: FontWeight.w500,
                                  ),
                            )
                          else
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '$anoMenor: $qtdMenor  |  $anoMaior: $qtdMaior',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                                Text(
                                  'Var: ${varTexto(qtdMaior, qtdMenor)}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: varCor(qtdMaior, qtdMenor),
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ],
                            ),
                        ],
                      ),
                      children: itens.map((e) {
                        final qtdEspComp = mapCompEsp[e.especialidade] ?? 0;
                        final qtdEspMenor = menorPrimeiro ? qtdEspComp : e.qtd;
                        final qtdEspMaior = menorPrimeiro ? e.qtd : qtdEspComp;
                        final pctEsp = qtd > 0 ? (e.qtd / qtd * 100) : 0.0;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: Tooltip(
                                  message: resumoUnidadesComparativo(
                                      tipo, e.especialidade),
                                  waitDuration:
                                      const Duration(milliseconds: 300),
                                  child: Text(
                                    e.especialidade,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurface,
                                        ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              if (comp == null)
                                Text(
                                  '${e.qtd} (${pctEsp.toStringAsFixed(1)}%)',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                        fontWeight: FontWeight.w500,
                                      ),
                                )
                              else
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '$anoMenor: $qtdEspMenor  |  $anoMaior: $qtdEspMaior',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurfaceVariant,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    Text(
                                      'Var: ${varTexto(qtdEspMaior, qtdEspMenor)}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color: varCor(
                                                qtdEspMaior, qtdEspMenor),
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(Icons.bed,
                        size: 18,
                        color: PedidoCertoTheme.primaryBlue
                            .withValues(alpha: 0.8)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Tooltip(
                        message: resumoUnidadesComparativo(tipo),
                        waitDuration: const Duration(milliseconds: 350),
                        child: Text(
                          tipo,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF111827),
                                  ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    if (comp == null)
                      Text(
                        '$qtd leitos (${pct.toStringAsFixed(1)}%)',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                      )
                    else
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '$anoMenor: $qtdMenor  |  $anoMaior: $qtdMaior',
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                          ),
                          Text(
                            'Var: ${varTexto(qtdMaior, qtdMenor)}',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: varCor(qtdMaior, qtdMenor),
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ],
                      ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildComparacao() {
    final comp = _consolidadoComparacao!;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
            color: PedidoCertoTheme.tealAccent.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ano de comparação ${comp.ano} · Mês ${comp.mes}',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: PedidoCertoTheme.tealAccent,
                  ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                _chip('Leitos', comp.totalLeitos),
                _chip('SUS', comp.totalLeitosSus),
                if (comp.totalLeitos > 0)
                  _chip('% SUS',
                      (comp.totalLeitosSus / comp.totalLeitos * 100).round()),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, num value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: PedidoCertoTheme.tealAccent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text('$label: $value',
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(fontWeight: FontWeight.w500)),
    );
  }

  Widget _buildCardServicos() {
    final r = _resumoServicos;
    final map = r?.classificacaoParaServicos;
    final classificacoes = (map != null && map.isNotEmpty)
        ? (map.keys.toList()..sort())
        : <String>[];
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.teal.withValues(alpha: 0.4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Icon(Icons.medical_services_outlined,
                    size: 22, color: Colors.teal),
                const SizedBox(width: 8),
                Text(
                  'Serviços e classificações (CNES_SERVICOCLASSIFICACAO_NOVO)',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: Colors.teal.shade700,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              r != null
                  ? 'Ano ${r.ano} · CodigoCNES = CNES da unidade. ClassificacaoNome → ServicoNome.'
                  : 'Dados onde CodigoCNES (tabela) = CNES da unidade.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            if (classificacoes.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Nenhum registro em CNES_SERVICOCLASSIFICACAO_NOVO para os CNES das unidades (CodigoCNES = CNES da unidade). '
                  'Verifique se o arquivo CNES foi importado com a aba CNES_SERVICOCLASSIFICACAO_NOVO.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              )
            else
              ...classificacoes.take(12).map((classificacao) {
                final servicos = map![classificacao]!;
                return Theme(
                  data: Theme.of(context)
                      .copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding:
                        const EdgeInsets.symmetric(horizontal: 0, vertical: 2),
                    childrenPadding: const EdgeInsets.only(left: 12, bottom: 6),
                    leading: Icon(Icons.category_outlined,
                        size: 18, color: Colors.teal.withValues(alpha: 0.8)),
                    title: Text(
                      classificacao,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${servicos.length} serviço(s)',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color:
                              Theme.of(context).colorScheme.onSurfaceVariant),
                    ),
                    children: servicos
                        .take(10)
                        .map((s) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(s.servicoNome,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                        overflow: TextOverflow.ellipsis),
                                  ),
                                  if (s.qtd > 0)
                                    Text('${s.qtd}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                                color: PedidoCertoTheme
                                                    .labelGray)),
                                ],
                              ),
                            ))
                        .toList(),
                  ),
                );
              }),
            if (classificacoes.length > 12)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '+ ${classificacoes.length - 12} outra(s) classificação(ões)',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.titulo,
    required this.valor,
    required this.subtitulo,
    required this.icon,
    required this.cor,
    this.tooltipMessage,
    this.linhaBruto,
    this.arred,
  });

  final String titulo;
  final String valor;
  final String subtitulo;
  final IconData icon;
  final Color cor;
  final String? tooltipMessage;
  final String? linhaBruto;
  final _Arred? arred;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final card = Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: cor.withValues(alpha: 0.28)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                      color: cor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8)),
                  child: Icon(icon, size: 18, color: cor),
                ),
                const Spacer(),
                Flexible(
                  child: Text(
                    subtitulo,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      valor,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF111827),
                        fontSize: 24,
                        height: 1.0,
                      ),
                    ),
                  ),
                ),
                if (arred != null && arred!.direcao != 0) ...[
                  const SizedBox(width: 6),
                  Tooltip(
                    message:
                        '${arred!.textoArred} em relação a ${arred!.bruto.toStringAsFixed(2)}',
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color:
                            PedidoCertoTheme.primaryBlue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                            color: PedidoCertoTheme.primaryBlue
                                .withValues(alpha: 0.35)),
                      ),
                      child: Text(
                        arred!.seta,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: PedidoCertoTheme.primaryBlue,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            // Uma linha quando bruto + arred exato (economiza altura no GridView).
            if (linhaBruto != null && arred != null && arred!.direcao == 0) ...[
              const SizedBox(height: 3),
              Text(
                '${linhaBruto!} · ${arred!.textoArred}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontSize: 9.5,
                  height: 1.15,
                  fontStyle: FontStyle.italic,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ] else ...[
              if (linhaBruto != null) ...[
                const SizedBox(height: 3),
                Text(
                  linhaBruto!,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontSize: 9.5,
                    height: 1.15,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              if (arred != null && arred!.direcao != 0) ...[
                const SizedBox(height: 2),
                Text(
                  arred!.textoArred,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 9,
                    fontStyle: FontStyle.italic,
                    color: theme.colorScheme.outline,
                    height: 1.1,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              if (arred != null &&
                  arred!.direcao == 0 &&
                  linhaBruto == null) ...[
                const SizedBox(height: 3),
                Text(
                  arred!.textoArred,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 9,
                    fontStyle: FontStyle.italic,
                    color: theme.colorScheme.outline,
                    height: 1.1,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
            const SizedBox(height: 4),
            Text(
              titulo,
              style: theme.textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF374151), fontSize: 12, height: 1.15),
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
            ),
          ],
        ),
      ),
    );
    if (tooltipMessage != null && tooltipMessage!.isNotEmpty) {
      return Tooltip(
        message: tooltipMessage!,
        waitDuration: const Duration(milliseconds: 400),
        child: card,
      );
    }
    return card;
  }
}

class _DesktopDragScrollBehavior extends MaterialScrollBehavior {
  const _DesktopDragScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}
