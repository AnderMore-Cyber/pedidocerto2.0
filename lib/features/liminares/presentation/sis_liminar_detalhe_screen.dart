import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../modules/usuarios/models/usuario_model.dart';
import '../data/liminares_repository.dart';
import '../domain/liminar_faixa_etaria.dart';
import '../domain/liminar_fluxo_pasta.dart';
import '../domain/liminar_fluxo_dtos.dart';
import '../domain/liminar_marcador_fluxo.dart';
import '../domain/liminar_assessoramento_pastas.dart';
import '../domain/liminar_models.dart';
import '../domain/liminar_rules.dart';
import 'registrar_cumprimento_sheet.dart';
import 'sis_liminar_nova_liminar_dialog.dart';
import 'sis_liminar_theme.dart';
import 'widgets/sis_liminar_detalhe_chat_panel.dart';
import 'widgets/sis_liminar_detalhe_fluxo_panel.dart';
import 'widgets/sis_liminar_historico_timeline.dart';

class SisLiminarDetalheScreen extends StatefulWidget {
  const SisLiminarDetalheScreen({
    super.key,
    required this.liminarId,
    required this.repo,
    required this.onChanged,
    this.usuarioLogado,
    this.meuSetorCompetenteId,
  });

  final String liminarId;
  final LiminaresRepository repo;
  final VoidCallback onChanged;
  final UsuarioModel? usuarioLogado;
  final String? meuSetorCompetenteId;

  @override
  State<SisLiminarDetalheScreen> createState() =>
      _SisLiminarDetalheScreenState();
}

