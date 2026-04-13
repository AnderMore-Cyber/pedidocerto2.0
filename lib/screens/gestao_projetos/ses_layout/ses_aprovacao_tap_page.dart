import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import '../../../modules/usuarios/models/usuario_model.dart';
import '../projeto_cadastro_screen.dart';
import '../tap_devolucao_alta_gestao_screen.dart';
import 'ses_projetos_theme.dart';

/// Projetos com TAP **em análise**: fila para membros do time [GestaoProjetosRepository.nomeTimeAltaGestao].
class SesAprovacaoTapPage extends StatefulWidget {
  const SesAprovacaoTapPage({super.key, this.usuarioLogado});

  final UsuarioModel? usuarioLogado;

  @override
  State<SesAprovacaoTapPage> createState() => _SesAprovacaoTapPageState();
}

class _SesAprovacaoTapPageState extends State<SesAprovacaoTapPage> {
  final _repo = GestaoProjetosRepository();
  List<ProjectModel> _lista = [];
  bool _loading = true;
  String? _erro;

  static final _fmtMoeda = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  static String? _fmtEnvio(DateTime? d) {
    if (d == null) return null;
    return DateFormat('dd/MM/yyyy HH:mm', 'pt_BR').format(d.toLocal());
  }

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _loading = true;
      _erro = null;
    });
    try {
      final list =
          await _repo.listarProjetos(status: StatusProjetoPublico.emAnalise);
      list.sort((a, b) {
        final ta = a.tapEnviadoEm;
        final tb = b.tapEnviadoEm;
        if (ta == null && tb == null) return b.dataInicio.compareTo(a.dataInicio);
        if (ta == null) return 1;
        if (tb == null) return -1;
        return tb.compareTo(ta);
      });
      if (mounted) {
        setState(() {
          _lista = list;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = e.toString();
          _loading = false;
        });
      }
    }
  }

  String _tipoLabel(String? t) {
    final e = TipoProjetoPublico.fromDb(t);
    return e == null ? (t ?? '—') : TipoProjetoPublico.label(e);
  }

  String _fmtData(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  int? _diasAguardando(ProjectModel p) {
    final t = p.tapEnviadoEm;
    if (t == null) return null;
    final a = DateTime(t.year, t.month, t.day);
    final h = DateTime.now();
    final b = DateTime(h.year, h.month, h.day);
    return b.difference(a).inDays;
  }

  Future<void> _abrirTap(ProjectModel p) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (ctx) => ProjetoCadastroScreen(
          projetoExistente: p,
          usuarioLogado: widget.usuarioLogado,
          createdBy: widget.usuarioLogado?.id,
          embedded: false,
        ),
      ),
    );
    if (mounted) await _carregar();
  }

  Future<void> _aprovar(ProjectModel p) async {
    final uid = widget.usuarioLogado?.id;
    if (uid == null || uid.isEmpty) return;
    try {
      await _repo.aprovarTapIniciarExecucao(p.id, uid);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('TAP de “${p.nome}” aprovado. Projeto em execução.')),
      );
      await _carregar();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao aprovar: $e')),
        );
      }
    }
  }

  Future<void> _devolver(ProjectModel p) async {
    final escolha = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Devolver TAP ao rascunho?'),
        content: Text(
          'O projeto “${p.nome}” volta para rascunho e poderá ser ajustado e reenviado para análise.\n\n'
          'Deseja registrar solicitação de mudança da Alta Gestão (escopo, mensagens e eventual inclusão no plano)?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'cancelar'),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'so_devolver'),
            child: const Text('Apenas devolver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'com_solicitacao'),
            child: const Text('Registrar solicitação'),
          ),
        ],
      ),
    );
    if (escolha == 'cancelar' || escolha == null || !mounted) return;

    if (escolha == 'com_solicitacao') {
      final ok = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (ctx) => TapDevolucaoAltaGestaoScreen(
            projeto: p,
            usuarioLogado: widget.usuarioLogado,
          ),
        ),
      );
      if (!mounted) return;
      if (ok == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('“${p.nome}” devolvido ao rascunho com registro da Alta Gestão.')),
        );
        await _carregar();
      }
      return;
    }

    try {
      await _repo.devolverTapAoRascunho(p.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('“${p.nome}” devolvido ao rascunho.')),
      );
      await _carregar();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e')),
        );
      }
    }
  }

  Widget _kpiCard({
    required String titulo,
    required String valor,
    required String subtitulo,
    IconData? icon,
    Color? accent,
  }) {
    final ac = accent ?? SesProjetosTheme.sidebarBg;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 3,
                height: 18,
                decoration: BoxDecoration(
                  color: ac,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              if (icon != null) ...[
                Icon(icon, size: 18, color: ac),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  titulo,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 11.5,
                    height: 1.2,
                    color: Colors.grey.shade800,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            valor,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitulo,
            style: TextStyle(
              fontSize: 11,
              height: 1.3,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _projetoCard(ProjectModel p, {required bool botoesEmColuna}) {
    final envio = _fmtEnvio(p.tapEnviadoEm);
    final dias = _diasAguardando(p);
    final orc = p.orcamentoEstimado;
    final gut = p.gutProduto;

    final infoRows = <Widget>[
      _infoRow('Tipo', _tipoLabel(p.tipoProjeto)),
      _infoRow('Período', '${_fmtData(p.dataInicio)} → ${_fmtData(p.dataFim)}'),
      if ((p.orgaoUnidade ?? '').trim().isNotEmpty)
        _infoRow('Órgão / unidade', p.orgaoUnidade!.trim()),
      _infoRow(
        'Gerente (TAP)',
        (p.gerenteProjetoNomeManual ?? '').trim().isNotEmpty
            ? p.gerenteProjetoNomeManual!.trim()
            : (p.gerenteProjetoId != null ? 'Cadastrado no sistema' : '—'),
      ),
      _infoRow(
        'Patrocinador',
        (p.patrocinadorNomeManual ?? '').trim().isNotEmpty
            ? p.patrocinadorNomeManual!.trim()
            : (p.patrocinadorId != null ? 'Cadastrado no sistema' : '—'),
      ),
      _infoRow('Orçamento estimado',
          orc != null ? _fmtMoeda.format(orc) : 'Não informado'),
      _infoRow('Prioridade GUT', gut != null ? '$gut (G×U×T)' : '—'),
      if (envio != null) _infoRow('Enviado para análise', envio),
      if (dias != null)
        _infoRow(
          'Tempo na fila',
          dias == 0
              ? 'Hoje'
              : '$dias dia${dias == 1 ? '' : 's'} aguardando decisão',
        ),
    ];

    final acoes = [
      SizedBox(
        width: botoesEmColuna ? double.infinity : null,
        child: OutlinedButton.icon(
          onPressed: () => _abrirTap(p),
          icon: const Icon(Icons.open_in_new, size: 18),
          label: const Text('Abrir TAP'),
        ),
      ),
      SizedBox(
        width: botoesEmColuna ? double.infinity : null,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: SesProjetosTheme.success,
          ),
          onPressed: () => _aprovar(p),
          icon: const Icon(Icons.verified_outlined, size: 18),
          label: const Text('Aprovar'),
        ),
      ),
      SizedBox(
        width: botoesEmColuna ? double.infinity : null,
        child: FilledButton.tonalIcon(
          onPressed: () => _devolver(p),
          icon: const Icon(Icons.undo, size: 18),
          label: const Text('Devolver ao rascunho'),
        ),
      ),
    ];

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.nome,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: Color(0xFF0F172A),
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _chip('Em análise', Icons.hourglass_top_outlined,
                              SesProjetosTheme.sidebarBg),
                          if (p.projetoEstrategico)
                            _chip('Estratégico', Icons.star_outline,
                                Colors.deepOrange),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (botoesEmColuna)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < infoRows.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: Colors.grey.shade200),
                    infoRows[i],
                  ],
                  const SizedBox(height: 14),
                  ...acoes.map((w) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: w,
                      )),
                ],
              )
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 5,
                    child: Column(
                      children: [
                        for (var i = 0; i < infoRows.length; i++) ...[
                          if (i > 0)
                            Divider(height: 1, color: Colors.grey.shade200),
                          infoRows[i],
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final w in acoes)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: w,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String texto, IconData icon, Color cor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cor.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: cor),
          const SizedBox(width: 5),
          Text(
            texto,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: cor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(
              k,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              v,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.35,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final uid = widget.usuarioLogado?.id;
    if (uid == null || uid.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Entre com um usuário autenticado para usar este painel.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade700),
          ),
        ),
      );
    }
    if (_erro != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: SelectableText(
            _erro!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      );
    }

    final n = _lista.length;
    final nEst = _lista.where((p) => p.projetoEstrategico).length;
    final comOrc = _lista.where((p) => p.orcamentoEstimado != null).length;
    final maxDias = _lista
        .map(_diasAguardando)
        .whereType<int>()
        .fold<int>(0, (a, b) => math.max(a, b));

    return RefreshIndicator(
      onRefresh: _carregar,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final padH = w > 960 ? 28.0 : (w > 520 ? 16.0 : 12.0);
          final botoesColuna = w < 720;
          final kpiCols = w > 900 ? 4 : (w > 600 ? 2 : 1);

          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(padH, 8, padH, 28),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Aprovação de TAP — Alta Gestão',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF0F172A),
                          ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Fila de projetos com status Em análise. Apenas membros do time '
                      '“${GestaoProjetosRepository.nomeTimeAltaGestao}” acessam este painel. '
                      'Aprovar coloca o projeto em execução; devolver reabre o rascunho.',
                      style: TextStyle(
                        color: Colors.grey.shade700,
                        height: 1.45,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 18),
                    LayoutBuilder(
                      builder: (context, bc) {
                        final cw = bc.maxWidth;
                        const gap = 10.0;
                        final cols = kpiCols;
                        final cell =
                            cols <= 1 ? cw : (cw - (cols - 1) * gap) / cols;
                        return Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          children: [
                            SizedBox(
                              width: cell,
                              child: _kpiCard(
                                titulo: 'Na fila de aprovação',
                                valor: '$n',
                                subtitulo: 'TAP enviado · aguardando decisão',
                                icon: Icons.pending_actions_outlined,
                              ),
                            ),
                            SizedBox(
                              width: cell,
                              child: _kpiCard(
                                titulo: 'Marcados estratégicos',
                                valor: '$nEst',
                                subtitulo: 'Prioridade no portfólio',
                                icon: Icons.military_tech_outlined,
                                accent: Colors.deepOrange,
                              ),
                            ),
                            SizedBox(
                              width: cell,
                              child: _kpiCard(
                                titulo: 'Com orçamento no TAP',
                                valor: '$comOrc',
                                subtitulo: 'De $n na fila',
                                icon: Icons.payments_outlined,
                              ),
                            ),
                            SizedBox(
                              width: cell,
                              child: _kpiCard(
                                titulo: 'Maior tempo na fila',
                                valor: n == 0 ? '—' : '${maxDias}d',
                                subtitulo: n == 0
                                    ? 'Nenhum item'
                                    : 'Desde o envio para análise',
                                icon: Icons.schedule_outlined,
                                accent: maxDias > 14
                                    ? SesProjetosTheme.danger
                                    : SesProjetosTheme.sidebarBg,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                    if (_lista.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(32),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Column(
                          children: [
                            Icon(Icons.check_circle_outline,
                                size: 48, color: Colors.green.shade600),
                            const SizedBox(height: 14),
                            Text(
                              'Nenhum TAP aguardando aprovação',
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Quando um gestor enviar um TAP para análise, ele aparecerá aqui.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      ..._lista.map(
                        (p) => _projetoCard(p, botoesEmColuna: botoesColuna),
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
