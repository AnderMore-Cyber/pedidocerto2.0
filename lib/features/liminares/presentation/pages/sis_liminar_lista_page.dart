import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:intl/intl.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../data/liminares_repository.dart';
import '../../data/sis_liminar_acesso_efetivo.dart';
import '../../domain/liminar_assessoramento_pastas.dart';
import '../../domain/liminar_filtro_lista.dart';
import '../../domain/liminar_models.dart';
import '../../domain/liminar_rules.dart';
import '../../domain/sis_liminar_perfil_operador.dart';
import '../../domain/sis_liminar_visibilidade.dart';
import '../sis_liminar_nova_liminar_dialog.dart';
import '../sis_liminar_theme.dart';
import '../widgets/liminar_processo_sigadoc_label.dart';
import '../widgets/sis_liminar_ajuda_campo.dart';

/// Fundo da linha/card de totais «Resumo (filtrado)» — visível à parte das linhas de dados.
const Color _kResumoFiltradoFundo = Color(0xFFDBE7FB);
const Color _kResumoFiltradoBordaTop = Color(0xFF6B9BD6);

class SisLiminarListaPage extends StatefulWidget {
  const SisLiminarListaPage({
    super.key,
    required this.repo,
    this.usuarioLogado,
    this.perfilSisLiminar,
    required this.onAbrirLiminar,
    this.somenteLeitura = false,
    this.acessoPastas,
  });

  final LiminaresRepository repo;
  final UsuarioModel? usuarioLogado;

  /// Papel no SisLiminar (menu Administração): restringe a lista para assessor / responsável.
  final SisLiminarPerfilOperador? perfilSisLiminar;
  final void Function(String liminarId) onAbrirLiminar;
  final bool somenteLeitura;
  final SisLiminarAcessoEfetivo? acessoPastas;

  @override
  State<SisLiminarListaPage> createState() => _SisLiminarListaPageState();
}

class _SisLiminarListaPageState extends State<SisLiminarListaPage> {
  final _filtroProcessoJudicial = TextEditingController();
  final _filtroPaciente = TextEditingController();
  final _filtroProtocoloRegistro = TextEditingController();
  final _filtroBuscaAvancada = TextEditingController();
  final Set<StatusLiminar> _statusSel = {};
  String? _comarca;
  String? _vara;
  String? _prioridade;
  bool? _prioridadeSecretarioSaude;
  int? _pastaCitadaNumero;
  int _page = 0;
  static const int _pageSize = 20;

  static final _df = DateFormat('dd/MM/yyyy', 'pt_BR');
  static final _moeda = NumberFormat.currency(locale: 'pt_BR', symbol: r'R$ ');

  @override
  void dispose() {
    _filtroProcessoJudicial.dispose();
    _filtroPaciente.dispose();
    _filtroProtocoloRegistro.dispose();
    _filtroBuscaAvancada.dispose();
    super.dispose();
  }

  FiltroLiminaresDto _filtroDto({required int page, required int pageSize}) {
    final q = _filtroBuscaAvancada.text.trim();
    return FiltroLiminaresDto(
      status: _statusSel.isEmpty ? [] : _statusSel.toList(),
      comarcas: _comarca != null && _comarca!.isNotEmpty ? [_comarca!] : [],
      prioridades: _prioridade == null
          ? []
          : [
              PrioridadeLiminar.values.firstWhere(
                (e) => e.dbValue == _prioridade,
                orElse: () => PrioridadeLiminar.eletivo,
              ),
            ],
      apenasPrioridadeSecretarioSaude: _prioridadeSecretarioSaude,
      processoJudicialTexto: _filtroProcessoJudicial.text,
      pacienteTexto: _filtroPaciente.text,
      protocoloRegistroTexto: _filtroProtocoloRegistro.text,
      varaTexto: _vara,
      pastaAssessoramentoNumero: _pastaCitadaNumero,
      buscaTexto: q.isEmpty ? null : q,
      page: page,
      pageSize: pageSize,
      sortColumn: 'prazo',
      sortAsc: true,
    );
  }

  FiltroLiminaresDto _filtro() => _filtroDto(page: _page, pageSize: _pageSize);

  /// Varas distintas já presentes no recorte; se [comarcaRotulo] não for nulo, só liminares dessa comarca.
  List<String> _varasFiltradasPorComarca(String? comarcaRotulo) {
    final src = widget.repo.all;
    final Iterable<Liminar> base =
        comarcaRotulo == null || comarcaRotulo.isEmpty
            ? src
            : src.where((l) => l.comarca == comarcaRotulo);
    final set = <String>{};
    for (final l in base) {
      final v = l.vara.trim();
      if (v.isNotEmpty) set.add(v);
    }
    final out = set.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return out;
  }

  String _cnjExibicao(Liminar l) {
    final t = l.processoJudicial.trim();
    return t.isEmpty ? '—' : t;
  }

  String _fmtPrazo(DateTime? d) => d == null ? '—' : _df.format(d);

  String _fmtValor(Liminar l) => _moeda.format(l.valorCausa ?? 0);

  String _pastasCitadasTexto(Liminar l) {
    final pastas = pastasAssessoramentoParaLiminar(l).toList()
      ..sort((a, b) => a.numero.compareTo(b.numero));
    if (pastas.isEmpty) return '—';
    return pastas
        .map((p) => 'P${p.numero} · ${p.marcaDaguaAssessoramento}')
        .join(' · ');
  }

