import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/liminares_repository.dart';
import '../domain/liminar_faixa_etaria.dart';
import '../domain/liminar_fluxo.dart';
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
  });

  final String liminarId;
  final LiminaresRepository repo;
  final VoidCallback onChanged;

  @override
  State<SisLiminarDetalheScreen> createState() => _SisLiminarDetalheScreenState();
}

class _SisLiminarDetalheScreenState extends State<SisLiminarDetalheScreen> with SingleTickerProviderStateMixin {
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
    final vencido = l.prazoFinal != null && agora.isAfter(DateTime(l.prazoFinal!.year, l.prazoFinal!.month, l.prazoFinal!.day, 23, 59, 59));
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
              if (snap.connectionState != ConnectionState.done) return const SizedBox.shrink();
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
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.warning_amber_rounded, color: Colors.amber.shade900),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'A faixa etária registrada nesta liminar pode estar incorreta: com a data de nascimento '
                          'do paciente, o esperado na data de recebimento seria outra classificação. '
                          'Revise o cadastro e corrija se necessário (novo registro ou ajuste futuro no processo).',
                          style: TextStyle(fontSize: 12, height: 1.35, color: Colors.grey.shade900),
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
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                            ),
                          ),
                          if (!narrow) ..._acoesTopo(context, l),
                        ],
                      ),
                      if (narrow) ...[
                        const SizedBox(height: 8),
                        Wrap(spacing: 8, runSpacing: 8, children: _acoesTopo(context, l)),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          _badge(l.status.labelPt, l.status == StatusLiminar.atrasada ? Colors.red : Colors.blue),
                          if (l.urgencia || l.prioridade == PrioridadeLiminar.emergencia)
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
                                l.sexoPaciente == 'M' ? Icons.male : Icons.female,
                                size: 18,
                                color: l.sexoPaciente == 'M'
                                    ? Colors.blue.shade800
                                    : Colors.pink.shade700,
                              ),
                              label: Text(
                                l.sexoPaciente == 'M' ? 'Masculino' : 'Feminino',
                              ),
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              padding: const EdgeInsets.symmetric(horizontal: 6),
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
                              Icon(Icons.warning_amber_rounded, color: Colors.red.shade800),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'PRAZO VENCIDO — Esta liminar está em atraso e pode gerar sanções judiciais. Providências imediatas necessárias!',
                                  style: TextStyle(color: Colors.red.shade900, fontWeight: FontWeight.w600),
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
                            style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w800),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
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
                _tabDados(l, df),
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
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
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
      OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.edit), label: const Text('Editar')),
      OutlinedButton.icon(onPressed: () {}, icon: const Icon(Icons.print), label: const Text('Imprimir')),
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
      decoration: BoxDecoration(color: c.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
      child: Text(t, style: TextStyle(color: c, fontWeight: FontWeight.w700)),
    );
  }

  Widget _tabDados(Liminar l, DateFormat df) {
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
                    Text(k, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                    Text(v, style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
              );
          final dtf = DateFormat('dd/MM/yyyy HH:mm:ss', 'pt_BR');
          final items = [
            cell('Processo judicial', l.processoJudicial),
            cell('Vara', l.vara),
            cell('Comarca', l.comarca),
            cell('Natureza', NaturezaLiminar.fromDb(l.natureza).labelPt),
            cell('Valor da causa', NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$ ').format(l.valorCausa ?? 0)),
            cell('Patrono', l.patrono ?? '—'),
            cell('Data recebimento', df.format(l.dataRecebimento)),
            if (l.registradoEm != null) cell('Data/hora do registro', dtf.format(l.registradoEm!)),
            if (l.registranteNome != null && l.registranteNome!.trim().isNotEmpty)
              cell(
                'Cadastrado por',
                l.registranteMatricula != null && l.registranteMatricula!.trim().isNotEmpty
                    ? '${l.registranteNome!.trim()} · mat. ${l.registranteMatricula!.trim()}'
                    : l.registranteNome!.trim(),
              ),
            cell('Meio', l.meioRecebimento),
            cell('Processo apenso', l.processoApenso ?? '—'),
            cell('Assessor jurídico', l.assessorJuridicoNome),
            cell('Técnico responsável', l.tecnicoResponsavelNome ?? '—'),
            cell('Setor competente', l.setorCompetente ?? '—'),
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
                FaixaEtariaLiminar.labelParaExibicao(l.faixaEtaria) ?? l.faixaEtaria ?? '—',
              ),
              _kv('Representante', l.representante ?? '—'),
            ],
          ),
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
                    Icon(Icons.flag_outlined, size: 18, color: Colors.teal.shade800),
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
                  style: TextStyle(fontSize: 12, height: 1.4, color: Colors.grey.shade900),
                ),
              ],
            ),
          ),
          if (l.atendimentoItens.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Itens solicitados',
              style: TextStyle(fontWeight: FontWeight.w700, color: Colors.grey.shade800),
            ),
            const SizedBox(height: 8),
            ...l.atendimentoItens.map(
              (i) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.chevron_right, size: 18, color: Colors.grey.shade600),
                    Expanded(child: Text(i.displayLabel, style: const TextStyle(fontWeight: FontWeight.w500))),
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
            Text(k, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            Text(v, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      );

  Widget _caixaInfo(String t, String v) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t, style: TextStyle(fontWeight: FontWeight.w600, color: Colors.grey.shade800)),
          const SizedBox(height: 4),
          Text(v),
        ],
      ),
    );
  }

  Widget _tabFluxo(Liminar l) {
    final etapas = etapasFluxoDe(l);
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: etapas.length,
      itemBuilder: (context, i) {
        final e = etapas[i];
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
        return Card(
          color: bg,
          child: ListTile(
            leading: CircleAvatar(backgroundColor: Colors.white, child: Text('${e.ordem}')),
            title: Text(e.titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(e.subtitulo ?? '—'),
            trailing: Text(
              e.situacao.replaceAll('_', ' '),
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: e.situacao == 'concluida' ? Colors.green.shade800 : Colors.grey.shade800,
              ),
            ),
            isThreeLine: true,
          ),
        );
      },
    );
  }

  Widget _tabDocs(Liminar l) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade400, style: BorderStyle.solid),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_upload_outlined, size: 48, color: Colors.grey.shade500),
              const SizedBox(height: 12),
              const Text('Clique ou arraste para adicionar documentos'),
              Text('PDF, PNG, JPG, DOCX até 20MB', style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
              if (l.anexos.isEmpty) Text('Nenhum documento anexado', style: TextStyle(color: Colors.grey.shade500)),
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
    final df = DateFormat('dd/MM/yyyy HH:mm', 'pt_BR');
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
