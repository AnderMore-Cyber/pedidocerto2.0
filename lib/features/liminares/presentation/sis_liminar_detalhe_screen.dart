import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../modules/usuarios/models/usuario_model.dart';
import '../data/liminares_repository.dart';
import '../domain/liminar_faixa_etaria.dart';
import '../domain/liminar_fluxo.dart';
import '../domain/liminar_fluxo_pasta.dart';
import '../domain/liminar_fluxo_dtos.dart';
import '../domain/liminar_marcador_fluxo.dart';
import '../domain/liminar_assessoramento_pastas.dart';
import '../domain/liminar_models.dart';
import '../domain/liminar_rules.dart';
import 'registrar_cumprimento_sheet.dart';
import 'sis_liminar_theme.dart';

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
    _tab = TabController(length: 5, vsync: this);
    final l0 = widget.repo.getById(widget.liminarId);
    final pid = l0?.pacienteId;
    _cargaPaciente = (pid != null && pid.isNotEmpty)
        ? widget.repo.pacienteLiminarPorId(pid)
        : Future<LiminarPaciente?>.value(null);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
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
              padding: const EdgeInsets.all(16),
              child: LayoutBuilder(
                builder: (context, c) {
                  final narrow = c.maxWidth < 800;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.arrow_back),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                          Expanded(
                            child: SelectableText(
                              l.processoSigadoc,
                              style: const TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w800),
                            ),
                          ),
                          if (!narrow) ..._acoesTopo(context, l),
                        ],
                      ),
                      if (narrow) ...[
                        const SizedBox(height: 8),
                        Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _acoesTopo(context, l)),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          _badge(
                              l.status.labelPt,
                              l.status == StatusLiminar.atrasada
                                  ? Colors.red
                                  : Colors.blue),
                          if (l.urgencia ||
                              l.prioridade == PrioridadeLiminar.emergencia)
                            _badge('Urgência', Colors.orange),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SelectableText(
                            l.nomePaciente,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          if (l.cpfCns != null && l.cpfCns!.trim().isNotEmpty)
                            SelectableText('· ${l.cpfCns}'),
                          if (l.sexoPaciente == 'M' || l.sexoPaciente == 'F')
                            Chip(
                              avatar: Icon(
                                l.sexoPaciente == 'M'
                                    ? Icons.male
                                    : Icons.female,
                                size: 18,
                                color: l.sexoPaciente == 'M'
                                    ? Colors.blue.shade800
                                    : Colors.pink.shade700,
                              ),
                              label: Text(
                                l.sexoPaciente == 'M'
                                    ? 'Masculino'
                                    : 'Feminino',
                              ),
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 6),
                            ),
                        ],
                      ),
                      Text('${l.vara} · ${l.comarca}'),
                      if (vencido)
                        Container(
                          margin: const EdgeInsets.only(top: 12),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.red.shade200),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.warning_amber_rounded,
                                  color: Colors.red.shade800),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'PRAZO VENCIDO — Esta liminar está em atraso e pode gerar sanções judiciais. Providências imediatas necessárias!',
                                  style: TextStyle(
                                      color: Colors.red.shade900,
                                      fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (dur != null && dur.isNegative)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            '${dur.inDays.abs()}d ${dur.inHours.remainder(24)}h VENCIDO',
                            style: const TextStyle(
                                color: Colors.red, fontWeight: FontWeight.w800),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
          _kpiPastasCitadas(context, l),
          Material(
            color: Colors.white,
            child: TabBar(
              controller: _tab,
              isScrollable: true,
              labelColor: SisLiminarTheme.primaryBlue,
              tabs: const [
                Tab(text: 'Dados processuais'),
                Tab(text: 'Classificação'),
                Tab(text: 'Fluxo e prazos'),
                Tab(text: 'Documentos'),
                Tab(text: 'Histórico'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tab,
              children: [
                _tabDados(l, df, agora),
                _tabClass(l),
                _tabFluxo(l),
                _tabDocs(l),
                _tabHist(l),
              ],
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

  List<Widget> _acoesTopo(BuildContext context, Liminar l) {
    return [
      FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: SisLiminarTheme.success),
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
        icon: const Icon(Icons.check_circle_outline),
        label: const Text('Registrar cumprimento'),
      ),
      OutlinedButton.icon(
          onPressed: () {},
          icon: const Icon(Icons.edit),
          label: const Text('Editar')),
      OutlinedButton.icon(
          onPressed: () {},
          icon: const Icon(Icons.print),
          label: const Text('Imprimir')),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(foregroundColor: Colors.red.shade800),
        onPressed: () => _confirmarExcluirLiminar(context, l),
        icon: const Icon(Icons.delete_outline),
        label: const Text('Excluir'),
      ),
    ];
  }

  Widget _badge(String t, Color c) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
          color: c.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(20)),
      child: Text(t, style: TextStyle(color: c, fontWeight: FontWeight.w700)),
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
            cell('Processo judicial (CNJ)', judTxt),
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
          return Wrap(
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
          );
        },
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
    final etapas = etapasFluxoDe(l, agora);
    final df = DateFormat('dd/MM/yyyy HH:mm', 'pt_BR');
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _painelRiscoMini(context, l, agora),
        const SizedBox(height: 12),
        _painelAcoesFluxo(context, l),
        const SizedBox(height: 16),
        Text(
          'Trilha por pasta de assessoramento',
          style: Theme.of(context)
              .textTheme
              .titleSmall
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          'Cada pasta citada no cadastro gera alerta e esta trilha: leitura pelo assessor da competência, '
          'encaminhamento ao setor de referência, recebimento, manifestação e retorno ao assessor. '
          'O perfil no rodapé (Assessor / Responsável pelo setor) define o que se registra ao abrir a liminar.',
          style: TextStyle(fontSize: 12, height: 1.35, color: Colors.grey.shade800),
        ),
        const SizedBox(height: 12),
        if (l.fluxoPastas.isEmpty)
          Text(
            'Nenhuma pasta registrada nesta versão do cadastro.',
            style: TextStyle(color: Colors.grey.shade700),
          )
        else
          ...l.fluxoPastas.map(
            (t) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ExpansionTile(
                leading: CircleAvatar(
                  backgroundColor: SisLiminarTheme.sidebarActive.withValues(alpha: 0.2),
                  child: Text(
                    '${t.pasta.numero}',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                  ),
                ),
                title: Text(
                  '${t.pasta.tipoBadge} · ${t.pasta.tituloAmigavel}',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                subtitle: Text(
                  'Ref. ${t.pasta.setorResponsavelEncaminhamento} · ${(t.progresso * 100).round()}% concluído',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                ),
                children: [
                  _linhaTrilha(df, 'Alerta / cadastro na pasta', t.alertaGeradoEm),
                  _linhaTrilha(df, 'Assessor visualizou (recebimento)', t.assessorVisualizouEm),
                  _linhaTrilha(df, 'Encaminhamento ao setor', t.encaminhouAoSetorEm),
                  _linhaTrilha(df, 'Setor recebeu / abriu', t.setorRecebeuEm),
                  _linhaTrilha(df, 'Manifestação do setor', t.setorManifestouEm),
                  if (t.textoManifestacao != null && t.textoManifestacao!.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Texto: ${t.textoManifestacao}',
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade800),
                        ),
                      ),
                    ),
                  _linhaTrilha(df, 'Retorno ao assessor da pasta', t.retornouAoAssessorEm),
                ],
              ),
            ),
          ),
        const SizedBox(height: 20),
        const Divider(),
        const SizedBox(height: 8),
        Text(
          'Fluxograma do processo',
          style: Theme.of(context)
              .textTheme
              .titleSmall
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        ...etapas.map((e) {
          Color bg;
          switch (e.situacao) {
            case 'concluida':
              bg = Colors.green.shade50;
              break;
            case 'em_andamento':
              bg = Colors.amber.shade50;
              break;
            case 'atrasada':
              bg = Colors.red.shade50;
              break;
            default:
              bg = Colors.grey.shade50;
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              color: bg,
              child: ListTile(
                leading: CircleAvatar(
                    backgroundColor: Colors.white, child: Text('${e.ordem}')),
                title: Text(e.titulo,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(e.subtitulo ?? '—'),
                trailing: Text(
                  e.situacao.replaceAll('_', ' '),
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: e.situacao == 'concluida'
                        ? Colors.green.shade800
                        : Colors.grey.shade800,
                  ),
                ),
                isThreeLine: true,
              ),
            ),
          );
        }),
      ],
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

  Widget _kpiPastasCitadas(BuildContext context, Liminar l) {
    if (l.fluxoPastas.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Material(
      color: SisLiminarTheme.pageBg,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.folder_special_outlined, color: SisLiminarTheme.sidebarBg, size: 22),
                    const SizedBox(width: 8),
                    Text(
                      'Pastas citadas e andamento',
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Setores de referência por competência. Barras: quanto da trilha desta pasta já foi registrada.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final t in l.fluxoPastas)
                      SizedBox(
                        width: 200,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  t.pasta.tipoBadge,
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                                ),
                                const Spacer(),
                                Text(
                                  '${(t.progresso * 100).round()}%',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: t.progresso >= 1 ? Colors.green.shade800 : Colors.grey.shade800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: t.progresso.clamp(0.0, 1.0),
                                minHeight: 6,
                                backgroundColor: Colors.grey.shade200,
                                color: SisLiminarTheme.sidebarBg,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              t.rotuloEtapaAtual,
                              style: TextStyle(fontSize: 11, color: Colors.grey.shade800),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Widget _linhaTrilha(DateFormat df, String rotulo, DateTime? quando) {
    return ListTile(
      dense: true,
      title: Text(rotulo, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      trailing: Text(
        quando != null ? df.format(quando.toLocal()) : '—',
        style: TextStyle(fontSize: 12, color: quando != null ? Colors.grey.shade900 : Colors.grey.shade500),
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
    if (l.historico.isEmpty) {
      return const Center(child: Text('Nenhuma alteração registrada'));
    }
    final df = DateFormat('dd/MM/yyyy HH:mm:ss', 'pt_BR');
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: l.historico.length,
      itemBuilder: (context, i) {
        final h = l.historico[i];
        return ListTile(
          leading: const Icon(Icons.history),
          title: Text('${h.campo}: ${h.valorAnterior} → ${h.valorNovo}'),
          subtitle: Text('${h.usuario} · ${df.format(h.quando)}'),
        );
      },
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
