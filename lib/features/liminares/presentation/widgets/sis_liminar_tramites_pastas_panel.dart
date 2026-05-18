import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../../../modules/usuarios/repositories/usuario_repository.dart';
import '../../data/liminares_repository.dart';
import '../../domain/liminar_fluxo_dtos.dart';
import '../../domain/liminar_fluxo_pasta.dart';
import '../../domain/liminar_models.dart';
import '../../domain/liminar_subpastas.dart';
import '../registrar_cumprimento_sheet.dart';
import '../sis_liminar_theme.dart';

/// Trâmite simplificado: notificar assessor → assessor preenche e envia ao setor → setor devolve ao assessor (loop).
/// Rascunhos nos campos são limpos a cada nova rodada (novos envios); o último registro permanece só em leitura + histórico.
class SisLiminarTramitesPastasPanel extends StatefulWidget {
  const SisLiminarTramitesPastasPanel({
    super.key,
    required this.liminar,
    required this.repo,
    required this.onChanged,
    this.usuarioLogado,
    this.meuSetorCompetenteId,

    /// Quando não nulo, só monta trâmites destas pastas (visão assessor / responsável).
    this.apenasPastasNumeros,

    /// Reduz dicas, paddings e campos (ex.: sub-aba de uma única pasta).
    this.layoutCompacto = false,
    this.somenteLeitura = false,
  });

  final Liminar liminar;
  final LiminaresRepository repo;
  final VoidCallback onChanged;
  final UsuarioModel? usuarioLogado;
  final String? meuSetorCompetenteId;
  final Set<int>? apenasPastasNumeros;
  final bool layoutCompacto;
  final bool somenteLeitura;

  @override
  State<SisLiminarTramitesPastasPanel> createState() =>
      _SisLiminarTramitesPastasPanelState();
}