class _SisLiminarDetalheScreenState extends State<SisLiminarDetalheScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tab;
  late final Future<LiminarPaciente?> _cargaPaciente;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 6, vsync: this);
    final l0 = widget.repo.getById(widget.liminarId);
    final pid = l0?.pacienteId;
    _cargaPaciente = (pid != null && pid.isNotEmpty)
        ? widget.repo.pacienteLiminarPorId(pid)
        : Future<LiminarPaciente?>.value(null);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await widget.repo.refreshLiminarCache(widget.liminarId);
      await widget.repo.registrarAberturaFluxoSeAplicavel(
        widget.liminarId,
        usuarioId: widget.usuarioLogado?.id,
        usuarioNome: widget.usuarioLogado?.nome.trim().isNotEmpty == true
            ? widget.usuarioLogado!.nome.trim()
            : 'Usuário',
        setorOperadorCompetenteId: widget.meuSetorCompetenteId,
      );
      if (mounted) {
        widget.onChanged();
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.repo.getById(widget.liminarId);
    if (l == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Liminar')),
        body: const Center(child: Text('Registro não encontrado.')),
      );
    }

    final df = DateFormat('dd/MM/yyyy', 'pt_BR');
    final agora = DateTime.now();
    final vencido = l.prazoFinal != null &&
        agora.isAfter(DateTime(l.prazoFinal!.year, l.prazoFinal!.month,
            l.prazoFinal!.day, 23, 59, 59));
    final dur = duracaoAtePrazo(l.prazoFinal, agora);

    return Scaffold(
      backgroundColor: SisLiminarTheme.pageBg,
      appBar: AppBar(
        title: const Text('Liminares'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 2,
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
          FutureBuilder<LiminarPaciente?>(
            future: _cargaPaciente,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const SizedBox.shrink();
              }
              final p = snap.data;
              if (p?.dataNascimento == null) return const SizedBox.shrink();
              final des = liminarFaixaDesalinhadaComDataNascimento(
                dataNascimentoPaciente: p!.dataNascimento!,
                faixaEtariaPersistidaNaLiminar: l.faixaEtaria,
                dataRecebimentoLiminar: l.dataRecebimento,
              );
              if (!des) return const SizedBox.shrink();
              return Material(
                color: Colors.amber.shade50,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.warning_amber_rounded,
                          color: Colors.amber.shade900),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'A faixa etária registrada nesta liminar pode estar incorreta: com a data de nascimento '
                          'do paciente, o esperado na data de recebimento seria outra classificação. '
                          'Revise o cadastro e corrija se necessário (novo registro ou ajuste futuro no processo).',
                          style: TextStyle(
                              fontSize: 12,
                              height: 1.35,
                              color: Colors.grey.shade900),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          Material(
            color: Colors.white,
            elevation: 1,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
              child: LayoutBuilder(
                builder: (context, c) {
                  final narrow = c.maxWidth < 800;
                  final judHeader = l.processoJudicial.trim().isEmpty
                  ? '— (${NaturezaLiminar.fromDb(l.natureza) == NaturezaLiminar.extrajudicial ? 'extrajudicial' : 'não informado'})'
                  : l.processoJudicial.trim();
                  final statusEx = statusParaExibicao(l, agora);
                  final badges = <Widget>[
                    _badge(
                      statusEx.labelPt,
                      statusEx == StatusLiminar.atrasada
                          ? Colors.red
                          : Colors.blue,
                    ),
                    if (l.urgencia ||
                        l.prioridade == PrioridadeLiminar.emergencia)
                      _badge('Urgência', Colors.orange),
                    if (l.ligadaSecretarioSaudeMt)
                      _badge('Prioridade Sec. Saúde (MT)', Colors.deepOrange),
                  ];
                  final acoes = _acoesTopo(context, l);
                  final varaTxt = l.vara.trim();
                  final comarcaTxt = l.comarca.trim();

              return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Processo judicial (CNJ)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey.shade700,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                SelectableText(
                                  judHeader,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    height: 1.2,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                if (l.processoSigadoc.trim().isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    'Protocolo administrativo: ${l.processoSigadoc.trim()}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                      height: 1.2,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (!narrow) ...[
                            const SizedBox(width: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              alignment: WrapAlignment.end,
                              children: badges,
                            ),
                            const SizedBox(width: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              alignment: WrapAlignment.end,
                              children: acoes,
                            ),
                          ],
                        ],
                      ),
                      if (narrow) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: badges,
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: acoes,
                        ),
                      ],
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SelectableText(
                            l.nomePaciente,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                              height: 1.2,
                            ),
                          ),
                          if (l.cpfCns != null && l.cpfCns!.trim().isNotEmpty)
                            SelectableText(
                              '· ${l.cpfCns}',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade800,
                              ),
                            ),
                          if (l.sexoPaciente == 'M' || l.sexoPaciente == 'F')
                            Chip(
                              avatar: Icon(
                                l.sexoPaciente == 'M'
                                    ? Icons.male
                                    : Icons.female,
                                size: 16,
                                color: l.sexoPaciente == 'M'
                                    ? Colors.blue.shade800
                                    : Colors.pink.shade700,
                              ),
                              label: Text(
                                l.sexoPaciente == 'M'
                                    ? 'Masculino'
                                    : 'Feminino',
                                style: const TextStyle(fontSize: 12),
                              ),
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 4),
                              labelPadding:
                                  const EdgeInsets.only(right: 6),
                            ),
                        ],
                      ),
                      if (comarcaTxt.isNotEmpty || varaTxt.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        if (comarcaTxt.isNotEmpty)
                          Text(
                            comarcaTxt,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade800,
                              height: 1.2,
                            ),
                          ),
                        if (varaTxt.isNotEmpty)
                          Builder(
                            builder: (context) {
                              final estVara = TextStyle(
                                fontSize: 11,
                                height: 1.25,
                                color: Colors.grey.shade600,
                              );
                              final tx = Text(
                                varaTxt,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: estVara,
                              );
                              return varaTxt.length > 120
                                  ? Tooltip(message: varaTxt, child: tx)
                                  : tx;
                            },
                          ),
                      ],
                      if (vencido)
                        Container(
                          margin: const EdgeInsets.only(top: 6),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.red.shade200),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.warning_amber_rounded,
                                  size: 16, color: Colors.red.shade800),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Prazo vencido — em atraso; providências imediatas.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.red.shade900,
                                    fontWeight: FontWeight.w600,
                                    height: 1.25,
                                  ),
                                ),
                              ),
                              if (dur != null && dur.isNegative)
                                Padding(
                                  padding: const EdgeInsets.only(left: 6),
                                  child: Text(
                                    '${dur.inDays.abs()}d ${dur.inHours.remainder(24)}h',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.red.shade800,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
          _kpiPastasCitadas(context, l),
                ],
              ),
            ),
          ),
          Material(
            color: Colors.white,
            elevation: 0,
            child: TabBar(
              controller: _tab,
              isScrollable: true,
              labelColor: SisLiminarTheme.primaryBlue,
              tabAlignment: TabAlignment.start,
              labelPadding: const EdgeInsets.symmetric(horizontal: 16),
              tabs: const [
                Tab(text: 'Dados processuais'),
                Tab(text: 'Classificação'),
                Tab(text: 'Fluxo e prazos'),
                Tab(text: 'Comunicação'),
                Tab(text: 'Documentos'),
                Tab(text: 'Histórico'),
              ],
            ),
          ),
          Expanded(
            flex: 5,
            child: ListenableBuilder(
              listenable: _tab,
              builder: (context, _) {
                // TabBarView (PageView) costuma falhar no web: aba em branco / jank.
                // Só monta o painel da aba ativa e força expandir na área disponível.
                final Widget painel = switch (_tab.index) {
                  0 => _tabDados(l, df, agora),
                  1 => _tabClass(l),
                  2 => _tabFluxo(l),
                  3 => _tabChat(l),
                  4 => _tabDocs(l),
                  5 => _tabHist(l),
                  _ => const SizedBox.shrink(),
                };
                return SizedBox.expand(child: painel);
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmarExcluirLiminar(BuildContext context, Liminar l) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir liminar'),
        content: Text(
          'Excluir permanentemente o processo ${l.processoSigadoc} (${l.nomePaciente})?\n\n'
          'Esta ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await widget.repo.excluirLiminar(l.id);
      widget.onChanged();
      if (context.mounted) Navigator.of(context).pop();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao excluir: $e')),
        );
      }
    }
  }

  static const EdgeInsets _paddingBotoesTopo =
      EdgeInsets.symmetric(horizontal: 10, vertical: 6);

  List<Widget> _acoesTopo(BuildContext context, Liminar l) {
    const labelStyle = TextStyle(fontSize: 12);
    return [
      FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: SisLiminarTheme.success,
          visualDensity: VisualDensity.compact,
          padding: _paddingBotoesTopo,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onPressed: l.isCumprida
            ? null
            : () {
                showRegistrarCumprimentoSheet(
                  context: context,
                  liminar: l,
                  repo: widget.repo,
                  onConcluido: () {
                    widget.onChanged();
                    setState(() {});
                  },
                );
              },
        icon: const Icon(Icons.check_circle_outline, size: 18),
        label: Text('Registrar cumprimento', style: labelStyle),
      ),
      OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: _paddingBotoesTopo,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: () {
            showEditarLiminarDialog(
              context,
              repo: widget.repo,
              liminar: l,
              usuarioLogado: widget.usuarioLogado,
              onEditado: () {
                widget.onChanged();
                setState(() {});
              },
            );
          },
          icon: const Icon(Icons.edit, size: 18),
          label: Text('Editar', style: labelStyle)),
      OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: _paddingBotoesTopo,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: () {},
          icon: const Icon(Icons.print, size: 18),
          label: Text('Imprimir', style: labelStyle)),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.red.shade800,
          visualDensity: VisualDensity.compact,
          padding: _paddingBotoesTopo,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onPressed: () => _confirmarExcluirLiminar(context, l),
        icon: const Icon(Icons.delete_outline, size: 18),
        label: Text('Excluir', style: labelStyle),
      ),
    ];
  }

  Widget _badge(String t, Color c) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
          color: c.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(20)),
      child: Text(
        t,
        style: TextStyle(
          color: c,
          fontWeight: FontWeight.w700,
          fontSize: 11,
          height: 1.1,
        ),
      ),
    );
  }

  Widget _tabDados(Liminar l, DateFormat df, DateTime agora) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(
        builder: (context, c) {
          final n = c.maxWidth > 1000 ? 3 : (c.maxWidth > 600 ? 2 : 1);
          Widget cell(String k, String v) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(k,
                        style: TextStyle(
                            fontSize: 12, color: Colors.grey.shade600)),
                    Text(v,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
              );
          final dtf = DateFormat('dd/MM/yyyy HH:mm:ss', 'pt_BR');
          final judTxt = l.processoJudicial.trim().isEmpty
              ? '— (${NaturezaLiminar.fromDb(l.natureza) == NaturezaLiminar.extrajudicial ? 'extrajudicial' : 'não informado'})'
              : l.processoJudicial;
          final items = [
            if (l.protocoloRegistro != null &&
                l.protocoloRegistro!.trim().isNotEmpty)
              cell('Protocolo de registro', l.protocoloRegistro!.trim()),
            cell('Vara', l.vara),
            cell('Comarca', l.comarca),
            cell('Natureza', NaturezaLiminar.fromDb(l.natureza).labelPt),
            cell(
                'Valor da causa',
                NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$ ')
                    .format(l.valorCausa ?? 0)),
            cell('Patrono', l.patrono ?? '—'),
            cell('Data recebimento', df.format(l.dataRecebimento)),
            if (l.registradoEm != null)
              cell('Data/hora do registro', dtf.format(l.registradoEm!)),
            if (l.registranteNome != null &&
                l.registranteNome!.trim().isNotEmpty)
              cell(
                'Cadastrado por',
                l.registranteMatricula != null &&
                        l.registranteMatricula!.trim().isNotEmpty
                    ? '${l.registranteNome!.trim()} · mat. ${l.registranteMatricula!.trim()}'
                    : l.registranteNome!.trim(),
              ),
            cell('Meio', l.meioRecebimento),
            cell('Situação geral (agregada)', l.situacaoGeral.labelPt),
            if (l.fluxoPastas.isNotEmpty)
              cell(
                'Cumprimento por pasta / setor de referência',
                textoResumoCumprimentoPastas(l.fluxoPastas),
              ),
            cell('Processo apenso', l.processoApenso ?? '—'),
            cell('Assessor jurídico', l.assessorJuridicoNome),
            cell('Técnico responsável', l.tecnicoResponsavelNome ?? '—'),
            cell('Setor competente', l.setorCompetente ?? '—'),
            if (l.enviadaAssessorEm != null)
              cell('Envio ao assessor (fluxo)',
                  dtf.format(l.enviadaAssessorEm!)),
            if (l.dataRecebimentoAssessor != null)
              cell('Recebimento assessor',
                  dtf.format(l.dataRecebimentoAssessor!)),
            if (l.setorRecebeuEncaminhamentoEm != null)
              cell('Recebimento pelo setor',
                  dtf.format(l.setorRecebeuEncaminhamentoEm!)),
            if (l.prazoFinal != null)
              cell(
                'Prazo final',
                '${df.format(l.prazoFinal!)} · ${rotuloPrazoSemaforoExibicao(l.prazoFinal, agora)}',
              ),
            cell(
              'Status de fase (classificação)',
              l.classificacaoStatus?.labelPt ?? '—',
            ),
            if (l.classificacaoSituacao != null)
              cell('Situação (natureza)', l.classificacaoSituacao!.labelPt),
            if (l.classificacaoSituacaoComplemento != null &&
                l.classificacaoSituacaoComplemento!.trim().isNotEmpty)
              cell(
                'Complemento da situação',
                l.classificacaoSituacaoComplemento!.trim(),
              ),
          ];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _destaqueProcessoJudicialCnj(judTxt),
              const SizedBox(height: 8),
              Wrap(
                spacing: 16,
                runSpacing: 16,
                children: items
                    .map(
                      (w) => SizedBox(
                        width: (c.maxWidth - 32 - (n - 1) * 16) / n,
                        child: w,
                      ),
                    )
                    .toList(),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Destaque do número CNJ na aba Dados processuais (campo principal da ficha).
  Widget _destaqueProcessoJudicialCnj(String judTxt) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: SisLiminarTheme.sidebarActive.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
        border: Border.all(
          color: SisLiminarTheme.sidebarActive.withValues(alpha: 0.28),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.gavel_outlined,
                  size: 20,
                  color: SisLiminarTheme.sidebarActive,
                ),
                const SizedBox(width: 8),
                Text(
                  'Processo judicial (CNJ)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.grey.shade800,
                    letterSpacing: 0.15,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SelectableText(
              judTxt,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                height: 1.25,
                letterSpacing: -0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabClass(Liminar l) {
    final pastasTab = pastasAssessoramentoParaLiminar(l);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 24,
            runSpacing: 16,
            children: [
              _kv('Prioridade (clínica / SUS)', l.prioridade.labelPt),
              _kv('Prioridade DP estadual', l.prioridadeDpEstadual.tituloLinha),
              if (l.atendimentoItens.isEmpty) ...[
                _kv('Especialidade', l.especialidade),
                _kv('Procedimento', l.procedimento),
              ],
              _kv('Componente', l.componente ?? '—'),
              _kv(
                'Faixa etária',
                FaixaEtariaLiminar.labelParaExibicao(l.faixaEtaria) ??
                    l.faixaEtaria ??
                    '—',
              ),
              _kv('Representante', l.representante ?? '—'),
            ],
          ),
          if (pastasTab.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Pastas de assessoramento (competência)',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: Colors.grey.shade900,
              ),
            ),
            const SizedBox(height: 8),
            FutureBuilder<List<LiminarSetor>>(
              future: widget.repo.listarSetoresLiminar(apenasAtivos: true),
              builder: (context, snap) {
                final setores = snap.data ?? const <LiminarSetor>[];
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in pastasTab)
                      Chip(
                        avatar: CircleAvatar(
                          backgroundColor: Colors.indigo.shade100,
                          foregroundColor: Colors.indigo.shade900,
                          maxRadius: 14,
                          child: Text(
                            '${p.numero}',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                          ),
                        ),
                        label: Text(
                          '${p.tituloAmigavel} — ref. ${p.setorEncaminhamentoResolvido(setores)}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
          _painelResumoOperacionalClassificacao(l),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.teal.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.teal.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.flag_outlined,
                        size: 18, color: Colors.teal.shade800),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l.prioridadeDpEstadual.tituloLinha,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: _corDpEstadualDetalhe(l.prioridadeDpEstadual),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  l.prioridadeDpEstadual.descricaoDetalhada,
                  style: TextStyle(
                      fontSize: 12, height: 1.4, color: Colors.grey.shade900),
                ),
              ],
            ),
          ),
          if (l.atendimentoItens.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Itens solicitados',
              style: TextStyle(
                  fontWeight: FontWeight.w700, color: Colors.grey.shade800),
            ),
            const SizedBox(height: 8),
            ...l.atendimentoItens.map(
              (i) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.chevron_right,
                        size: 18, color: Colors.grey.shade600),
                    Expanded(
                        child: Text(i.displayLabel,
                            style:
                                const TextStyle(fontWeight: FontWeight.w500))),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          _caixaInfo('Situação atual', l.situacaoAtual),
          const SizedBox(height: 12),
          _caixaInfo('Andamento', l.andamento),
        ],
      ),
    );
  }

  /// Resumo do fluxo operacional (SAF / vaga SUS) na mesma ficha da classificação.
  Widget _painelResumoOperacionalClassificacao(Liminar l) {
    if (l.fluxoPastas.isEmpty) return const SizedBox.shrink();
    final trilhas = l.fluxoPastas
        .where(
          (t) =>
              pastaComFluxoOperacionalSaf(t.pasta) || pastaComFluxoOperacionalVagaSus(t.pasta),
        )
        .toList();
    if (trilhas.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Text(
          'Fluxo operacional por pasta',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 13,
            color: Colors.grey.shade900,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Etapas após o setor abrir a pasta (estoque SAF, vaga SUS ou trâmite privado). '
          'O detalhe e os botões ficam em «Fluxo e prazos». Setores como CERMAC seguem o mesmo roteiro da pasta de acolhimento quando vinculados.',
          style: TextStyle(fontSize: 11, height: 1.35, color: Colors.grey.shade700),
        ),
        const SizedBox(height: 8),
        ...trilhas.map(
          (t) => Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${t.pasta.tipoBadge} · ${t.pasta.marcaDaguaAssessoramento}',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    t.setorRecebeuEm == null
                        ? 'Aguardando o setor registrar recebimento / abertura nesta pasta.'
                        : (rotuloFluxoOperacionalResumo(t).isEmpty
                            ? 'Operacional: acompanhe na aba Fluxo e prazos.'
                            : rotuloFluxoOperacionalResumo(t)),
                    style: TextStyle(fontSize: 12, height: 1.35, color: Colors.grey.shade900),
                  ),
                  if (t.informouAssessorDaPastaEm != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Assessor da pasta foi informado (desfecho clínico) — ver também alertas da pasta.',
                      style: TextStyle(fontSize: 11, color: Colors.indigo.shade900),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _kv(String k, String v) => SizedBox(
        width: 200,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(k,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            Text(v, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      );

  Widget _caixaInfo(String t, String v) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: Colors.grey.shade100, borderRadius: BorderRadius.circular(8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t,
              style: TextStyle(
                  fontWeight: FontWeight.w600, color: Colors.grey.shade800)),
          const SizedBox(height: 4),
          Text(v),
        ],
      ),
    );
  }

  Widget _tabFluxo(Liminar l) {
    final agora = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: _painelRiscoMini(context, l, agora),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: _painelAcoesFluxo(context, l),
        ),
        Expanded(
          child: SisLiminarDetalheFluxoPanel(
            liminar: l,
            repo: widget.repo,
            onFluxChanged: () {
              widget.onChanged();
              setState(() {});
            },
            usuarioLogado: widget.usuarioLogado,
            meuSetorCompetenteId: widget.meuSetorCompetenteId,
          ),
        ),
      ],
    );
  }

  Widget _tabChat(Liminar l) {
    return SisLiminarDetalheChatPanel(
      liminar: l,
      repo: widget.repo,
      onSent: () {
        widget.onChanged();
        setState(() {});
      },
      usuarioLogado: widget.usuarioLogado,
      meuSetorCompetenteId: widget.meuSetorCompetenteId,
    );
  }

  Widget _painelRiscoMini(BuildContext context, Liminar l, DateTime agora) {
    if (l.isCumprida || l.prazoFinal == null) return const SizedBox.shrink();
    final sem = semaforoPrazo(l.prazoFinal, agora);
    final dur = duracaoAtePrazo(l.prazoFinal, agora);
    Color cor;
    String msg;
    if (sem == 'vermelho') {
      cor = Colors.red.shade800;
      msg = dur != null && dur.isNegative
          ? 'Prazo vencido — providências urgentes.'
          : 'Menos de 24h para o prazo final — risco alto de atraso na entrega.';
    } else if (sem == 'amarelo') {
      cor = Colors.amber.shade900;
      final h = dur?.inHours ?? 0;
      msg =
          'Prazo em janela de atenção (cerca de ${h}h até o fim do dia do prazo) — acompanhar para concluir a tempo.';
    } else {
      cor = Colors.green.shade800;
      msg = 'Prazo confortável — manter ritmo de tramitação.';
    }
    return Card(
      color: sem == 'vermelho'
          ? Colors.red.shade50
          : sem == 'amarelo'
              ? Colors.amber.shade50
              : Colors.green.shade50,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.insights_outlined, color: cor),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Inteligência de prazo',
                    style: TextStyle(fontWeight: FontWeight.w800, color: cor),
                  ),
                  const SizedBox(height: 4),
                  Text(msg,
                      style: TextStyle(
                          fontSize: 13,
                          height: 1.35,
                          color: Colors.grey.shade900)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _painelAcoesFluxo(BuildContext context, Liminar l) {
    final uid = widget.usuarioLogado?.id?.trim();
    final aid = l.assessorJuridicoId.trim();
    final souAssessor =
        uid != null && uid.isNotEmpty && aid.isNotEmpty && uid == aid;
    final sid = l.setorCompetenteId?.trim();
    final meuS = widget.meuSetorCompetenteId?.trim();
    final souSetor =
        sid != null && meuS != null && sid.isNotEmpty && sid == meuS;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Ações do fluxo (registram data, hora, minuto e segundo)',
          style: Theme.of(context)
              .textTheme
              .titleSmall
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        if (souAssessor &&
            l.dataRecebimentoAssessor != null &&
            l.dataEncaminhamentoSetor == null)
          OutlinedButton.icon(
            onPressed: () => _dialogEncaminharAssessor(context, l),
            icon: const Icon(Icons.forward_outlined),
            label: const Text('Encaminhar documento ao setor competente'),
          ),
        if (souSetor && l.dataEncaminhamentoSetor != null)
          FilledButton.icon(
            style: FilledButton.styleFrom(
                backgroundColor: SisLiminarTheme.sidebarBg),
            onPressed: () => _dialogAtualizacaoSetor(context, l),
            icon: const Icon(Icons.edit_note_outlined),
            label:
                const Text('Atualizar situação / situação geral / protocolo'),
          ),
        if (!souAssessor && !souSetor)
          Text(
            'Logue-se como assessor designado ou selecione seu setor (ícone da pasta) para ver ações aqui.',
            style: TextStyle(
                fontSize: 12, color: Colors.grey.shade700, height: 1.35),
          ),
      ],
    );
  }

  Future<void> _dialogEncaminharAssessor(
      BuildContext context, Liminar l) async {
    final doc = TextEditingController();
    final prazo = TextEditingController(text: '5');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Encaminhar ao setor competente'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: doc,
                decoration: const InputDecoration(
                  labelText: 'Documento elaborado (resumo ou referência)',
                  border: OutlineInputBorder(),
                ),
                maxLines: 4,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: prazo,
                decoration: const InputDecoration(
                  labelText: 'Prazo dado ao setor (dias corridos)',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              if (doc.text.trim().isEmpty) return;
              if (int.tryParse(prazo.text.trim()) == null) return;
              Navigator.pop(ctx, true);
            },
            child: const Text('Encaminhar'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) {
      doc.dispose();
      prazo.dispose();
      return;
    }
    try {
      await widget.repo.assessorEncaminharAoSetorCompetente(
        AssessorEncaminharSetorDto(
          liminarId: l.id,
          documentoElaborado: doc.text.trim(),
          prazoDadoSetorDias: int.parse(prazo.text.trim()),
          usuarioNome: widget.usuarioLogado?.nome.trim().isNotEmpty == true
              ? widget.usuarioLogado!.nome.trim()
              : 'Assessor',
        ),
      );
      doc.dispose();
      prazo.dispose();
      if (context.mounted) {
        widget.onChanged();
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Encaminhamento registrado com data/hora.')),
        );
      }
    } catch (e) {
      doc.dispose();
      prazo.dispose();
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  Future<void> _dialogAtualizacaoSetor(BuildContext context, Liminar l) async {
    MarcadorUnificadoFluxo marcador = MarcadorUnificadoFluxo.analisado;
    final sitPorPasta = <int, SituacaoGeralLiminar>{
      for (final t in l.fluxoPastas) t.pasta.numero: t.situacaoCumprimento,
    };
    var sitSemPastas = l.situacaoGeral;
    final compl =
        TextEditingController(text: l.classificacaoSituacaoComplemento ?? '');
    final proto = TextEditingController(text: l.numeroProtocolo ?? '');
    var registrarProtoAgora = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setL) => AlertDialog(
          title: const Text('Evolução pelo setor competente'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<MarcadorUnificadoFluxo>(
                  initialValue: marcador,
                  decoration: const InputDecoration(
                    labelText: 'Situação / status no processo',
                    border: OutlineInputBorder(),
                  ),
                  items: MarcadorUnificadoFluxo.values
                      .map(
                        (m) => DropdownMenuItem(
                          value: m,
                          child:
                              Text(m.labelPt, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setL(() => marcador = v);
                  },
                ),
                const SizedBox(height: 12),
                Text(
                  l.fluxoPastas.isEmpty
                      ? 'Situação geral (sem pastas no cadastro)'
                      : 'Situação de cumprimento por pasta (setor de referência)',
                  style: Theme.of(ctx).textTheme.labelLarge,
                ),
                const SizedBox(height: 6),
                if (l.fluxoPastas.isEmpty) ...[
                  Wrap(
                    spacing: 8,
                    children: SituacaoGeralLiminar.values.map((e) {
                      final sel = sitSemPastas == e;
                      return ChoiceChip(
                        label: Text(e.labelPt),
                        selected: sel,
                        onSelected: (_) => setL(() => sitSemPastas = e),
                      );
                    }).toList(),
                  ),
                ] else
                  ...l.fluxoPastas.map(
                    (t) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '${t.pasta.tipoBadge} · ${t.pasta.marcaDaguaAssessoramento}',
                            style: Theme.of(ctx)
                                .textTheme
                                .labelMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            children: SituacaoGeralLiminar.values.map((e) {
                              final sel =
                                  sitPorPasta[t.pasta.numero] == e;
                              return ChoiceChip(
                                label: Text(e.labelPt),
                                selected: sel,
                                onSelected: (_) => setL(() {
                                  sitPorPasta[t.pasta.numero] = e;
                                }),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                TextField(
                  controller: compl,
                  decoration: const InputDecoration(
                    labelText:
                        'Complemento (obrigatório se marcador for natureza: convênio, SUS, etc.)',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: proto,
                  decoration: const InputDecoration(
                    labelText: 'Nº protocolo de cumprimento (opcional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                CheckboxListTile(
                  value: registrarProtoAgora,
                  onChanged: (v) =>
                      setL(() => registrarProtoAgora = v ?? false),
                  title: const Text('Registrar data/hora do protocolo agora'),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                if (marcador.alvo == MarcadorAlvo.situacao &&
                    compl.text.trim().isEmpty) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(
                      content: Text(
                          'Informe o complemento para este tipo de marcador.'),
                    ),
                  );
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Registrar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) {
      compl.dispose();
      proto.dispose();
      return;
    }
    try {
      await widget.repo.setorAtualizarFluxoMarcacao(
        SetorAtualizacaoFluxoDto(
          liminarId: l.id,
          usuarioNome: widget.usuarioLogado?.nome.trim().isNotEmpty == true
              ? widget.usuarioLogado!.nome.trim()
              : 'Setor',
          marcador: marcador,
          situacaoCumprimentoPorPasta:
              l.fluxoPastas.isEmpty ? {} : Map<int, SituacaoGeralLiminar>.from(sitPorPasta),
          situacaoGeralQuandoSemPastas: l.fluxoPastas.isEmpty ? sitSemPastas : null,
          classificacaoSituacaoComplemento:
              compl.text.trim().isEmpty ? null : compl.text.trim(),
          numeroProtocolo: proto.text.trim().isEmpty ? null : proto.text.trim(),
          dataProtocoloCumprimento: registrarProtoAgora ? DateTime.now() : null,
        ),
      );
      compl.dispose();
      proto.dispose();
      if (context.mounted) {
        widget.onChanged();
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Atualização registrada no histórico.')),
        );
      }
    } catch (e) {
      compl.dispose();
      proto.dispose();
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  /// Uma linha com ref. de cada pasta e % (resumo quando o bloco está recolhido).
  String _resumoPastasCitadasLinha(List<LiminarTrilhaPasta> pastas) {
    if (pastas.isEmpty) return '';
    return pastas
        .map((t) =>
            '${t.pasta.marcaDaguaAssessoramento} ${(t.progresso * 100).round()}%')
        .join(' · ');
  }

  Widget _kpiPastasCitadas(BuildContext context, Liminar l) {
    if (l.fluxoPastas.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final pastas = l.fluxoPastas;
    final resumo = _resumoPastasCitadasLinha(pastas);
    return Material(
      color: SisLiminarTheme.pageBg,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 2, 10, 4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
            border: Border.all(
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
            ),
            boxShadow: SisLiminarTheme.cardShadow,
          ),
          child: Theme(
            data: theme.copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              initiallyExpanded: false,
              tilePadding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              childrenPadding: EdgeInsets.zero,
              title: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: SisLiminarTheme.sidebarActive.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.account_tree_outlined,
                      color: SisLiminarTheme.sidebarActive,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Pastas citadas e andamento',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.15,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(left: 40, top: 2),
                child: Text(
                  resumo,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.3,
                  ),
                ),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cada cartão corresponde a uma competência citada no cadastro. '
                        'A barra indica quanto da trilha administrativa e operacional desta pasta já foi registrada.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 10),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          const minCard = 200.0;
                          const gap = 10.0;
                          final n = pastas.length;
                          final rowCardW =
                              (constraints.maxWidth - (n - 1) * gap) / n;
                          final useRow = rowCardW >= minCard && n <= 5;

                          if (useRow) {
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (var i = 0; i < n; i++) ...[
                                  Expanded(
                                    child: _kpiPastaAndamentoCard(
                                        context, pastas[i]),
                                  ),
                                  if (i < n - 1) const SizedBox(width: gap),
                                ],
                              ],
                            );
                          }

                          return SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            clipBehavior: Clip.none,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (var i = 0; i < n; i++) ...[
                                  SizedBox(
                                    width: minCard.clamp(196.0, 260.0),
                                    child: _kpiPastaAndamentoCard(
                                        context, pastas[i]),
                                  ),
                                  if (i < n - 1) const SizedBox(width: gap),
                                ],
                              ],
                            ),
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
      ),
    );
  }

  /// Cartão compacto de uma pasta no resumo superior da ficha.
  Widget _kpiPastaAndamentoCard(BuildContext context, LiminarTrilhaPasta t) {
    final theme = Theme.of(context);
    final p = t.progresso.clamp(0.0, 1.0);
    final pct = (p * 100).round();
    final barColor = p >= 0.999
        ? SisLiminarTheme.success
        : (p > 0 ? SisLiminarTheme.sidebarActive : Colors.grey.shade400);
    final ref = t.pasta.marcaDaguaAssessoramento;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.35),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 15,
                  backgroundColor: SisLiminarTheme.sidebarActive.withValues(alpha: 0.18),
                  child: Text(
                    '${t.pasta.numero}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      color: SisLiminarTheme.sidebarBg,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.pasta.tituloAmigavel,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          height: 1.2,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Text(
                          'ref. $ref',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '$pct%',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: p >= 0.999
                        ? SisLiminarTheme.success
                        : theme.colorScheme.onSurface,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: p,
                minHeight: 6,
                backgroundColor: Colors.grey.shade200,
                color: barColor,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.timeline_outlined,
                  size: 14,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Tooltip(
                    message: t.rotuloEtapaAtual,
                    child: Text(
                      t.rotuloEtapaAtual,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.3,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.85),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabDocs(Liminar l) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            border: Border.all(
                color: Colors.grey.shade400, style: BorderStyle.solid),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_upload_outlined,
                  size: 48, color: Colors.grey.shade500),
              const SizedBox(height: 12),
              const Text('Clique ou arraste para adicionar documentos'),
              Text('PDF, PNG, JPG, DOCX até 20MB',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
              if (l.anexos.isEmpty)
                Text('Nenhum documento anexado',
                    style: TextStyle(color: Colors.grey.shade500)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabHist(Liminar l) {
    var ordenado = List<HistoricoAlteracaoLiminar>.from(l.historico)
      ..sort((a, b) => b.quando.compareTo(a.quando));
    if (ordenado.isEmpty) {
      final quando = l.registradoEm ?? l.dataRecebimento;
      final nome = l.registranteNome?.trim() ?? '';
      ordenado = [
        HistoricoAlteracaoLiminar(
          id: '${l.id}_cadastro_fallback',
          quando: quando,
          usuario: nome.isEmpty ? '—' : nome,
          campo: 'cadastro',
          valorAnterior: '',
          valorNovo:
              'Cadastro carregado (histórico de alterações indisponível ou ainda não sincronizado).',
          detalhes: const [
            HistoricoDetalheItem(
              rotulo: 'Dica',
              valor:
                  'Alterações futuras e eventos de fluxo passam a ser registrados aqui. Se já existiam eventos na base, abra a lista novamente após recarregar os dados.',
            ),
          ],
        ),
      ];
    }
    return SisLiminarHistoricoTimeline(
      key: ValueKey<Object>(Object.hash(l.id, ordenado.length)),
      eventos: ordenado,
    );
  }
}

Color _corDpEstadualDetalhe(PrioridadeDpEstadual p) {
  return switch (p) {
    PrioridadeDpEstadual.p0 => Colors.red.shade700,
    PrioridadeDpEstadual.p1 => Colors.deepOrange.shade700,
    PrioridadeDpEstadual.p2 => Colors.amber.shade800,
    PrioridadeDpEstadual.p3 => Colors.blueGrey.shade600,
  };
}