  InputDecoration _decFiltroComAjuda({
    required String label,
    required String tituloAjuda,
    required String textoAjuda,
  }) {
    return InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      isDense: true,
      suffixIcon: SisLiminarAjudaCampo(
          titulo: tituloAjuda, texto: textoAjuda, size: 18),
    );
  }

  static const Color _dropdownZebraClaro = Colors.white;
  static const Color _dropdownZebraEscuro = Color(0xFFF1F5F9);

  InputDecoration _decFiltroComAjudaELupa({
    required String label,
    required String tituloAjuda,
    required String textoAjuda,
    required VoidCallback onBuscaAvancada,
  }) {
    return InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      isDense: true,
      suffixIcon: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Busca avançada',
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.all(8),
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            icon: Icon(Icons.search, size: 20, color: Colors.grey.shade800),
            onPressed: onBuscaAvancada,
          ),
          SisLiminarAjudaCampo(
            titulo: tituloAjuda,
            texto: textoAjuda,
            size: 18,
          ),
        ],
      ),
    );
  }

  Widget _dropdownItemZebrado(int indice, Widget child) {
    return ColoredBox(
      color: indice.isEven ? _dropdownZebraClaro : _dropdownZebraEscuro,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: child,
      ),
    );
  }

  List<DropdownMenuItem<String?>> _itensDropdownComarca(List<String> comarcas) {
    return [
      DropdownMenuItem<String?>(
        value: null,
        child: _dropdownItemZebrado(
          0,
          Row(
            children: [
              const Expanded(child: Text('Todas')),
              Icon(Icons.search, size: 18, color: Colors.grey.shade700),
            ],
          ),
        ),
      ),
      ...comarcas.asMap().entries.map((e) {
        final i = e.key + 1;
        final texto = e.value;
        return DropdownMenuItem<String?>(
          value: texto,
          child: _dropdownItemZebrado(
            i,
            Text(
              texto,
              maxLines: 4,
              softWrap: true,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
      }),
    ];
  }

  List<DropdownMenuItem<String?>> _itensDropdownVara(List<String> varas) {
    return [
      DropdownMenuItem<String?>(
        value: null,
        child: _dropdownItemZebrado(
          0,
          Row(
            children: [
              const Expanded(child: Text('Todas')),
              Icon(Icons.search, size: 18, color: Colors.grey.shade700),
            ],
          ),
        ),
      ),
      ...varas.asMap().entries.map((e) {
        final i = e.key + 1;
        final texto = e.value;
        return DropdownMenuItem<String?>(
          value: texto,
          child: _dropdownItemZebrado(
            i,
            Text(
              texto,
              maxLines: 6,
              softWrap: true,
              overflow: TextOverflow.fade,
            ),
          ),
        );
      }),
    ];
  }

  Future<void> _abrirBuscaListaString({
    required String titulo,
    required List<String> opcoes,
    required void Function(String? valor) onEscolhido,
  }) async {
    final busca = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            final q = busca.text.trim().toLowerCase();
            final filtradas = q.isEmpty
                ? opcoes
                : opcoes.where((e) => e.toLowerCase().contains(q)).toList();
            final altura = math.min(
              460.0,
              MediaQuery.sizeOf(ctx).height * 0.62,
            );
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  bottom: 16 + MediaQuery.viewInsetsOf(ctx).bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      titulo,
                      style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: busca,
                      decoration: InputDecoration(
                        hintText: 'Digite para filtrar na lista…',
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(SisLiminarTheme.radiusMd),
                        ),
                        isDense: true,
                      ),
                      onChanged: (_) => setLocal(() {}),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: altura,
                      child: Scrollbar(
                        child: ListView.builder(
                          itemCount: filtradas.length + 1,
                          itemBuilder: (_, i) {
                            final strip = i.isEven
                                ? _dropdownZebraClaro
                                : _dropdownZebraEscuro;
                            if (i == 0) {
                              return Material(
                                color: strip,
                                child: ListTile(
                                  title: Row(
                                    children: [
                                      const Expanded(child: Text('Todas')),
                                      Icon(Icons.search,
                                          size: 18,
                                          color: Colors.grey.shade700),
                                    ],
                                  ),
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    onEscolhido(null);
                                  },
                                ),
                              );
                            }
                            final item = filtradas[i - 1];
                            return Material(
                              color: strip,
                              child: ListTile(
                                title: Text(
                                  item,
                                  maxLines: 8,
                                  softWrap: true,
                                ),
                                onTap: () {
                                  Navigator.pop(ctx);
                                  onEscolhido(item);
                                },
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    busca.dispose();
  }

  DataColumn _dataColAjuda(
    String label,
    String tituloAjuda,
    String textoAjuda, {
    bool numeric = false,
  }) {
    return DataColumn(
      numeric: numeric,
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
            ),
          ),
          SisLiminarAjudaCampo(
            titulo: tituloAjuda,
            texto: textoAjuda,
            size: 16,
          ),
        ],
      ),
    );
  }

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
    if (!usuarioPodeExcluirLiminarNoSisLiminar(
      usuario: widget.usuarioLogado,
      liminar: l,
    )) {
      return;
    }
    final idProc = _cnjExibicao(l) != '—' ? _cnjExibicao(l) : l.processoSigadoc;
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

  Widget _celulaPrioridade(Liminar l, {bool compacta = false}) {
    Widget badge({
      required String texto,
      required Color fundo,
      required Color borda,
      required Color corTexto,
    }) {
      return Tooltip(
        message: texto,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 120),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: fundo,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: borda),
          ),
          child: Text(
            texto,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: corTexto,
              height: 1.15,
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            softWrap: false,
          ),
        ),
      );
    }

    return ClipRect(
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            l.prioridade.labelPt,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          if (l.urgencia || l.prioridade == PrioridadeLiminar.emergencia) ...[
            badge(
              texto: 'Urgência',
              fundo: Colors.orange.shade50,
              borda: Colors.orange.shade200,
              corTexto: Colors.orange.shade900,
            ),
          ],
          if (l.ligadaSecretarioSaudeMt)
            badge(
              texto:
                  compacta ? 'Sec. Saúde (MT)' : 'Prioridade Sec. Saúde (MT)',
              fundo: const Color(0xFFFFF1EB),
              borda: const Color(0xFFFED7C3),
              corTexto: const Color(0xFFB93815),
            ),
        ],
      ),
    );
  }

  Widget _acoesLinha(Liminar l) {
    if (widget.somenteLeitura) {
      return IconButton(
        icon: const Icon(Icons.visibility_outlined, size: 20),
        tooltip: 'Abrir (somente leitura)',
        onPressed: () => widget.onAbrirLiminar(l.id),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.visibility_outlined, size: 20),
          tooltip: 'Abrir',
          onPressed: () => widget.onAbrirLiminar(l.id),
        ),
        if (usuarioPodeExcluirLiminarNoSisLiminar(
          usuario: widget.usuarioLogado,
          liminar: l,
        ))
          IconButton(
            icon: Icon(Icons.delete_outline,
                size: 20, color: Colors.red.shade700),
            tooltip: NaturezaLiminar.fromDb(l.natureza) ==
                    NaturezaLiminar.extrajudicial
                ? 'Excluir (cadastrante ou administrador do sistema)'
                : 'Excluir (apenas administrador do sistema)',
            onPressed: () => _confirmarExcluirLiminar(l),
          ),
      ],
    );
  }

  /// Segunda linha sob o CNJ: assessor designado, ID sem nome ou ausência explícita.
  Widget _linhaAssessorSobCnj(
    BuildContext context,
    Liminar l, {
    required double fontSize,
  }) {
    final theme = Theme.of(context);
    final nome = l.assessorJuridicoNome.trim();
    final temNomeUtil = nome.isNotEmpty && nome != '—';
    final id = l.assessorJuridicoId.trim();
    final baseStyle = TextStyle(
      fontSize: fontSize,
      height: 1.25,
      color: theme.colorScheme.onSurfaceVariant,
    );
    if (temNomeUtil) {
      return Text(
        nome,
        style: baseStyle.copyWith(
          fontWeight: FontWeight.w700,
          color: theme.colorScheme.onSurface.withValues(alpha: 0.88),
        ),
      );
    }
    if (id.isNotEmpty) {
      return Text(
        'Assessor (ID: $id)',
        style: baseStyle.copyWith(
          fontWeight: FontWeight.w600,
          fontStyle: FontStyle.italic,
        ),
      );
    }
    return Text(
      'Sem assessor responsável',
      style: baseStyle.copyWith(
        color: theme.colorScheme.error.withValues(alpha: 0.92),
        fontWeight: FontWeight.w800,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final agora = DateTime.now();
    final comarcas = widget.repo.comarcasDistintas;
    final varasFiltro = _varasFiltradasPorComarca(_comarca);

    return FutureBuilder<List<LiminarSetor>>(
      future: widget.repo.listarSetoresLiminar(apenasAtivos: true),
      builder: (context, snapSetores) {
        final res = widget.repo.getLiminares(_filtro());
        final restringe = widget.usuarioLogado?.isAdministrador != true &&
            !perfilVeLiminarIntegral(widget.perfilSisLiminar) &&
            snapSetores.hasData;
        final pastasOv = widget.acessoPastas != null &&
                widget.acessoPastas!.pastasVinculoForcado.isNotEmpty
            ? widget.acessoPastas!.pastasVinculoForcado
            : null;
        final itemsMostrados = restringe
            ? res.items
                .where(
                  (l) => liminarVisivelParaPerfilOperador(
                    perfil: widget.perfilSisLiminar,
                    usuarioId: widget.usuarioLogado?.id,
                    liminar: l,
                    setores: snapSetores.data!,
                    pastasPermitidasOverride: pastasOv,
                    usuario: widget.usuarioLogado,
                  ),
                )
                .toList()
            : res.items;
        final filtroSemPagina = _filtroDto(page: 0, pageSize: 2000000000);
        final todosFiltrados =
            filtrarEOrdenarLiminares(widget.repo.all, filtroSemPagina);
        final visiveisRecorte = restringe && snapSetores.hasData
            ? todosFiltrados
                .where(
                  (l) => liminarVisivelParaPerfilOperador(
                    perfil: widget.perfilSisLiminar,
                    usuarioId: widget.usuarioLogado?.id,
                    liminar: l,
                    setores: snapSetores.data!,
                    pastasPermitidasOverride: pastasOv,
                    usuario: widget.usuarioLogado,
                  ),
                )
                .toList()
            : todosFiltrados;
        final somaValorCausaRecorte =
            visiveisRecorte.fold<double>(0, (s, l) => s + (l.valorCausa ?? 0));
        if (widget.usuarioLogado?.isAdministrador != true &&
            !perfilVeLiminarIntegral(widget.perfilSisLiminar) &&
            snapSetores.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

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
                        borderRadius:
                            BorderRadius.circular(SisLiminarTheme.radiusMd),
                        side: BorderSide(
                          color: theme.colorScheme.outlineVariant
                              .withValues(alpha: 0.5),
                        ),
                      ),
                      child: ExpansionTile(
                        tilePadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 4),
                        title: Row(
                          children: [
                            const Icon(
                              Icons.tune_rounded,
                              size: 20,
                              color: SisLiminarTheme.sidebarActive,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Filtros avançados',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SisLiminarAjudaCampo(
                              titulo: 'Filtros avançados',
                              texto:
                                  'Restringem a tabela de limin por status, identificação do processo, paciente, '
                                  'comarca, vara, prioridades e pasta de assessoramento. A pesquisa ampla atua em '
                                  'conjunto e varre também CNJ, SES-PRO, especialidade, itens e textos de comarca/vara. '
                                  'Use em conjunto para afunilar resultados; limpe um filtro alterando de volta para '
                                  '«Todas» / vazio.',
                            ),
                          ],
                        ),
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Text(
                                      'Status',
                                      style:
                                          theme.textTheme.labelLarge?.copyWith(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SisLiminarAjudaCampo(
                                      titulo: 'Filtro por status',
                                      texto:
                                          'Cada chip corresponde a um estágio do fluxo da liminar (em cumprimento, '
                                          'atrasada, cumprida, etc.). Selecione um ou vários; a lista mostra apenas '
                                          'processos que estão em algum dos status marcados.',
                                      size: 17,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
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
                                          width: c.maxWidth > 500
                                              ? 220
                                              : double.infinity,
                                          child: TextFormField(
                                            controller: _filtroProcessoJudicial,
                                            decoration: _decFiltroComAjuda(
                                              label: 'Processo judicial (CNJ)',
                                              tituloAjuda:
                                                  'Processo judicial (CNJ)',
                                              textoAjuda:
                                                  'Número único do processo na Justiça (padrão CNJ). O filtro localiza '
                                                  'qualquer processo cujo número contenha o texto digitado.',
                                            ),
                                            onChanged: (_) =>
                                                setState(() => _page = 0),
                                          ),
                                        ),
                                        SizedBox(
                                          width: c.maxWidth > 500
                                              ? 220
                                              : double.infinity,
                                          child: TextFormField(
                                            controller: _filtroPaciente,
                                            decoration: _decFiltroComAjuda(
                                              label: 'Paciente',
                                              tituloAjuda: 'Paciente',
                                              textoAjuda:
                                                  'Nome da pessoa vinculada à liminar. Busca por trecho do nome.',
                                            ),
                                            onChanged: (_) =>
                                                setState(() => _page = 0),
                                          ),
                                        ),
                                        SizedBox(
                                          width: c.maxWidth > 500
                                              ? 260
                                              : double.infinity,
                                          child: TextFormField(
                                            controller:
                                                _filtroProtocoloRegistro,
                                            decoration: _decFiltroComAjuda(
                                              label: 'Protocolo de registro',
                                              tituloAjuda:
                                                  'Protocolo de registro',
                                              textoAjuda:
                                                  'Código interno atribuído no cadastro da liminar (ex.: REG-SES-LIM-…). '
                                                  'Busca por qualquer trecho do protocolo.',
                                            ),
                                            onChanged: (_) =>
                                                setState(() => _page = 0),
                                          ),
                                        ),
                                        SizedBox(
                                          width: c.maxWidth > 500
                                              ? double.infinity
                                              : double.infinity,
                                          child: TextFormField(
                                            controller: _filtroBuscaAvancada,
                                            decoration: _decFiltroComAjuda(
                                              label: 'Pesquisa ampla (recorte)',
                                              tituloAjuda: 'Pesquisa ampla',
                                              textoAjuda:
                                                  'Localiza trechos em CNJ, SES-PRO, paciente, protocolo de registro, '
                                                  'especialidade, procedimento, comarca, vara e itens de atendimento — '
                                                  'em conjunto com os demais filtros.',
                                            ),
                                            onChanged: (_) =>
                                                setState(() => _page = 0),
                                          ),
                                        ),
                                        SizedBox(
                                          width: c.maxWidth > 500
                                              ? 200
                                              : double.infinity,
                                          child:
                                              DropdownButtonFormField<String?>(
                                            key: ValueKey<String?>(
                                                'filtro_comarca_$_comarca'),
                                            initialValue: _comarca,
                                            isExpanded: true,
                                            menuMaxHeight: 420,
                                            decoration:
                                                _decFiltroComAjudaELupa(
                                              label: 'Comarca',
                                              tituloAjuda: 'Comarca',
                                              textoAjuda:
                                                  'Circunscrição judiciária onde o processo tramita. Restringe a lista '
                                                  'à comarca escolhida. Ao alterar a comarca, a lista de varas é limitada '
                                                  'às varas já registradas nessa comarca no sistema. A lupa abre busca '
                                                  'com filtro textual sobre todas as comarcas.',
                                              onBuscaAvancada: () =>
                                                  _abrirBuscaListaString(
                                                titulo: 'Busca avançada — Comarca',
                                                opcoes: comarcas,
                                                onEscolhido: (v) {
                                                  setState(() {
                                                    _comarca = v;
                                                    _vara = null;
                                                    _page = 0;
                                                  });
                                                },
                                              ),
                                            ),
                                            items: _itensDropdownComarca(
                                                comarcas),
                                            onChanged: (v) => setState(() {
                                              _comarca = v;
                                              _vara = null;
                                              _page = 0;
                                            }),
                                          ),
                                        ),
                                        SizedBox(
                                          width: c.maxWidth > 500
                                              ? 280
                                              : double.infinity,
                                          child:
                                              DropdownButtonFormField<String?>(
                                            key: ValueKey<String?>(
                                                'filtro_vara_$_comarca|$_vara'),
                                            initialValue: _vara,
                                            isExpanded: true,
                                            menuMaxHeight: 480,
                                            decoration:
                                                _decFiltroComAjudaELupa(
                                              label: 'Vara',
                                              tituloAjuda: 'Vara',
                                              textoAjuda:
                                                  'Unidade judicial específica dentro da comarca (ex.: 1ª Vara Cível). '
                                                  'Com uma comarca selecionada, só aparecem varas já usadas nessa comarca. '
                                                  'Filtra processos distribuídos na vara escolhida. A lupa abre busca com filtro.',
                                              onBuscaAvancada: () =>
                                                  _abrirBuscaListaString(
                                                titulo: 'Busca avançada — Vara',
                                                opcoes: varasFiltro,
                                                onEscolhido: (v) {
                                                  setState(() {
                                                    _vara = v;
                                                    _page = 0;
                                                  });
                                                },
                                              ),
                                            ),
                                            items: _itensDropdownVara(
                                                varasFiltro),
                                            onChanged: (v) => setState(() {
                                              _vara = v;
                                              _page = 0;
                                            }),
                                          ),
                                        ),
                                        SizedBox(
                                          width: c.maxWidth > 500
                                              ? 180
                                              : double.infinity,
                                          child:
                                              DropdownButtonFormField<String?>(
                                            key: ValueKey<String?>(
                                                'filtro_pri_$_prioridade'),
                                            initialValue: _prioridade,
                                            isExpanded: true,
                                            decoration: _decFiltroComAjuda(
                                              label: 'Prioridade',
                                              tituloAjuda: 'Prioridade',
                                              textoAjuda:
                                                  'Grau de urgência cadastrado na liminar (ex.: urgência, eletivo).',
                                            ),
                                            items: [
                                              const DropdownMenuItem<String?>(
                                                value: null,
                                                child: Text('Todas'),
                                              ),
                                              ...PrioridadeLiminar.values.map(
                                                (p) =>
                                                    DropdownMenuItem<String?>(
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
                                        SizedBox(
                                          width: c.maxWidth > 500
                                              ? 210
                                              : double.infinity,
                                          child: DropdownButtonFormField<bool?>(
                                            key: ValueKey(
                                                'filtro_secs_$_prioridadeSecretarioSaude'),
                                            initialValue:
                                                _prioridadeSecretarioSaude,
                                            isExpanded: true,
                                            decoration: _decFiltroComAjuda(
                                              label: 'Prioridade Sec. Saúde',
                                              tituloAjuda:
                                                  'Prioridade secretário(a) de saúde',
                                              textoAjuda:
                                                  'Indica se a liminar foi marcada com prioridade definida pela '
                                                  'secretaria de saúde (critério institucional de gestão).',
                                            ),
                                            items: const [
                                              DropdownMenuItem<bool?>(
                                                value: null,
                                                child: Text('Todas'),
                                              ),
                                              DropdownMenuItem<bool?>(
                                                value: true,
                                                child: Text(
                                                    'Somente com prioridade'),
                                              ),
                                              DropdownMenuItem<bool?>(
                                                value: false,
                                                child: Text(
                                                    'Somente sem prioridade'),
                                              ),
                                            ],
                                            onChanged: (v) => setState(() {
                                              _prioridadeSecretarioSaude = v;
                                              _page = 0;
                                            }),
                                          ),
                                        ),
                                        SizedBox(
                                          width: c.maxWidth > 500
                                              ? 220
                                              : double.infinity,
                                          child: DropdownButtonFormField<int?>(
                                            key: ValueKey(
                                                'filtro_pasta_$_pastaCitadaNumero'),
                                            initialValue: _pastaCitadaNumero,
                                            isExpanded: true,
                                            decoration: _decFiltroComAjuda(
                                              label: 'Pasta citada',
                                              tituloAjuda:
                                                  'Pasta de assessoramento',
                                              textoAjuda:
                                                  'Competência temática (ex.: medicamentos, NAJ) em que a liminar possui '
                                                  'itens ou trâmite. Filtra processos que citam aquela pasta.',
                                            ),
                                            items: [
                                              const DropdownMenuItem<int?>(
                                                value: null,
                                                child: Text('Todas'),
                                              ),
                                              ...PastaAssessoramento.values.map(
                                                (p) => DropdownMenuItem<int?>(
                                                  value: p.numero,
                                                  child: Text(
                                                    'P${p.numero} · ${p.marcaDaguaAssessoramento}',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ),
                                            ],
                                            onChanged: (v) => setState(() {
                                              _pastaCitadaNumero = v;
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
                  const SizedBox(height: 10),
                  Expanded(
                    child: itemsMostrados.isEmpty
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
                                    style:
                                        theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: Colors.grey.shade800,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Ajuste os filtros ou cadastre uma nova liminar.',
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
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Expanded(
                                      child: ListView.separated(
                                        padding: const EdgeInsets.fromLTRB(
                                            16, 0, 16, 8),
                                        itemCount: itemsMostrados.length,
                                        separatorBuilder: (_, __) =>
                                            const SizedBox(height: 10),
                                        itemBuilder: (context, i) {
                                          final l = itemsMostrados[i];
                                          return Material(
                                            color: Colors.white,
                                            elevation: 0,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(
                                                      SisLiminarTheme.radiusMd),
                                              side: BorderSide(
                                                color: theme
                                                    .colorScheme.outlineVariant
                                                    .withValues(alpha: 0.45),
                                              ),
                                            ),
                                            child: InkWell(
                                              borderRadius:
                                                  BorderRadius.circular(
                                                      SisLiminarTheme.radiusMd),
                                              onTap: () =>
                                                  widget.onAbrirLiminar(l.id),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.all(14),
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Row(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Expanded(
                                                          child: Column(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .start,
                                                            children: [
                                                              Text(
                                                                'Processo judicial (CNJ)',
                                                                style:
                                                                    TextStyle(
                                                                  fontSize: 11,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                  color: Colors
                                                                      .grey
                                                                      .shade600,
                                                                ),
                                                              ),
                                                              const SizedBox(
                                                                  height: 2),
                                                              SelectableText(
                                                                _cnjExibicao(l),
                                                                style:
                                                                    const TextStyle(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w800,
                                                                  fontSize: 15,
                                                                ),
                                                              ),
                                                              const SizedBox(
                                                                  height: 4),
                                                              _linhaAssessorSobCnj(
                                                                context,
                                                                l,
                                                                fontSize: 12.5,
                                                              ),
                                                              if (l.processoSigadoc
                                                                  .trim()
                                                                  .isNotEmpty) ...[
                                                                const SizedBox(
                                                                    height: 6),
                                                                Text(
                                                                  'SES-PRO',
                                                                  style:
                                                                      TextStyle(
                                                                    fontSize: 11,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                    color: Colors
                                                                        .grey
                                                                        .shade600,
                                                                  ),
                                                                ),
                                                                const SizedBox(
                                                                    height: 2),
                                                                LiminarProcessoSigadocLabel(
                                                                  l.processoSigadoc,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                ),
                                                              ],
                                                              const SizedBox(
                                                                  height: 6),
                                                            ],
                                                          ),
                                                        ),
                                                        Column(
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .end,
                                                          children: [
                                                            if (l.isPreliminar)
                                                              Padding(
                                                                padding:
                                                                    const EdgeInsets
                                                                        .only(
                                                                        bottom:
                                                                            6),
                                                                child: Chip(
                                                                  label: Text(
                                                                    CategoriaRegistroLiminar
                                                                        .preliminar
                                                                        .labelPtUi,
                                                                    style: const TextStyle(
                                                                        fontSize:
                                                                            11),
                                                                  ),
                                                                  visualDensity:
                                                                      VisualDensity
                                                                          .compact,
                                                                  padding:
                                                                      EdgeInsets
                                                                          .zero,
                                                                  backgroundColor: Colors
                                                                      .blueGrey
                                                                      .shade100,
                                                                ),
                                                              ),
                                                            _chipStatus(
                                                                statusParaExibicao(
                                                                    l, agora)),
                                                          ],
                                                        ),
                                                      ],
                                                    ),
                                                    const Divider(height: 20),
                                                    Text(
                                                      l.nomePacientesParaListagens,
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w600,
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
                                                          color: Colors
                                                              .grey.shade700,
                                                        ),
                                                      ),
                                                    const SizedBox(height: 8),
                                                    Wrap(
                                                      spacing: 12,
                                                      runSpacing: 6,
                                                      children: [
                                                        _kvMini('Comarca',
                                                            l.comarca),
                                                        _kvMini('Vara', l.vara),
                                                        _kvMini(
                                                          'Pastas citadas',
                                                          _pastasCitadasTexto(
                                                              l),
                                                        ),
                                                        _kvMini(
                                                            'Prazo',
                                                            _fmtPrazo(
                                                                l.prazoFinal)),
                                                        _kvMini('Valor',
                                                            _fmtValor(l)),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 8),
                                                    _celulaPrioridade(l),
                                                    const SizedBox(height: 10),
                                                    Row(
                                                      children: [
                                                        const Spacer(),
                                                        _acoesLinha(l),
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                          16, 0, 16, 88),
                                      child: Material(
                                        color: _kResumoFiltradoFundo,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                              SisLiminarTheme.radiusMd),
                                          side: BorderSide(
                                            color: _kResumoFiltradoBordaTop
                                                .withValues(alpha: 0.55),
                                            width: 1.5,
                                          ),
                                        ),
                                        elevation: 0,
                                        shadowColor: Colors.transparent,
                                        child: Padding(
                                          padding: const EdgeInsets.all(14),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Resumo do recorte filtrado',
                                                style: theme
                                                    .textTheme.titleSmall
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.w900,
                                                  color: SisLiminarTheme.sidebarBg,
                                                ),
                                              ),
                                              const SizedBox(height: 6),
                                              Text(
                                                visiveisRecorte.isEmpty
                                                    ? 'Nenhum registro no recorte.'
                                                    : '${visiveisRecorte.length} liminar(es) · Total valor da causa: ${_moeda.format(somaValorCausaRecorte)}',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  height: 1.35,
                                                  color: theme
                                                      .colorScheme.onSurface,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              }
                              final tableMinW =
                                  math.max(c.maxWidth - 32, 1420).toDouble();
                              return ScrollConfiguration(
                                behavior:
                                    const MaterialScrollBehavior().copyWith(
                                  dragDevices: {
                                    PointerDeviceKind.touch,
                                    PointerDeviceKind.mouse,
                                    PointerDeviceKind.trackpad,
                                    PointerDeviceKind.stylus,
                                    PointerDeviceKind.unknown,
                                  },
                                ),
                                child: Scrollbar(
                                  child: SingleChildScrollView(
                                    padding: const EdgeInsets.fromLTRB(
                                        16, 0, 16, 88),
                                    scrollDirection: Axis.vertical,
                                    child: SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: ConstrainedBox(
                                        constraints: BoxConstraints(
                                          minWidth: tableMinW,
                                        ),
                                        child: DataTable(
                                          showCheckboxColumn: false,
                                          // CNJ + assessor + SES-PRO (opcional).
                                          dataRowMinHeight: 80,
                                          dataRowMaxHeight: 112,
                                          headingRowColor:
                                              WidgetStateProperty.all(
                                            SisLiminarTheme.sidebarBg
                                                .withValues(alpha: 0.06),
                                          ),
                                          headingTextStyle: theme
                                              .textTheme.labelLarge
                                              ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            color: theme.colorScheme.onSurface,
                                          ),
                                          columns: [
                                            _dataColAjuda(
                                              'Processo judicial (CNJ)',
                                              'Processo judicial (CNJ)',
                                              'Identificador oficial na Justiça, o assessor jurídico designado (ou «Sem assessor responsável») '
                                                  'e o SES-PRO, quando houver.',
                                            ),
                                            _dataColAjuda(
                                              'Paciente',
                                              'Paciente',
                                              'Pessoa atendida vinculada ao pedido de liminar.',
                                            ),
                                            _dataColAjuda(
                                              'Prioridade',
                                              'Prioridade',
                                              'Nível de urgência cadastrado (impacta alertas e ordenação).',
                                            ),
                                            _dataColAjuda(
                                              'Valor da causa',
                                              'Valor da causa',
                                              'Valor econômico informado no processo, exibido em reais.',
                                              numeric: true,
                                            ),
                                            _dataColAjuda(
                                              'Comarca',
                                              'Comarca',
                                              'Unidade geográfica do foro onde o processo tramita.',
                                            ),
                                            _dataColAjuda(
                                              'Vara',
                                              'Vara',
                                              'Órgão julgador específico dentro da comarca.',
                                            ),
                                            _dataColAjuda(
                                              'Pastas citadas',
                                              'Pastas citadas',
                                              'Competências de assessoramento (pastas) em que há itens ou movimentação '
                                                  'para esta liminar.',
                                            ),
                                            _dataColAjuda(
                                              'Prazo',
                                              'Prazo',
                                              'Data limite relevante ao cumprimento ou manifestação, conforme regras do sistema.',
                                            ),
                                            _dataColAjuda(
                                              'Status',
                                              'Status',
                                              'Situação atual calculada a partir de prazos, cumprimentos e trâmites.',
                                            ),
                                            _dataColAjuda(
                                              'Ações',
                                              'Ações',
                                              'Atalhos para abrir o detalhe do processo ou outras operações permitidas ao seu perfil.',
                                            ),
                                          ],
                                          rows: [
                                            for (final l in itemsMostrados)
                                              DataRow(
                                                onSelectChanged: (_) =>
                                                    widget.onAbrirLiminar(l.id),
                                                cells: [
                                                  DataCell(
                                                    InkWell(
                                                      onTap: () => widget
                                                          .onAbrirLiminar(l.id),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              4),
                                                      child: Padding(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          vertical: 4,
                                                        ),
                                                        child: Column(
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: [
                                                            Text(
                                                              _cnjExibicao(l),
                                                              style: TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                fontSize: 13,
                                                                color: theme
                                                                    .colorScheme
                                                                    .primary,
                                                                decoration:
                                                                    TextDecoration
                                                                        .underline,
                                                                decorationColor: theme
                                                                    .colorScheme
                                                                    .primary
                                                                    .withValues(
                                                                        alpha:
                                                                            0.4),
                                                              ),
                                                            ),
                                                            const SizedBox(
                                                                height: 4),
                                                            _linhaAssessorSobCnj(
                                                              context,
                                                              l,
                                                              fontSize: 11.5,
                                                            ),
                                                            if (l.processoSigadoc
                                                                .trim()
                                                                .isNotEmpty) ...[
                                                              const SizedBox(
                                                                  height: 4),
                                                              LiminarProcessoSigadocLabel(
                                                                l.processoSigadoc,
                                                                style: TextStyle(
                                                                  fontSize: 11.5,
                                                                  height: 1.2,
                                                                  color: theme
                                                                      .colorScheme
                                                                      .onSurfaceVariant,
                                                                ),
                                                              ),
                                                            ],
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  DataCell(
                                                    Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Text(
                                                          l.nomePacientesParaListagens,
                                                          style:
                                                              const TextStyle(
                                                            fontWeight:
                                                                FontWeight.w600,
                                                          ),
                                                        ),
                                                        if (l.sexoPaciente ==
                                                                'M' ||
                                                            l.sexoPaciente ==
                                                                'F')
                                                          Text(
                                                            l.sexoPaciente ==
                                                                    'M'
                                                                ? 'Masculino'
                                                                : 'Feminino',
                                                            style: TextStyle(
                                                              fontSize: 11,
                                                              color: Colors.grey
                                                                  .shade700,
                                                            ),
                                                          ),
                                                        if (l.isPreliminar)
                                                          Padding(
                                                            padding:
                                                                const EdgeInsets
                                                                    .only(
                                                                    top: 6),
                                                            child: Align(
                                                              alignment: Alignment
                                                                  .centerLeft,
                                                              child: Chip(
                                                                label: Text(
                                                                  CategoriaRegistroLiminar
                                                                      .preliminar
                                                                      .labelPtUi,
                                                                  style: const TextStyle(
                                                                      fontSize:
                                                                          11),
                                                                ),
                                                                visualDensity:
                                                                    VisualDensity
                                                                        .compact,
                                                                backgroundColor:
                                                                    Colors
                                                                        .blueGrey
                                                                        .shade100,
                                                              ),
                                                            ),
                                                          ),
                                                      ],
                                                    ),
                                                  ),
                                                  DataCell(
                                                    ConstrainedBox(
                                                      constraints:
                                                          const BoxConstraints(
                                                              maxWidth: 180),
                                                      child: _celulaPrioridade(
                                                          l,
                                                          compacta: true),
                                                    ),
                                                  ),
                                                  DataCell(
                                                    Text(
                                                      _fmtValor(l),
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ),
                                                  DataCell(Text(l.comarca)),
                                                  DataCell(
                                                    ConstrainedBox(
                                                      constraints:
                                                          const BoxConstraints(
                                                              maxWidth: 420),
                                                      child: Text(
                                                        l.vara,
                                                        maxLines: 4,
                                                        softWrap: true,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ),
                                                  ),
                                                  DataCell(
                                                    ConstrainedBox(
                                                      constraints:
                                                          const BoxConstraints(
                                                              maxWidth: 220),
                                                      child: Text(
                                                        _pastasCitadasTexto(l),
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ),
                                                  ),
                                                  DataCell(Text(
                                                      _fmtPrazo(l.prazoFinal))),
                                                  DataCell(_chipStatus(
                                                      statusParaExibicao(
                                                          l, agora))),
                                                  DataCell(_acoesLinha(l)),
                                                ],
                                              ),
                                            DataRow(
                                              color: const WidgetStatePropertyAll(
                                                  _kResumoFiltradoFundo),
                                              cells: [
                                                const DataCell(
                                                  Text(
                                                    'Resumo (filtrado)',
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      color: SisLiminarTheme
                                                          .sidebarBg,
                                                    ),
                                                  ),
                                                ),
                                                DataCell(
                                                  Text(
                                                    visiveisRecorte.isEmpty
                                                        ? '—'
                                                        : '${visiveisRecorte.length} liminar(es)',
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                                const DataCell(Text('—')),
                                                DataCell(
                                                  Text(
                                                    _moeda.format(
                                                        somaValorCausaRecorte),
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w900,
                                                    ),
                                                  ),
                                                ),
                                                const DataCell(Text('—')),
                                                const DataCell(Text('—')),
                                                const DataCell(Text('—')),
                                                const DataCell(Text('—')),
                                                const DataCell(Text('—')),
                                                const DataCell(Text('—')),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  Material(
                    color: theme.colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.5),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      child: Row(
                        children: [
                          Builder(
                            builder: (context) {
                              final total = res.total;
                              final totalPaginas = total <= 0
                                  ? 1
                                  : math.max(
                                      1,
                                      ((total + _pageSize - 1) / _pageSize)
                                          .floor(),
                                    );
                              final rotulo = restringe
                                  ? 'Nesta página: ${itemsMostrados.length} (visão ${widget.perfilSisLiminar?.labelPt ?? '—'}) · '
                                      'Página ${_page + 1} de $totalPaginas · $_pageSize por página'
                                  : 'Total: $total · Página ${_page + 1} de $totalPaginas · $_pageSize por página';
                              return Text(
                                rotulo,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              );
                            },
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: _page > 0
                                ? () => setState(() => _page--)
                                : null,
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
            if (!widget.somenteLeitura)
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
      },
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