class _SisLiminarTramitesPastasPanelState
    extends State<SisLiminarTramitesPastasPanel> {
  final Map<int, TextEditingController> _proc = {};
  final Map<int, TextEditingController> _sit = {};
  final Map<int, TextEditingController> _obsA = {};
  final Map<int, TextEditingController> _obsS = {};
  final Map<int, String> _epochMem = {};
  bool _busy = false;
  final Map<int, bool> _envioTodoSetor = {};
  final Map<int, Set<String>> _envioRespSelecionados = {};

  Future<({List<LiminarSetor> setores, List<UsuarioModel> usuarios})>?
      _futureSetoresUsuarios;

  Future<({List<LiminarSetor> setores, List<UsuarioModel> usuarios})>
      _fetchSetoresUsuarios() async {
    final setores = await widget.repo.listarSetoresLiminar();
    final usuarios = await UsuarioRepository().getUsuarios();
    return (setores: setores, usuarios: usuarios);
  }

  @override
  void initState() {
    super.initState();
    _futureSetoresUsuarios = _fetchSetoresUsuarios();
    _ensureControllers(widget.liminar);
    _aplicarEpoch(widget.liminar, forcar: true);
  }

  @override
  void didUpdateWidget(covariant SisLiminarTramitesPastasPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repo != widget.repo ||
        oldWidget.liminar.id != widget.liminar.id) {
      _futureSetoresUsuarios = _fetchSetoresUsuarios();
    }
    if (oldWidget.liminar.id != widget.liminar.id) {
      _disposeControllers();
      _epochMem.clear();
      _envioTodoSetor.clear();
      _envioRespSelecionados.clear();
      _ensureControllers(widget.liminar);
      _aplicarEpoch(widget.liminar, forcar: true);
    } else {
      _ensureControllers(widget.liminar);
      _aplicarEpoch(widget.liminar, forcar: false);
    }
  }

  void _ensureControllers(Liminar l) {
    for (final t in l.fluxoPastas) {
      final n = t.pasta.numero;
      _proc[n] ??= TextEditingController();
      _sit[n] ??= TextEditingController();
      _obsA[n] ??= TextEditingController();
      _obsS[n] ??= TextEditingController();
    }
  }

  String _epochTrilha(LiminarTrilhaPasta t) {
    return [
      t.tramiteSolicitacaoAoAssessorEm?.millisecondsSinceEpoch ?? 0,
      t.tramiteUltimoEnvioAoSetorEm?.millisecondsSinceEpoch ?? 0,
      t.tramiteUltimoRetornoAoAssessorEm?.millisecondsSinceEpoch ?? 0,
      (t.tramiteUltimoEnvioVisivelTodosSetor ?? false) ? 1 : 0,
      t.tramiteUltimoEnvioDestinatariosResponsavelIds.join(','),
      t.subpastaFolhaId ?? '',
    ].join(':');
  }

  void _aplicarEpoch(Liminar l, {required bool forcar}) {
    var mudouAlguma = forcar;
    for (final t in l.fluxoPastas) {
      final n = t.pasta.numero;
      final e = _epochTrilha(t);
      if (forcar || _epochMem[n] != e) {
        mudouAlguma = true;
        _epochMem[n] = e;
        _proc[n]?.clear();
        _sit[n]?.clear();
        _obsA[n]?.clear();
        _obsS[n]?.clear();
      }
    }
    if (mudouAlguma) {
      _envioTodoSetor.clear();
      _envioRespSelecionados.clear();
    }
  }

  LiminarSetor? _setorDaPasta(List<LiminarSetor> setores, int pastaNumero) {
    for (final s in setores) {
      if (s.ativo && s.assessoramentoPasta == pastaNumero) return s;
    }
    return null;
  }

  List<LiminarSubpastaFolha> _folhasSubpastasTrilha(LiminarSetor? s) {
    if (s == null) return [];
    final seen = <String>{};
    final out = <LiminarSubpastaFolha>[];
    for (final n1 in s.subpastasAssessoramento) {
      for (final f in n1.filhos) {
        if (seen.add(f.id)) out.add(f);
      }
    }
    for (final n1 in s.subpastasSetor) {
      for (final f in n1.filhos) {
        if (seen.add(f.id)) out.add(f);
      }
    }
    return out;
  }

  void _garantirEstadoDestino(int n, LiminarSetor? setor) {
    final ids = (setor?.responsaveisSetorUsuarioIds ?? const <String>[])
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    _envioTodoSetor.putIfAbsent(n, () => ids.isEmpty);
    _envioRespSelecionados.putIfAbsent(n, () => ids.toSet());
  }

  String? _nomeDeUsuarioLista(List<UsuarioModel> usuarios, String? id) {
    if (id == null || id.isEmpty) return null;
    for (final u in usuarios) {
      if (u.id == id) return u.nome;
    }
    return null;
  }

  void _disposeControllers() {
    for (final c in _proc.values) {
      c.dispose();
    }
    for (final c in _sit.values) {
      c.dispose();
    }
    for (final c in _obsA.values) {
      c.dispose();
    }
    for (final c in _obsS.values) {
      c.dispose();
    }
    _proc.clear();
    _sit.clear();
    _obsA.clear();
    _obsS.clear();
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  String _nomeUsuario() {
    final n = widget.usuarioLogado?.nome.trim();
    if (n != null && n.isNotEmpty) return n;
    return 'Usuário';
  }

  Future<void> _run(Future<void> Function() fn) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await fn();
      if (mounted) widget.onChanged();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: Colors.red.shade800),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmarInicioSetorSemAssessor(
    BuildContext context,
    Liminar l,
    int pastaNumero,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Iniciar trâmite no setor'),
        content: const Text(
          'O assessor ainda não encaminhou ao setor. Deseja dar início pulando a etapa de envio?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sim, iniciar'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await _run(() async {
      await widget.repo.tramitarSetorInicioSemEnvioAssessor(
        TramiteSetorInicioSemEnvioAssessorDto(
          liminarId: l.id,
          pastaNumero: pastaNumero,
          usuarioNome: _nomeUsuario(),
          usuarioMatricula: widget.usuarioLogado?.matricula?.trim(),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = widget.liminar;
    var pastas = List<LiminarTrilhaPasta>.from(l.fluxoPastas)
      ..sort((a, b) => a.pasta.numero.compareTo(b.pasta.numero));
    final filtro = widget.apenasPastasNumeros;
    if (filtro != null && filtro.isNotEmpty) {
      pastas = pastas.where((t) => filtro.contains(t.pasta.numero)).toList();
    }
    final df = DateFormat('dd/MM/yyyy HH:mm', 'pt_BR');

    return Material(
      color: SisLiminarTheme.pageBg,
      child: FutureBuilder<
          ({
            List<LiminarSetor> setores,
            List<UsuarioModel> usuarios,
          })>(
        future: _futureSetoresUsuarios,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final setores = snap.data!.setores;
          final usuarios = snap.data!.usuarios;
          if (pastas.isEmpty) {
            final tinhaFluxo = l.fluxoPastas.isNotEmpty;
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  tinhaFluxo
                      ? 'Nenhuma pasta desta liminar está na sua competência para trâmite. Gerente e cadastro integral exibem todas as pastas.'
                      : 'Nenhuma pasta de assessoramento citada nesta liminar. Inclua pastas no cadastro para habilitar o trâmite.',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            );
          }
          final edgePad = widget.layoutCompacto ? 8.0 : 16.0;
          final betweenPad = widget.layoutCompacto ? 6.0 : 12.0;
          return ListView.separated(
            padding: EdgeInsets.fromLTRB(edgePad, edgePad, edgePad, edgePad + 4),
            itemCount: pastas.length + 1,
            separatorBuilder: (_, __) => SizedBox(height: betweenPad),
            itemBuilder: (context, i) {
              if (i == 0) {
                return Card(
                  elevation: 0,
                  color: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.4),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  child: Padding(
                    padding: EdgeInsets.all(widget.layoutCompacto ? 8 : 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                                Icons.route_outlined,
                                color: SisLiminarTheme.sidebarBg,
                                size: widget.layoutCompacto ? 16 : 22),
                            SizedBox(width: widget.layoutCompacto ? 8 : 12),
                            Expanded(
                              child: Text(
                                widget.layoutCompacto && pastas.length == 1
                                    ? 'Conclua o trâmite abaixo. A liminar só fica «Cumprida» quando todas as pastas estiverem concluídas (aba Histórico único).'
                                    : 'Cada pasta citada tem o seu fluxo abaixo. O histórico da liminar permanece único (aba Histórico). '
                                        'Registre o cumprimento por pasta; a liminar só fica «Cumprida» quando todas as pastas tiverem cumprimento.',
                                style: theme.textTheme.bodySmall
                                    ?.copyWith(
                                  height: 1.3,
                                  fontSize:
                                      widget.layoutCompacto ? 11.5 : null,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (l.fluxoPastas.length > 1 &&
                            l.cumprimentoParcial) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Cumprida parcialmente — ainda falta(m): ${l.titulosPastasPendentesCumprimento(setores).join(', ')}',
                            style: TextStyle(
                              fontSize: 11,
                              height: 1.35,
                              fontWeight: FontWeight.w700,
                              color: Colors.teal.shade900,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }
              final t = pastas[i - 1];
              final n = t.pasta.numero;
              _proc[n] ??= TextEditingController();
              _sit[n] ??= TextEditingController();
              _obsA[n] ??= TextEditingController();
              _obsS[n] ??= TextEditingController();

              final uid = widget.usuarioLogado?.id;
              final ro = widget.somenteLeitura;
              final adm =
                  !ro && widget.usuarioLogado?.isAdministrador == true;
              final ehAssessor = !ro &&
                  (adm ||
                      usuarioEhAssessorDaPastaNaTrilha(
                          trilha: t, setores: setores, usuarioId: uid));
              final ehSetor = !ro &&
                  (adm ||
                      usuarioEhResponsavelSetorNaTrilha(
                        trilha: t,
                        setores: setores,
                        usuarioId: uid,
                        meuSetorCompetenteId: widget.meuSetorCompetenteId,
                      ));

              final pend = t.tramitePendencia;
              final notificado = t.tramiteSolicitacaoAoAssessorEm != null;
              final setorRef = t.pasta.setorEncaminhamentoResolvido(setores);

              String statusTxt;
              if (!notificado) {
                statusTxt =
                    'Assessor da pasta: preencha SES-PRO/processos e use «Enviar ao setor responsável» (o trâmite inicia automaticamente).';
              } else if (pend == 'assessor') {
                statusTxt = 'Aguardando assessor da pasta';
              } else if (pend == 'setor') {
                statusTxt = 'Aguardando setor responsável';
              } else {
                statusTxt = 'Sem pendência de trâmite';
              }

              final cumpridaPasta =
                  t.situacaoCumprimento == SituacaoGeralLiminar.cumprido;
              final refCump = t.cumprimentoRegistradoEm;
              final protoCump = t.cumprimentoProtocoloResumo?.trim();
              final podeIniciarSetorSemAssessor = ehSetor &&
                  !cumpridaPasta &&
                  t.setorPodeIniciarTramiteSemEnvioAssessor;

              final trilhaPad = widget.layoutCompacto ? 10.0 : 14.0;
              return Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                      color: theme.colorScheme.outlineVariant
                          .withValues(alpha: 0.45)),
                ),
                child: Padding(
                  padding: EdgeInsets.all(trilhaPad),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: widget.layoutCompacto ? 18 : 20,
                            backgroundColor: SisLiminarTheme.primaryBlue
                                .withValues(alpha: 0.15),
                            child: Text(
                              '$n',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: SisLiminarTheme.sidebarBg),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              t.pasta.tituloParaExibicao(setores),
                              style: theme.textTheme.titleSmall
                                  ?.copyWith(
                                fontWeight: FontWeight.w800,
                                fontSize: widget.layoutCompacto ? 14 : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (!widget.somenteLeitura) ...[
                        Builder(
                          builder: (ctx) {
                            final folhas = _folhasSubpastasTrilha(
                                _setorDaPasta(setores, n));
                            if (folhas.isEmpty) {
                              return const SizedBox.shrink();
                            }
                            final curRaw = t.subpastaFolhaId?.trim();
                            String? curVal;
                            if (curRaw != null &&
                                curRaw.isNotEmpty &&
                                folhas.any((f) => f.id == curRaw)) {
                              curVal = curRaw;
                            }
                            return Padding(
                              padding: EdgeInsets.only(
                                  bottom: widget.layoutCompacto ? 8 : 10),
                              child: InputDecorator(
                                decoration: const InputDecoration(
                                  labelText: 'Subpasta (direcionamento)',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                  helperText:
                                      'Opcional: direciona o caso a uma folha do setor.',
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String?>(
                                    isExpanded: true,
                                    value: curVal,
                                    items: [
                                      const DropdownMenuItem<String?>(
                                        value: null,
                                        child: Text('Nenhuma (visão geral)'),
                                      ),
                                      for (final f in folhas)
                                        DropdownMenuItem<String?>(
                                          value: f.id,
                                          child: Text(
                                            f.titulo.trim().isEmpty
                                                ? f.id
                                                : f.titulo.trim(),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                    ],
                                    onChanged: _busy
                                        ? null
                                        : (v) async => _run(() async {
                                              await widget.repo
                                                  .definirSubpastaFolhaTrilhaLiminar(
                                                liminarId: l.id,
                                                pastaNumero: n,
                                                subpastaFolhaId: v,
                                              );
                                            }),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                      SizedBox(height: widget.layoutCompacto ? 6 : 8),
                      _BannerPendenciaTramite(
                        notificado: notificado,
                        pend: pend,
                        statusTxt: statusTxt,
                        setorRef: setorRef,
                      ),
                      if (podeIniciarSetorSemAssessor) ...[
                        SizedBox(height: widget.layoutCompacto ? 8 : 10),
                        Material(
                          color: Colors.amber.shade50,
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: Colors.amber.shade300,
                                width: 1.1,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.apartment_rounded,
                                      color: Colors.amber.shade900,
                                      size: 22,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Setor responsável: se o assessor ainda não encaminhou ao setor, você pode dar início ao trâmite aqui. O sistema registra esta decisão no histórico e no documento de impressão.',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          height: 1.35,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.amber.shade900,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                FilledButton.tonalIcon(
                                  onPressed: _busy
                                      ? null
                                      : () => _confirmarInicioSetorSemAssessor(
                                            context,
                                            l,
                                            n,
                                          ),
                                  icon: const Icon(Icons.play_arrow_rounded),
                                  label: const Text(
                                    'Iniciar no setor sem aguardar o assessor',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      SizedBox(height: widget.layoutCompacto ? 8 : 12),
                      if (cumpridaPasta && refCump != null) ...[
                        Row(
                          children: [
                            const Icon(Icons.check_circle,
                                size: 18, color: SisLiminarTheme.success),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Cumprimento desta pasta em ${df.format(refCump.toLocal())}'
                                '${protoCump != null && protoCump.isNotEmpty ? ' · protocolo $protoCump' : ''}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                  color: Colors.green.shade800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                      ] else if (!cumpridaPasta) ...[
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _busy
                                    ? null
                                    : () {
                                        showRegistrarCumprimentoSheet(
                                          context: context,
                                          liminar: l,
                                          repo: widget.repo,
                                          pastaNumero: n,
                                          pastaTitulo:
                                              t.pasta.tituloParaExibicao(setores),
                                          usuarioRegistroNome:
                                              widget.usuarioLogado?.nome,
                                          setorResponsavelInicial: setorRef
                                                      .isNotEmpty &&
                                                  setorRef != '—'
                                              ? setorRef
                                              : null,
                                          onConcluido: () {
                                            widget.onChanged();
                                            setState(() {});
                                          },
                                        );
                                      },
                                icon: const Icon(Icons.task_alt_outlined,
                                    size: 18),
                                label: const Text(
                                    'Registrar cumprimento desta pasta'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _busy
                                    ? null
                                    : () => _run(() async {
                                          await widget.repo
                                              .informarEmCumprimentoPasta(
                                            liminarId: l.id,
                                            pastaNumero: n,
                                            usuarioNome: _nomeUsuario(),
                                            usuarioMatricula: widget
                                                .usuarioLogado?.matricula
                                                ?.trim(),
                                          );
                                        }),
                                icon: const Icon(Icons.hourglass_top_rounded,
                                    size: 18),
                                label: const Text('Em cumprimento'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (ehAssessor && (!notificado || pend == 'assessor')) ...[
                        if (t.tramiteUltimoEnvioAoSetorEm != null) ...[
                          Text(
                            'Último envio ao setor (registro anterior)',
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: SisLiminarTheme.sidebarBg,
                            ),
                          ),
                          const SizedBox(height: 6),
                          if (t.tramiteProcessoRef?.trim().isNotEmpty == true)
                            _linhaLeitura(
                                theme, 'Processo', t.tramiteProcessoRef!),
                          if (t.tramiteSituacaoProcesso?.trim().isNotEmpty ==
                              true)
                            _linhaLeitura(theme, 'Situação do processo',
                                t.tramiteSituacaoProcesso!),
                          if (t.tramiteObservacaoAssessor?.trim().isNotEmpty ==
                              true)
                            _linhaLeitura(theme, 'Observação (assessor)',
                                t.tramiteObservacaoAssessor!),
                          if (t.tramiteUltimoEnvioVisivelTodosSetor == true)
                            _linhaLeitura(theme, 'Destino do envio',
                                'Visível para todo o setor'),
                          if (t.tramiteUltimoEnvioVisivelTodosSetor != true &&
                              t.tramiteUltimoEnvioDestinatariosResponsavelIds
                                  .isNotEmpty)
                            _linhaLeitura(
                              theme,
                              'Responsáveis citados',
                              t.tramiteUltimoEnvioDestinatariosResponsavelIds
                                  .map((id) =>
                                      _nomeDeUsuarioLista(usuarios, id) ?? id)
                                  .join('; '),
                            ),
                          const SizedBox(height: 10),
                        ],
                        if (t.tramiteObservacaoSetor?.trim().isNotEmpty ==
                                true &&
                            t.tramiteUltimoRetornoAoAssessorEm != null) ...[
                          Text(
                            'Último retorno do setor',
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: SisLiminarTheme.sidebarBg,
                            ),
                          ),
                          const SizedBox(height: 6),
                          _linhaLeitura(theme, 'Observação (setor)',
                              t.tramiteObservacaoSetor!),
                          const SizedBox(height: 10),
                        ],
                        Builder(
                          builder: (ctx) {
                            final setorPasta = _setorDaPasta(setores, n);
                            _garantirEstadoDestino(n, setorPasta);
                            final respIds = (setorPasta
                                        ?.responsaveisSetorUsuarioIds ??
                                    const <String>[])
                                .map((e) => e.trim())
                                .where((e) => e.isNotEmpty)
                                .toList();
                            final todoSetor = _envioTodoSetor[n] == true ||
                                respIds.isEmpty;
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Destino do envio ao setor',
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                if (respIds.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Text(
                                      'Nenhum responsável cadastrado para este setor nesta pasta — use Configurações do SisLiminar. '
                                      'O sistema enviará como «visível para todo o setor».',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        height: 1.35,
                                        color: Colors.orange.shade900,
                                      ),
                                    ),
                                  )
                                else ...[
                                  SwitchListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title:
                                        const Text('Visível para todo o setor'),
                                    subtitle: const Text(
                                      'Todos os responsáveis cadastrados enxergam o trâmite nesta pasta; sem citação direcionada a nomes.',
                                      style: TextStyle(fontSize: 11.5),
                                    ),
                                    value: todoSetor,
                                    onChanged: ro
                                        ? null
                                        : (v) {
                                            setState(() {
                                              _envioTodoSetor[n] = v;
                                              if (!v) {
                                                _envioRespSelecionados[n] =
                                                    Set<String>.from(respIds);
                                              }
                                            });
                                          },
                                  ),
                                  if (!todoSetor) ...[
                                    Text(
                                      'Citar responsáveis (destinatários)',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                              fontWeight: FontWeight.w700),
                                    ),
                                    const SizedBox(height: 4),
                                    for (final uid in respIds)
                                      CheckboxListTile(
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        value: _envioRespSelecionados[n]
                                                ?.contains(uid) ??
                                            false,
                                        onChanged: ro
                                            ? null
                                            : (ck) {
                                                setState(() {
                                                  _envioRespSelecionados[n] ??=
                                                      {};
                                                  if (ck == true) {
                                                    _envioRespSelecionados[n]!
                                                        .add(uid);
                                                  } else {
                                                    _envioRespSelecionados[n]!
                                                        .remove(uid);
                                                  }
                                                });
                                              },
                                        secondary: Icon(
                                          Icons.person_pin_circle_outlined,
                                          size: 22,
                                          color: Colors.teal.shade800,
                                        ),
                                        title: Text(
                                          _nomeDeUsuarioLista(
                                                  usuarios, uid) ??
                                              uid,
                                          style: const TextStyle(fontSize: 13.5),
                                        ),
                                      ),
                                  ],
                                ],
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Novo envio ao setor',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _proc[n],
                          readOnly: ro,
                          decoration: const InputDecoration(
                            labelText:
                                'SES-PRO / processo (referência desta pasta)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          maxLines: 2,
                        ),
                        SizedBox(height: widget.layoutCompacto ? 6 : 8),
                        TextField(
                          controller: _sit[n],
                          readOnly: ro,
                          decoration: const InputDecoration(
                            labelText: 'Situação do processo',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          maxLines: 2,
                        ),
                        SizedBox(height: widget.layoutCompacto ? 6 : 8),
                        TextField(
                          controller: _obsA[n],
                          readOnly: ro,
                          decoration: const InputDecoration(
                            labelText: 'Observação',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          maxLines: widget.layoutCompacto ? 2 : 3,
                        ),
                        const SizedBox(height: 10),
                        _acoesTramiteRow(
                          theme: theme,
                          busy: _busy,
                          podeSetor:
                              ehAssessor && (!notificado || pend == 'assessor'),
                          podeAssessor: false,
                          onSetor: () => _run(() async {
                            final setorPasta = _setorDaPasta(setores, n);
                            final respIds = (setorPasta
                                        ?.responsaveisSetorUsuarioIds ??
                                    const <String>[])
                                .map((e) => e.trim())
                                .where((e) => e.isNotEmpty)
                                .toList();
                            final todo = _envioTodoSetor[n] == true ||
                                respIds.isEmpty;
                            final sel = _envioRespSelecionados[n] ?? {};
                            final idsOrd = sel.toList()..sort();
                            final nomes = idsOrd
                                .map((id) =>
                                    _nomeDeUsuarioLista(usuarios, id) ?? id)
                                .toList();
                            await widget.repo.tramitarAssessorEnviarAoSetor(
                              TramiteAssessorEnviarSetorDto(
                                liminarId: l.id,
                                pastaNumero: n,
                                usuarioNome: _nomeUsuario(),
                                usuarioMatricula:
                                    widget.usuarioLogado?.matricula?.trim(),
                                usuarioId: widget.usuarioLogado?.id,
                                processoRef: _proc[n]!.text,
                                situacaoProcesso: _sit[n]!.text,
                                observacao: _obsA[n]!.text,
                                enviarVisivelTodoSetor: todo,
                                destinatariosResponsavelUsuarioIds:
                                    todo ? const [] : idsOrd,
                                destinatariosResponsavelNomes:
                                    todo ? const [] : nomes,
                              ),
                            );
                          }),
                          onAssessor: null,
                          hintSetor: null,
                          hintAssessor: 'Só após o setor responder',
                        ),
                      ] else if (pend == 'setor' && ehSetor) ...[
                        if (t.tramiteObservacaoAssessor?.trim().isNotEmpty ==
                            true) ...[
                          Text(
                            'Última observação do assessor neste envio',
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: SisLiminarTheme.sidebarBg,
                            ),
                          ),
                          const SizedBox(height: 6),
                          _linhaLeitura(theme, 'Observação',
                              t.tramiteObservacaoAssessor!),
                          const SizedBox(height: 10),
                        ],
                        Text(
                          'Nova observação do setor',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _obsS[n],
                          readOnly: ro,
                          decoration: const InputDecoration(
                            labelText: 'Observação do setor',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          maxLines: widget.layoutCompacto ? 3 : 4,
                        ),
                        const SizedBox(height: 10),
                        _acoesTramiteRow(
                          theme: theme,
                          busy: _busy,
                          podeSetor: false,
                          podeAssessor: ehSetor && pend == 'setor',
                          onSetor: null,
                          onAssessor: () => _run(() async {
                            await widget.repo.tramitarSetorEnviarAoAssessor(
                              TramiteSetorEnviarAssessorDto(
                                liminarId: l.id,
                                pastaNumero: n,
                                usuarioNome: _nomeUsuario(),
                                usuarioMatricula:
                                    widget.usuarioLogado?.matricula?.trim(),
                                usuarioId: widget.usuarioLogado?.id,
                                observacao: _obsS[n]!.text,
                              ),
                            );
                          }),
                          hintSetor: 'Só após o assessor enviar ao setor',
                          hintAssessor: null,
                        ),
                      ] else ...[
                        if (notificado) ...[
                          if (t.tramiteProcessoRef?.trim().isNotEmpty == true)
                            _linhaLeitura(
                                theme, 'Processo', t.tramiteProcessoRef!),
                          if (t.tramiteSituacaoProcesso?.trim().isNotEmpty ==
                              true)
                            _linhaLeitura(theme, 'Situação do processo',
                                t.tramiteSituacaoProcesso!),
                          if (t.tramiteObservacaoAssessor?.trim().isNotEmpty ==
                              true)
                            _linhaLeitura(theme, 'Observação (assessor)',
                                t.tramiteObservacaoAssessor!),
                          if (t.tramiteObservacaoSetor?.trim().isNotEmpty ==
                              true)
                            _linhaLeitura(theme, 'Observação (setor)',
                                t.tramiteObservacaoSetor!),
                          const SizedBox(height: 8),
                          Text(
                            ehAssessor || ehSetor
                                ? (pend == 'assessor'
                                    ? 'Aguardando ação do assessor da pasta.'
                                    : pend == 'setor'
                                        ? 'Aguardando ação do setor responsável.'
                                        : 'Use o histórico para acompanhar as interações.')
                                : 'Sem permissão para esta etapa ou aguardando outro perfil.',
                            style: theme.textTheme.labelSmall
                                ?.copyWith(color: theme.colorScheme.outline),
                          ),
                          const SizedBox(height: 10),
                          _acoesTramiteRow(
                            theme: theme,
                            busy: _busy,
                            podeSetor: false,
                            podeAssessor: false,
                            onSetor: null,
                            onAssessor: null,
                            hintSetor: pend == 'assessor'
                                ? 'Apenas o assessor da pasta nesta etapa'
                                : 'Só após o assessor enviar ao setor',
                            hintAssessor: pend == 'setor'
                                ? 'Apenas o setor responsável nesta etapa'
                                : 'Só após o setor devolver ao assessor',
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  /// Sempre exibe as duas direções do trâmite; só a etapa correta fica habilitada.
  Widget _acoesTramiteRow({
    required ThemeData theme,
    required bool busy,
    required bool podeSetor,
    required bool podeAssessor,
    VoidCallback? onSetor,
    VoidCallback? onAssessor,
    String? hintSetor,
    String? hintAssessor,
  }) {
    Widget btnSetor() {
      const icon = Icon(Icons.send_rounded, size: 20);
      const label = Text('Enviar ao setor responsável');
      if (podeSetor && onSetor != null) {
        return FilledButton.icon(
          onPressed: busy ? null : onSetor,
          icon: icon,
          label: label,
          style:
              FilledButton.styleFrom(backgroundColor: SisLiminarTheme.success),
        );
      }
      return Tooltip(
        message: hintSetor ?? 'Etapa indisponível',
        child: OutlinedButton.icon(
          onPressed: null,
          icon: icon,
          label: label,
        ),
      );
    }

    Widget btnAssessor() {
      const icon = Icon(Icons.reply_rounded, size: 20);
      const label = Text('Enviar ao assessor da pasta');
      if (podeAssessor && onAssessor != null) {
        return FilledButton.icon(
          onPressed: busy ? null : onAssessor,
          icon: icon,
          label: label,
          style: FilledButton.styleFrom(
              backgroundColor: SisLiminarTheme.primaryBlue),
        );
      }
      return Tooltip(
        message: hintAssessor ?? 'Etapa indisponível',
        child: OutlinedButton.icon(
          onPressed: null,
          icon: icon,
          label: label,
        ),
      );
    }

    final soSetor = podeSetor && onSetor != null && !podeAssessor;
    final soAssessor = podeAssessor && onAssessor != null && !podeSetor;
    if (soSetor) {
      return btnSetor();
    }
    if (soAssessor) {
      return btnAssessor();
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: btnSetor()),
        const SizedBox(width: 8),
        Expanded(child: btnAssessor()),
      ],
    );
  }

  Widget _linhaLeitura(ThemeData theme, String r, String v) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(r,
              style: theme.textTheme.labelSmall
                  ?.copyWith(fontWeight: FontWeight.w700)),
          Text(v, style: theme.textTheme.bodySmall?.copyWith(height: 1.3)),
        ],
      ),
    );
  }
}

/// Faixa de status da etapa do trâmite (alto contraste, sobretudo setor aguardado).
class _BannerPendenciaTramite extends StatelessWidget {
  const _BannerPendenciaTramite({
    required this.notificado,
    required this.pend,
    required this.statusTxt,
    required this.setorRef,
  });

  final bool notificado;
  final String? pend;
  final String statusTxt;
  final String setorRef;

  @override
  Widget build(BuildContext context) {
    late final Color bg;
    late final Color border;
    late final Color fg;
    late final IconData icon;

    if (!notificado) {
      bg = Colors.indigo.shade50;
      border = Colors.indigo.shade200;
      fg = Colors.indigo.shade900;
      icon = Icons.edit_note_outlined;
    } else if (pend == 'assessor') {
      bg = Colors.indigo.shade50;
      border = Colors.indigo.shade200;
      fg = Colors.indigo.shade900;
      icon = Icons.support_agent;
    } else if (pend == 'setor') {
      bg = Colors.deepOrange.shade50;
      border = Colors.deepOrange.shade300;
      fg = Colors.deepOrange.shade900;
      icon = Icons.apartment;
    } else {
      bg = Colors.green.shade50;
      border = Colors.green.shade200;
      fg = Colors.green.shade900;
      icon = Icons.check_circle_outline;
    }

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: border, width: 1.2),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: fg),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    statusTxt,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: fg,
                      height: 1.25,
                    ),
                  ),
                  if (setorRef.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Setor de referência: $setorRef',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: fg.withValues(alpha: 0.88),
                        height: 1.2,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
